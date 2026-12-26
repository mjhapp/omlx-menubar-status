import AppKit

/// The always-visible bar window for the top placement.
///
/// A borderless, non-activating panel with a vibrant surface: fixed size,
/// draggable by its background, never hidden on deactivation, and with no
/// close affordance — the segmented control in its content is the only
/// way out.
enum TopBarWindow {
    static let size = NSSize(width: 760, height: 36)
    static let cornerRadius: CGFloat = 10

    static func make() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true

        let surface = NSVisualEffectView()
        surface.material = .popover
        surface.blendingMode = .behindWindow
        surface.state = .active
        surface.wantsLayer = true
        surface.layer?.cornerRadius = cornerRadius
        surface.layer?.masksToBounds = true
        panel.contentView = surface
        return panel
    }
}