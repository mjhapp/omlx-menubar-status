import SwiftUI

/// Dashboard footer: settings, refresh, window placement, quit, and
/// the version label. Dumb view — every action arrives as a closure.
struct DashboardFooter: View {
    let onOpenSettings: () -> Void
    let onRefresh: () -> Void
    let onQuit: () -> Void
    /// Placement state mirror; the controller owns it and applies the
    /// window transition (writing here would defeat its change guard).
    let placement: WindowPlacement
    let onPlacementChange: (WindowPlacement) -> Void
    /// Shown only while the dashboard floats in its own window.
    let onClose: (() -> Void)?

    var body: some View {
        HStack(spacing: DashboardTheme.spaceXS) {
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
            }
            .help("Settings…")
            .keyboardShortcut(",", modifiers: .command)
            .accessibilityLabel("Settings")

            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
            }
            .help("Refresh")
            .accessibilityLabel("Refresh")

            PlacementPicker(selection: placement, onSelect: onPlacementChange)
                .accessibilityLabel("Window placement")

            Button(action: onQuit) {
                Image(systemName: "power")
            }
            .help("Quit")
            .keyboardShortcut("q")
            .accessibilityLabel("Quit")

            Spacer(minLength: 0)

            Text(AppVersion.label())
                .font(.caption)
                .monospaced()
                .foregroundStyle(.tertiary)
                .accessibilityLabel("Version \(AppVersion.shortVersion())")

            if placement == .floating, let onClose {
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
