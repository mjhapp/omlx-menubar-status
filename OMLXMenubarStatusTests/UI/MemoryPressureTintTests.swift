import Foundation
import Testing

@testable import OMLXMenubarStatus

struct MemoryPressureTintTests {
    @Test("Critical and hard pressure map to the critical state")
    func criticalStates() {
        #expect(MemoryPressureTint.state("critical") == .critical)
        #expect(MemoryPressureTint.state("hard") == .critical)
    }

    @Test("Soft, warn, and warning map to the warning state")
    func warningStates() {
        #expect(MemoryPressureTint.state("soft") == .warning)
        #expect(MemoryPressureTint.state("warn") == .warning)
        #expect(MemoryPressureTint.state("warning") == .warning)
    }

    @Test("Healthy, unknown, and missing levels map to healthy")
    func healthyStates() {
        #expect(MemoryPressureTint.state("ok") == .healthy)
        #expect(MemoryPressureTint.state("something-new") == .healthy)
        #expect(MemoryPressureTint.state(nil) == .healthy)
    }
}