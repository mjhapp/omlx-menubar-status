import AppKit
import Observation
import SwiftUI

/// User-controlled pin state for the status window. Session-only by
/// design: the app always starts in the unpinned dropdown mode.
@Observable
final class PinState {
    /// When true, the window floats above other apps, is draggable by its
    /// background, no longer dismisses on click-away, and shows a close
    /// button that also unpins it.
    var isPinned = false
}

/// Pure window-resize geometry for the panel.
enum PanelGeometry {
    /// AppKit window origin is the bottom-left corner, so keeping the top
    /// edge fixed while the height changes means moving the origin by the
    /// height delta — even after the user has dragged the panel.
    static func fixedTopOriginY(
        currentOriginY: CGFloat,
        currentHeight: CGFloat,
        newHeight: CGFloat
    ) -> CGFloat {
        currentOriginY + currentHeight - newHeight
    }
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
        dropdown.contentView = NSHostingView(rootView: content())
        updateIcon()
        startObserving()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.pinState.isPinned else { return }
                self.dropdown.orderOut(nil)
            }
        }
    }

    // MARK: - Content

    private func content() -> MenuBarContent {
        MenuBarContent(
            monitor: monitor,
            onOpenSettings: onOpenSettings,
            pinState: pinState,
            onTogglePin: { [weak self] in self?.togglePin() },
            onClose: { [weak self] in self?.unpin() },
            onContentSizeChange: { [weak self] size in
                MainActor.assumeIsolated {
                    self?.applyContentSize(size)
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

    /// Shows the dropdown just below the status button, clamped to the
    /// screen's visible frame.
    private func present() {
        let height = (dropdown.contentView as? NSHostingView<MenuBarContent>)?
            .fittingSize.height
            ?? dropdown.frame.height
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main
        else {
            dropdown.orderFrontRegardless()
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
        dropdown.setFrame(
            NSRect(
                x: x,
                y: top - height,
                width: Self.panelWidth,
                height: height
            ),
            display: true
        )
        dropdown.orderFrontRegardless()
    }

    /// Keeps the window's top edge fixed while the content grows or
    /// shrinks (online vs. offline states, model list), so a dragged
    /// pinned window resizes in place instead of snapping back.
    private func applyContentSize(_ size: CGSize) {
        guard dropdown.isVisible else { return }
        let newHeight = max(size.height, 1)
        let originY = PanelGeometry.fixedTopOriginY(
            currentOriginY: dropdown.frame.origin.y,
            currentHeight: dropdown.frame.height,
            newHeight: newHeight
        )
        dropdown.setFrame(
            NSRect(
                x: dropdown.frame.origin.x,
                y: originY,
                width: Self.panelWidth,
                height: newHeight
            ),
            display: true
        )
    }

    // MARK: - Interaction

    @objc private func toggleDropdown() {
        if dropdown.isVisible {
            dropdown.orderOut(nil)
        } else {
            installClickMonitors()
            present()
        }
    }

    // MARK: - Pinning

    /// Flips the existing window between dropdown and pinned modes: while
    /// pinned it is draggable, floats above other apps, ignores
    /// click-away, and shows a close button.
    private func togglePin() {
        pinState.isPinned.toggle()
        dropdown.isMovableByWindowBackground = pinState.isPinned
    }

    /// The floating window's "x": closes the window and unpins it.
    private func unpin() {
        pinState.isPinned = false
        dropdown.isMovableByWindowBackground = false
        dropdown.orderOut(nil)
    }

    /// Closes the dropdown when a click lands outside of it and outside of
    /// the status button, reproducing `MenuBarExtra`'s click-away. Pinned
    /// windows are exempt — they stay until closed by their "x" or the
    /// status button.
    private func installClickMonitors() {
        guard monitors.isEmpty else { return }

        func handleClick() {
            guard dropdown.isVisible, !pinState.isPinned else { return }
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