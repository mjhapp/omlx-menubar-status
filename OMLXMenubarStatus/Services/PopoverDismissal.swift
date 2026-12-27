import AppKit

/// Pure dismissal geometry for the dropdown panel.
enum PopoverDismissal {
    /// A click dismisses the dropdown when it lands outside both the panel
    /// and the status-item button.
    static func shouldClose(
        point: NSPoint,
        panelFrame: NSRect,
        buttonFrame: NSRect?
    ) -> Bool {
        if panelFrame.contains(point) { return false }
        if let buttonFrame, buttonFrame.contains(point) { return false }
        return true
    }
}