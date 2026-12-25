import Foundation

/// Shared JSON decoding configuration for oMLX admin API payloads.
/// The server sends snake_case keys; DTO properties are camelCase to match
/// the result of `.convertFromSnakeCase`.
enum OMLXJSON {
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}
