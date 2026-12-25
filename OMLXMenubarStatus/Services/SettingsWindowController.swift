import AppKit
import SwiftUI

/// Owns the settings window for this menu bar app.
///
/// The SwiftUI `Settings` scene plus `openSettings()` does not reliably
/// surface in `LSUIElement` apps — the window opens without ever bringing
/// the app forward, so nothing appears. Presenting an `NSWindow` with an
/// explicit activation is the dependable approach for menubar apps.
@MainActor
final class SettingsWindowController {
    private let makeModel: @MainActor () -> SettingsFormModel
    private(set) var window: NSWindow?

    init(makeModel: @escaping @MainActor () -> SettingsFormModel) {
        self.makeModel = makeModel
    }

    /// Shows the settings window, or re-focuses it if already open.
    func show() {
        let window: NSWindow
        if let existing = self.window {
            window = existing
        } else {
            let hostingController = NSHostingController(
                rootView: SettingsView(model: makeModel())
            )
            let newWindow = NSWindow(contentViewController: hostingController)
            newWindow.title = "Settings"
            newWindow.styleMask = [.titled, .closable]
            newWindow.setContentSize(NSSize(width: 460, height: 420))
            newWindow.isReleasedWhenClosed = false
            newWindow.center()
            self.window = newWindow
            window = newWindow
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}