import Foundation

/// The app's own version, read from the bundle's Info.plist.
///
/// Release builds carry the CI-computed marketing version (e.g. "0.12");
/// local builds carry whatever `project.yml` sets. The display is
/// short-only — build numbers are release-engineering noise.
enum AppVersion {
    /// "v0.12", or "v—" when the bundle carries no version.
    static func label(bundle: Bundle = .main) -> String {
        "v" + shortVersion(bundle: bundle)
    }

    /// The bundle's CFBundleShortVersionString, or "—" when missing.
    static func shortVersion(bundle: Bundle = .main) -> String {
        guard let version = bundle.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String, !version.isEmpty
        else { return "—" }
        return version
    }
}