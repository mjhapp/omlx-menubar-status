import SwiftUI

/// The window shown when the menubar item is clicked. Renders coordinator
/// state only; every decision lives in `MenuBarStatus`, `StatusPill`, or
/// the monitors.
struct MenuBarContent: View {
    let coordinator: FleetCoordinator
    /// Invoked by the Settings button; provided by the app composition root.
    let onOpenSettings: () -> Void
    /// Observable mirror of the user's window placement; shared across
    /// the dropdown and floating windows so both show the same state.
    var placementState: PlacementState = .init()
    /// Reports a placement change; provided by the app composition root.
    var onPlacementChange: (WindowPlacement) -> Void = { _ in }
    /// When non-nil, enables the close button shown while pinned, which
    /// closes the window and unpins it.
    var onClose: (() -> Void)? = nil
    /// When true, the content is hosted inside `DashboardWindow`, which
    /// supplies the vibrant surface — skip the self-drawn material slab
    /// and hairline border.
    var presentsInWindow: Bool = false
    /// Reports the rendered content size so the hosting panel can resize
    /// while staying pinned to its top edge.
    var onContentSizeChange: (CGSize) -> Void = { _ in }

    /// The server the header, stats, and models follow.
    private var monitor: StatusMonitor { coordinator.selectedMonitor }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DashboardHeader(
                headline: headline,
                status: status,
                pill: pill,
                updatedAt: monitor.snapshot?.updatedAt,
                showPickers: !fleet.isEmpty || monitor.connectionPhase == .online,
                showScopePicker: monitor.connectionPhase == .online,
                selectedServerID: Binding(
                    get: { coordinator.selectedEntry?.id ?? fleet.first?.id ?? "" },
                    set: { coordinator.select($0) }
                ),
                statsScope: Binding(
                    get: { coordinator.statsScope },
                    set: { coordinator.setStatsScope($0) }
                ),
                fleetEntries: fleet,
                serverSelectionDisabled: fleet.count <= 1
            )
            Divider()
            // No ScrollView here: the hosting panel sizes to the content,
            // and a ScrollView has no ambient height to fill, so it would
            // collapse to zero and hide the metrics.
            content
                .padding(DashboardTheme.spaceS)
            Divider()
            DashboardFooter(
                onOpenSettings: onOpenSettings,
                onRefresh: { monitor.restart() },
                onQuit: { NSApplication.shared.terminate(nil) },
                placement: placementState.placement,
                onPlacementChange: onPlacementChange,
                onClose: onClose
            )
        }
        .frame(width: 480)
        .background {
            if !presentsInWindow {
                RoundedRectangle(cornerRadius: DashboardTheme.cornerLarge)
                    .fill(.regularMaterial)
            }
        }
        .overlay {
            if !presentsInWindow {
                RoundedRectangle(cornerRadius: DashboardTheme.cornerLarge)
                    .strokeBorder(.quaternary)
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { onContentSizeChange(proxy.size) }
                    .onChange(of: proxy.size) { _, size in
                        onContentSizeChange(size)
                    }
            }
        )
    }

    // MARK: - Header

    private var status: MenuBarStatus {
        MenuBarStatus.make(
            phase: monitor.connectionPhase,
            snapshot: monitor.snapshot
        )
    }

    private var pill: StatusPill {
        StatusPill.make(phase: monitor.connectionPhase, snapshot: monitor.snapshot)
    }

    private var headline: String {
        switch monitor.connectionPhase {
        case .notConfigured: "Not configured"
        case .offline: "Offline"
        case .unauthorized: "Authentication failed"
        case .online: "Connected"
        }
    }

    /// Every configured server, not just the selected one.
    private var fleet: [ServerFleetEntry] {
        coordinator.fleetEntries
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch monitor.connectionPhase {
        case .notConfigured:
            ContentUnavailableView(
                "No server configured",
                systemImage: "server.rack",
                description: Text(
                    "Add the URL and API key of your oMLX server to see live status here."
                )
            )
        case .offline, .unauthorized:
            // Dynamic headline: the title-key init takes a
            // LocalizedStringKey, so this case builds the label directly.
            ContentUnavailableView {
                Label(headline, systemImage: monitor.connectionPhase == .unauthorized
                    ? "key.horizontal"
                    : "wifi.exclamationmark")
            } description: {
                Text(monitor.lastFailureMessage ?? "Waiting for the server…")
            }
        case .online:
            OnlineContentView(coordinator: coordinator)
        }
    }
}

#if DEBUG
#Preview("Not configured") {
    MenuBarContent(coordinator: PreviewFleets.notConfigured, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Offline") {
    MenuBarContent(coordinator: PreviewFleets.offline, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Online") {
    MenuBarContent(coordinator: PreviewFleets.single, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Online, three servers") {
    MenuBarContent(coordinator: PreviewFleets.busy, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Online, mixed fleet") {
    MenuBarContent(coordinator: PreviewFleets.mixed, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Floating window") {
    let state = PlacementState()
    state.placement = .floating
    return MenuBarContent(
        coordinator: PreviewFleets.busy,
        onOpenSettings: {},
        placementState: state,
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
#endif