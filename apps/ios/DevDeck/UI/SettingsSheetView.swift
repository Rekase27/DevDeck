import SwiftUI

struct SettingsSheetView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var githubToken = ""
    @State private var atlasPwaUrl = ""
    @State private var atlasVaultRepo = ""
    @State private var atlasVaultBranch = "main"
    @State private var atlasClipFolder = "DevDeck"
    @State private var keepAwake = true
    @State private var biometricLock = false
    @State private var aiEndpoint = ""
    @State private var aiModel = ""
    @State private var aiApiKey = ""
    @State private var importJson = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("GitHub Auth (Apple Keychain)") {
                    Text(viewModel.hasGitHubToken ? "Status: GitHub token stored in Keychain." : "Status: No GitHub token saved.")
                        .font(.caption).foregroundStyle(.secondary)
                    SecureField("GitHub PAT (codespace + repo scopes)", text: $githubToken)
                    Button("Save Token to Keychain") {
                        guard !githubToken.isEmpty else { return }
                        viewModel.saveGitHubToken(githubToken)
                        githubToken = ""
                    }
                }

                Section("ATLAS Second Brain (Configurable)") {
                    TextField("ATLAS PWA URL (https://your-atlas-pwa.example.com)", text: $atlasPwaUrl)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Vault Repo (your-username/your-atlas-vault)", text: $atlasVaultRepo)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Branch", text: $atlasVaultBranch)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Default Clip Folder", text: $atlasClipFolder)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }

                Section("Security & Reliability") {
                    Toggle("Keep Screen Awake", isOn: $keepAwake)
                    Toggle("Face ID / Touch ID App Lock", isOn: $biometricLock)
                }

                Section("Optional Ollama / OpenAI-Compatible AI") {
                    TextField("Endpoint URL (e.g. http://host:11434/v1)", text: $aiEndpoint)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Model Name", text: $aiModel)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Optional API Key (Keychain)", text: $aiApiKey)
                }

                Section("Local JSON Backup (Free-ID Sideload Friendly)") {
                    Button("Copy JSON Backup to Clipboard") {
                        viewModel.exportBackupJson()
                    }
                    TextField("Paste Backup JSON to Import", text: $importJson, axis: .vertical)
                        .lineLimit(2...4)
                    Button("Import Backup JSON") {
                        guard !importJson.isEmpty else { return }
                        viewModel.importBackupJson(importJson)
                        importJson = ""
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        viewModel.updateSettings(
                            AppSettings(
                                atlasPwaUrl: atlasPwaUrl.trimmingCharacters(in: .whitespacesAndNewlines),
                                atlasVaultRepo: atlasVaultRepo.trimmingCharacters(in: .whitespacesAndNewlines),
                                atlasVaultBranch: atlasVaultBranch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "main" : atlasVaultBranch.trimmingCharacters(in: .whitespacesAndNewlines),
                                atlasClipFolder: atlasClipFolder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "DevDeck" : atlasClipFolder.trimmingCharacters(in: .whitespacesAndNewlines),
                                keepScreenAwake: keepAwake,
                                biometricLockEnabled: biometricLock,
                                aiEndpointUrl: aiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines),
                                aiModelName: aiModel.trimmingCharacters(in: .whitespacesAndNewlines)
                            ),
                            optionalAiApiKey: aiApiKey.isEmpty ? nil : aiApiKey
                        )
                        dismiss()
                    }
                }
            }
            .onAppear {
                atlasPwaUrl = viewModel.settings.atlasPwaUrl
                atlasVaultRepo = viewModel.settings.atlasVaultRepo
                atlasVaultBranch = viewModel.settings.atlasVaultBranch
                atlasClipFolder = viewModel.settings.atlasClipFolder
                keepAwake = viewModel.settings.keepScreenAwake
                biometricLock = viewModel.settings.biometricLockEnabled
                aiEndpoint = viewModel.settings.aiEndpointUrl
                aiModel = viewModel.settings.aiModelName
            }
        }
    }
}
