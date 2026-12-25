import SwiftUI

/// The persistent menubar item: a single SF Symbol whose color carries the
/// connection and activity state. Never shows text or numbers.
struct MenuBarLabel: View {
    let monitor: StatusMonitor

    var body: some View {
        let status = MenuBarStatus.make(
            phase: monitor.connectionPhase,
            snapshot: monitor.snapshot
        )
        Image(systemName: status.systemImage)
            .foregroundStyle(status.toneColor)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    MenuBarLabel(monitor: PreviewMonitors.busy)
}
#endif