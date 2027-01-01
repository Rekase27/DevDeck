import SwiftUI

struct WorkspacesSheetView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @Environment(\.dismiss) private var dismiss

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
            Form {
                Section {
                    if let user = viewModel.githubUser {
                        HStack {
                            Text("Connected as @\(user)").font(.caption).foregroundStyle(DevDeckPalette.sky)
                            Spacer()
                            Button("Refresh") { viewModel.refreshGitHubState() }.font(.caption)
                        }
                    } else {
                        Text("Add a GitHub PAT in Settings to manage Codespaces.")
                            .font(.caption).foregroundStyle(DevDeckPalette.textMuted)
                    }
                    ForEach(viewModel.codespaces) { cs in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(cs.displayName).font(.subheadline.bold())
                                Text("\(cs.repository) · \(cs.state)").font(.caption2).foregroundStyle(DevDeckPalette.textMuted)
                            }
                            Spacer()
                            Button("Open") {
                                viewModel.openTab(title: cs.displayName, url: cs.webUrl, type: .remoteIDE)
                                dismiss()
                            }
                            if cs.state.lowercased() == "available" {
                                Button("Stop") { viewModel.stopCodespace(cs.name) }
                            } else {
                                Button("Start") { viewModel.startCodespace(cs.name) }
                            }
                        }
                    }
                } header: {
                    Text("GitHub Codespaces")
                }

                Section("Custom Remote IDEs (code-server, Coder, Gitpod)") {
                    ForEach(viewModel.servers) { srv in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(srv.name).font(.subheadline.bold())
                                Text(srv.url).font(.caption2).foregroundStyle(DevDeckPalette.textMuted)
                            }
                            Spacer()
                            Button("Open") {
                                viewModel.openTab(title: srv.name, url: srv.url, type: .remoteIDE)
                                dismiss()
                            }
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets { viewModel.deleteCustomServer(viewModel.servers[idx].id) }
                    }

                    TextField("Server Label", text: $serverName)
                    TextField("https://code.example.com or *.ts.net", text: $serverUrl)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save Custom Server") {
                        guard !serverName.isEmpty, !serverUrl.isEmpty else { return }
                        viewModel.addCustomServer(name: serverName, url: serverUrl)
                        serverName = ""
                        serverUrl = ""
                    }
                }

                Section("SSH Servers (Keychain + TOFU)") {
                    ForEach(viewModel.sshProfiles) { profile in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(profile.name).font(.subheadline.bold())
                                Text("\(profile.username)@\(profile.host):\(profile.port)").font(.caption2).foregroundStyle(DevDeckPalette.textMuted)
                            }
                            Spacer()
                            Button("Connect") {
                                viewModel.openTab(title: "SSH: \(profile.name)", url: "", type: .ssh, sshProfileId: profile.id)
                                dismiss()
                            }
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets { viewModel.deleteSshProfile(viewModel.sshProfiles[idx].id) }
                    }

                    TextField("SSH Label", text: $sshName)
                    TextField("Host / Tailscale IP", text: $sshHost)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Port", text: $sshPort)
                    TextField("Username", text: $sshUser)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("Auth", selection: $sshAuthType) {
                        Text("Ed25519 Key").tag(SshAuthType.privateKey)
                        Text("Password").tag(SshAuthType.password)
                    }
                    .pickerStyle(.segmented)
                    TextField(sshAuthType == .privateKey ? "OpenSSH Ed25519 Private Key" : "Password", text: $sshSecret, axis: .vertical)
                        .lineLimit(3...6)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save SSH Profile") {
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
                    }
                }
            }
            .navigationTitle("Workspaces & SSH")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
