import Foundation
import Testing

@testable import OMLXMenubarStatus

/// A Bundle whose Info.plist lookups come from a fixed dictionary.
private final class StubBundle: Bundle, @unchecked Sendable {
    private let values: [String: Any]

    init(values: [String: Any]) {
        self.values = values
        super.init()
    }

    override func object(
        forInfoDictionaryKey key: String
    ) -> Any? {
        values[key]
    }
}

struct AppVersionTests {
    @Test("The label pairs the short version with the build number")
    func labelPairsVersionAndBuild() {
        let bundle = StubBundle(values: [
            "CFBundleShortVersionString": "0.3",
            "CFBundleVersion": "42",
        ])
        #expect(AppVersion.label(bundle: bundle) == "v0.3 (42)")
        #expect(AppVersion.shortVersion(bundle: bundle) == "0.3")
        #expect(AppVersion.buildNumber(bundle: bundle) == "42")
    }

    @Test("A missing build number leaves the label short-only")
    func missingBuildOmitsParentheses() {
        let bundle = StubBundle(values: ["CFBundleShortVersionString": "0.3"])
        #expect(AppVersion.label(bundle: bundle) == "v0.3")
        #expect(AppVersion.buildNumber(bundle: bundle) == "—")
    }

    @Test("A missing or empty version falls back to an em dash")
    func missingVersionFallsBack() {
        #expect(AppVersion.label(bundle: StubBundle(values: [:])) == "v—")
        #expect(
            AppVersion.label(
                bundle: StubBundle(values: ["CFBundleShortVersionString": ""])
            ) == "v—"
        )
        #expect(
            AppVersion.shortVersion(
                bundle: StubBundle(values: ["CFBundleShortVersionString": 42])
            ) == "—"
        )
    }

    @Test("The live app bundle reports the project's marketing version")
    func liveBundleHasVersion() {
        #expect(AppVersion.shortVersion() != "—")
    }
}