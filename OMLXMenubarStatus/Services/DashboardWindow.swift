import AppKit

/// The chromeless real window hosting the pinned dashboard.
///
/// A titled window with a transparent, title-less title bar: the top
/// strip is a native macOS drag handle (no gesture code), the traffic
/// lights are hidden, and a vibrant surface fills the frame behind the
/// SwiftUI content. Window level floats above other apps; the app never
/// hides it on deactivation.
@MainActor
enum DashboardWindow {
    /// Fallback title-bar height used until AppKit reports a real one.
    static let fallbackTitlebarHeight: CGFloat = 28

    static func make() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 120),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.level = .floating
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true

        let surface = NSVisualEffectView()
        surface.material = .popover
        surface.blendingMode = .behindWindow
        surface.state = .active
        window.contentView = surface
        return window
    }

    /// Hides the traffic lights. The standard window buttons only exist
    /// once the window has been ordered in, so this must run after the
    /// first `orderFront`.
    static func hideTrafficLights(of window: NSWindow) {
        for button in [
            window.standardWindowButton(.closeButton),
            window.standardWindowButton(.miniaturizeButton),
            window.standardWindowButton(.zoomButton),
        ] {
            button?.isHidden = true
        }
    }

    /// Height of the empty title-bar strip at the top of the window —
    /// the native drag handle above the SwiftUI content.
    static func titlebarHeight(of window: NSWindow) -> CGFloat {
        let inset = window.frame.height - window.contentLayoutRect.height
        return inset > 0 ? inset : fallbackTitlebarHeight
    }
}
