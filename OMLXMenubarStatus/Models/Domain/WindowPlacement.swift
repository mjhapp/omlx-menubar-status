import Foundation

/// Where the dashboard window lives.
///
/// `.top` and `.side` are reserved for upcoming anchored placements:
/// the picker shows them but they are not selectable yet, so only
/// `.menuBar` and `.floating` are available.
enum WindowPlacement: String, CaseIterable, Sendable, Identifiable, Codable {
    /// The dropdown attached to the menubar status item.
    case menuBar
    /// A free-floating, draggable window.
    case floating
    /// Pinned to the top edge of the screen (not available yet).
    case top
    /// Pinned to a screen edge, left or right (not available yet).
    case side

    var id: String { rawValue }

    /// Whether the user can pick this placement today.
    var isAvailable: Bool {
        switch self {
        case .menuBar, .floating: true
        case .top, .side: false
        }
    }

    /// SF Symbol shown in the placement picker.
    var symbolName: String {
        switch self {
        case .menuBar: "menubar.rectangle"
        case .floating: "macwindow"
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