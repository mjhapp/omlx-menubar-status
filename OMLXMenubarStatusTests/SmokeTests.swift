import Foundation
import Testing

@testable import OMLXMenubarStatus

struct SmokeTests {
    @Test("Tests run hosted inside the OMLX Menubar Status app")
    func hostedByApp() {
        #expect(Bundle.main.bundleIdentifier == "com.marshallhapp.OMLXMenubarStatus")
    }
}
