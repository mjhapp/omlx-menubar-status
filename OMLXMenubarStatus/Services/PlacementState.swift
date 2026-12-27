import Observation

/// Observable mirror of the user's window placement so the hosted
/// SwiftUI content re-renders when it changes. The controller owns it
/// and persists every change through the configuration store.
@Observable
@MainActor
final class PlacementState {
    /// Where the dashboard lives; anything but `.menuBar` means a
    /// standalone window.
    var placement: WindowPlacement = .menuBar
}