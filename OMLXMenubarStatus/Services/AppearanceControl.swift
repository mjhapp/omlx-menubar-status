import AppKit

/// Applies the user's color-scheme choice to the app. Injected into the
/// settings model so tests can observe applications without touching
/// `NSApp`.
@MainActor
protocol AppearanceControl: AnyObject {
    func apply(_ appearance: AppAppearance)
}

/// Sets `NSApp.appearance`, which every window inherits: `nil` restores
/// following the system, and dark/light pin an appearance.
@MainActor
final class AppKitAppearanceControl: AppearanceControl {
    func apply(_ appearance: AppAppearance) {
        NSApp.appearance = appearance.pinnedNSAppearance
    }
}

extension AppAppearance {
    /// The AppKit appearance that pins this choice, or nil to follow the
    /// system.
    var pinnedNSAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .dark: NSAppearance(named: .darkAqua)
        case .light: NSAppearance(named: .aqua)
        }
    }
}