import Foundation

/// Wire shape of `GET /admin/api/device-info`: the server machine's static
/// hardware description.
///
/// The response also carries an `owner_hash` device identifier, which is
/// deliberately not declared here: this app never decodes, stores, or logs
/// it. Note the wire key `memory_gb` decodes to `memoryGb` under the
/// snake-case conversion strategy.
struct DeviceInfoDTO: Codable, Sendable, Equatable {
    var chipName: String?
    var chipVariant: String?
    var memoryGb: Int?
    var gpuCores: Int?
}
