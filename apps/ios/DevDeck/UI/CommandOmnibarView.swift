import SwiftUI

struct CommandOmnibarView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var input: String = ""
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                // Spotlight-style search & URL bar
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(DevDeckPalette.textMuted)
                    TextField("Enter URL, search, or jump to a tab...", text: $input)
                        .font(.body)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isSearchFocused)
                        .submitLabel(.go)
                        .onSubmit {
                            viewModel.navigateActiveTab(input)
                            dismiss()
                        }
                    if !input.isEmpty {
                        Button {
                            input = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(DevDeckPalette.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(DevDeckPalette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(DevDeckPalette.borderStrong, lineWidth: 1)
                )

                // Quick actions
                HStack(spacing: 8) {
                    Button {
                        viewModel.navigateActiveTab(input)
                        dismiss()
                    } label: {
                        Label("Go", systemImage: "arrow.right")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        let title = input.isEmpty ? "New Tab" : input
                        viewModel.openTab(title: title, url: input.isEmpty ? "https://github.com" : input, type: .browser)
                        dismiss()
                    } label: {
                        Label("New Tab", systemImage: "plus")
                            .font(.subheadline.weight(.medium))
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        viewModel.openTab(title: "Private", url: input.isEmpty ? "https://duckduckgo.com" : input, type: .privateBrowser)
                        dismiss()
                    } label: {
                        Label("Private", systemImage: "eye.slash")
                            .font(.subheadline.weight(.medium))
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                    }
                    .buttonStyle(.bordered)
                }

                List {
                    let needle = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let matchingTabs = viewModel.tabs.filter {
                        needle.isEmpty || $0.title.lowercased().contains(needle) || $0.url.lowercased().contains(needle)
                    }
                    if !matchingTabs.isEmpty {
                        Section("Open Tabs") {
                            ForEach(matchingTabs) { tab in
                                Button {
                                    viewModel.selectTab(tab.id)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: iconForTab(tab.type))
                                            .foregroundStyle(DevDeckPalette.textSecondary)
                                            .frame(width: 20)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(tab.title)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(DevDeckPalette.textPrimary)
                                            if !tab.url.isEmpty {
                                                Text(tab.url)
                                                    .font(.caption)
                                                    .foregroundStyle(DevDeckPalette.textMuted)
                                                    .lineLimit(1)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    let matchingServers = viewModel.servers.filter {
                        needle.isEmpty || $0.name.lowercased().contains(needle) || $0.url.lowercased().contains(needle)
                    }
                    if !matchingServers.isEmpty {
                        Section("Remote IDEs") {
                            ForEach(matchingServers) { srv in
                                Button {
                                    viewModel.openTab(title: srv.name, url: srv.url, type: .remoteIDE)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                                            .foregroundStyle(DevDeckPalette.accent)
                                            .frame(width: 20)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(srv.name)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(DevDeckPalette.textPrimary)
                                            Text(srv.url)
                                                .font(.caption)
                                                .foregroundStyle(DevDeckPalette.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    let matchingBookmarks = viewModel.bookmarks.filter {
                        needle.isEmpty || $0.title.lowercased().contains(needle) || $0.url.lowercased().contains(needle)
                    }
                    if !matchingBookmarks.isEmpty {
                        Section("Bookmarks") {
                            ForEach(matchingBookmarks) { item in
                                Button {
                                    viewModel.navigateActiveTab(item.url)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "star.fill")
                                            .foregroundStyle(DevDeckPalette.warning)
                                            .frame(width: 20)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(DevDeckPalette.textPrimary)
                                            Text(item.url)
                                                .font(.caption)
                                                .foregroundStyle(DevDeckPalette.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                            .onDelete { offsets in
                                for idx in offsets { viewModel.deleteBookmark(matchingBookmarks[idx].id) }
                            }
                        }
                    }

                    let matchingHistory = Array(
                        viewModel.history
                            .filter { needle.isEmpty || $0.title.lowercased().contains(needle) || $0.url.lowercased().contains(needle) }
                            .prefix(12)
                    )
                    if !matchingHistory.isEmpty {
                        Section("Recent History") {
                            ForEach(matchingHistory) { item in
                                Button {
                                    viewModel.navigateActiveTab(item.url)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "clock")
                                            .foregroundStyle(DevDeckPalette.textMuted)
                                            .frame(width: 20)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.title)
                                                .font(.subheadline)
                                                .foregroundStyle(DevDeckPalette.textPrimary)
                                                .lineLimit(1)
                                            Text(item.url)
                                                .font(.caption)
                                                .foregroundStyle(DevDeckPalette.textMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .padding()
            .background(DevDeckPalette.bg)
            .navigationTitle("Command Bar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                input = viewModel.activeTab?.url ?? ""
                isSearchFocused = true
            }
        }
    }

    private func iconForTab(_ type: TabType) -> String {
        switch type {
        case .remoteIDE: return "chevron.left.forwardslash.chevron.right"
        case .ssh: return "terminal"
        case .atlasPWA: return "book.closed"
        case .privateBrowser: return "eye.slash"
        case .browser: return "globe"
        }
    }
}
