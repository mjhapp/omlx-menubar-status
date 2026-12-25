import SwiftUI

/// The window shown when the menubar item is clicked. Renders monitor
/// state only; every decision lives in `MenuBarStatus` or the monitor.
struct MenuBarContent: View {
    let monitor: StatusMonitor
    /// Invoked by the Settings button; provided by the app composition root.
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            // No ScrollView here: inside a MenuBarExtra window it has no
            // ambient height to fill and collapses to zero, hiding the
            // metrics. The window sizes to its content instead.
            content
                .padding(12)
            Divider()
            footer
        }
        .frame(width: 320)
    }

    // MARK: - Header

    private var status: MenuBarStatus {
        MenuBarStatus.make(
            phase: monitor.connectionPhase,
            snapshot: monitor.snapshot
        )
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
        HStack(spacing: 8) {
            Image(systemName: status.systemImage)
                .foregroundStyle(status.toneColor)
                .accessibilityHidden(true)
            Text(headline)
                .font(.headline)
            Spacer()
            if let updatedAt = monitor.snapshot?.updatedAt {
                Text(updatedAt, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(
                        "Updated \(updatedAt, format: .relative(presentation: .named))"
                    )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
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
            OnlineContentView(monitor: monitor)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button("Settings…") { onOpenSettings() }
                .keyboardShortcut(",", modifiers: .command)
            Spacer()
            Button("Refresh") { monitor.restart() }
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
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
    MenuBarContent(monitor: PreviewMonitors.notConfigured, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Offline") {
    MenuBarContent(monitor: PreviewMonitors.offline, onOpenSettings: {})
        .preferredColorScheme(.dark)
}

#Preview("Online") {
    MenuBarContent(monitor: PreviewMonitors.busy, onOpenSettings: {})
        .preferredColorScheme(.dark)
}
#endif