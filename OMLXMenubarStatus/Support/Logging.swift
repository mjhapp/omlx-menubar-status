import Foundation
import os

extension Logger {
    /// App-wide logger. Nothing sensitive (API keys, response payloads)
    /// may ever be interpolated into a log message.
    static let omlxStatus = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.marshallhapp.OMLXMenubarStatus",
        category: "General"
    )
}
