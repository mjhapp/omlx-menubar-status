import AppKit

/// The always-visible bar windows for the top and side placements.
///
/// A borderless, non-activating panel with a vibrant surface: draggable
/// by its background, never hidden on deactivation, and with no close
/// affordance — the segmented control in its content is the only way
/// out. Resizable along the long dimension: the panels carry the
/// `.resizable` mask, and the controller pins the short axis and clamps
/// the long one between the content's length and the screen. The side
/// window uses the top window's nominal dimensions swapped, so its
/// rotated content fits pixel-for-pixel.
enum TopBarWindow {
    /// Nominal size the panels are created at; the controller resizes
    /// them to the content's length immediately after install.
    static let size = NSSize(width: 760, height: 36)
    static let cornerRadius: CGFloat = 10

    static func make() -> NSPanel {
        make(size: size)
    }

    static func make(size: NSSize) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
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

/// The tall-and-skinny side-placement window: the top bar's window with
/// its dimensions swapped, hosting the same content rotated clockwise.
enum SideBarWindow {
    static let size = NSSize(
        width: TopBarWindow.size.height,
        height: TopBarWindow.size.width
    )

    static func make() -> NSPanel {
        TopBarWindow.make(size: size)
    }
}