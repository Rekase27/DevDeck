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
    @State private var showImportField = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(viewModel.hasGitHubToken ? DevDeckPalette.success : DevDeckPalette.textMuted)
                            .frame(width: 8, height: 8)
                        Text(viewModel.hasGitHubToken ? "GitHub token saved in Keychain" : "Not connected yet")
                            .font(.subheadline)
                            .foregroundStyle(DevDeckPalette.textSecondary)
                    }
                    SecureField("Paste GitHub Personal Access Token", text: $githubToken)
                    if !githubToken.isEmpty {
                        Button("Save Token to Keychain") {
                            viewModel.saveGitHubToken(githubToken)
                            githubToken = ""
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } header: {
                    Text("GitHub Account")
                } footer: {
                    Text("Used for GitHub Codespaces and your ATLAS vault repository. Stored securely in Apple Keychain.")
                }

                Section {
                    TextField("ATLAS App URL (optional)", text: $atlasPwaUrl)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Vault Repo (owner/repo)", text: $atlasVaultRepo)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Branch", text: $atlasVaultBranch)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Clip Folder", text: $atlasClipFolder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("ATLAS Second Brain")
                } footer: {
                    Text("DevDeck only creates new notes in your clip folder and never deletes or overwrites existing notes.")
                }

                Section {
                    Toggle("Keep Screen Awake", isOn: $keepAwake)
                    Toggle("Require Face ID / Touch ID", isOn: $biometricLock)
                } header: {
                    Text("Device & Security")
                } footer: {
                    Text("Keep Screen Awake prevents SSH and Remote IDE connections from dropping while you work.")
                }

                Section {
                    TextField("Endpoint URL (e.g. http://host:11434/v1)", text: $aiEndpoint)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Model Name", text: $aiModel)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("API Key (optional)", text: $aiApiKey)
                } header: {
                    Text("Local / Custom AI (Optional)")
                } footer: {
                    Text("Claude Pro and ChatGPT Plus work directly in the AI drawer without any API key.")
                }

                Section {
                    Button("Copy Workspace Backup JSON") {
                        viewModel.exportBackupJson()
                    }
                    DisclosureGroup("Restore from Backup JSON", isExpanded: $showImportField) {
                        TextField("Paste JSON backup here", text: $importJson, axis: .vertical)
                            .lineLimit(3...5)
                            .font(.caption.monospaced())
                        Button("Import Backup") {
                            guard !importJson.isEmpty else { return }
                            viewModel.importBackupJson(importJson)
                            importJson = ""
                            showImportField = false
                        }
                        .disabled(importJson.isEmpty)
                    }
                } header: {
                    Text("Backup & Restore")
                } footer: {
                    Text("Saves your servers, bookmarks, and preferences locally. Tokens and SSH keys stay in Keychain.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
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
