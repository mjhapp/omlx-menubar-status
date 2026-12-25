import Foundation
import Testing

@testable import OMLXMenubarStatus

struct StatusFormatTests {
    @Test("Tokens per second keeps one decimal")
    func tokensPerSecond() {
        #expect(StatusFormat.tokensPerSecond(42.1) == "42.1")
        #expect(StatusFormat.tokensPerSecond(812.45) == "812.5" || StatusFormat.tokensPerSecond(812.45) == "812.4")
        #expect(StatusFormat.tokensPerSecond(0) == "0.0")
    }

    @Test("Token counts are grouped")
    func tokenGrouping() {
        #expect(StatusFormat.tokens(1_234_567) == "1,234,567")
        #expect(StatusFormat.tokens(0) == "0")
    }

    @Test("Percent gets one decimal and a sign")
    func percent() {
        #expect(StatusFormat.percent(41.5) == "41.5%")
        #expect(StatusFormat.percent(0) == "0.0%")
    }

    @Test("Bytes use binary units with a unit suffix")
    func bytes() {
        let formatted = StatusFormat.bytes(31_501_724_030)
        #expect(formatted.hasSuffix("GB"))
        #expect(formatted.contains("29"))
    }

    @Test("Durations use compact human units")
    func duration() {
        #expect(StatusFormat.duration(45) == "45s")
        #expect(StatusFormat.duration(59.6) == "1m")
        #expect(StatusFormat.duration(12 * 60) == "12m")
        #expect(StatusFormat.duration(3 * 3600 + 25 * 60) == "3h 25m")
        #expect(StatusFormat.duration(2 * 86400 + 4 * 3600) == "2d 4h")
        #expect(StatusFormat.duration(-5) == "0s")
    }
}