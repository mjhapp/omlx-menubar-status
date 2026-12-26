import AppKit
import Observation
import SwiftUI

/// Observable mirror of the user's window placement so the hosted
/// SwiftUI content re-renders when it changes. The controller owns it
/// and persists every change through the configuration store.
@Observable
final class PlacementState {
    /// Where the dashboard lives; anything but `.menuBar` means a
    /// standalone window.
    var placement: WindowPlacement = .menuBar
}

/// Pure window-resize geometry for the panel.
enum PanelGeometry {
    /// AppKit window origin is the bottom-left corner, so keeping the top
    /// edge fixed while the height changes means moving the origin by the
    /// height delta — even after the user has dragged the panel.
    static func fixedTopOriginY(
        currentOriginY: CGFloat,
        currentHeight: CGFloat,
        newHeight: CGFloat
    ) -> CGFloat {
        currentOriginY + currentHeight - newHeight
    }
}

/// Pure dismissal geometry for the dropdown panel.
enum PopoverDismissal {
    /// A click dismisses the dropdown when it lands outside both the panel
    /// and the status-item button.
    static func shouldClose(
        point: NSPoint,
        panelFrame: NSRect,
        buttonFrame: NSRect?
    ) -> Bool {
        if panelFrame.contains(point) { return false }
        if let buttonFrame, buttonFrame.contains(point) { return false }
        return true
    }
}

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

    private func topBarContent() -> TopBarContent {
        TopBarContent(
            coordinator: coordinator,
            placementState: placementState,
            onPlacementChange: { [weak self] placement in
                self?.setPlacement(placement)
            }
        )
    }

    /// The side bar's content: the exact same view, rotated clockwise a
    /// quarter turn as a raster — pixel-for-pixel, text included — laid
    /// out inside the swapped-dimensions window.
    private func sideBarContent() -> some View {
        topBarContent()
            .frame(
                width: TopBarWindow.size.width,
                height: TopBarWindow.size.height
            )
            .fixedSize()
            .rotationEffect(.degrees(90))
            .frame(
                width: SideBarWindow.size.width,
                height: SideBarWindow.size.height
            )
    }

    /// Shows the always-visible bar for a placement at its saved
    /// position, clamped to a screen so a stale origin can never strand
    /// it. Windows are created once and reused, so toggling placements
    /// back is instant.
    private func showBar(_ placement: WindowPlacement) {
        switch placement {
        case .top:
            if bars[placement] == nil {
                installBar(placement, panel: TopBarWindow.make(), content: topBarContent())
            }
        case .side:
            if bars[placement] == nil {
                installBar(placement, panel: SideBarWindow.make(), content: sideBarContent())
            }
        case .menuBar, .floating:
            return
        }
        guard let panel = bars[placement] else { return }
        positionBar(panel, placement)
        panel.orderFrontRegardless()
    }

    private func installBar<V: View>(
        _ placement: WindowPlacement,
        panel: NSPanel,
        content: V
    ) {
        guard let surface = panel.contentView else { return }
        let hosting = NSHostingView(rootView: content)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: surface.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: surface.bottomAnchor),
        ])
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
    /// changes, so switching servers re-points the icon.
    private func startObserving() {
        let current = coordinator.selectedMonitor
        withObservationTracking({
            _ = coordinator.selectedEntry
            _ = current.connectionPhase
            _ = current.snapshot
        }, onChange: { [weak self] in
            Task { @MainActor in
                self?.updateIcon()
                self?.startObserving()
            }
        })
    }
}