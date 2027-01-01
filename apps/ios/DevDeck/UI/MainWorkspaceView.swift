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
                        .font(.body)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .navigationTitle("Reader View")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { viewModel.readerMarkdown = nil }
                    }
                }
            }
        }
        .alert(item: $viewModel.hostKeyPrompt) { prompt in
            Alert(
                title: Text(prompt.isMismatch ? "WARNING: SSH Host Key Changed!" : "Trust SSH Host Key?"),
                message: Text(
                    prompt.isMismatch
                        ? "Host \(prompt.host):\(prompt.port) presented a DIFFERENT key.\nExpected: \(prompt.expectedFingerprint ?? "")\nReceived: \(prompt.fingerprint)"
                        : "Host \(prompt.host):\(prompt.port)\nSHA-256: \(prompt.fingerprint)"
                ),
                primaryButton: .destructive(Text(prompt.isMismatch ? "Trust New Key" : "Trust & Pin")) {
                    prompt.onDecision(true)
                },
                secondaryButton: .cancel(Text("Reject")) {
                    prompt.onDecision(false)
                }
            )
        }
    }

    private var lockScreen: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 44))
                .foregroundStyle(DevDeckPalette.sky)
            Text("DevDeck is Locked")
                .font(.title2.bold())
                .foregroundStyle(DevDeckPalette.textPrimary)
            Button("Unlock with Face ID / Touch ID") {
                viewModel.unlockWithBiometrics()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DevDeckPalette.bg)
        .onAppear {
            viewModel.unlockWithBiometrics()
        }
    }

    private var workspaceShell: some View {
        HStack(spacing: 0) {
            if isRegularWidth && !viewModel.fullscreenIde {
                leftRail
                Divider().overlay(DevDeckPalette.border)
            }

            VStack(spacing: 0) {
                if !viewModel.fullscreenIde {
                    topBar
                    tabStrip
                }

                if let banner = viewModel.statusBanner {
                    HStack {
                        Text(banner)
                            .font(.caption)
                            .foregroundStyle(DevDeckPalette.sky)
                            .lineLimit(2)
                        Spacer()
                        Button("Dismiss") { viewModel.statusBanner = nil }
                            .font(.caption2)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(DevDeckPalette.surfaceElevated)
                }

                HStack(spacing: 0) {
                    ZStack(alignment: .topTrailing) {
                        activeTabContent
                        if viewModel.fullscreenIde {
                            Button {
                                viewModel.fullscreenIde = false
                            } label: {
                                Image(systemName: "arrow.down.right.and.arrow.up.left")
                                    .padding(8)
                                    .background(DevDeckPalette.surface.opacity(0.85))
                                    .foregroundStyle(DevDeckPalette.sky)
                                    .clipShape(Circle())
                            }
                            .padding(10)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if viewModel.sideDrawer != .none {
                        Divider().overlay(DevDeckPalette.border)
                        sideDrawerContent
                            .frame(width: isRegularWidth ? 390 : nil)
                            .frame(maxWidth: isRegularWidth ? 390 : .infinity, maxHeight: .infinity)
                    }
                }

                if viewModel.showTouchBar, let type = viewModel.activeTab?.type, (type == .remoteIDE || type == .ssh) {
                    TouchCodingBar { shortcut, sshSeq in
                        viewModel.sendTouchKey(shortcutId: shortcut, sshSequence: sshSeq)
                    }
                }
            }
        }
        .background(DevDeckPalette.bg)
    }

    private var leftRail: some View {
        VStack(spacing: 16) {
            railButton(icon: "terminal.fill", label: "IDEs", tint: DevDeckPalette.violet) {
                viewModel.showWorkspaces = true
            }
            railButton(icon: "ladybug.fill", label: "Inspect", tint: DevDeckPalette.amber) {
                viewModel.toggleSideDrawer(.inspector)
            }
            railButton(icon: "sparkles", label: "AI", tint: DevDeckPalette.rose) {
                viewModel.toggleSideDrawer(.ai)
            }
            railButton(icon: "book.closed.fill", label: "ATLAS", tint: DevDeckPalette.teal) {
                viewModel.toggleSideDrawer(.atlas)
            }
            railButton(icon: "rectangle.badge.plus", label: "Window", tint: DevDeckPalette.sky) {
                openWindow(id: "workspace")
            }
            Spacer()
            railButton(icon: "gearshape.fill", label: "Settings", tint: DevDeckPalette.textMuted) {
                viewModel.showSettings = true
            }
        }
        .padding(.vertical, 12)
        .frame(width: 64)
        .background(DevDeckPalette.surface)
    }

    private func railButton(icon: String, label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 10))
                    .foregroundStyle(DevDeckPalette.textMuted)
            }
        }
        .buttonStyle(.plain)
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if !isRegularWidth {
                Button { viewModel.showWorkspaces = true } label: {
                    Image(systemName: "terminal.fill").foregroundStyle(DevDeckPalette.violet)
                }
            }

            Button { viewModel.showOmnibar = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(DevDeckPalette.textMuted)
                    Text(viewModel.activeTab?.url.isEmpty == false ? viewModel.activeTab!.url : (viewModel.activeTab?.title ?? "⌘L Omnibar"))
                        .font(.subheadline)
                        .foregroundStyle(DevDeckPalette.textPrimary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(DevDeckPalette.bg)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            Button { if let id = viewModel.activeTab?.id { viewModel.webViewPool.reload(tabId: id) } } label: {
                Image(systemName: "arrow.clockwise").foregroundStyle(DevDeckPalette.textMuted)
            }
            Button { viewModel.extractReaderView() } label: {
                Image(systemName: "doc.plaintext").foregroundStyle(DevDeckPalette.textMuted)
            }
            Button { viewModel.showTouchBar.toggle() } label: {
                Image(systemName: "keyboard").foregroundStyle(viewModel.showTouchBar ? DevDeckPalette.sky : DevDeckPalette.textMuted)
            }

            if !isRegularWidth {
                Button { viewModel.toggleSideDrawer(.inspector) } label: {
                    Image(systemName: "ladybug.fill").foregroundStyle(DevDeckPalette.amber)
                }
                Button { viewModel.toggleSideDrawer(.ai) } label: {
                    Image(systemName: "sparkles").foregroundStyle(DevDeckPalette.rose)
                }
                Button { viewModel.toggleSideDrawer(.atlas) } label: {
                    Image(systemName: "book.closed.fill").foregroundStyle(DevDeckPalette.teal)
                }
                Button { viewModel.showSettings = true } label: {
                    Image(systemName: "gearshape.fill").foregroundStyle(DevDeckPalette.textMuted)
                }
            }

            Button { viewModel.fullscreenIde = true } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right").foregroundStyle(DevDeckPalette.sky)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(DevDeckPalette.surface)
    }

    private var tabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(viewModel.tabs) { tab in
                    let isActive = tab.id == viewModel.activeTab?.id
                    HStack(spacing: 6) {
                        Text(String(tab.title.prefix(24)))
                            .font(.system(size: 12, weight: isActive ? .bold : .regular))
                            .foregroundStyle(isActive ? tabAccent(tab.type) : DevDeckPalette.textMuted)
                        if !tab.isPinned {
                            Button {
                                viewModel.closeTab(tab.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10))
                                    .foregroundStyle(DevDeckPalette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(isActive ? DevDeckPalette.surfaceElevated : DevDeckPalette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .onTapGesture { viewModel.selectTab(tab.id) }
                }

                Button {
                    viewModel.openTab(title: "New Tab", url: "https://github.com", type: .browser)
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(DevDeckPalette.sky)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .background(DevDeckPalette.bg)
    }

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
                .id(tab.id)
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
            VStack(spacing: 12) {
                Text("No Open Tabs").foregroundStyle(DevDeckPalette.textMuted)
                Button("Open Workspaces") { viewModel.showWorkspaces = true }
                    .buttonStyle(.borderedProminent)
            }
        }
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

    private func tabAccent(_ type: TabType) -> Color {
        switch type {
        case .remoteIDE: return DevDeckPalette.violet
        case .ssh: return DevDeckPalette.emerald
        case .atlasPWA: return DevDeckPalette.teal
        case .privateBrowser: return DevDeckPalette.amber
        case .browser: return DevDeckPalette.sky
        }
    }
}

private struct ReaderContent: Identifiable {
    let id = UUID()
    let markdown: String
}
