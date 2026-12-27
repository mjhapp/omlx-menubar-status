import Foundation

/// One editable server row in the settings form.
///
/// `id` is the persisted server identity — also the Keychain account for
/// the server's API key. Editing the URL never changes the id, so the
/// stored key follows the server.
struct ServerDraft: Identifiable, Equatable {
    var id: String
    var endpointInput: String
    var customNameInput: String
    var apiKeyInput: String = ""
    var hasStoredAPIKey: Bool
    /// Whether the server appears in the top and side bar placements;
    /// the dropdown and floating grid always show every server.
    var showsInBars: Bool = true
    /// True when the row was added in this editing session and has never
    /// been persisted; an untouched new row is dropped on save instead of
    /// failing validation.
    var isNew: Bool

    /// Row label in the "Dashboard follows" picker.
    var displayLabel: String {
        let custom = customNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        let endpoint = endpointInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if let host = URL(string: endpoint)?.host, !host.isEmpty { return host }
        return "New server"
    }
}