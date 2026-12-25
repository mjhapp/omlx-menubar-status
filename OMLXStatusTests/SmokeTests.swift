import Foundation
import Testing

@testable import OMLXStatus

struct SmokeTests {
    @Test("Tests run hosted inside the OMLX Status app")
    func hostedByApp() {
        #expect(Bundle.main.bundleIdentifier == "com.marshallhapp.OMLXStatus")
    }
}
