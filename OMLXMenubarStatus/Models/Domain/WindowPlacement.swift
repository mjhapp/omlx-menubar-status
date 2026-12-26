import Foundation

/// Where the dashboard window lives.
enum WindowPlacement: String, CaseIterable, Sendable, Identifiable, Codable {
    /// The dropdown attached to the menubar status item.
    case menuBar
    /// A free-floating, draggable window.
    case floating
    /// The short-and-wide bar pinned near the top of the screen.
    case top
    /// The tall-and-skinny side bar: the top bar's content rotated
    /// clockwise a quarter turn, pinned near a screen edge.
    case side

    var id: String { rawValue }

    /// Whether the user can pick this placement today.
    var isAvailable: Bool {
        switch self {
        case .menuBar, .floating, .top, .side: true
        }
    }

    /// SF Symbol shown in the placement picker.
    var symbolName: String {
        switch self {
        case .menuBar: "square.and.arrow.down"
        case .floating: "square.on.square"
        case .top: "rectangle.topthird.inset.filled"
        case .side: "rectangle.trailinghalf.inset.filled"
        }
    }

    /// VoiceOver / tooltip label for the placement picker.
    var accessibilityLabel: String {
        switch self {
        case .menuBar: "Show in menubar"
        case .floating: "Floating window"
        case .top: "Pin to top of screen"
        case .side: "Pin to side of screen"
        }
    }
}