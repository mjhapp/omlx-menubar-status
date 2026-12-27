import AppKit
import SwiftUI

/// Owns the menubar status item and the dropdown panel.
///
/// Replaces the SwiftUI `MenuBarExtra` scene, which owns its window and
/// closes it the moment it loses focus. An AppKit panel lets the dropdown
/// reproduce the old click-away behavior while staying openable again from
/// the status button at any time.
@MainActor
final class StatusItemController: NSObject {
    private static let panelWidth: CGFloat = 480
    private static let anchorGap: CGFloat = 4
    private static let initialHeight: CGFloat = 120

    private let coordinator: FleetCoordinator
    private let configurationStore: any ServerConfigurationStore
    private let onOpenSettings: () -> Void

    /// The server the icon and dashboard follow; swaps when the user
    /// picks another server.
    private var monitor: StatusMonitor { coordinator.selectedMonitor }

    private let statusItem: NSStatusItem
    private let dropdown: NSPanel
    private let placementState = PlacementState()
    private var dashboard: NSWindow?
    /// Standalone bar windows keyed by placement (`.top`, `.side`).
    private var bars: [WindowPlacement: NSPanel] = [:]
    /// Hosting views for the bar windows; their root views are rebuilt
    /// whenever the window length or the pill grouping changes.
    private var barHostings: [WindowPlacement: NSHostingView<AnyView>] = [:]
    /// The pill grouping each bar's content currently renders.
    private var barRowCaches: [WindowPlacement: [[ServerFleetEntry]]] = [:]
    /// The window length each bar's content is currently framed at.
    private var barContentLengths: [WindowPlacement: CGFloat] = [:]
    /// Cumulative translation of each in-flight long-axis resize drag,
    /// so successive drag events convert to incremental deltas.
    private var barResizeTranslations: [WindowPlacement: CGFloat] = [:]
    /// Cumulative translation of each in-flight bottom-edge row drag,
    /// and the stored row count it began from.
    private var barRowTranslations: [WindowPlacement: CGFloat] = [:]
    private var barRowDragBases: [WindowPlacement: Int] = [:]
    /// Each bar's minimum length (what its content needs), refreshed
    /// whenever the fleet changes so drag clamping never re-measures.
    private var barMinLengths: [WindowPlacement: CGFloat] = [:]
    private var barMoveTasks: [WindowPlacement: Task<Void, Never>] = [:]
    private var monitors: [Any] = []
    private var topAnchorY: CGFloat = 0

    init(
        coordinator: FleetCoordinator,
        configurationStore: any ServerConfigurationStore,
        onOpenSettings: @escaping () -> Void
    ) {
        self.coordinator = coordinator
        self.configurationStore = configurationStore
        self.onOpenSettings = onOpenSettings
        statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )
        dropdown = Self.makePanel()
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(toggleDropdown)
        }
        dropdown.contentView = NSHostingView(rootView: content())
        updateIcon()
        startObserving()
        restorePlacement()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isFloating else { return }
                self.dropdown.orderOut(nil)
            }
        }
    }

    /// The dashboard currently lives in the floating window.
    private var isFloating: Bool {
        placementState.placement == .floating
    }

    // MARK: - Content

    private func content() -> MenuBarContent {
        MenuBarContent(
            coordinator: coordinator,
            onOpenSettings: onOpenSettings,
            placementState: placementState,
            onPlacementChange: { [weak self] placement in
                self?.setPlacement(placement)
            },
            onClose: { [weak self] in self?.unpin() },
            onContentSizeChange: { [weak self] size in
                MainActor.assumeIsolated {
                    self?.applyContentSize(size)
                }
            }
        )
    }

    /// Content for the pinned dashboard window: its own "x" closes and
    /// unpins, and size changes resize the window in place.
    private func dashboardContent() -> MenuBarContent {
        MenuBarContent(
            coordinator: coordinator,
            onOpenSettings: onOpenSettings,
            placementState: placementState,
            onPlacementChange: { [weak self] placement in
                self?.setPlacement(placement)
            },
            onClose: { [weak self] in self?.unpin() },
            presentsInWindow: true,
            onContentSizeChange: { [weak self] size in
                MainActor.assumeIsolated {
                    self?.applyDashboardContentSize(size)
                }
            }
        )
    }

    // MARK: - Panel

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(
                x: 0, y: 0, width: panelWidth, height: initialHeight
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        return panel
    }

    /// Shows the dropdown just below the status button, clamped to the
    /// screen's visible frame.
    private func present() {
        let height = (dropdown.contentView as? NSHostingView<MenuBarContent>)?
            .fittingSize.height
            ?? dropdown.frame.height
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main
        else {
            dropdown.orderFrontRegardless()
            return
        }
        let buttonFrame = statusItem.button?.window?.frame ?? .zero
        let visible = screen.visibleFrame
        let x = min(
            max(buttonFrame.minX, visible.minX),
            max(visible.minX, visible.maxX - Self.panelWidth)
        )
        let top = buttonFrame.minY - Self.anchorGap
        topAnchorY = top
        dropdown.setFrame(
            NSRect(
                x: x,
                y: top - height,
                width: Self.panelWidth,
                height: height
            ),
            display: true
        )
        dropdown.orderFrontRegardless()
    }

    /// Keeps the window's top edge fixed while the content grows or
    /// shrinks (online vs. offline states, model list), so a dragged
    /// pinned window resizes in place instead of snapping back.
    private func applyContentSize(_ size: CGSize) {
        guard dropdown.isVisible else { return }
        let newHeight = max(size.height, 1)
        let originY = PanelGeometry.fixedTopOriginY(
            currentOriginY: dropdown.frame.origin.y,
            currentHeight: dropdown.frame.height,
            newHeight: newHeight
        )
        dropdown.setFrame(
            NSRect(
                x: dropdown.frame.origin.x,
                y: originY,
                width: Self.panelWidth,
                height: newHeight
            ),
            display: true
        )
    }

    // MARK: - Interaction

    @objc private func toggleDropdown() {
        if isFloating {
            // One dashboard at a time: while pinned, the menubar click
            // toggles the real window instead of the dropdown panel.
            guard let dashboard else { return }
            if dashboard.isVisible {
                dashboard.orderOut(nil)
            } else {
                dashboard.makeKeyAndOrderFront(nil)
            }
            return
        }
        if dropdown.isVisible {
            dropdown.orderOut(nil)
        } else {
            installClickMonitors()
            present()
        }
    }

    // MARK: - Placement

    /// Restores the persisted placement at launch: floating and bar
    /// placements reopen their windows; the dropdown is the default.
    private func restorePlacement() {
        let placement = configurationStore.windowPlacement
        guard placement != .menuBar else { return }
        placementState.placement = placement
        switch placement {
        case .floating:
            showDashboard()
        case .top, .side:
            showBar(placement)
        case .menuBar:
            break
        }
    }

    /// Applies a user placement choice: updates the observable mirror,
    /// persists it, and moves the dashboard between the dropdown and
    /// the standalone windows.
    private func setPlacement(_ placement: WindowPlacement) {
        guard placement.isAvailable, placement != placementState.placement
        else { return }
        placementState.placement = placement
        configurationStore.setWindowPlacement(placement)
        switch placement {
        case .menuBar:
            // The dashboard stays visible: the standalone windows step
            // aside and the dropdown opens right below the status item,
            // so the switch reads as a snap back rather than a close.
            hideBars()
            dashboard?.orderOut(nil)
            installClickMonitors()
            present()
        case .floating:
            hideBars()
            dropdown.orderOut(nil)
            showDashboard()
        case .top, .side:
            hideBars(except: placement)
            dropdown.orderOut(nil)
            dashboard?.orderOut(nil)
            showBar(placement)
        }
    }

    /// Hides every standalone bar window, optionally keeping one.
    private func hideBars(except placement: WindowPlacement? = nil) {
        for (key, panel) in bars where key != placement {
            panel.orderOut(nil)
        }
    }

    /// The window's "x": closes it and returns to dropdown mode without
    /// reopening anything.
    private func unpin() {
        placementState.placement = .menuBar
        configurationStore.setWindowPlacement(.menuBar)
        dashboard?.orderOut(nil)
    }

    private func showDashboard() {
        if dashboard == nil {
            let window = DashboardWindow.make()
            guard let surface = window.contentView else { return }
            let hosting = NSHostingView(rootView: dashboardContent())
            hosting.translatesAutoresizingMaskIntoConstraints = false
            surface.addSubview(hosting)
            NSLayoutConstraint.activate([
                hosting.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
                hosting.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
                hosting.bottomAnchor.constraint(equalTo: surface.bottomAnchor),
                hosting.topAnchor.constraint(
                    equalTo: surface.topAnchor,
                    constant: DashboardWindow.titlebarHeight(of: window)
                ),
            ])
            dashboard = window
        }
        guard let window = dashboard else { return }

        // Anchor just below the status button, clamped on screen.
        let height = dashboardHeight()
        if let screen = statusItem.button?.window?.screen ?? NSScreen.main {
            let buttonFrame = statusItem.button?.window?.frame ?? .zero
            let visible = screen.visibleFrame
            let x = min(
                max(buttonFrame.minX, visible.minX),
                max(visible.minX, visible.maxX - Self.panelWidth)
            )
            let top = buttonFrame.minY - Self.anchorGap
            window.setFrame(
                NSRect(x: x, y: top - height, width: Self.panelWidth, height: height),
                display: true
            )
        }
        window.makeKeyAndOrderFront(nil)
        // Traffic-light buttons only materialize once the window is on
        // screen; hide them on first display.
        DashboardWindow.hideTrafficLights(of: window)
    }

    /// Full window height: content plus the title-bar drag strip.
    private func dashboardHeight() -> CGFloat {
        guard let dashboard else { return DashboardWindow.fallbackTitlebarHeight + Self.initialHeight }
        let titlebar = DashboardWindow.titlebarHeight(of: dashboard)
        return titlebar + Self.initialHeight
    }

    /// Resizes the pinned window in place as the content grows or
    /// shrinks, keeping the top edge (and thus the dragged position)
    /// fixed.
    private func applyDashboardContentSize(_ size: CGSize) {
        guard let dashboard, dashboard.isVisible else { return }
        let titlebar = DashboardWindow.titlebarHeight(of: dashboard)
        let newHeight = titlebar + max(size.height, 1)
        let originY = PanelGeometry.fixedTopOriginY(
            currentOriginY: dashboard.frame.origin.y,
            currentHeight: dashboard.frame.height,
            newHeight: newHeight
        )
        dashboard.setFrame(
            NSRect(
                x: dashboard.frame.origin.x,
                y: originY,
                width: Self.panelWidth,
                height: newHeight
            ),
            display: true
        )
    }

    // MARK: - Bar placements (top and side)

    /// The bar's user-owned row count, persisted per placement.
    private func storedRowCount(_ placement: WindowPlacement) -> Int {
        switch placement {
        case .top: configurationStore.topBarRowCount
        case .side: configurationStore.sideBarRowCount
        case .menuBar, .floating: 1
        }
    }

    private func setStoredRowCount(
        _ rows: Int,
        placement: WindowPlacement
    ) {
        switch placement {
        case .top: configurationStore.setTopBarRowCount(rows)
        case .side: configurationStore.setSideBarRowCount(rows)
        case .menuBar, .floating: break
        }
    }

    private func topBarContent(
        for placement: WindowPlacement,
        pillRows: [[ServerFleetEntry]]
    ) -> TopBarContent {
        TopBarContent(
            coordinator: coordinator,
            placementState: placementState,
            onPlacementChange: { [weak self] newPlacement in
                self?.setPlacement(newPlacement)
            },
            pillRows: pillRows,
            onResizeChanged: { [weak self] translation in
                self?.applyBarResize(placement, translation: translation)
            },
            onResizeEnded: { [weak self] in
                self?.barResizeTranslations[placement] = nil
            },
            // The side bar's content is rotated a quarter turn, so its
            // long axis runs vertically on screen.
            resizeCursor: placement == .top ? .resizeLeftRight : .resizeUpDown,
            onRowsChanged: { [weak self] translation in
                self?.applyBarRows(placement, translation: translation)
            },
            onRowsEnded: { [weak self] in
                self?.barRowTranslations[placement] = nil
                self?.barRowDragBases[placement] = nil
            },
            // The bottom-edge strip drags along the screen axis
            // perpendicular to the long-axis region.
            rowsCursor: placement == .top ? .resizeUpDown : .resizeLeftRight
        )
    }

    /// The bar's full content for a placement at a window length: the
    /// unrotated top bar, or — for the side placement — the exact same
    /// view rotated clockwise a quarter turn as a raster, pixel-for-pixel,
    /// text included, framed so the rotation fills the swapped-dimensions
    /// window exactly.
    private func barContent(
        placement: WindowPlacement,
        length: CGFloat,
        pillRows: [[ServerFleetEntry]]
    ) -> some View {
        let content = topBarContent(for: placement, pillRows: pillRows)
        guard placement == .side else {
            return AnyView(
                content.frame(maxWidth: .infinity, alignment: .leading)
            )
        }
        let height = CGFloat(max(pillRows.count, 1)) * TopBarWindow.size.height
        return AnyView(
            content
                .frame(width: length, height: height)
                .fixedSize()
                .rotationEffect(.degrees(90))
                .frame(
                    width: TopBarWindow.size.height,
                    height: length
                )
        )
    }

    /// The server pills shown in bars, grouped per row: measured pill
    /// widths plus the header's measured width feed the balanced layout,
    /// with the header leading the first row.
    private func barPillRows(
        placement: WindowPlacement,
        rowLength: CGFloat
    ) -> [[ServerFleetEntry]] {
        let entries = coordinator.fleetEntries.filter(\.showsInBars)
        guard !entries.isEmpty else { return [] }
        let assignment = BarRowLayout.rows(
            itemWidths: [measureHeaderWidth()]
                + entries.map(measurePillWidth),
            spacing: DashboardTheme.spaceS,
            rowLength: rowLength,
            rowCount: storedRowCount(placement)
        )
        // Item 0 is the header; each group's remaining indices select
        // pills.
        return assignment.map { row in
            row.filter { $0 > 0 }.map { entries[$0 - 1] }
        }
    }

    private func measurePillWidth(_ entry: ServerFleetEntry) -> CGFloat {
        ceil(
            NSHostingView(rootView: ServerPill(entry: entry)).fittingSize.width
        )
    }

    private func measureHeaderWidth() -> CGFloat {
        ceil(
            NSHostingView(
                rootView: TopBarHeader(
                    coordinator: coordinator,
                    placementState: placementState
                )
            ).fittingSize.width
        )
    }

    /// The bar's minimum length: the widest row of the balanced split of
    /// the content into the user's row count. The split that minimizes
    /// the widest row does not depend on the row length, so this is the
    /// shortest window in which every row fits.
    private func barContentMinLength(_ placement: WindowPlacement) -> CGFloat {
        let entries = coordinator.fleetEntries.filter(\.showsInBars)
        guard !entries.isEmpty else { return TopBarWindow.size.height }
        let itemWidths = [measureHeaderWidth()] + entries.map(measurePillWidth)
        let assignment = BarRowLayout.rows(
            itemWidths: itemWidths,
            spacing: DashboardTheme.spaceS,
            rowLength: .greatestFiniteMagnitude,
            rowCount: storedRowCount(placement)
        )
        let widestRow = assignment
            .map { row in
                BarRowLayout.rowWidth(
                    row.map { itemWidths[$0] },
                    spacing: DashboardTheme.spaceS
                )
            }
            .max() ?? TopBarWindow.size.height
        return ceil(widestRow) + 2 * DashboardTheme.spaceS
    }

    /// The screen a bar lives on; nil only when no screen exists.
    private func barScreen(_ placement: WindowPlacement) -> NSScreen? {
        bars[placement].flatMap { panel in
            NSScreen.screens.first { $0.frame.contains(panel.frame.origin) }
        } ?? NSScreen.main
    }

    /// The screen a bar lives on bounds its long dimension: the visible
    /// frame's width for the top bar, its height for the side bar.
    private func barMaxScreenLength(_ placement: WindowPlacement) -> CGFloat {
        guard let screen = barScreen(placement) else {
            return .greatestFiniteMagnitude
        }
        return placement == .top
            ? screen.visibleFrame.width
            : screen.visibleFrame.height
    }

    /// The most 36pt rows the screen can hold along the axis rows grow
    /// in: vertically for the top bar, along its length for the side bar.
    private func barMaxRowCount(_ placement: WindowPlacement) -> Int {
        guard let screen = barScreen(placement) else { return 1 }
        let limit = placement == .top
            ? screen.visibleFrame.height
            : screen.visibleFrame.width
        return max(1, Int(limit / TopBarWindow.size.height))
    }

    /// Shows the always-visible bar for a placement at its saved
    /// position, clamped to a screen so a stale origin can never strand
    /// it. Windows are created once and reused, so toggling placements
    /// back is instant.
    private func showBar(_ placement: WindowPlacement) {
        let installedNow: Bool
        switch placement {
        case .top:
            installedNow = bars[placement] == nil
            if installedNow {
                installBar(placement, panel: TopBarWindow.make())
            }
        case .side:
            installedNow = bars[placement] == nil
            if installedNow {
                installBar(placement, panel: SideBarWindow.make())
            }
        case .menuBar, .floating:
            return
        }
        guard let panel = bars[placement] else { return }
        refreshBarSize(placement, initialFit: installedNow)
        positionBar(panel, placement)
        panel.orderFrontRegardless()
    }

    /// Sizes a bar window along its long dimension. On first install the
    /// window hugs its content exactly; afterwards it only grows, so a
    /// manually widened bar survives fleet changes. The result is always
    /// clamped between the content's length and the screen. The top bar
    /// grows rightward from its left edge; the side bar grows downward
    /// from its top edge.
    private func refreshBarSize(
        _ placement: WindowPlacement,
        initialFit: Bool
    ) {
        guard let panel = bars[placement] else { return }
        let maxScreenLength = barMaxScreenLength(placement)
        // The content's length is the floor: manual resizing may widen
        // the bar but never shrink it below what the content needs.
        let minLength = BarGeometry.clampedLength(
            barContentMinLength(placement),
            minimum: TopBarWindow.size.height,
            maximum: maxScreenLength
        )
        barMinLengths[placement] = minLength
        let currentLength = placement == .top
            ? panel.frame.width
            : panel.frame.height
        let target = initialFit
            ? minLength
            : max(currentLength, minLength)
        applyBarLength(
            BarGeometry.clampedLength(
                target,
                minimum: minLength,
                maximum: maxScreenLength
            ),
            to: placement
        )
    }

    /// Applies one long-axis resize drag: the content view reports the
    /// gesture's cumulative translation, which converts to an incremental
    /// delta against the previous event. The result clamps between the
    /// cached content floor and the screen — never re-measuring content
    /// on every event.
    private func applyBarResize(
        _ placement: WindowPlacement,
        translation: CGFloat
    ) {
        guard let panel = bars[placement] else { return }
        let last = barResizeTranslations[placement] ?? 0
        barResizeTranslations[placement] = translation
        let delta = translation - last
        guard delta != 0 else { return }
        let currentLength = placement == .top
            ? panel.frame.width
            : panel.frame.height
        applyBarLength(
            BarGeometry.clampedLength(
                currentLength + delta,
                minimum: barMinLengths[placement] ?? TopBarWindow.size.height,
                maximum: barMaxScreenLength(placement)
            ),
            to: placement
        )
    }

    /// Applies one bottom-edge drag: the translation converts to a row
    /// count in 36pt steps against the count the drag began with, so a
    /// drag down (top bar) or away from the screen edge (side bar) adds
    /// rows and the opposite removes them.
    private func applyBarRows(
        _ placement: WindowPlacement,
        translation: CGFloat
    ) {
        guard let panel = bars[placement] else { return }
        barRowTranslations[placement] = translation
        let base = barRowDragBases[placement] ?? storedRowCount(placement)
        barRowDragBases[placement] = base
        let steps = Int(
            (translation / TopBarWindow.size.height).rounded()
        )
        let rows = min(
            max(base + steps, 1),
            barMaxRowCount(placement)
        )
        guard rows != storedRowCount(placement) else { return }
        setStoredRowCount(rows, placement: placement)
        applyBarLength(
            placement == .top ? panel.frame.width : panel.frame.height,
            to: placement
        )
    }

    /// Resizes a bar window to `newLength` along its long dimension,
    /// anchored at its fixed edge, and rebuilds the content when the
    /// length moved or the pills re-balanced into different rows. The
    /// short dimension grows in 36pt row steps to match.
    private func applyBarLength(
        _ newLength: CGFloat,
        to placement: WindowPlacement
    ) {
        guard let panel = bars[placement] else { return }
        let shortAxis = TopBarWindow.size.height
        let pillRows = barPillRows(
            placement: placement,
            rowLength: newLength - 2 * DashboardTheme.spaceS
        )
        let rowCount = max(pillRows.count, 1)
        var frame = panel.frame
        if placement == .top {
            frame.size = NSSize(
                width: newLength,
                height: CGFloat(rowCount) * shortAxis
            )
        } else {
            frame.origin.y = PanelGeometry.fixedTopOriginY(
                currentOriginY: panel.frame.origin.y,
                currentHeight: panel.frame.height,
                newHeight: newLength
            )
            frame.size = NSSize(width: shortAxis, height: newLength)
        }
        panel.setFrame(frame, display: true)

        guard barContentLengths[placement] != newLength
            || barRowCaches[placement] != pillRows
        else { return }
        barContentLengths[placement] = newLength
        barRowCaches[placement] = pillRows
        barHostings[placement]?.rootView = AnyView(
            barContent(
                placement: placement,
                length: newLength,
                pillRows: pillRows
            )
        )
    }

    /// Re-fits whichever bar is on screen when the fleet changes.
    private func refreshVisibleBar() {
        switch placementState.placement {
        case .top, .side:
            refreshBarSize(placementState.placement, initialFit: false)
        case .menuBar, .floating:
            break
        }
    }

    private func installBar(
        _ placement: WindowPlacement,
        panel: NSPanel
    ) {
        guard let surface = panel.contentView else { return }
        let hosting = NSHostingView(rootView: AnyView(EmptyView()))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: surface.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: surface.bottomAnchor),
        ])
        barHostings[placement] = hosting
        bars[placement] = panel
        observeBarMoves(panel, placement)
    }

    /// Restores the saved origin — the screen that contains it wins, so
    /// a saved position on another display follows that display — falling
    /// back to the placement's default, clamped to the visible frame.
    private func positionBar(_ panel: NSPanel, _ placement: WindowPlacement) {
        let saved: BarWindowPosition?
        switch placement {
        case .top: saved = configurationStore.topBarPosition
        case .side: saved = configurationStore.sideBarPosition
        case .menuBar, .floating: saved = nil
        }
        let size = panel.frame.size
        let point = saved.map { CGPoint(x: $0.x, y: $0.y) }
        let screen = point.flatMap { origin in
            NSScreen.screens.first { $0.frame.contains(origin) }
        } ?? NSScreen.main
        guard let screen else {
            panel.orderFrontRegardless()
            return
        }
        let fallback: (CGSize, CGRect) -> CGPoint = { size, visible in
            placement == .side
                ? BarGeometry.defaultSideOrigin(size: size, visible: visible)
                : BarGeometry.defaultTopOrigin(size: size, visible: visible)
        }
        let origin = point.map {
            BarGeometry.clampedOrigin($0, size: size, visible: screen.visibleFrame)
        } ?? fallback(size, screen.visibleFrame)
        panel.setFrameOrigin(origin)
    }

    /// Persists a bar's origin after each drag, debounced so a long
    /// drag writes once when it settles.
    private func observeBarMoves(_ panel: NSPanel, _ placement: WindowPlacement) {
        NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.scheduleBarPositionSave(panel, placement)
            }
        }
    }

    private func scheduleBarPositionSave(_ panel: NSPanel, _ placement: WindowPlacement) {
        let origin = panel.frame.origin
        barMoveTasks[placement]?.cancel()
        barMoveTasks[placement] = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let position = BarWindowPosition(x: origin.x, y: origin.y)
            switch placement {
            case .top: configurationStore.setTopBarPosition(position)
            case .side: configurationStore.setSideBarPosition(position)
            case .menuBar, .floating: break
            }
        }
    }

    /// Closes the dropdown when a click lands outside of it and outside of
    /// the status button, reproducing `MenuBarExtra`'s click-away. Pinned
    /// windows are exempt — they stay until closed by their "x" or the
    /// status button.
    private func installClickMonitors() {
        guard monitors.isEmpty else { return }

        func handleClick() {
            guard dropdown.isVisible, !isFloating else { return }
            let closed = PopoverDismissal.shouldClose(
                point: NSEvent.mouseLocation,
                panelFrame: dropdown.frame,
                buttonFrame: statusItem.button?.window?.frame
            )
            if closed {
                dropdown.orderOut(nil)
            }
        }

        let global = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        ) { _ in
            MainActor.assumeIsolated(handleClick)
        }
        let local = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        ) { event in
            MainActor.assumeIsolated(handleClick)
            return event
        }
        monitors = [global, local].compactMap { $0 }
    }

    // MARK: - Icon

    private func updateIcon() {
        let status = MenuBarStatus.make(
            phase: monitor.connectionPhase,
            snapshot: monitor.snapshot
        )
        let image = NSImage(
            systemSymbolName: status.systemImage,
            accessibilityDescription: "oMLX status"
        )
        image?.isTemplate = true
        guard let button = statusItem.button else { return }
        button.image = image
        // The metric label sits beside the bolt; nil or Off means
        // bolt-only, exactly as before.
        let label = MenuBarMetricLabel.make(
            metric: configurationStore.menuBarMetric,
            snapshot: monitor.snapshot
        )
        button.title = label ?? ""
        button.imagePosition = label == nil ? .imageOnly : .imageLeading
    }

    /// Re-arms the observation loop each time state changes so the status
    /// icon follows connection phase and live activity. Reading through
    /// `coordinator.selectedMonitor` also tracks selection and fleet
    /// changes, so switching servers re-points the icon. The whole fleet
    /// is tracked too: adding or removing a server changes the bar
    /// content's length, which re-fits the bar window.
    private func startObserving() {
        let current = coordinator.selectedMonitor
        withObservationTracking({
            _ = coordinator.selectedEntry
            _ = coordinator.fleetEntries
            _ = current.connectionPhase
            _ = current.snapshot
        }, onChange: { [weak self] in
            Task { @MainActor in
                self?.updateIcon()
                self?.startObserving()
                self?.refreshVisibleBar()
            }
        })
    }
}