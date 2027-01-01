import SwiftUI

struct WorkspacesSheetView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showAddCodespace = false
    @State private var newCodespaceRepo = ""
    @State private var showAddServer = false
    @State private var showAddSsh = false

    @State private var serverName = ""
    @State private var serverUrl = ""
    @State private var sshName = ""
    @State private var sshHost = ""
    @State private var sshPort = "22"
    @State private var sshUser = "dev"
    @State private var sshAuthType: SshAuthType = .privateKey
    @State private var sshSecret = ""

    var body: some View {
        NavigationStack {
            List {
                // 1. GitHub Codespaces
                Section {
                    if let user = viewModel.githubUser {
                        HStack {
                            Circle()
                                .fill(DevDeckPalette.success)
                                .frame(width: 7, height: 7)
                            Text("Signed in as @\(user)")
                                .font(.caption)
                                .foregroundStyle(DevDeckPalette.textSecondary)
                            Spacer()
                            Button("Refresh") { viewModel.refreshGitHubState() }
                                .font(.caption.weight(.medium))
                        }
                    } else {
                        HStack {
                            Text("Add a GitHub token in Settings to list your Codespaces.")
                                .font(.caption)
                                .foregroundStyle(DevDeckPalette.textSecondary)
                            Spacer()
                            Button("Settings") {
                                dismiss()
                                viewModel.showSettings = true
                            }
                            .font(.caption.weight(.medium))
                        }
                    }

                    ForEach(viewModel.codespaces) { cs in
                        let isOnline = cs.state.lowercased() == "available"
                        HStack(spacing: 10) {
                            Circle()
                                .fill(isOnline ? DevDeckPalette.success : DevDeckPalette.textMuted)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cs.displayName)
                                    .font(.subheadline.weight(.medium))
                                Text("\(cs.repository) · \(cs.state)")
                                    .font(.caption)
                                    .foregroundStyle(DevDeckPalette.textMuted)
                            }
                            Spacer()
                            Button(isOnline ? "Stop" : "Start") {
                                if isOnline {
                                    viewModel.stopCodespace(cs.name)
                                } else {
                                    viewModel.startCodespace(cs.name)
                                }
                            }
                            .buttonStyle(.bordered)
                            .font(.caption)

                            Button("Open") {
                                viewModel.openTab(title: cs.displayName, url: cs.webUrl, type: .remoteIDE)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .font(.caption)
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets { viewModel.deleteCodespace(viewModel.codespaces[idx].name) }
                    }

                    if viewModel.hasGitHubToken {
                        DisclosureGroup("New Codespace", isExpanded: $showAddCodespace) {
                            TextField("Repository (owner/repo)", text: $newCodespaceRepo)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button("Create Codespace") {
                                guard !newCodespaceRepo.isEmpty else { return }
                                viewModel.createCodespace(ownerRepo: newCodespaceRepo)
                                newCodespaceRepo = ""
                                showAddCodespace = false
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(newCodespaceRepo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                } header: {
                    Text("GitHub Codespaces")
                }

                // 2. Self-Hosted Remote IDEs
                Section {
                    if viewModel.servers.isEmpty {
                        Text("No saved servers yet. Add your code-server, Coder, or Gitpod URL.")
                            .font(.caption)
                            .foregroundStyle(DevDeckPalette.textMuted)
                    } else {
                        ForEach(viewModel.servers) { srv in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(srv.name)
                                        .font(.subheadline.weight(.medium))
                                    Text(srv.url)
                                        .font(.caption)
                                        .foregroundStyle(DevDeckPalette.textMuted)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button("Open") {
                                    viewModel.openTab(title: srv.name, url: srv.url, type: .remoteIDE)
                                    dismiss()
                                }
                                .buttonStyle(.borderedProminent)
                                .font(.caption)
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets { viewModel.deleteCustomServer(viewModel.servers[idx].id) }
                        }
                    }

                    DisclosureGroup("Add Remote IDE Server", isExpanded: $showAddServer) {
                        TextField("Name (e.g. Homelab)", text: $serverName)
                        TextField("https://code.example.ts.net", text: $serverUrl)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Save Server") {
                            guard !serverName.isEmpty, !serverUrl.isEmpty else { return }
                            viewModel.addCustomServer(name: serverName, url: serverUrl)
                            serverName = ""
                            serverUrl = ""
                            showAddServer = false
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(serverName.isEmpty || serverUrl.isEmpty)
                    }
                } header: {
                    Text("Self-Hosted IDEs")
                } footer: {
                    Text("Connect unlimited code-server, Coder, or Gitpod instances over HTTPS or Tailscale.")
                }

                // 3. SSH Terminals
                Section {
                    if viewModel.sshProfiles.isEmpty {
                        Text("No SSH hosts saved yet.")
                            .font(.caption)
                            .foregroundStyle(DevDeckPalette.textMuted)
                    } else {
                        ForEach(viewModel.sshProfiles) { profile in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(profile.name)
                                        .font(.subheadline.weight(.medium))
                                    Text("\(profile.username)@\(profile.host):\(profile.port)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(DevDeckPalette.textMuted)
                                }
                                Spacer()
                                Button("Connect") {
                                    viewModel.openTab(title: profile.name, url: "", type: .ssh, sshProfileId: profile.id)
                                    dismiss()
                                }
                                .buttonStyle(.borderedProminent)
                                .font(.caption)
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets { viewModel.deleteSshProfile(viewModel.sshProfiles[idx].id) }
                        }
                    }

                    DisclosureGroup("Add SSH Host", isExpanded: $showAddSsh) {
                        TextField("Label (e.g. Prod VPS)", text: $sshName)
                        TextField("Host or Tailscale IP", text: $sshHost)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        HStack {
                            TextField("Username", text: $sshUser)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            TextField("Port", text: $sshPort)
                                .frame(width: 72)
                        }
                        Picker("Authentication", selection: $sshAuthType) {
                            Text("Ed25519 Key").tag(SshAuthType.privateKey)
                            Text("Password").tag(SshAuthType.password)
                        }
                        .pickerStyle(.segmented)
                        TextField(
                            sshAuthType == .privateKey ? "Paste OpenSSH Ed25519 Private Key" : "Password",
                            text: $sshSecret,
                            axis: .vertical
                        )
                        .lineLimit(3...5)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                        Button("Save SSH Host") {
                            guard !sshName.isEmpty, !sshHost.isEmpty, !sshSecret.isEmpty else { return }
                            let profile = SshProfile(
                                name: sshName,
                                host: sshHost,
                                port: Int(sshPort) ?? 22,
                                username: sshUser.isEmpty ? "dev" : sshUser,
                                authType: sshAuthType
                            )
                            viewModel.addSshProfile(profile, secret: sshSecret)
                            sshName = ""
                            sshHost = ""
                            sshSecret = ""
                            showAddSsh = false
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(sshName.isEmpty || sshHost.isEmpty || sshSecret.isEmpty)
                    }
                } header: {
                    Text("SSH Terminals")
                } footer: {
                    Text("Keys and passwords are stored in Apple Keychain with Trust-On-First-Use host verification.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Workspaces")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
