import Foundation
import ServiceManagement

/// Toggling "launch at login" for this app, behind a protocol so the
/// settings model can be tested without touching the real service.
protocol LoginItemAccess: Sendable {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

/// `SMAppService`-backed implementation for the main app bundle.
struct SMAppServiceLoginItem: LoginItemAccess {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}