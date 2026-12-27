import Foundation

/// The app's own version, read from the bundle's Info.plist.
///
/// Release builds carry the tag as the marketing version (e.g. "0.3")
/// and the CI run number as the build; local builds carry whatever
/// `project.yml` sets. The display pairs the two: "v0.3 (42)".
enum AppVersion {
    /// "v0.3 (42)", or "v—" when the bundle carries no version.
    static func label(bundle: Bundle = .main) -> String {
        let short = shortVersion(bundle: bundle)
        guard short != "—" else { return "v—" }
        let build = buildNumber(bundle: bundle)
        guard build != "—" else { return "v" + short }
        return "v\(short) (\(build))"
    }

    /// The bundle's CFBundleShortVersionString, or "—" when missing.
    static func shortVersion(bundle: Bundle = .main) -> String {
        guard let version = bundle.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String, !version.isEmpty
        else { return "—" }
        return version
    }

    /// The bundle's CFBundleVersion, or "—" when missing.
    static func buildNumber(bundle: Bundle = .main) -> String {
        guard let build = bundle.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String, !build.isEmpty
        else { return "—" }
        return build
    }
}