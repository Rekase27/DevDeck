package dev.devdeck.android.ui

import android.app.Application
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import dev.devdeck.android.bridge.IncomingBridgeMessage
import dev.devdeck.android.bridge.KeyRouteDecision
import dev.devdeck.android.bridge.KeyboardShortcutRouter
import dev.devdeck.android.bridge.ShellAction
import dev.devdeck.android.bridge.WebViewTabPool
import dev.devdeck.android.data.KnownHostsStore
import dev.devdeck.android.data.SecureTokenStore
import dev.devdeck.android.data.WorkspaceRepository
import dev.devdeck.android.model.AppSettings
import dev.devdeck.android.model.BookmarkItem
import dev.devdeck.android.model.BrowserTab
import dev.devdeck.android.model.CodespaceInfo
import dev.devdeck.android.model.ConsoleLogItem
import dev.devdeck.android.model.HistoryItem
import dev.devdeck.android.model.HostKeyPrompt
import dev.devdeck.android.model.InspectorState
import dev.devdeck.android.model.NetworkLogItem
import dev.devdeck.android.model.SavedServer
import dev.devdeck.android.model.SideDrawerMode
import dev.devdeck.android.model.SshProfile
import dev.devdeck.android.model.StorageItem
import dev.devdeck.android.model.TabType
import dev.devdeck.android.model.WorkspaceBackup
import dev.devdeck.android.services.AtlasVaultClient
import dev.devdeck.android.services.CodespacesApi
import dev.devdeck.android.services.GitHubAuthClient
import dev.devdeck.android.services.JschSessionHandle
import dev.devdeck.android.services.JschSessionManager
import dev.devdeck.android.services.OptionalAIClient
import dev.devdeck.android.services.SshSessionListener
import dev.devdeck.android.services.VaultNoteSummary
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.longOrNull
import java.io.File
import java.time.Instant
import java.util.Base64
import java.util.concurrent.ConcurrentHashMap

data class DevDeckUiState(
    val tabs: List<BrowserTab> = emptyList(),
    val activeTabId: String? = null,
    val fullscreenIde: Boolean = false,
    val showTouchBar: Boolean = true,
    val sideDrawer: SideDrawerMode = SideDrawerMode.NONE,
    val showOmnibar: Boolean = false,
    val showWorkspaces: Boolean = false,
    val showSettings: Boolean = false,
    val isLocked: Boolean = false,
    val settings: AppSettings = AppSettings(),
    val servers: List<SavedServer> = emptyList(),
    val sshProfiles: List<SshProfile> = emptyList(),
    val bookmarks: List<BookmarkItem> = emptyList(),
    val history: List<HistoryItem> = emptyList(),
    val codespaces: List<CodespaceInfo> = emptyList(),
    val githubUser: String? = null,
    val hasGitHubToken: Boolean = false,
    val inspector: InspectorState = InspectorState(),
    val aiProvider: String = "claude", // "claude" | "chatgpt" | "optional_api"
    val aiOptionalResponse: String = "",
    val aiLoading: Boolean = false,
    val atlasNotes: List<VaultNoteSummary> = emptyList(),
    val atlasSelectedNotePath: String? = null,
    val atlasSelectedNoteContent: String = "",
    val atlasLoading: Boolean = false,
    val readerMarkdown: String? = null,
    val hostKeyPrompt: HostKeyPrompt? = null,
    val statusBanner: String? = null,
) {
    val activeTab: BrowserTab?
        get() = tabs.firstOrNull { it.id == activeTabId } ?: tabs.firstOrNull()
}

class DevDeckViewModel(application: Application) : AndroidViewModel(application) {

    private val repo = WorkspaceRepository(File(application.filesDir, "devdeck_workspace.json"))
    val tokenStore = SecureTokenStore(application)
    val knownHostsStore = KnownHostsStore(File(application.filesDir, "known_hosts.json"))

    private val githubAuth = GitHubAuthClient()
    private val codespacesApi = CodespacesApi()
    private val atlasClient = AtlasVaultClient()
    private val optionalAiClient = OptionalAIClient()
    private val sshManager = JschSessionManager(knownHostsStore)

    private val sshHandles = ConcurrentHashMap<String, JschSessionHandle>()
    private val sshTerminalCallbacks = ConcurrentHashMap<String, (String) -> Unit>()
    private val pendingRequestKind = ConcurrentHashMap<String, String>()

    val webViewPool = WebViewTabPool(
        context = application,
        onTitleOrUrlChanged = { tabId, title, url ->
            _uiState.update { state ->
                val updatedTabs = state.tabs.map { tab ->
                    if (tab.id != tabId) tab
                    else tab.copy(
                        title = title?.takeIf { it.isNotBlank() } ?: tab.title,
                        url = url?.takeIf { it.isNotBlank() } ?: tab.url,
                    )
                }
                val newHistory = if (!url.isNullOrBlank() && updatedTabs.any { it.id == tabId && it.type != TabType.PRIVATE_BROWSER }) {
                    (listOf(HistoryItem(title ?: url, url, Instant.now().toString())) + state.history).take(100)
                } else {
                    state.history
                }
                state.copy(tabs = updatedTabs, history = newHistory)
            }
        },
        onBridgeMessage = { tabId, rawJson ->
            handleBridgeMessage(tabId, rawJson)
        },
    )

    private val _uiState = MutableStateFlow(DevDeckUiState())
    val uiState: StateFlow<DevDeckUiState> = _uiState.asStateFlow()

    init {
        val saved = repo.load()
        val initialTabs = buildList {
            if (saved.settings.atlasPwaUrl.isNotBlank()) {
                add(
                    BrowserTab(
                        id = "pinned-atlas",
                        title = "ATLAS",
                        url = saved.settings.atlasPwaUrl,
                        type = TabType.ATLAS_PWA,
                        isPinned = true,
                    ),
                )
            }
            add(
                BrowserTab(
                    title = "Welcome",
                    url = "https://github.com/codespaces",
                    type = TabType.BROWSER,
                ),
            )
        }
        val hasToken = tokenStore.getGitHubToken() != null
        _uiState.value = DevDeckUiState(
            tabs = initialTabs,
            activeTabId = initialTabs.firstOrNull()?.id,
            isLocked = saved.settings.biometricLockEnabled,
            settings = saved.settings,
            servers = saved.servers,
            sshProfiles = saved.sshProfiles,
            bookmarks = saved.bookmarks,
            history = saved.history,
            hasGitHubToken = hasToken,
        )
        if (hasToken) {
            refreshGitHubState()
        }
    }

    private fun persist() {
        val s = _uiState.value
        repo.save(
            WorkspaceBackup(
                servers = s.servers,
                sshProfiles = s.sshProfiles,
                bookmarks = s.bookmarks,
                history = s.history,
                settings = s.settings,
            ),
        )
    }

    fun setStatus(message: String?) {
        _uiState.update { it.copy(statusBanner = message) }
    }

    fun unlockApp() {
        _uiState.update { it.copy(isLocked = false) }
    }

    fun lockApp() {
        _uiState.update { it.copy(isLocked = true) }
    }

    // --- Tab Management ---

    fun selectTab(tabId: String) {
        _uiState.update { it.copy(activeTabId = tabId) }
    }

    fun openTab(title: String, url: String, type: TabType, sshProfileId: String? = null) {
        val normalizedUrl = normalizeUrl(url, type)
        val tab = BrowserTab(title = title.ifBlank { normalizedUrl }, url = normalizedUrl, type = type, sshProfileId = sshProfileId)
        _uiState.update { state ->
            state.copy(
                tabs = state.tabs + tab,
                activeTabId = tab.id,
                showWorkspaces = false,
                showOmnibar = false,
            )
        }
    }

    fun openOrFocusAtlasPwa() {
        val pwaUrl = _uiState.value.settings.atlasPwaUrl.trim()
        if (pwaUrl.isBlank()) {
            setStatus("Configure your ATLAS PWA URL in Settings first.")
            _uiState.update { it.copy(showSettings = true) }
            return
        }
        val existing = _uiState.value.tabs.firstOrNull { it.type == TabType.ATLAS_PWA }
        if (existing != null) {
            selectTab(existing.id)
        } else {
            val tab = BrowserTab(
                id = "pinned-atlas",
                title = "ATLAS",
                url = pwaUrl,
                type = TabType.ATLAS_PWA,
                isPinned = true,
            )
            _uiState.update { it.copy(tabs = listOf(tab) + it.tabs, activeTabId = tab.id) }
        }
    }

    fun closeTab(tabId: String) {
        val target = _uiState.value.tabs.firstOrNull { it.id == tabId } ?: return
        if (target.isPinned) {
            setStatus("Pinned tabs cannot be closed.")
            return
        }
        webViewPool.removeTab(tabId)
        sshHandles.remove(tabId)?.disconnect()
        sshTerminalCallbacks.remove(tabId)

        _uiState.update { state ->
            val remaining = state.tabs.filterNot { it.id == tabId }
            val nextActive = if (state.activeTabId == tabId) remaining.lastOrNull()?.id else state.activeTabId
            state.copy(tabs = remaining, activeTabId = nextActive)
        }
    }

    fun navigateActiveTab(rawInput: String) {
        val tab = _uiState.value.activeTab
        val url = normalizeUrl(rawInput, tab?.type ?: TabType.BROWSER)
        if (tab == null || tab.type == TabType.SSH) {
            openTab(url, url, TabType.BROWSER)
            return
        }
        webViewPool.loadUrl(tab.id, url)
        _uiState.update { state ->
            state.copy(
                tabs = state.tabs.map { if (it.id == tab.id) it.copy(url = url) else it },
                showOmnibar = false,
            )
        }
    }

    fun toggleFullscreen() {
        _uiState.update { it.copy(fullscreenIde = !it.fullscreenIde) }
    }

    fun toggleTouchBar() {
        _uiState.update { it.copy(showTouchBar = !it.showTouchBar) }
    }

    fun toggleSideDrawer(mode: SideDrawerMode) {
        _uiState.update { state ->
            val next = if (state.sideDrawer == mode) SideDrawerMode.NONE else mode
            state.copy(sideDrawer = next)
        }
        if (_uiState.value.sideDrawer == SideDrawerMode.INSPECTOR) {
            enableInspectorOnActiveTab()
        } else if (_uiState.value.sideDrawer == SideDrawerMode.ATLAS) {
            searchAtlasNotes("")
        }
    }

    fun setShowOmnibar(show: Boolean) = _uiState.update { it.copy(showOmnibar = show) }
    fun setShowWorkspaces(show: Boolean) = _uiState.update { it.copy(showWorkspaces = show) }
    fun setShowSettings(show: Boolean) = _uiState.update { it.copy(showSettings = show) }
    fun setAiProvider(provider: String) = _uiState.update { it.copy(aiProvider = provider) }

    // --- Hardware Keyboard & Touch Bar ---

    fun handleHardwareKey(
        keyCode: Int,
        isCtrl: Boolean,
        isMeta: Boolean,
        isShift: Boolean,
        isAlt: Boolean,
    ): Boolean {
        val active = _uiState.value.activeTab ?: return false
        return when (val decision = KeyboardShortcutRouter.route(active.type, keyCode, isCtrl, isMeta, isShift, isAlt)) {
            is KeyRouteDecision.ForwardToWebBridge -> {
                webViewPool.dispatchKeyboardShortcut(active.id, decision.shortcutId, decision.platform)
                true
            }
            is KeyRouteDecision.TriggerShellAction -> {
                when (decision.action) {
                    ShellAction.OPEN_OMNIBAR -> setShowOmnibar(true)
                    ShellAction.NEW_TAB -> openTab("New Tab", "https://github.com", TabType.BROWSER)
                    ShellAction.CLOSE_TAB -> closeTab(active.id)
                    ShellAction.TOGGLE_AI_DRAWER -> toggleSideDrawer(SideDrawerMode.AI)
                    ShellAction.TOGGLE_ATLAS_DRAWER -> toggleSideDrawer(SideDrawerMode.ATLAS)
                    ShellAction.TOGGLE_INSPECTOR -> toggleSideDrawer(SideDrawerMode.INSPECTOR)
                    ShellAction.TOGGLE_FULLSCREEN -> toggleFullscreen()
                }
                true
            }
            is KeyRouteDecision.PassThrough -> false
        }
    }

    fun sendTouchKey(shortcutOrSeq: String, sshSequence: String) {
        val active = _uiState.value.activeTab ?: return
        if (active.type == TabType.SSH) {
            sshHandles[active.id]?.write(sshSequence)
        } else {
            webViewPool.dispatchKeyboardShortcut(active.id, shortcutOrSeq, "pc")
        }
    }

    // --- Web Inspector & Shared Web Bridge ---

    fun enableInspectorOnActiveTab() {
        val tab = _uiState.value.activeTab ?: return
        if (tab.type == TabType.SSH) return
        webViewPool.sendBridgeCommand(tab.id, "inspector.enable")
        refreshInspectorData()
    }

    fun refreshInspectorData() {
        val tab = _uiState.value.activeTab ?: return
        if (tab.type == TabType.SSH) return
        webViewPool.sendBridgeCommand(tab.id, "inspector.getDomSnapshot")?.let { pendingRequestKind[it] = "dom" }
        webViewPool.sendBridgeCommand(tab.id, "inspector.getConsoleLogs")?.let { pendingRequestKind[it] = "console" }
        webViewPool.sendBridgeCommand(tab.id, "inspector.getNetworkLogs")?.let { pendingRequestKind[it] = "network" }
        webViewPool.sendBridgeCommand(tab.id, "inspector.getStorage")?.let { pendingRequestKind[it] = "storage" }
    }

    fun toggleElementPicker() {
        val tab = _uiState.value.activeTab ?: return
        val next = !_uiState.value.inspector.picking
        val cmd = if (next) "inspector.startElementPicker" else "inspector.stopElementPicker"
        webViewPool.sendBridgeCommand(tab.id, cmd)
        _uiState.update { it.copy(inspector = it.inspector.copy(picking = next)) }
    }

    fun applyLiveStyle(selector: String, property: String, value: String) {
        val tab = _uiState.value.activeTab ?: return
        webViewPool.sendBridgeCommand(
            tab.id,
            "inspector.applyStyle",
            buildJsonObject {
                put("selector", JsonPrimitive(selector))
                put("property", JsonPrimitive(property))
                put("value", JsonPrimitive(value))
            },
        )
    }

    fun revertAllLiveStyles() {
        val tab = _uiState.value.activeTab ?: return
        webViewPool.sendBridgeCommand(tab.id, "inspector.revertAllStyles")
        setStatus("Reverted live CSS edits.")
    }

    fun evalConsole(expression: String) {
        val tab = _uiState.value.activeTab ?: return
        webViewPool.sendBridgeCommand(
            tab.id,
            "inspector.evalConsole",
            buildJsonObject { put("expression", JsonPrimitive(expression)) },
        )?.let { pendingRequestKind[it] = "repl" }
    }

    fun copyForAgent(openAiDrawer: Boolean = false) {
        val tab = _uiState.value.activeTab ?: return
        val selector = _uiState.value.inspector.selectedSelector
        val reqId = webViewPool.sendBridgeCommand(
            tab.id,
            "inspector.buildAgentBundle",
            buildJsonObject {
                if (!selector.isNullOrBlank()) put("selector", JsonPrimitive(selector))
            },
        )
        if (reqId != null) {
            pendingRequestKind[reqId] = if (openAiDrawer) "agent_bundle_ai" else "agent_bundle_copy"
        }
    }

    fun extractReaderView() {
        val tab = _uiState.value.activeTab ?: return
        webViewPool.sendBridgeCommand(tab.id, "reader.extract")?.let { pendingRequestKind[it] = "reader" }
    }

    fun closeReaderView() {
        _uiState.update { it.copy(readerMarkdown = null) }
    }

    fun clipActivePageToAtlas(extraNotes: String = "") {
        val tab = _uiState.value.activeTab ?: return
        val folder = _uiState.value.settings.atlasClipFolder.ifBlank { "DevDeck" }
        webViewPool.sendBridgeCommand(
            tab.id,
            "clipper.buildAtlasNote",
            buildJsonObject {
                put("folder", JsonPrimitive(folder))
                if (extraNotes.isNotBlank()) put("extraNotes", JsonPrimitive(extraNotes))
            },
        )?.let { pendingRequestKind[it] = "atlas_clip" }
    }

    private fun handleBridgeMessage(tabId: String, rawJson: String) {
        val msg = dev.devdeck.android.bridge.BridgeProtocol.parseIncoming(rawJson) ?: return
        when (msg) {
            is IncomingBridgeMessage.Event -> handleBridgeEvent(msg.event, msg.payload)
            is IncomingBridgeMessage.Response -> handleBridgeResponse(msg)
        }
    }

    private fun handleBridgeEvent(event: String, payload: JsonObject) {
        when (event) {
            "inspector.elementPicked" -> {
                val selector = payload["selector"]?.jsonPrimitive?.content
                val tag = payload["tag"]?.jsonPrimitive?.content
                val computed = (payload["computed"] as? JsonObject)
                    ?.mapValues { it.value.jsonPrimitive.content }
                    .orEmpty()
                _uiState.update {
                    it.copy(
                        inspector = it.inspector.copy(
                            picking = false,
                            selectedSelector = selector,
                            selectedTag = tag,
                            computedStyles = computed,
                        ),
                    )
                }
            }
            "inspector.consoleEvent" -> {
                val item = parseConsoleItem(payload) ?: return
                _uiState.update {
                    val updated = (it.inspector.consoleLogs + item).takeLast(200)
                    it.copy(inspector = it.inspector.copy(consoleLogs = updated))
                }
            }
            "inspector.networkEvent" -> {
                val item = parseNetworkItem(payload) ?: return
                _uiState.update {
                    val updated = (it.inspector.networkLogs + item).takeLast(200)
                    it.copy(inspector = it.inspector.copy(networkLogs = updated))
                }
            }
        }
    }

    private fun handleBridgeResponse(res: IncomingBridgeMessage.Response) {
        val kind = pendingRequestKind.remove(res.id) ?: return
        if (!res.ok) {
            setStatus("Bridge error: ${res.errorMessage ?: res.errorCode ?: "unknown"}")
            return
        }
        val result = res.result ?: return
        when (kind) {
            "dom" -> {
                val total = result["totalNodes"]?.jsonPrimitive?.intOrNull ?: 0
                val root = result["root"]?.toString().orEmpty().take(4000)
                _uiState.update {
                    it.copy(inspector = it.inspector.copy(domSummary = "Nodes: $total\n$root"))
                }
            }
            "console" -> {
                val entries = (result["entries"] as? JsonArray)?.mapNotNull {
                    parseConsoleItem(it.jsonObject)
                }.orEmpty()
                _uiState.update { it.copy(inspector = it.inspector.copy(consoleLogs = entries)) }
            }
            "network" -> {
                val entries = (result["entries"] as? JsonArray)?.mapNotNull {
                    parseNetworkItem(it.jsonObject)
                }.orEmpty()
                _uiState.update { it.copy(inspector = it.inspector.copy(networkLogs = entries)) }
            }
            "storage" -> {
                fun parsePairs(arr: JsonArray?): List<StorageItem> = arr?.mapNotNull { el ->
                    val o = el.jsonObject
                    val k = o["key"]?.jsonPrimitive?.content ?: return@mapNotNull null
                    val v = o["value"]?.jsonPrimitive?.content ?: ""
                    StorageItem(k, v)
                }.orEmpty()
                _uiState.update {
                    it.copy(
                        inspector = it.inspector.copy(
                            localStorage = parsePairs(result["localStorage"] as? JsonArray),
                            sessionStorage = parsePairs(result["sessionStorage"] as? JsonArray),
                            cookies = parsePairs(result["cookies"] as? JsonArray),
                        ),
                    )
                }
            }
            "repl" -> {
                val value = result["value"]?.jsonPrimitive?.content ?: ""
                _uiState.update { it.copy(inspector = it.inspector.copy(lastReplOutput = value)) }
            }
            "agent_bundle_copy", "agent_bundle_ai" -> {
                val markdown = result["markdown"]?.jsonPrimitive?.content ?: return
                copyToClipboard("DevDeck Agent Context", markdown)
                _uiState.update {
                    it.copy(
                        inspector = it.inspector.copy(lastAgentBundle = markdown),
                        sideDrawer = if (kind == "agent_bundle_ai") SideDrawerMode.AI else it.sideDrawer,
                        statusBanner = if (kind == "agent_bundle_ai") {
                            "Context copied! Paste directly into Claude Pro / ChatGPT Plus."
                        } else {
                            "Copied Agent debug packet to clipboard."
                        },
                    )
                }
            }
            "reader" -> {
                val markdown = result["markdown"]?.jsonPrimitive?.content ?: ""
                _uiState.update { it.copy(readerMarkdown = markdown) }
            }
            "atlas_clip" -> {
                val path = result["path"]?.jsonPrimitive?.content ?: return
                val markdown = result["markdown"]?.jsonPrimitive?.content ?: return
                commitAtlasClip(path, markdown)
            }
        }
    }

    // --- GitHub, Codespaces & Custom Servers ---

    fun saveGitHubToken(token: String) {
        tokenStore.setGitHubToken(token)
        _uiState.update { it.copy(hasGitHubToken = token.isNotBlank()) }
        if (token.isNotBlank()) {
            refreshGitHubState()
        } else {
            _uiState.update { it.copy(githubUser = null, codespaces = emptyList()) }
        }
    }

    fun refreshGitHubState() {
        val token = tokenStore.getGitHubToken() ?: return
        viewModelScope.launch {
            runCatching {
                val user = githubAuth.fetchCurrentUser(token)
                val spaces = codespacesApi.listCodespaces(token)
                _uiState.update { it.copy(githubUser = user.login, codespaces = spaces) }
            }.onFailure { err ->
                setStatus("GitHub sync error: ${err.message}")
            }
        }
    }

    fun startCodespace(name: String) {
        val token = tokenStore.getGitHubToken() ?: return
        viewModelScope.launch {
            runCatching {
                codespacesApi.startCodespace(token, name)
                refreshGitHubState()
                setStatus("Starting Codespace $name...")
            }.onFailure { setStatus("Start failed: ${it.message}") }
        }
    }

    fun stopCodespace(name: String) {
        val token = tokenStore.getGitHubToken() ?: return
        viewModelScope.launch {
            runCatching {
                codespacesApi.stopCodespace(token, name)
                refreshGitHubState()
                setStatus("Stopping Codespace $name...")
            }.onFailure { setStatus("Stop failed: ${it.message}") }
        }
    }

    fun addCustomServer(name: String, url: String, provider: String) {
        val server = SavedServer(name = name.trim(), url = normalizeUrl(url, TabType.REMOTE_IDE), provider = provider)
        _uiState.update { it.copy(servers = it.servers + server) }
        persist()
    }

    fun deleteCustomServer(id: String) {
        _uiState.update { it.copy(servers = it.servers.filterNot { s -> s.id == id }) }
        persist()
    }

    fun addBookmarkForActiveTab() {
        val tab = _uiState.value.activeTab ?: return
        if (tab.url.isBlank()) return
        val bm = BookmarkItem(title = tab.title, url = tab.url)
        _uiState.update { it.copy(bookmarks = listOf(bm) + it.bookmarks) }
        persist()
        setStatus("Bookmarked ${tab.title}")
    }

    // --- SSH Terminal Tabs ---

    fun addSshProfile(profile: SshProfile, secret: String, passphrase: String?) {
        tokenStore.setSshSecret(profile.id, secret)
        tokenStore.setSshPassphrase(profile.id, passphrase)
        _uiState.update { it.copy(sshProfiles = it.sshProfiles + profile) }
        persist()
    }

    fun deleteSshProfile(id: String) {
        tokenStore.deleteSshSecrets(id)
        _uiState.update { it.copy(sshProfiles = it.sshProfiles.filterNot { p -> p.id == id }) }
        persist()
    }

    fun connectSshTab(tabId: String, profileId: String, onAppendBase64: (String) -> Unit) {
        sshTerminalCallbacks[tabId] = onAppendBase64
        if (sshHandles.containsKey(tabId)) return

        val profile = _uiState.value.sshProfiles.firstOrNull { it.id == profileId }
        val secret = profile?.let { tokenStore.getSshSecret(it.id) }
        if (profile == null || secret.isNullOrBlank()) {
            onAppendBase64(Base64.getEncoder().encodeToString("Missing SSH profile or Keystore credential.\r\n".toByteArray()))
            return
        }
        val passphrase = tokenStore.getSshPassphrase(profile.id)

        viewModelScope.launch {
            runCatching {
                val handle = sshManager.connect(
                    profile = profile,
                    secret = secret,
                    passphrase = passphrase,
                    scope = viewModelScope,
                    listener = object : SshSessionListener {
                        override fun onOutput(bytes: ByteArray) {
                            val b64 = Base64.getEncoder().encodeToString(bytes)
                            sshTerminalCallbacks[tabId]?.invoke(b64)
                        }

                        override fun onStatus(status: String) {
                            val b64 = Base64.getEncoder().encodeToString("\u001B[36m[DevDeck] $status\u001B[0m\r\n".toByteArray())
                            sshTerminalCallbacks[tabId]?.invoke(b64)
                        }

                        override fun onClosed(reason: String) {
                            sshHandles.remove(tabId)
                            val b64 = Base64.getEncoder().encodeToString("\u001B[31m[DevDeck] $reason\u001B[0m\r\n".toByteArray())
                            sshTerminalCallbacks[tabId]?.invoke(b64)
                        }
                    },
                    onHostKeyVerification = { host, port, keyType, fp, expected, isMismatch ->
                        val decision = CompletableDeferred<Boolean>()
                        _uiState.update {
                            it.copy(
                                hostKeyPrompt = HostKeyPrompt(
                                    host = host,
                                    port = port,
                                    keyType = keyType,
                                    fingerprint = fp,
                                    expectedFingerprint = expected,
                                    isMismatch = isMismatch,
                                    onDecision = { accept ->
                                        _uiState.update { st -> st.copy(hostKeyPrompt = null) }
                                        decision.complete(accept)
                                    },
                                ),
                            )
                        }
                        decision.await()
                    },
                )
                sshHandles[tabId] = handle
            }.onFailure { err ->
                val msg = "\u001B[31m[SSH Error] ${err.message ?: "connection failed"}\u001B[0m\r\n"
                onAppendBase64(Base64.getEncoder().encodeToString(msg.toByteArray()))
            }
        }
    }

    fun sendSshInput(tabId: String, text: String) {
        sshHandles[tabId]?.write(text)
    }

    fun resizeSsh(tabId: String, cols: Int, rows: Int) {
        sshHandles[tabId]?.resize(cols, rows)
    }

    // --- ATLAS Vault & Optional AI ---

    fun searchAtlasNotes(query: String) {
        val repoName = _uiState.value.settings.atlasVaultRepo.trim()
        val branch = _uiState.value.settings.atlasVaultBranch.ifBlank { "main" }
        val token = tokenStore.getGitHubToken()
        if (repoName.isBlank() || token.isNullOrBlank()) return

        viewModelScope.launch {
            _uiState.update { it.copy(atlasLoading = true) }
            runCatching {
                val results = atlasClient.searchNotes(repoName, branch, token, query)
                _uiState.update { it.copy(atlasNotes = results, atlasLoading = false) }
            }.onFailure { err ->
                _uiState.update { it.copy(atlasLoading = false, statusBanner = "ATLAS search error: ${err.message}") }
            }
        }
    }

    fun openAtlasNote(path: String) {
        val repoName = _uiState.value.settings.atlasVaultRepo.trim()
        val branch = _uiState.value.settings.atlasVaultBranch.ifBlank { "main" }
        val token = tokenStore.getGitHubToken() ?: return

        viewModelScope.launch {
            _uiState.update { it.copy(atlasLoading = true) }
            runCatching {
                val content = atlasClient.readNote(repoName, branch, token, path)
                _uiState.update {
                    it.copy(
                        atlasSelectedNotePath = path,
                        atlasSelectedNoteContent = content,
                        atlasLoading = false,
                    )
                }
            }.onFailure { err ->
                _uiState.update { it.copy(atlasLoading = false, statusBanner = "Read note error: ${err.message}") }
            }
        }
    }

    private fun commitAtlasClip(relativePath: String, markdown: String) {
        val repoName = _uiState.value.settings.atlasVaultRepo.trim()
        val branch = _uiState.value.settings.atlasVaultBranch.ifBlank { "main" }
        val token = tokenStore.getGitHubToken()
        if (repoName.isBlank() || token.isNullOrBlank()) {
            copyToClipboard("ATLAS Clip Markdown", markdown)
            setStatus("Configure ATLAS Vault repo + GitHub token in Settings. Copied clip Markdown to clipboard.")
            return
        }
        viewModelScope.launch {
            runCatching {
                val committedPath = atlasClient.clipNote(repoName, branch, token, relativePath, markdown)
                setStatus("Clipped to ATLAS: $committedPath")
            }.onFailure { err ->
                setStatus("ATLAS clip failed: ${err.message}")
            }
        }
    }

    fun runOptionalAiPrompt(prompt: String) {
        val endpoint = _uiState.value.settings.aiEndpointUrl.trim()
        if (endpoint.isBlank()) {
            setStatus("Configure an Ollama or OpenAI-compatible URL in Settings first.")
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(aiLoading = true) }
            runCatching {
                val response = optionalAiClient.complete(
                    endpointBaseUrl = endpoint,
                    model = _uiState.value.settings.aiModelName,
                    apiKey = tokenStore.getOptionalAiApiKey(),
                    prompt = prompt,
                )
                _uiState.update { it.copy(aiOptionalResponse = response, aiLoading = false) }
            }.onFailure { err ->
                _uiState.update { it.copy(aiLoading = false, statusBanner = "AI request failed: ${err.message}") }
            }
        }
    }

    fun shareContextExternally(context: Context, text: String) {
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(Intent.createChooser(intent, "Send DevDeck Context"))
    }

    fun updateSettings(newSettings: AppSettings, optionalAiApiKey: String?) {
        if (optionalAiApiKey != null) {
            tokenStore.setOptionalAiApiKey(optionalAiApiKey)
        }
        _uiState.update { it.copy(settings = newSettings) }
        persist()
        setStatus("Settings saved.")
    }

    fun exportBackupJson(): String {
        val s = _uiState.value
        val json = WorkspaceRepository.encodeBackup(
            WorkspaceBackup(
                servers = s.servers,
                sshProfiles = s.sshProfiles,
                bookmarks = s.bookmarks,
                history = s.history,
                settings = s.settings,
            ),
        )
        copyToClipboard("DevDeck Backup JSON", json)
        setStatus("Copied JSON backup to clipboard (credentials excluded).")
        return json
    }

    fun importBackupJson(rawJson: String) {
        runCatching {
            val backup = WorkspaceRepository.decodeBackup(rawJson)
            _uiState.update {
                it.copy(
                    servers = backup.servers,
                    sshProfiles = backup.sshProfiles,
                    bookmarks = backup.bookmarks,
                    history = backup.history,
                    settings = backup.settings,
                )
            }
            persist()
            setStatus("Imported backup JSON.")
        }.onFailure { err ->
            setStatus("Invalid backup JSON: ${err.message}")
        }
    }

    private fun copyToClipboard(label: String, text: String) {
        val cm = getApplication<Application>().getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText(label, text))
    }

    override fun onCleared() {
        super.onCleared()
        sshHandles.values.forEach { it.disconnect() }
        sshHandles.clear()
        webViewPool.destroyAll()
    }

    companion object {
        fun normalizeUrl(raw: String, type: TabType): String {
            val trimmed = raw.trim()
            if (trimmed.isEmpty()) return if (type == TabType.REMOTE_IDE) "https://github.com/codespaces" else "about:blank"
            if (trimmed.startsWith("http://") || trimmed.startsWith("https://") || trimmed.startsWith("about:")) {
                return trimmed
            }
            return if (trimmed.contains('.') && !trimmed.contains(' ')) {
                "https://$trimmed"
            } else {
                "https://duckduckgo.com/?q=${java.net.URLEncoder.encode(trimmed, "UTF-8")}"
            }
        }

        private fun parseConsoleItem(o: JsonObject): ConsoleLogItem? {
            val id = o["id"]?.jsonPrimitive?.intOrNull ?: return null
            return ConsoleLogItem(
                id = id,
                timestamp = o["timestamp"]?.jsonPrimitive?.content.orEmpty(),
                level = o["level"]?.jsonPrimitive?.content ?: "log",
                message = o["message"]?.jsonPrimitive?.content.orEmpty(),
                source = o["source"]?.jsonPrimitive?.content,
            )
        }

        private fun parseNetworkItem(o: JsonObject): NetworkLogItem? {
            val id = o["id"]?.jsonPrimitive?.intOrNull ?: return null
            return NetworkLogItem(
                id = id,
                timestamp = o["timestamp"]?.jsonPrimitive?.content.orEmpty(),
                method = o["method"]?.jsonPrimitive?.content ?: "GET",
                url = o["url"]?.jsonPrimitive?.content.orEmpty(),
                status = o["status"]?.jsonPrimitive?.intOrNull ?: 0,
                ok = o["ok"]?.jsonPrimitive?.booleanOrNull ?: false,
                durationMs = o["durationMs"]?.jsonPrimitive?.longOrNull ?: 0L,
                responsePreview = o["responsePreview"]?.jsonPrimitive?.content.orEmpty(),
                error = o["error"]?.jsonPrimitive?.content,
            )
        }
    }
}
