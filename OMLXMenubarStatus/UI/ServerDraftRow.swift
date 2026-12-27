import SwiftUI

/// One editable server row in the settings form: URL, optional name,
/// and the per-server API key. Dumb view — the parent hands it a single
/// binding into the draft (projected from the collection, so edits are
/// keyed by row identity) plus the row-level actions.
struct ServerDraftRow: View {
    @Binding var draft: ServerDraft
    let canRemove: Bool
    let onRemove: () -> Void
    let onRemoveKey: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            HStack {
                endpointField
                if canRemove {
                    removeButton
                }
            }
            nameField
            HStack {
                keyField
                if draft.hasStoredAPIKey {
                    removeKeyButton
                }
            }
            Text(
                draft.hasStoredAPIKey
                    ? "Key stored in your Keychain. Leave blank to keep it."
                    : "Stored in your Keychain."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            Toggle("Show in top and side bars", isOn: $draft.showsInBars)
                .accessibilityHint(
                    "Hidden servers still appear in the dropdown and "
                        + "floating views."
                )
        }
        .padding(.vertical, 2)
    }

    private var endpointField: some View {
        TextField(
            "http://192.168.1.20:8000",
            text: $draft.endpointInput
        )
        .accessibilityLabel("Server URL")
        .textFieldStyle(.roundedBorder)
    }

    private var removeButton: some View {
        Button(role: .destructive, action: onRemove) {
            Image(systemName: "minus.circle")
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Remove \(draft.displayLabel)")
    }

    private var nameField: some View {
        TextField(
            "Name (optional)",
            text: $draft.customNameInput
        )
        .accessibilityLabel("Server name")
        .textFieldStyle(.roundedBorder)
    }

    private var keyField: some View {
        SecureField("API key", text: $draft.apiKeyInput)
            .accessibilityLabel("API key")
            .textFieldStyle(.roundedBorder)
    }

    private var removeKeyButton: some View {
        Button("Remove key", role: .destructive, action: onRemoveKey)
    }
}

#Preview("Server draft row") {
    @Previewable @State var draft = ServerDraft(
        id: "sample",
        endpointInput: "http://192.168.1.20:8000",
        customNameInput: "Lab box",
        hasStoredAPIKey: true,
        isNew: false
    )
    ServerDraftRow(
        draft: $draft,
        canRemove: true,
        onRemove: {},
        onRemoveKey: {}
    )
    .padding()
    .frame(width: 420)
    .preferredColorScheme(.dark)
}