import AppKit
import Testing

@testable import OMLXMenubarStatus

@MainActor
struct AppAppearanceTests {
    @Test("Each case carries a distinct id, name, and symbol")
    func pickerMetadata() {
        let all = AppAppearance.allCases
        #expect(all == [.system, .dark, .light])
        #expect(Set(all.map(\.id)).count == all.count)
        #expect(Set(all.map(\.displayName)).count == all.count)
        #expect(Set(all.map(\.systemImageName)).count == all.count)
        #expect(all.allSatisfy { !$0.displayName.isEmpty })
    }

    @Test("Only dark and light pin an AppKit appearance")
    func pinnedAppearances() {
        #expect(AppAppearance.system.pinnedNSAppearance == nil)
        #expect(AppAppearance.dark.pinnedNSAppearance?.name == .darkAqua)
        #expect(AppAppearance.light.pinnedNSAppearance?.name == .aqua)
    }
}