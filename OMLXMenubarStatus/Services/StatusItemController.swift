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
    /// Hosting views for the bar windows; the side bar's root view is
    /// rebuilt whenever its rotated content's length changes.
    private var barHostings: [WindowPlacement: NSHostingView<AnyView>] = [:]
    /// Length the side bar's rotated content is currently framed at.
    private var sideBarContentLength: CGFloat = TopBarWindow.size.width
    /// Cumulative translation of each in-flight long-axis resize drag,
    /// so successive drag events convert to incremental deltas.
    private var barResizeTranslations: [WindowPlacement: CGFloat] = [:]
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

    private func topBarContent(for placement: WindowPlacement) -> TopBarContent {
        TopBarContent(
            coordinator: coordinator,
            placementState: placementState,
            onPlacementChange: { [weak self] newPlacement in
                self?.setPlacement(newPlacement)
            },
            onResizeChanged: { [weak self] translation in
                self?.applyBarResize(placement, translation: translation)
            },
            onResizeEnded: { [weak self] in
                self?.barResizeTranslations[placement] = nil
            },
            // The side bar's content is rotated a quarter turn, so its
            // long axis runs vertically on screen.
            resizeCursor: placement == .top ? .resizeLeftRight : .resizeUpDown
        )
    }

    /// The side bar's content: the exact same view, rotated clockwise a
    /// quarter turn as a raster — pixel-for-pixel, text included — laid
    /// out inside the swapped-dimensions window. `length` is the bar's
    /// current long-dimension length in points; the unrotated content is
    /// framed to it so the rotation fills the window exactly.
    private func sideBarContent(length: CGFloat) -> some View {
        topBarContent(for: .side)
            .frame(
                width: length,
                height: TopBarWindow.size.height
            )
            .fixedSize()
            .rotationEffect(.degrees(90))
            .frame(
                width: TopBarWindow.size.height,
                height: length
            )
    }

    /// The bar content's intrinsic long-dimension length: an unattached
    /// hosting view reports the fit-to-content width of the unrotated
    /// top bar, which is what both placements size themselves to.
    private func measureBarContentLength() -> CGFloat {
        let hosting = NSHostingView(rootView: topBarContent(for: .top))
        return ceil(hosting.fittingSize.width)
    }

    /// The screen a bar lives on bounds its long dimension: the visible
    /// frame's width for the top bar, its height for the side bar.
    private func barMaxScreenLength(_ placement: WindowPlacement) -> CGFloat {
        let panel = bars[placement]
        let screen = panel.flatMap { panel in
            NSScreen.screens.first { $0.frame.contains(panel.frame.origin) }
        } ?? NSScreen.main
        guard let screen else { return .greatestFiniteMagnitude }
        return placement == .top
            ? screen.visibleFrame.width
            : screen.visibleFrame.height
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
                installBar(
                    placement,
                    panel: TopBarWindow.make(),
                    content: topBarContent(for: .top)
                )
            }
        case .side:
            installedNow = bars[placement] == nil
            if installedNow {
                installBar(
                    placement,
                    panel: SideBarWindow.make(),
                    content: sideBarContent(length: sideBarContentLength)
                )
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
    /// manually widened bar survives fleet changes. The short axis stays
    /// locked, and the result is always clamped between the content's
    /// length and the screen. The top bar grows rightward from its left
    /// edge; the side bar grows downward from its top edge.
    private func refreshBarSize(
        _ placement: WindowPlacement,
        initialFit: Bool
    ) {
        guard let panel = bars[placement] else { return }
        let maxScreenLength = barMaxScreenLength(placement)
        // The content's length is the floor: manual resizing may widen
        // the bar but never shrink it below what the content needs.
        let minLength = BarGeometry.clampedLength(
            measureBarContentLength(),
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

    /// Resizes a bar window to `newLength` along its long dimension,
    /// anchored at its fixed edge, and re-frames the side bar's rotated
    /// content when that length moves.
    private func applyBarLength(
        _ newLength: CGFloat,
        to placement: WindowPlacement
    ) {
        guard let panel = bars[placement] else { return }
        let shortAxis = TopBarWindow.size.height
        var frame = panel.frame
        if placement == .top {
            frame.size = NSSize(width: newLength, height: shortAxis)
        } else {
            frame.origin.y = PanelGeometry.fixedTopOriginY(
                currentOriginY: panel.frame.origin.y,
                currentHeight: panel.frame.height,
                newHeight: newLength
            )
            frame.size = NSSize(width: shortAxis, height: newLength)
            // The rotated content is framed at the window's length;
            // re-frame its root view when that length moves.
            if newLength != sideBarContentLength,
               let hosting = barHostings[placement] {
                sideBarContentLength = newLength
                hosting.rootView = AnyView(sideBarContent(length: newLength))
            }
        }
        panel.setFrame(frame, display: true)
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
        panel: NSPanel,
        content: some View
    ) {
        guard let surface = panel.contentView else { return }
        let hosting = NSHostingView(rootView: AnyView(content))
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