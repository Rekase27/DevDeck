import SwiftUI

struct CommandOmnibarView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var input: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                TextField("URL, search, tab, or workspace...", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit {
                        viewModel.navigateActiveTab(input)
                        dismiss()
                    }

                HStack {
                    Button("Go") {
                        viewModel.navigateActiveTab(input)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("New Tab") {
                        viewModel.openTab(title: input, url: input, type: .browser)
                        dismiss()
                    }
                    .buttonStyle(.bordered)

                    Button("Private Tab") {
                        viewModel.openTab(title: "Private", url: input, type: .privateBrowser)
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                }

                List {
                    let needle = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    Section("Open Tabs") {
                        ForEach(viewModel.tabs.filter { needle.isEmpty || $0.title.lowercased().contains(needle) || $0.url.lowercased().contains(needle) }) { tab in
                            Button {
                                viewModel.selectTab(tab.id)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(tab.title).font(.subheadline)
                                    Text(tab.url).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    Section("Saved Remote IDEs") {
                        ForEach(viewModel.servers.filter { needle.isEmpty || $0.name.lowercased().contains(needle) || $0.url.lowercased().contains(needle) }) { srv in
                            Button {
                                viewModel.openTab(title: srv.name, url: srv.url, type: .remoteIDE)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(srv.name).font(.subheadline)
                                    Text(srv.url).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .padding()
            .navigationTitle("Omnibar (⌘L)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                input = viewModel.activeTab?.url ?? ""
            }
        }
    }
}
