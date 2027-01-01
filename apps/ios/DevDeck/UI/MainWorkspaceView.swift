import SwiftUI

struct MainWorkspaceView: View {
    @StateObject private var viewModel = DevDeckViewModel()
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openWindow) private var openWindow

    private var isRegularWidth: Bool { sizeClass == .regular }

    var body: some View {
        Group {
            if viewModel.isLocked {
                lockScreen
            } else {
                workspaceShell
            }
        }
        .preferredColorScheme(.dark)
        .tint(DevDeckPalette.accent)
        .sheet(isPresented: $viewModel.showOmnibar) {
            CommandOmnibarView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showWorkspaces) {
            WorkspacesSheetView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showSettings) {
            SettingsSheetView(viewModel: viewModel)
        }
        .sheet(item: Binding(
            get: { viewModel.readerMarkdown.map { ReaderContent(markdown: $0) } },
            set: { if $0 == nil { viewModel.readerMarkdown = nil } }
        )) { item in
            NavigationStack {
                ScrollView {
                    Text(item.markdown)
                        .font(.system(.body, design: .serif))
                        .lineSpacing(6)
                        .foregroundStyle(DevDeckPalette.textPrimary)
                        .padding(24)
                        .frame(maxWidth: 700, alignment: .leading)
                        .frame(maxWidth: .infinity)
                }
                .background(DevDeckPalette.bg)
                .navigationTitle("Reader View")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { viewModel.readerMarkdown = nil }
                    }
                }
            }
        }
        .alert(item: $viewModel.hostKeyPrompt) { prompt in
            Alert(
                title: Text(prompt.isMismatch ? "SSH Host Key Changed" : "Trust SSH Host?"),
                message: Text(
                    prompt.isMismatch
                        ? "\(prompt.host):\(prompt.port) presented a different key.\n\nExpected: \(prompt.expectedFingerprint ?? "")\nReceived: \(prompt.fingerprint)"
                        : "\(prompt.host):\(prompt.port)\nFingerprint: \(prompt.fingerprint)"
                ),
                primaryButton: .destructive(Text(prompt.isMismatch ? "Trust New Key" : "Trust & Connect")) {
                    prompt.onDecision(true)
                },
                secondaryButton: .cancel(Text("Cancel")) {
                    prompt.onDecision(false)
                }
            )
        }
    }

    // MARK: - Lock Screen

    private var lockScreen: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(DevDeckPalette.textPrimary)
                .frame(width: 68, height: 68)
                .background(DevDeckPalette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(DevDeckPalette.border, lineWidth: 1)
                )

            VStack(spacing: 6) {
                Text("DevDeck Locked")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(DevDeckPalette.textPrimary)
                Text("Authenticate to resume your workspace.")
                    .font(.subheadline)
                    .foregroundStyle(DevDeckPalette.textSecondary)
            }

            Button {
                viewModel.unlockWithBiometrics()
            } label: {
                Label("Unlock with Face ID", systemImage: "faceid")
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DevDeckPalette.bg)
        .onAppear {
            viewModel.unlockWithBiometrics()
        }
    }

    // MARK: - Unified Workspace Shell (No Cluttered Side Rail)

    private var workspaceShell: some View {
        VStack(spacing: 0) {
            if !viewModel.fullscreenIde {
                unifiedHeaderBar
                Divider().overlay(DevDeckPalette.border)
            }

            if viewModel.showFindInPage {
                findInPageBar
                Divider().overlay(DevDeckPalette.border)
            }

            if let banner = viewModel.statusBanner {
                statusToast(banner)
            }

            HStack(spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    activeTabContent
                    HStack(spacing: 8) {
                        if let tab = viewModel.activeTab, tab.type == .ssh {
                            Button {
                                viewModel.reconnectSshTab(tab.id)
                            } label: {
                                Label("Reconnect", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(DevDeckPalette.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(DevDeckPalette.surfaceElevated.opacity(0.92))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(DevDeckPalette.borderStrong, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }

                        if viewModel.fullscreenIde {
                            Button {
                                withAnimation(.easeOut(duration: 0.18)) {
                                    viewModel.fullscreenIde = false
                                }
                            } label: {
                                Label("Exit Focus", systemImage: "arrow.down.right.and.arrow.up.left")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(DevDeckPalette.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(DevDeckPalette.surfaceElevated.opacity(0.92))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(DevDeckPalette.borderStrong, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if viewModel.sideDrawer != .none {
                    Divider().overlay(DevDeckPalette.border)
                    sideDrawerContent
                        .frame(width: isRegularWidth ? 360 : nil)
                        .frame(maxWidth: isRegularWidth ? 360 : .infinity, maxHeight: .infinity)
                }
            }

            if viewModel.showTouchBar, let type = viewModel.activeTab?.type, (type == .remoteIDE || type == .ssh) {
                Divider().overlay(DevDeckPalette.border)
                TouchCodingBar(
                    onKey: { shortcut, sshSeq, literalText in
                        viewModel.sendTouchKey(shortcutId: shortcut, sshSequence: sshSeq, literalText: literalText)
                    },
                    onDismiss: {
                        withAnimation(.easeOut(duration: 0.15)) {
                            viewModel.showTouchBar = false
                        }
                    }
                )
            }
        }
        .background(DevDeckPalette.bg)
    }

    // MARK: - Single Unified Header (Tabs + Omnibar + Companion Controls)

    private var unifiedHeaderBar: some View {
        HStack(spacing: 10) {
            // Workspaces button
            Button { viewModel.showWorkspaces = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 13, weight: .medium))
                    if isRegularWidth {
                        Text("Workspaces")
                            .font(.system(size: 13, weight: .medium))
                    }
                }
                .foregroundStyle(DevDeckPalette.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(DevDeckPalette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(DevDeckPalette.border, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // Quiet Back / Forward for active web tabs
            if let tab = viewModel.activeTab, tab.type != .ssh, isRegularWidth {
                HStack(spacing: 2) {
                    Button {
                        viewModel.webViewPool.goBack(tabId: tab.id)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(DevDeckPalette.textSecondary)
                            .frame(width: 26, height: 28)
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.webViewPool.goForward(tabId: tab.id)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(DevDeckPalette.textSecondary)
                            .frame(width: 26, height: 28)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Compact inline tabs
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(viewModel.tabs) { tab in
                        tabPill(tab)
                    }

                    Button {
                        viewModel.showOmnibar = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(DevDeckPalette.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("New Tab or Command (⌘L)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Compact Omnibar pill (tap or ⌘L)
            if isRegularWidth {
                Button { viewModel.showOmnibar = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11))
                            .foregroundStyle(DevDeckPalette.textMuted)
                        Text(compactDisplayAddress)
                            .font(.system(size: 12))
                            .foregroundStyle(DevDeckPalette.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("⌘L")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(DevDeckPalette.textMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(DevDeckPalette.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(width: 220)
                    .background(DevDeckPalette.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(DevDeckPalette.border, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            // Quiet companion drawer toggles: Inspect · AI · ATLAS
            HStack(spacing: 2) {
                companionButton(title: "Inspect", icon: "wrench.and.screwdriver", mode: .inspector)
                companionButton(title: "AI", icon: "sparkles", mode: .ai)
                companionButton(title: "ATLAS", icon: "book.closed", mode: .atlas)
            }
            .padding(3)
            .background(DevDeckPalette.bg)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(DevDeckPalette.border, lineWidth: 1)
            )

            // Clean overflow menu for secondary tools (keeps top bar uncluttered)
            Menu {
                Button {
                    if let id = viewModel.activeTab?.id {
                        viewModel.webViewPool.reload(tabId: id)
                    }
                } label: {
                    Label("Reload Page", systemImage: "arrow.clockwise")
                }

                Button {
                    viewModel.toggleBookmarkActiveTab()
                } label: {
                    Label(
                        viewModel.isActiveTabBookmarked ? "Remove Bookmark" : "Bookmark Page",
                        systemImage: viewModel.isActiveTabBookmarked ? "star.fill" : "star"
                    )
                }

                Button {
                    viewModel.showFindInPage.toggle()
                    if !viewModel.showFindInPage { viewModel.clearFindInPage() }
                } label: {
                    Label("Find on Page (⌘F)", systemImage: "text.magnifyingglass")
                }

                Button {
                    viewModel.showOmnibar = true
                } label: {
                    Label("Open Command Bar (⌘L)", systemImage: "magnifyingglass")
                }

                Button {
                    viewModel.extractReaderView()
                } label: {
                    Label("Reader View", systemImage: "doc.plaintext")
                }

                Button {
                    viewModel.showTouchBar.toggle()
                } label: {
                    Label(viewModel.showTouchBar ? "Hide Touch Keys" : "Show Touch Keys", systemImage: "keyboard")
                }

                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        viewModel.fullscreenIde = true
                    }
                } label: {
                    Label("Focus Mode (Hide Bar)", systemImage: "arrow.up.left.and.arrow.down.right")
                }

                Divider()

                Button {
                    openWindow(id: "workspace")
                } label: {
                    Label("New Window", systemImage: "rectangle.badge.plus")
                }

                Button {
                    viewModel.showSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DevDeckPalette.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(DevDeckPalette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(DevDeckPalette.border, lineWidth: 1)
                    )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(DevDeckPalette.surface)
    }

    private func tabPill(_ tab: BrowserTab) -> some View {
        let isActive = tab.id == viewModel.activeTab?.id
        return HStack(spacing: 6) {
            Image(systemName: tabIcon(tab.type))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isActive ? DevDeckPalette.accent : DevDeckPalette.textMuted)

            Text(String(tab.title.prefix(20)))
                .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                .foregroundStyle(isActive ? DevDeckPalette.textPrimary : DevDeckPalette.textSecondary)
                .lineLimit(1)

            if !tab.isPinned {
                Button {
                    viewModel.closeTab(tab.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(DevDeckPalette.textMuted)
                        .padding(3)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(isActive ? DevDeckPalette.surfaceElevated : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isActive ? DevDeckPalette.borderStrong : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { viewModel.selectTab(tab.id) }
    }

    private func companionButton(title: String, icon: String, mode: SideDrawerMode) -> some View {
        let isSelected = viewModel.sideDrawer == mode
        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                viewModel.toggleSideDrawer(mode)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                if isRegularWidth {
                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                }
            }
            .foregroundStyle(isSelected ? DevDeckPalette.textPrimary : DevDeckPalette.textSecondary)
            .padding(.horizontal, isRegularWidth ? 9 : 8)
            .padding(.vertical, 5)
            .background(isSelected ? DevDeckPalette.surfaceElevated : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func statusToast(_ message: String) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(DevDeckPalette.accent)
                .frame(width: 6, height: 6)
            Text(message)
                .font(.caption)
                .foregroundStyle(DevDeckPalette.textPrimary)
                .lineLimit(2)
            Spacer()
            Button {
                viewModel.statusBanner = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DevDeckPalette.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(DevDeckPalette.surfaceElevated)
    }

    private var findInPageBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "text.magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(DevDeckPalette.textMuted)

            TextField("Find on page...", text: Binding(
                get: { viewModel.findQuery },
                set: { viewModel.findInPage($0) }
            ))
            .font(.subheadline)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .onSubmit { viewModel.findInPage(viewModel.findQuery) }

            if !viewModel.findQuery.isEmpty {
                Text("\(viewModel.findMatchCount) matches")
                    .font(.caption.monospaced())
                    .foregroundStyle(DevDeckPalette.textSecondary)
            }

            Button("Done") {
                viewModel.showFindInPage = false
                viewModel.clearFindInPage()
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(DevDeckPalette.accent)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(DevDeckPalette.surface)
    }

    // MARK: - Active Tab Content & Calm Launchpad

    @ViewBuilder
    private var activeTabContent: some View {
        if let tab = viewModel.activeTab {
            if tab.type == .ssh, let profileId = tab.sshProfileId {
                SSHTerminalTabView(
                    tabId: tab.id,
                    profileId: profileId,
                    onReady: viewModel.connectSshTab,
                    onSendBytes: viewModel.sendSshBytes,
                    onResize: viewModel.resizeSsh
                )
                .id("\(tab.id)-\(viewModel.sshReconnectEpoch[tab.id] ?? 0)")
            } else {
                let webView = viewModel.webViewPool.getOrCreate(tabId: tab.id, tabType: tab.type, initialUrl: tab.url)
                KeyboardForwardingWebView(
                    webView: webView,
                    tabType: tab.type,
                    onKeyCommand: viewModel.handleKeyCommand
                )
                .id(tab.id)
            }
        } else {
            emptyLaunchpad
        }
    }

    private var emptyLaunchpad: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text("DevDeck")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(DevDeckPalette.textPrimary)
                Text("Choose where you want to start.")
                    .font(.subheadline)
                    .foregroundStyle(DevDeckPalette.textSecondary)
            }

            HStack(spacing: 12) {
                launchpadCard(
                    icon: "terminal",
                    title: "Workspaces",
                    subtitle: "Codespaces, code-server, or SSH"
                ) {
                    viewModel.showWorkspaces = true
                }

                launchpadCard(
                    icon: "globe",
                    title: "Open URL",
                    subtitle: "Browse or inspect any site (⌘L)"
                ) {
                    viewModel.showOmnibar = true
                }

                launchpadCard(
                    icon: "book.closed",
                    title: "ATLAS",
                    subtitle: "Open your second brain notes"
                ) {
                    viewModel.toggleSideDrawer(.atlas)
                }
            }
            .frame(maxWidth: 640)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DevDeckPalette.bg)
    }

    private func launchpadCard(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(DevDeckPalette.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DevDeckPalette.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(DevDeckPalette.textSecondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DevDeckPalette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(DevDeckPalette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var sideDrawerContent: some View {
        switch viewModel.sideDrawer {
        case .inspector: WebInspectorPanel(viewModel: viewModel)
        case .ai: AISideDrawerView(viewModel: viewModel)
        case .atlas: AtlasDrawerView(viewModel: viewModel)
        case .none: EmptyView()
        }
    }

    private var compactDisplayAddress: String {
        guard let tab = viewModel.activeTab else { return "Search or enter URL" }
        if tab.url.isEmpty { return tab.title }
        if let host = URL(string: tab.url)?.host, !host.isEmpty {
            return host
        }
        return tab.url
    }

    private func tabIcon(_ type: TabType) -> String {
        switch type {
        case .remoteIDE: return "chevron.left.forwardslash.chevron.right"
        case .ssh: return "terminal"
        case .atlasPWA: return "book.closed"
        case .privateBrowser: return "eye.slash"
        case .browser: return "globe"
        }
    }
}

private struct ReaderContent: Identifiable {
    let id = UUID()
    let markdown: String
}
