import Foundation
import Sparkle

/// Checking for a newer build of the app, behind a protocol so the
/// settings model can be tested without the real updater.
@MainActor
protocol AppUpdating: AnyObject {
    func checkForUpdates()
}

/// `SPUStandardUpdaterController`-backed implementation for the main app
/// bundle. The controller owns Sparkle's standard flow: update alerts
/// with release notes, download progress, and install + relaunch through
/// the Installer Launcher XPC service (which is how sandboxed apps
/// outside the Mac App Store install updates).
@MainActor
final class SparkleAppUpdating: AppUpdating {
    private let updater: SPUStandardUpdaterController

    init() {
        updater = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }

    func checkForUpdates() {
        updater.checkForUpdates(nil)
    }
}