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

    @Test("Counts below the threshold stay grouped")
    func tokenGrouping() {
        #expect(StatusFormat.tokens(0) == "0")
        #expect(StatusFormat.tokens(999) == "999")
        #expect(StatusFormat.tokens(99_999) == "99,999")
    }

    @Test("Large counts compact to K, M, and B with two decimals")
    func tokenCompaction() {
        #expect(StatusFormat.tokens(100_000) == "100.00K")
        #expect(StatusFormat.tokens(123_456) == "123.46K")
        #expect(StatusFormat.tokens(1_000_000) == "1.00M")
        #expect(StatusFormat.tokens(1_234_567) == "1.23M")
        #expect(StatusFormat.tokens(51_758_946) == "51.76M")
        #expect(StatusFormat.tokens(2_500_000_000) == "2.50B")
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