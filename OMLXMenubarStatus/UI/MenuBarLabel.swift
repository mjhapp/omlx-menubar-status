import SwiftUI

/// The persistent menubar item: icon plus, when there is something live to
/// show, the current token rate.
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
        if let title = status.title {
            Text(title)
        }
    }
}

#if DEBUG
#Preview {
    MenuBarLabel(monitor: PreviewMonitors.busy)
}
#endif