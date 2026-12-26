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
    var placementState: PlacementState = PlacementState()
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
            header
            Divider()
            // No ScrollView here: the hosting panel sizes to the content,
            // and a ScrollView has no ambient height to fill, so it would
            // collapse to zero and hide the metrics.
            content
                .padding(DashboardTheme.spaceS)
            Divider()
            footer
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

    private var header: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            HStack(spacing: DashboardTheme.spaceXS + 2) {
                DashboardTheme.iconBadge(status.systemImage, tint: status.toneColor)
                Text(headline)
                    .font(.headline)
                StatusPillBadge(pill: pill)
                Spacer(minLength: 8)
                if let updatedAt = monitor.snapshot?.updatedAt {
                    Text(updatedAt, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(
                            "Updated \(updatedAt, format: .relative(presentation: .named))"
                        )
                }
            }
            if !fleet.isEmpty || monitor.connectionPhase == .online {
                HStack(spacing: DashboardTheme.spaceXS) {
                    serverPicker
                    Spacer(minLength: 8)
                    if monitor.connectionPhase == .online {
                        scopePicker
                    }
                }
            }
        }
        .padding(.horizontal, DashboardTheme.spaceS)
        .padding(.vertical, 10)
    }

    // MARK: - Server picker

    /// Every configured server, with the selected one first-class.
    private var fleet: [ServerFleetEntry] {
        coordinator.fleetEntries
    }

    /// Menu picker over the fleet; switching re-points the header, icon,
    /// and stats at the chosen server.
    private var serverPicker: some View {
        let entries = fleet
        return Picker("Server", selection: Binding(
            get: { coordinator.selectedEntry?.id ?? entries.first?.id ?? "" },
            set: { coordinator.select($0) }
        )) {
            ForEach(entries) { entry in
                Text(entry.displayName).tag(entry.id)
            }
        }
        .pickerStyle(.menu)
        .controlSize(.small)
        .labelsHidden()
        .disabled(entries.count <= 1)
        .accessibilityLabel("Server")
    }

    /// Session vs. all-time counters; switching re-polls every server.
    private var scopePicker: some View {
        Picker("Stats scope", selection: Binding(
            get: { coordinator.statsScope },
            set: { coordinator.setStatsScope($0) }
        )) {
            ForEach(StatsScope.allCases) { scope in
                Text(scope.displayName).tag(scope)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch monitor.connectionPhase {
        case .notConfigured:
            EmptyStateView(
                symbol: "server.rack",
                title: "No server configured",
                message: "Add the URL and API key of your oMLX server to see live status here."
            )
        case .offline, .unauthorized:
            EmptyStateView(
                symbol: monitor.connectionPhase == .unauthorized
                    ? "key.horizontal"
                    : "wifi.exclamationmark",
                title: headline,
                message: monitor.lastFailureMessage ?? "Waiting for the server…"
            )
        case .online:
            OnlineContentView(coordinator: coordinator)
        }
    }

    private var footer: some View {
        HStack(spacing: DashboardTheme.spaceXS) {
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
            }
            .help("Settings…")
            .keyboardShortcut(",", modifiers: .command)
            .accessibilityLabel("Settings")

            Button { monitor.restart() } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help("Refresh")
            .accessibilityLabel("Refresh")

            PlacementPicker(
                selection: placementState.placement,
                onSelect: { placement in
                    // The controller owns placementState and applies the
                    // window transition; writing here would make its
                    // change guard see no-op.
                    onPlacementChange(placement)
                }
            )
            .accessibilityLabel("Window placement")

            Button { NSApplication.shared.terminate(nil) } label: {
                Image(systemName: "power")
            }
            .help("Quit")
            .keyboardShortcut("q")
            .accessibilityLabel("Quit")

            Spacer(minLength: 0)

            Text(AppVersion.label())
                .font(.caption2)
                .monospaced()
                .foregroundStyle(.tertiary)
                .accessibilityLabel("Version \(AppVersion.shortVersion())")

            if placementState.placement == .floating, let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .help("Close and unpin window")
                .accessibilityLabel("Close and unpin window")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .padding(.horizontal, DashboardTheme.spaceS)
        .padding(.vertical, DashboardTheme.spaceXS + 2)
    }
}

/// Centered icon + title + message used for the non-online states.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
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