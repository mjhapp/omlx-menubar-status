import Foundation
import Testing

/// Polls `condition` on the main actor until it holds, failing the test on
/// timeout. Used to wait for the async polling loops to reach a state.
@MainActor
func waitFor(
    _ description: String,
    timeout: Duration = .seconds(5),
    until condition: @MainActor () -> Bool
) async throws {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while clock.now < deadline {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out after \(timeout) waiting for \(description)")
}