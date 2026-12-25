import Foundation

/// Wire shape of `GET /admin/api/activity`: loaded models and their live
/// activity, cheap enough for frequent polling.
struct ServerActivityDTO: Codable, Sendable, Equatable {
    var activeModels: ActiveModelsDTO?
}
