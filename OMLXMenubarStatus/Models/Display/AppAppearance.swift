import Foundation

/// The app's color scheme: follow the system, or pin one appearance.
/// The theme already carries dark and light variants of every color, so
/// this only chooses which side of the system setting wins.
enum AppAppearance: String, CaseIterable, Sendable, Identifiable {
    /// Follow the macOS appearance — the default.
    case system
    /// Always dark.
    case dark
    /// Always light.
    case light

    var id: String { rawValue }

    /// Human-readable name for the Settings picker.
    var displayName: String {
        switch self {
        case .system: "System"
        case .dark: "Dark"
        case .light: "Light"
        }
    }

    /// SF Symbol for the Settings picker row.
    var systemImageName: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .dark: "moon.fill"
        case .light: "sun.max.fill"
        }
    }
}