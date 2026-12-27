import SwiftUI

/// Dashboard header: connection headline with status pill, updated-at
/// timestamp, the fleet server picker, and (while online) the stats
/// scope switch. Dumb view — every selection arrives as a binding and
/// the state is handed in by the caller.
struct DashboardHeader: View {
    let headline: String
    let status: MenuBarStatus
    let pill: StatusPill
    let updatedAt: Date?
    let showPickers: Bool
    let showScopePicker: Bool
    @Binding var selectedServerID: String
    @Binding var statsScope: StatsScope
    let fleetEntries: [ServerFleetEntry]
    let serverSelectionDisabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            HStack(spacing: DashboardTheme.spaceXS + 2) {
                DashboardTheme.iconBadge(status.systemImage, tint: status.toneColor)
                Text(headline)
                    .font(.headline)
                StatusPillBadge(pill: pill)
                Spacer(minLength: 8)
                if let updatedAt {
                    Text(updatedAt, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(
                            "Updated \(updatedAt, format: .relative(presentation: .named))"
                        )
                }
            }
            if showPickers {
                HStack(spacing: DashboardTheme.spaceXS) {
                    serverPicker
                    Spacer(minLength: 8)
                    if showScopePicker {
                        scopePicker
                    }
                }
            }
        }
        .padding(.horizontal, DashboardTheme.spaceS)
        .padding(.vertical, 10)
    }

    /// Every configured server, with the selected one first-class.
    private var serverPicker: some View {
        Picker("Server", selection: $selectedServerID) {
            ForEach(fleetEntries) { entry in
                Text(entry.displayName).tag(entry.id)
            }
        }
        .pickerStyle(.menu)
        .controlSize(.small)
        .labelsHidden()
        .disabled(serverSelectionDisabled)
        .accessibilityLabel("Server")
    }

    /// Session vs. all-time counters; switching re-polls every server.
    private var scopePicker: some View {
        Picker("Stats scope", selection: $statsScope) {
            ForEach(StatsScope.allCases) { scope in
                Text(scope.displayName).tag(scope)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
    }
}
