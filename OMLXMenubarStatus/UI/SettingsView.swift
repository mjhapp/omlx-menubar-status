import SwiftUI

/// Server configuration window: endpoint URL, API key, and polling
/// interval. All logic lives in `SettingsFormModel`.
struct SettingsView: View {
    @Bindable var model: SettingsFormModel

    var body: some View {
        Form {
            Section("Server") {
                TextField("http://192.168.1.20:8000", text: $model.endpointInput)
                    .accessibilityLabel("Server URL")
                SecureField("API key", text: $model.apiKeyInput)
                    .accessibilityLabel("API key")
                Text("Stored in your Keychain. Leave blank to keep the current key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if model.hasStoredAPIKey {
                    Button("Remove API key", role: .destructive) {
                        model.removeAPIKey()
                    }
                }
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
        .frame(width: 440)
    }

    @ViewBuilder
    private var outcomeView: some View {
        switch model.outcome {
        case .idle:
            EmptyView()
        case .saved:
            Label("Saved. The monitor reconnected.", systemImage: "checkmark.circle")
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
            apiKeyStore: PreviewAPIKeyStore(),
            monitorControl: PreviewMonitorReloader()
        )
    )
    .preferredColorScheme(.dark)
}

#Preview("Settings · unsaved error") {
    SettingsView(
        model: SettingsFormModel(
            configurationStore: PreviewConfigurationStore(),
            apiKeyStore: PreviewAPIKeyStore(),
            monitorControl: PreviewMonitorReloader()
        )
    )
    .preferredColorScheme(.dark)
    .task {
        // Populates the form; the failure outcome is shown by editing the
        // URL in a live preview session.
    }
}
#endif