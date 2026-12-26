import SwiftUI

/// Server configuration window: the server list with per-server API
/// keys, plus polling, menubar, and login options. All logic lives in
/// `SettingsFormModel`.
struct SettingsView: View {
    @Bindable var model: SettingsFormModel

    var body: some View {
        Form {
            Section("Servers") {
                ForEach(model.serverDrafts) { draft in
                    serverRow(draft)
                }
                Button {
                    model.addServerDraft()
                } label: {
                    Label("Add server", systemImage: "plus")
                }
                if model.serverDrafts.count > 1 {
                    Picker(
                        "Dashboard follows",
                        selection: Binding(
                            get: { model.selectedServerID ?? "" },
                            set: { model.selectedServerID = $0 }
                        )
                    ) {
                        ForEach(model.serverDrafts) { draft in
                            Text(draft.displayLabel).tag(draft.id)
                        }
                    }
                    .accessibilityLabel("Dashboard follows")
                }
            }

            Section("Connection") {
                Stepper(value: $model.pollingIntervalInput, in: 0.5...30, step: 0.5) {
                    Text(
                        "Poll every \(model.pollingIntervalInput, format: .number.precision(.fractionLength(1))) seconds"
                    )
                }
                .accessibilityLabel("Polling interval")
                Toggle("Launch at login", isOn: Binding(
                    get: { model.launchAtLoginEnabled },
                    set: { model.setLaunchAtLogin($0) }
                ))
            }

            Section("Menu Bar") {
                Picker(
                    "Icon metric",
                    selection: $model.menuBarMetricInput
                ) {
                    ForEach(MenuBarMetric.allCases) { metric in
                        Text(metric.displayName).tag(metric)
                    }
                }
                .accessibilityLabel("Menubar icon metric")
                Text(
                    "Shown next to the lightning bolt. The bolt keeps its "
                        + "connection and activity behavior."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Section("Updates") {
                LabeledContent("Version", value: AppVersion.label())
                    .accessibilityLabel("App version")
                Button("Check for Updates…") {
                    model.checkForUpdates()
                }
                .accessibilityHint("Checks the update feed and shows the result.")
            }

            Section {
                outcomeView
                HStack {
                    Spacer()
                    Button("Save & Reconnect") { model.save() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
    }

    @ViewBuilder
    private func serverRow(_ draft: ServerDraft) -> some View {
        VStack(alignment: .leading, spacing: DashboardTheme.spaceXS) {
            HStack {
                TextField(
                    "http://192.168.1.20:8000",
                    text: rowBinding(draft.id, \.endpointInput)
                )
                .accessibilityLabel("Server URL")
                .textFieldStyle(.roundedBorder)
                if model.serverDrafts.count > 1 {
                    Button(role: .destructive) {
                        model.removeServerDraft(id: draft.id)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove \(draft.displayLabel)")
                }
            }
            TextField(
                "Name (optional)",
                text: rowBinding(draft.id, \.customNameInput)
            )
            .accessibilityLabel("Server name")
            .textFieldStyle(.roundedBorder)
            HStack {
                SecureField("API key", text: rowBinding(draft.id, \.apiKeyInput))
                    .accessibilityLabel("API key")
                    .textFieldStyle(.roundedBorder)
                if draft.hasStoredAPIKey {
                    Button("Remove key", role: .destructive) {
                        model.removeAPIKey(serverID: draft.id)
                    }
                }
            }
            Text(
                draft.hasStoredAPIKey
                    ? "Key stored in your Keychain. Leave blank to keep it."
                    : "Stored in your Keychain."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    /// A binding into one draft row, keyed by row id so edits survive
    /// reordering and re-rendering.
    private func rowBinding<T: Equatable>(
        _ id: String,
        _ keyPath: WritableKeyPath<ServerDraft, T>
    ) -> Binding<T> {
        Binding(
            get: {
                model.serverDrafts.first(where: { $0.id == id })?[keyPath: keyPath]
                    ?? ServerDraft.fallback[keyPath: keyPath]
            },
            set: { newValue in
                if let index = model.serverDrafts.firstIndex(where: { $0.id == id }) {
                    model.serverDrafts[index][keyPath: keyPath] = newValue
                }
            }
        )
    }

    @ViewBuilder
    private var outcomeView: some View {
        switch model.outcome {
        case .idle:
            EmptyView()
        case .saved:
            Label("Saved. The servers reconnected.", systemImage: "checkmark.circle")
                .foregroundStyle(.green)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
        }
    }
}

#if DEBUG
#Preview("Settings") {
    SettingsView(
        model: SettingsFormModel(
            configurationStore: PreviewConfigurationStore(),
            keyStoreFactory: PreviewServerKeyStoreFactory(),
            monitorControl: PreviewMonitorReloader(),
            appUpdater: PreviewAppUpdating()
        )
    )
    .preferredColorScheme(.dark)
}

#Preview("Settings · three servers") {
    let store = PreviewConfigurationStore(servers: [
        PreviewFleets.server("xcalibur"),
        PreviewFleets.server("mac-mini-01.local", customName: "Lab box"),
        PreviewFleets.server("192.168.1.31"),
    ])
    return SettingsView(
        model: SettingsFormModel(
            configurationStore: store,
            keyStoreFactory: PreviewServerKeyStoreFactory(),
            monitorControl: PreviewMonitorReloader(),
            appUpdater: PreviewAppUpdating()
        )
    )
    .preferredColorScheme(.dark)
}
#endif