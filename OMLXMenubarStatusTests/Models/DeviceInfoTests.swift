import Foundation
import Testing

@testable import OMLXMenubarStatus

struct DeviceInfoTests {
    @Test("Decodes the device-info payload and ignores the owner hash")
    func decodesPayload() throws {
        // The fixture carries an owner_hash; decoding must succeed and the
        // DTO has no property for it, so it can never be retained.
        let dto = try decodeFixture(DeviceInfoDTO.self, Fixtures.deviceInfoFull)
        #expect(dto.chipName == "M5")
        #expect(dto.chipVariant == "Max")
        #expect(dto.memoryGb == 64)
        #expect(dto.gpuCores == 40)
    }

    @Test("Mapping keeps the summary intact")
    func mapsPayload() throws {
        let dto = try decodeFixture(DeviceInfoDTO.self, Fixtures.deviceInfoFull)
        let info = DeviceInfo(dto: dto)
        #expect(info.summaryLabel == "M5 Max · 40-core GPU · 64 GB")
    }

    @Test(arguments: [
        (
            DeviceInfo(chipName: "M4", memoryGb: 16, gpuCores: 10),
            "M4 · 10-core GPU · 16 GB"
        ),
        (
            DeviceInfo(chipName: "M5", chipVariant: "Base", memoryGb: 24, gpuCores: 20),
            "M5 · 20-core GPU · 24 GB"
        ),
        (
            DeviceInfo(chipName: "M5", chipVariant: "", gpuCores: 40),
            "M5 · 40-core GPU"
        ),
        (DeviceInfo(), nil),
    ])
    func summaryLabelHandlesPartialData(_ input: (DeviceInfo, String?)) {
        let (info, expected) = input
        #expect(info.summaryLabel == expected)
    }
}
