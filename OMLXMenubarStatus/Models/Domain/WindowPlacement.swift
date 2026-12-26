import Foundation

/// Where the dashboard window lives.
///
/// `.side` is reserved for an upcoming anchored placement: the picker
/// shows it but it is not selectable yet.
enum WindowPlacement: String, CaseIterable, Sendable, Identifiable, Codable {
    /// The dropdown attached to the menubar status item.
    case menuBar
    /// A free-floating, draggable window.
    case floating
    /// A short, wide always-visible bar pinned to the top of the screen.
    case top
    /// Pinned to a screen edge, left or right (not available yet).
    case side

    var id: String { rawValue }

    /// Whether the user can pick this placement today.
    var isAvailable: Bool {
        switch self {
        case .menuBar, .floating, .top: true
        case .side: false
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