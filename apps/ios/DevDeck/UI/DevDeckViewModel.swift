import Foundation
import SwiftUI
import UIKit

@MainActor
final class DevDeckViewModel: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var activeTabId: String?
    @Published var fullscreenIde: Bool = false
    @Published var showTouchBar: Bool = true
    @Published var sideDrawer: SideDrawerMode = .none
    @Published var showOmnibar: Bool = false
    @Published var showWorkspaces: Bool = false
    @Published var showSettings: Bool = false
    @Published var isLocked: Bool = false

    @Published var settings: AppSettings = AppSettings()
    @Published var servers: [SavedServer] = []
    @Published var sshProfiles: [SshProfile] = []
    @Published var bookmarks: [BookmarkItem] = []
    @Published var history: [HistoryItem] = []
    @Published var codespaces: [CodespaceInfo] = []
    @Published var githubUser: String?
    @Published var hasGitHubToken: Bool = false

    @Published var inspector: InspectorState = InspectorState()
    @Published var aiProvider: String = "claude" // "claude" | "chatgpt" | "optional_api"
    @Published var aiOptionalResponse: String = ""
    @Published var aiLoading: Bool = false

    @Published var atlasNotes: [VaultNoteSummary] = []
    @Published var atlasSelectedNotePath: String?
    @Published var atlasSelectedNoteContent: String = ""
    @Published var atlasLoading: Bool = false

    @Published var readerMarkdown: String?
    @Published var hostKeyPrompt: HostKeyPrompt?
    @Published var statusBanner: String?
    @Published var showFindInPage: Bool = false
    @Published var findQuery: String = ""
    @Published var findMatchCount: Int = 0
    @Published var attachAtlasNoteToContext: Bool = true
    @Published var sshReconnectEpoch: [String: Int] = [:]

    let keychain = KeychainStore()
    let workspaceStore = WorkspaceStore()
    let knownHostsStore = KnownHostsStore()
    let webViewPool = WebViewPool()

    private let codespacesService = CodespacesService()
    private let atlasService = AtlasVaultService()
    private let optionalAIService = OptionalAIService()

    private var sshSessions: [String: SSHSessionController] = [:]
    private var pendingRequestKind: [String: String] = [:]

    var activeTab: BrowserTab? {
        tabs.first(where: { $0.id == activeTabId }) ?? tabs.first
    }

    var isActiveTabBookmarked: Bool {
        guard let url = activeTab?.url, !url.isEmpty else { return false }
        return bookmarks.contains(where: { $0.url == url })
    }

    init() {
        let saved = workspaceStore.load()
        self.settings = saved.settings
        self.servers = saved.servers
        self.sshProfiles = saved.sshProfiles
        self.bookmarks = saved.bookmarks
        self.history = saved.history
        self.isLocked = saved.settings.biometricLockEnabled
        self.hasGitHubToken = keychain.githubToken != nil

        var initial: [BrowserTab] = []
        if !saved.settings.atlasPwaUrl.isEmpty {
            initial.append(
                BrowserTab(
                    id: "pinned-atlas",
                    title: "ATLAS",
                    url: saved.settings.atlasPwaUrl,
                    type: .atlasPWA,
                    isPinned: true
                )
            )
        }
        // Start on the calm Launchpad when no pinned ATLAS PWA is configured yet
        self.tabs = initial
        self.activeTabId = initial.first?.id

        WakeLockManager.setKeepScreenAwake(saved.settings.keepScreenAwake)

        webViewPool.onTitleOrUrlChanged = { [weak self] tabId, title, url in
            guard let self else { return }
            self.tabs = self.tabs.map { tab in
                guard tab.id == tabId else { return tab }
                var copy = tab
                if let title, !title.isEmpty { copy.title = title }
                if let url, !url.isEmpty { copy.url = url }
                return copy
            }
            if let url, !url.isEmpty,
               let tab = self.tabs.first(where: { $0.id == tabId }),
               tab.type != .privateBrowser {
                let item = HistoryItem(title: title ?? url, url: url, visitedAtIso: ISO8601DateFormatter().string(from: Date()))
                self.history = Array(([item] + self.history.filter { $0.url != url }).prefix(100))
                self.persist()
            }
        }

        webViewPool.onBridgeMessage = { [weak self] _, rawJson in
            self?.handleBridgeMessage(rawJson)
        }

        webViewPool.onDownloadMessage = { [weak self] msg in
            self?.statusBanner = msg
        }

        if hasGitHubToken {
            refreshGitHubState()
        }
    }

    private func persist() {
        workspaceStore.save(
            WorkspaceBackup(
                servers: servers,
                sshProfiles: sshProfiles,
                bookmarks: bookmarks,
                history: history,
                settings: settings
            )
        )
    }

    func unlockWithBiometrics() {
        Task {
            let ok = await BiometricLockManager.authenticate()
            if ok { isLocked = false }
        }
    }

    // MARK: - Tabs & Navigation

    func selectTab(_ tabId: String) {
        activeTabId = tabId
    }

    func openTab(title: String, url: String, type: TabType, sshProfileId: String? = nil) {
        let normalized = Self.normalizeUrl(url, type: type)
        let tab = BrowserTab(
            title: title.isEmpty ? normalized : title,
            url: normalized,
            type: type,
            sshProfileId: sshProfileId
        )
        tabs.append(tab)
        activeTabId = tab.id
        showWorkspaces = false
        showOmnibar = false
    }

    func openOrFocusAtlasPwa() {
        let pwa = settings.atlasPwaUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pwa.isEmpty else {
            statusBanner = "Configure your ATLAS PWA URL in Settings first."
            showSettings = true
            return
        }
        if let existing = tabs.first(where: { $0.type == .atlasPWA }) {
            activeTabId = existing.id
        } else {
            let tab = BrowserTab(id: "pinned-atlas", title: "ATLAS", url: pwa, type: .atlasPWA, isPinned: true)
            tabs.insert(tab, at: 0)
            activeTabId = tab.id
        }
    }

    func closeTab(_ tabId: String) {
        guard let target = tabs.first(where: { $0.id == tabId }) else { return }
        guard !target.isPinned else {
            statusBanner = "Pinned tabs cannot be closed."
            return
        }
        webViewPool.removeTab(tabId: tabId)
        sshSessions.removeValue(forKey: tabId)?.disconnect()
        tabs.removeAll { $0.id == tabId }
        if activeTabId == tabId {
            activeTabId = tabs.last?.id
        }
    }

    func navigateActiveTab(_ rawInput: String) {
        guard let tab = activeTab, tab.type != .ssh else {
            openTab(title: rawInput, url: rawInput, type: .browser)
            return
        }
        let normalized = Self.normalizeUrl(rawInput, type: tab.type)
        webViewPool.loadUrl(tabId: tab.id, urlString: normalized)
        tabs = tabs.map { $0.id == tab.id ? BrowserTab(id: $0.id, title: $0.title, url: normalized, type: $0.type, sshProfileId: $0.sshProfileId, isPinned: $0.isPinned) : $0 }
        showOmnibar = false
    }

    func toggleSideDrawer(_ mode: SideDrawerMode) {
        sideDrawer = (sideDrawer == mode) ? .none : mode
        if sideDrawer == .inspector {
            enableInspectorOnActiveTab()
        } else if sideDrawer == .atlas {
            searchAtlasNotes("")
        }
    }

    // MARK: - Hardware Keyboard & Touch Bar

    func handleKeyCommand(input: String, modifiers: UIKeyModifierFlags) {
        guard let tab = activeTab else { return }
        switch KeyboardShortcutRouter.route(tabType: tab.type, input: input, modifiers: modifiers) {
        case .forwardToWebBridge(let shortcutId, let platform):
            webViewPool.dispatchKeyboardShortcut(tabId: tab.id, shortcutId: shortcutId, platform: platform)
        case .triggerShellAction(let action):
            switch action {
            case .openOmnibar: showOmnibar = true
            case .newTab: openTab(title: "New Tab", url: "https://github.com", type: .browser)
            case .closeTab: closeTab(tab.id)
            case .toggleAiDrawer: toggleSideDrawer(.ai)
            case .toggleAtlasDrawer: toggleSideDrawer(.atlas)
            case .toggleInspector: toggleSideDrawer(.inspector)
            case .toggleFullscreen: fullscreenIde.toggle()
            case .toggleFindInPage:
                showFindInPage.toggle()
                if !showFindInPage { clearFindInPage() }
            }
        case .passThrough:
            break
        }
    }

    func sendTouchKey(shortcutId: String, sshSequence: String, literalText: String = "") {
        guard let tab = activeTab else { return }
        if tab.type == .ssh {
            let seq = !sshSequence.isEmpty ? sshSequence : literalText
            if !seq.isEmpty {
                sshSessions[tab.id]?.sendString(seq)
            }
        } else if !literalText.isEmpty {
            webViewPool.insertText(tabId: tab.id, text: literalText)
        } else if !shortcutId.isEmpty {
            webViewPool.dispatchKeyboardShortcut(tabId: tab.id, shortcutId: shortcutId, platform: "apple")
        }
    }

    // MARK: - Bookmarks & Find on Page

    func toggleBookmarkActiveTab() {
        guard let tab = activeTab, !tab.url.isEmpty else { return }
        if let idx = bookmarks.firstIndex(where: { $0.url == tab.url }) {
            bookmarks.remove(at: idx)
            statusBanner = "Removed bookmark."
        } else {
            bookmarks.insert(BookmarkItem(title: tab.title.isEmpty ? tab.url : tab.title, url: tab.url), at: 0)
            statusBanner = "Bookmarked \(tab.title)."
        }
        persist()
    }

    func deleteBookmark(_ id: String) {
        bookmarks.removeAll { $0.id == id }
        persist()
    }

    func findInPage(_ query: String) {
        findQuery = query
        guard let tab = activeTab, tab.type != .ssh else { return }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            clearFindInPage()
            return
        }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "find.highlight", payload: ["query": trimmed]) {
            pendingRequestKind[id] = "find"
        }
    }

    func clearFindInPage() {
        findQuery = ""
        findMatchCount = 0
        guard let tab = activeTab, tab.type != .ssh else { return }
        webViewPool.sendBridgeCommand(tabId: tab.id, command: "find.clear")
    }

    // MARK: - Web Inspector & Bridge

    func enableInspectorOnActiveTab() {
        guard let tab = activeTab, tab.type != .ssh else { return }
        webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.enable")
        refreshInspectorData()
    }

    func refreshInspectorData() {
        guard let tab = activeTab, tab.type != .ssh else { return }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.getDomSnapshot") { pendingRequestKind[id] = "dom" }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.getConsoleLogs") { pendingRequestKind[id] = "console" }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.getNetworkLogs") { pendingRequestKind[id] = "network" }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.getStorage") { pendingRequestKind[id] = "storage" }
    }

    func toggleElementPicker() {
        guard let tab = activeTab, tab.type != .ssh else { return }
        let next = !inspector.picking
        webViewPool.sendBridgeCommand(tabId: tab.id, command: next ? "inspector.startElementPicker" : "inspector.stopElementPicker")
        inspector.picking = next
    }

    func applyLiveStyle(selector: String, property: String, value: String) {
        guard let tab = activeTab, tab.type != .ssh else { return }
        webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.applyStyle", payload: [
            "selector": selector,
            "property": property,
            "value": value,
        ])
    }

    func revertAllLiveStyles() {
        guard let tab = activeTab, tab.type != .ssh else { return }
        webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.revertAllStyles")
        statusBanner = "Reverted live CSS edits."
    }

    func evalConsole(_ expression: String) {
        guard let tab = activeTab, tab.type != .ssh else { return }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.evalConsole", payload: ["expression": expression]) {
            pendingRequestKind[id] = "repl"
        }
    }

    func copyForAgent(openAiDrawer: Bool = false) {
        guard let tab = activeTab, tab.type != .ssh else { return }
        var payload: [String: Any] = [:]
        if let sel = inspector.selectedSelector, !sel.isEmpty { payload["selector"] = sel }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "inspector.buildAgentBundle", payload: payload) {
            pendingRequestKind[id] = openAiDrawer ? "agent_bundle_ai" : "agent_bundle_copy"
        }
    }

    func extractReaderView() {
        guard let tab = activeTab, tab.type != .ssh else { return }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "reader.extract") {
            pendingRequestKind[id] = "reader"
        }
    }

    func clipActivePageToAtlas(extraNotes: String = "") {
        guard let tab = activeTab, tab.type != .ssh else { return }
        var payload: [String: Any] = ["folder": settings.atlasClipFolder.isEmpty ? "DevDeck" : settings.atlasClipFolder]
        if !extraNotes.isEmpty { payload["extraNotes"] = extraNotes }
        if let id = webViewPool.sendBridgeCommand(tabId: tab.id, command: "clipper.buildAtlasNote", payload: payload) {
            pendingRequestKind[id] = "atlas_clip"
        }
    }

    private func handleBridgeMessage(_ rawJson: String) {
        guard let msg = BridgeProtocol.parseIncoming(rawJson) else { return }
        switch msg {
        case .event(let name, let payload):
            handleBridgeEvent(name: name, payload: payload)
        case .response(let id, let ok, let result, let errorCode, let errorMessage):
            guard let kind = pendingRequestKind.removeValue(forKey: id) else { return }
            guard ok, let result else {
                statusBanner = "Bridge error: \(errorMessage ?? errorCode ?? "unknown")"
                return
            }
            handleBridgeResponse(kind: kind, result: result)
        }
    }

    private func handleBridgeEvent(name: String, payload: [String: Any]) {
        switch name {
        case "inspector.elementPicked":
            inspector.picking = false
            inspector.selectedSelector = payload["selector"] as? String
            inspector.selectedTag = payload["tag"] as? String
            inspector.computedStyles = payload["computed"] as? [String: String] ?? [:]
        case "inspector.consoleEvent":
            if let item = Self.parseConsoleItem(payload) {
                inspector.consoleLogs = Array((inspector.consoleLogs + [item]).suffix(200))
            }
        case "inspector.networkEvent":
            if let item = Self.parseNetworkItem(payload) {
                inspector.networkLogs = Array((inspector.networkLogs + [item]).suffix(200))
            }
        default:
            break
        }
    }

    private func handleBridgeResponse(kind: String, result: [String: Any]) {
        switch kind {
        case "dom":
            let total = result["totalNodes"] as? Int ?? 0
            let rootText = (result["root"]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            inspector.domSummary = "Nodes: \(total)\n\(String(rootText.prefix(4000)))"
        case "console":
            let arr = result["entries"] as? [[String: Any]] ?? []
            inspector.consoleLogs = arr.compactMap(Self.parseConsoleItem)
        case "network":
            let arr = result["entries"] as? [[String: Any]] ?? []
            inspector.networkLogs = arr.compactMap(Self.parseNetworkItem)
        case "storage":
            func mapStorage(_ key: String) -> [StorageEntryItem] {
                (result[key] as? [[String: Any]] ?? []).compactMap { dict in
                    guard let k = dict["key"] as? String else { return nil }
                    return StorageEntryItem(key: k, value: dict["value"] as? String ?? "")
                }
            }
            inspector.localStorage = mapStorage("localStorage")
            inspector.sessionStorage = mapStorage("sessionStorage")
            inspector.cookies = mapStorage("cookies")
        case "repl":
            inspector.lastReplOutput = result["value"] as? String ?? ""
        case "agent_bundle_copy", "agent_bundle_ai":
            if var md = result["markdown"] as? String {
                if attachAtlasNoteToContext, let notePath = atlasSelectedNotePath, !atlasSelectedNoteContent.isEmpty {
                    let snippet = String(atlasSelectedNoteContent.prefix(4000))
                    md += "\n\n## Linked ATLAS Note (`\(notePath)`)\n\(snippet)\n"
                }
                UIPasteboard.general.string = md
                inspector.lastAgentBundle = md
                if kind == "agent_bundle_ai" {
                    sideDrawer = .ai
                    statusBanner = "Context copied! Paste directly into Claude or ChatGPT."
                } else {
                    statusBanner = "Copied page context to clipboard."
                }
            }
        case "find":
            findMatchCount = result["matches"] as? Int ?? 0
        case "reader":
            readerMarkdown = result["markdown"] as? String ?? ""
        case "atlas_clip":
            if let path = result["path"] as? String, let md = result["markdown"] as? String {
                commitAtlasClip(relativePath: path, markdown: md)
            }
        default:
            break
        }
    }

    // MARK: - GitHub, Codespaces, Servers & SSH

    func saveGitHubToken(_ token: String) {
        keychain.githubToken = token
        hasGitHubToken = keychain.githubToken != nil
        if hasGitHubToken {
            refreshGitHubState()
        } else {
            githubUser = nil
            codespaces = []
        }
    }

    func refreshGitHubState() {
        guard let token = keychain.githubToken else { return }
        Task {
            do {
                let user = try await codespacesService.fetchCurrentUser(token: token)
                let list = try await codespacesService.listCodespaces(token: token)
                githubUser = user.login
                codespaces = list
            } catch {
                statusBanner = "GitHub sync error: \(error.localizedDescription)"
            }
        }
    }

    func startCodespace(_ name: String) {
        guard let token = keychain.githubToken else { return }
        Task {
            do {
                try await codespacesService.startCodespace(token: token, name: name)
                refreshGitHubState()
                statusBanner = "Starting Codespace \(name)..."
            } catch {
                statusBanner = "Start failed: \(error.localizedDescription)"
            }
        }
    }

    func stopCodespace(_ name: String) {
        guard let token = keychain.githubToken else { return }
        Task {
            do {
                try await codespacesService.stopCodespace(token: token, name: name)
                refreshGitHubState()
                statusBanner = "Stopping Codespace \(name)..."
            } catch {
                statusBanner = "Stop failed: \(error.localizedDescription)"
            }
        }
    }

    func createCodespace(ownerRepo: String) {
        guard let token = keychain.githubToken else {
            statusBanner = "Add a GitHub token in Settings first."
            return
        }
        Task {
            do {
                let created = try await codespacesService.createCodespace(token: token, ownerRepo: ownerRepo)
                refreshGitHubState()
                statusBanner = "Created Codespace \(created.displayName)."
            } catch {
                statusBanner = "Create Codespace failed: \(error.localizedDescription)"
            }
        }
    }

    func deleteCodespace(_ name: String) {
        guard let token = keychain.githubToken else { return }
        Task {
            do {
                try await codespacesService.deleteCodespace(token: token, name: name)
                codespaces.removeAll { $0.name == name }
                statusBanner = "Deleted Codespace \(name)."
            } catch {
                statusBanner = "Delete failed: \(error.localizedDescription)"
            }
        }
    }

    func reconnectSshTab(_ tabId: String) {
        sshSessions.removeValue(forKey: tabId)?.disconnect()
        sshReconnectEpoch[tabId] = (sshReconnectEpoch[tabId] ?? 0) + 1
        statusBanner = "Reconnecting SSH session..."
    }

    func addCustomServer(name: String, url: String) {
        servers.append(SavedServer(name: name.trimmingCharacters(in: .whitespaces), url: Self.normalizeUrl(url, type: .remoteIDE)))
        persist()
    }

    func deleteCustomServer(_ id: String) {
        servers.removeAll { $0.id == id }
        persist()
    }

    func addSshProfile(_ profile: SshProfile, secret: String) {
        keychain.setSshSecret(secret, for: profile.id)
        sshProfiles.append(profile)
        persist()
    }

    func deleteSshProfile(_ id: String) {
        keychain.deleteSshSecrets(for: id)
        sshProfiles.removeAll { $0.id == id }
        persist()
    }

    func connectSshTab(tabId: String, profileId: String, feed: @escaping ([UInt8]) -> Void) {
        guard sshSessions[tabId] == nil else { return }
        guard let profile = sshProfiles.first(where: { $0.id == profileId }),
              let secret = keychain.sshSecret(for: profile.id), !secret.isEmpty else {
            feed(Array("Missing SSH profile or Keychain credential.\r\n".utf8))
            return
        }

        let controller = SSHSessionController()
        sshSessions[tabId] = controller
        controller.connect(
            profile: profile,
            secret: secret,
            knownHostsStore: knownHostsStore,
            onOutput: { bytes in feed(bytes) },
            onStatus: { status in feed(Array("\u{1B}[36m[DevDeck] \(status)\u{1B}[0m\r\n".utf8)) },
            onHostKeyPrompt: { [weak self] host, port, keyType, fp, expected, isMismatch in
                await withCheckedContinuation { continuation in
                    Task { @MainActor in
                        guard let self else {
                            continuation.resume(returning: false)
                            return
                        }
                        self.hostKeyPrompt = HostKeyPrompt(
                            host: host,
                            port: port,
                            keyType: keyType,
                            fingerprint: fp,
                            expectedFingerprint: expected,
                            isMismatch: isMismatch,
                            onDecision: { accept in
                                self.hostKeyPrompt = nil
                                continuation.resume(returning: accept)
                            }
                        )
                    }
                }
            }
        )
    }

    func sendSshBytes(tabId: String, bytes: [UInt8]) {
        sshSessions[tabId]?.send(bytes)
    }

    func resizeSsh(tabId: String, cols: Int, rows: Int) {
        sshSessions[tabId]?.resize(cols: cols, rows: rows)
    }

    // MARK: - ATLAS & Optional AI

    func searchAtlasNotes(_ query: String) {
        guard !settings.atlasVaultRepo.isEmpty, let token = keychain.githubToken else { return }
        atlasLoading = true
        Task {
            do {
                atlasNotes = try await atlasService.searchNotes(
                    ownerRepo: settings.atlasVaultRepo,
                    branch: settings.atlasVaultBranch.isEmpty ? "main" : settings.atlasVaultBranch,
                    token: token,
                    query: query
                )
            } catch {
                statusBanner = "ATLAS search error: \(error.localizedDescription)"
            }
            atlasLoading = false
        }
    }

    func openAtlasNote(_ path: String) {
        guard let token = keychain.githubToken else { return }
        atlasLoading = true
        Task {
            do {
                atlasSelectedNoteContent = try await atlasService.readNote(
                    ownerRepo: settings.atlasVaultRepo,
                    branch: settings.atlasVaultBranch.isEmpty ? "main" : settings.atlasVaultBranch,
                    token: token,
                    path: path
                )
                atlasSelectedNotePath = path
            } catch {
                statusBanner = "Read note failed: \(error.localizedDescription)"
            }
            atlasLoading = false
        }
    }

    private func commitAtlasClip(relativePath: String, markdown: String) {
        guard !settings.atlasVaultRepo.isEmpty, let token = keychain.githubToken else {
            UIPasteboard.general.string = markdown
            statusBanner = "Configure ATLAS Vault repo + GitHub token in Settings. Copied clip to clipboard."
            return
        }
        Task {
            do {
                let committed = try await atlasService.clipNote(
                    ownerRepo: settings.atlasVaultRepo,
                    branch: settings.atlasVaultBranch.isEmpty ? "main" : settings.atlasVaultBranch,
                    token: token,
                    relativePath: relativePath,
                    markdown: markdown
                )
                statusBanner = "Clipped to ATLAS: \(committed)"
            } catch {
                statusBanner = "ATLAS clip failed: \(error.localizedDescription)"
            }
        }
    }

    func runOptionalAiPrompt(_ prompt: String) {
        guard !settings.aiEndpointUrl.isEmpty else {
            statusBanner = "Configure an Ollama or OpenAI-compatible URL in Settings first."
            return
        }
        aiLoading = true
        Task {
            do {
                aiOptionalResponse = try await optionalAIService.complete(
                    endpointBaseUrl: settings.aiEndpointUrl,
                    model: settings.aiModelName,
                    apiKey: keychain.optionalAiApiKey,
                    prompt: prompt
                )
            } catch {
                statusBanner = "AI endpoint error: \(error.localizedDescription)"
            }
            aiLoading = false
        }
    }

    func updateSettings(_ newSettings: AppSettings, optionalAiApiKey: String?) {
        if let optionalAiApiKey, !optionalAiApiKey.isEmpty {
            keychain.optionalAiApiKey = optionalAiApiKey
        }
        settings = newSettings
        WakeLockManager.setKeepScreenAwake(newSettings.keepScreenAwake)
        persist()
        statusBanner = "Settings saved."
    }

    func exportBackupJson() {
        let backup = WorkspaceBackup(servers: servers, sshProfiles: sshProfiles, bookmarks: bookmarks, history: history, settings: settings)
        if let data = try? WorkspaceStore.encode(backup), let str = String(data: data, encoding: .utf8) {
            UIPasteboard.general.string = str
            statusBanner = "Copied JSON backup to clipboard (Keychain credentials excluded)."
        }
    }

    func importBackupJson(_ raw: String) {
        guard let data = raw.data(using: .utf8), let backup = try? WorkspaceStore.decode(data) else {
            statusBanner = "Invalid backup JSON."
            return
        }
        servers = backup.servers
        sshProfiles = backup.sshProfiles
        bookmarks = backup.bookmarks
        history = backup.history
        settings = backup.settings
        WakeLockManager.setKeepScreenAwake(settings.keepScreenAwake)
        persist()
        statusBanner = "Imported backup JSON."
    }

    static func normalizeUrl(_ raw: String, type: TabType) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return type == .remoteIDE ? "https://github.com/codespaces" : "about:blank" }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("about:") {
            return trimmed
        }
        if trimmed.contains(".") && !trimmed.contains(" ") {
            return "https://\(trimmed)"
        }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        return "https://duckduckgo.com/?q=\(encoded)"
    }

    private static func parseConsoleItem(_ d: [String: Any]) -> ConsoleLogItem? {
        guard let id = d["id"] as? Int else { return nil }
        return ConsoleLogItem(
            id: id,
            timestamp: d["timestamp"] as? String ?? "",
            level: d["level"] as? String ?? "log",
            message: d["message"] as? String ?? "",
            source: d["source"] as? String
        )
    }

    private static func parseNetworkItem(_ d: [String: Any]) -> NetworkLogItem? {
        guard let id = d["id"] as? Int else { return nil }
        return NetworkLogItem(
            id: id,
            timestamp: d["timestamp"] as? String ?? "",
            method: d["method"] as? String ?? "GET",
            url: d["url"] as? String ?? "",
            status: d["status"] as? Int ?? 0,
            ok: d["ok"] as? Bool ?? false,
            durationMs: d["durationMs"] as? Int ?? 0,
            responsePreview: d["responsePreview"] as? String ?? "",
            error: d["error"] as? String
        )
    }
}
