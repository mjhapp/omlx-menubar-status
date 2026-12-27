import AppKit

/// The dashed rectangle that previews a bar's size during a row drag.
///
/// It lives in its own transparent, click-through window floating just
/// above the bars, so it can extend past the bar's current edges while
/// the bar itself stays untouched until the drag is released. Moving it
/// is a window-frame change plus one layer path update — no SwiftUI
/// work — so it keeps up with the pointer.
@MainActor
final class BarResizeOutline {
    private var panel: NSPanel?
    private let shape = CAShapeLayer()

    init() {
        shape.fillColor = NSColor.controlAccentColor.withAlphaComponent(0.08).cgColor
        shape.strokeColor = NSColor.controlAccentColor.cgColor
        shape.lineWidth = 2
        shape.lineDashPattern = [6, 4]
    }

    /// Shows (or moves) the outline to `frame`, in screen coordinates.
    func show(frame: NSRect) {
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrame(frame, display: false)
        // Snap, don't tween: implicit layer animations would lag the
        // outline behind the pointer.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bounds = NSRect(origin: .zero, size: frame.size)
        shape.frame = bounds
        shape.path = CGPath(
            roundedRect: bounds.insetBy(dx: 1, dy: 1),
            cornerWidth: TopBarWindow.cornerRadius - 1,
            cornerHeight: TopBarWindow.cornerRadius - 1,
            transform: nil
        )
        CATransaction.commit()
        panel.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        // One level above the bars so the outline draws over them.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        let view = NSView()
        view.wantsLayer = true
        view.layer?.addSublayer(shape)
        panel.contentView = view
        return panel
    }
}
