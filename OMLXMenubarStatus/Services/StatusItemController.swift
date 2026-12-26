import AppKit
import Observation
import SwiftUI

/// User-controlled pin state for the status window. Session-only by
/// design: the app always starts in the unpinned dropdown mode.
@Observable
final class PinState {
    /// When true, the dashboard also shows in a floating window that stays
    /// above other windows until closed with its "x" or unpinned.
    var isPinned = false
}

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

/// Owns the menubar status item and the dropdown panel.
///
/// Replaces the SwiftUI `MenuBarExtra` scene, which owns its window and
/// closes it the moment it loses focus. An AppKit panel lets the dropdown
/// reproduce the old click-away behavior while staying openable again from
/// the status button at any time.
@MainActor
final class StatusItemController: NSObject {
    private static let panelWidth: CGFloat = 480
    private static let anchorGap: CGFloat = 4
    private static let initialHeight: CGFloat = 120

    private let monitor: StatusMonitor
    private let onOpenSettings: () -> Void

    private let statusItem: NSStatusItem
    private let dropdown: NSPanel
    private let pinState = PinState()
    private var floating: NSPanel?
    private var monitors: [Any] = []
    private var topAnchorY: CGFloat = 0

    init(monitor: StatusMonitor, onOpenSettings: @escaping () -> Void) {
        self.monitor = monitor
        self.onOpenSettings = onOpenSettings
        statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )
        dropdown = Self.makePanel()
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(toggleDropdown)
        }
        dropdown.contentView = NSHostingView(rootView: content(isFloating: false))
        updateIcon()
        startObserving()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.dropdown.orderOut(nil) }
        }
    }

    // MARK: - Content

    private func content(isFloating: Bool) -> MenuBarContent {
        MenuBarContent(
            monitor: monitor,
            onOpenSettings: onOpenSettings,
            pinState: pinState,
            onTogglePin: { [weak self] in self?.togglePin() },
            onClose: isFloating
                ? { [weak self] in self?.unpin() }
                : nil,
            onContentSizeChange: { [weak self] size in
                MainActor.assumeIsolated {
                    self?.applyContentSize(size, floating: isFloating)
                }
            }
        )
    }

    // MARK: - Panel

    private static func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(
                x: 0, y: 0, width: panelWidth, height: initialHeight
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        return panel
    }

    /// Shows a panel just below the status button, clamped to the screen's
    /// visible frame.
    private func present(_ panel: NSPanel) {
        let height = (panel.contentView as? NSHostingView<MenuBarContent>)?
            .fittingSize.height
            ?? panel.frame.height
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main
        else {
            panel.orderFrontRegardless()
            return
        }
        let buttonFrame = statusItem.button?.window?.frame ?? .zero
        let visible = screen.visibleFrame
        let x = min(
            max(buttonFrame.minX, visible.minX),
            max(visible.minX, visible.maxX - Self.panelWidth)
        )
        let top = buttonFrame.minY - Self.anchorGap
        topAnchorY = top
        panel.setFrame(
            NSRect(
                x: x,
                y: top - height,
                width: Self.panelWidth,
                height: height
            ),
            display: true
        )
        panel.orderFrontRegardless()
    }

    /// Keeps a panel pinned to its top edge while the content grows or
    /// shrinks (online vs. offline states, model list).
    private func applyContentSize(_ size: CGSize, floating: Bool) {
        let panel = floating ? self.floating : self.dropdown
        guard let panel, panel.isVisible else { return }
        var frame = panel.frame
        frame.size = NSSize(width: Self.panelWidth, height: max(size.height, 1))
        frame.origin.y = topAnchorY - frame.size.height
        panel.setFrame(frame, display: true)
    }

    // MARK: - Interaction

    @objc private func toggleDropdown() {
        if dropdown.isVisible {
            dropdown.orderOut(nil)
        } else {
            installClickMonitors()
            present(dropdown)
        }
    }

    // MARK: - Pinning

    private func togglePin() {
        pinState.isPinned.toggle()
        if pinState.isPinned {
            let panel = floating ?? Self.makePanel()
            if panel.contentView == nil {
                panel.contentView = NSHostingView(
                    rootView: content(isFloating: true)
                )
            }
            floating = panel
            present(panel)
        } else {
            closeFloating()
        }
    }

    private func unpin() {
        pinState.isPinned = false
        closeFloating()
    }

    private func closeFloating() {
        floating?.orderOut(nil)
    }

    /// Closes the dropdown when a click lands outside of it and outside of
    /// the status button, reproducing `MenuBarExtra`'s click-away.
    private func installClickMonitors() {
        guard monitors.isEmpty else { return }

        func handleClick() {
            guard dropdown.isVisible else { return }
            let closed = PopoverDismissal.shouldClose(
                point: NSEvent.mouseLocation,
                panelFrame: dropdown.frame,
                buttonFrame: statusItem.button?.window?.frame
            )
            if closed {
                dropdown.orderOut(nil)
            }
        }

        let global = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        ) { _ in
            MainActor.assumeIsolated(handleClick)
        }
        let local = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        ) { event in
            MainActor.assumeIsolated(handleClick)
            return event
        }
        monitors = [global, local].compactMap { $0 }
    }

    // MARK: - Icon

    private func updateIcon() {
        let status = MenuBarStatus.make(
            phase: monitor.connectionPhase,
            snapshot: monitor.snapshot
        )
        let image = NSImage(
            systemSymbolName: status.systemImage,
            accessibilityDescription: "oMLX status"
        )
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    /// Re-arms the observation loop each time state changes so the status
    /// icon follows connection phase and live activity.
    private func startObserving() {
        withObservationTracking({
            _ = monitor.connectionPhase
            _ = monitor.snapshot
        }, onChange: { [weak self] in
            Task { @MainActor in
                self?.updateIcon()
                self?.startObserving()
            }
        })
    }
}