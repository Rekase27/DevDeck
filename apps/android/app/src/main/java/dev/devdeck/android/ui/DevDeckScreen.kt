package dev.devdeck.android.ui

import android.view.ViewGroup
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Book
import androidx.compose.material.icons.filled.BugReport
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Fullscreen
import androidx.compose.material.icons.filled.FullscreenExit
import androidx.compose.material.icons.filled.Keyboard
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Terminal
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.VerticalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import dev.devdeck.android.model.SideDrawerMode
import dev.devdeck.android.model.TabType
import dev.devdeck.android.ui.components.AIDrawerPanel
import dev.devdeck.android.ui.components.AtlasDrawerPanel
import dev.devdeck.android.ui.components.OmnibarDialog
import dev.devdeck.android.ui.components.SettingsDialog
import dev.devdeck.android.ui.components.SshTerminalView
import dev.devdeck.android.ui.components.TouchCodingBar
import dev.devdeck.android.ui.components.WebInspectorPanel
import dev.devdeck.android.ui.components.WorkspacesDialog
import dev.devdeck.android.ui.theme.DevDeckColors

@Composable
fun DevDeckScreen(
    viewModel: DevDeckViewModel,
    onRequestBiometricUnlock: () -> Unit,
) {
    val state by viewModel.uiState.collectAsState()
    val context = LocalContext.current
    val isTablet = LocalConfiguration.current.screenWidthDp >= 600

    if (state.isLocked) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(DevDeckColors.Bg),
            contentAlignment = Alignment.Center,
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Icon(Icons.Default.Lock, contentDescription = null, tint = DevDeckColors.Sky)
                Text("DevDeck is Locked", color = DevDeckColors.TextPrimary, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                Button(onClick = onRequestBiometricUnlock) { Text("Unlock with Biometrics") }
            }
        }
        return
    }

    Row(
        modifier = Modifier
            .fillMaxSize()
            .background(DevDeckColors.Bg),
    ) {
        // Adaptive Tablet Navigation Rail (hidden in Fullscreen IDE mode)
        if (isTablet && !state.fullscreenIde) {
            NavigationRail(containerColor = DevDeckColors.Surface) {
                NavigationRailItem(
                    selected = state.showWorkspaces,
                    onClick = { viewModel.setShowWorkspaces(true) },
                    icon = { Icon(Icons.Default.Terminal, contentDescription = "Workspaces") },
                    label = { Text("IDEs", fontSize = 10.sp) },
                )
                NavigationRailItem(
                    selected = state.sideDrawer == SideDrawerMode.INSPECTOR,
                    onClick = { viewModel.toggleSideDrawer(SideDrawerMode.INSPECTOR) },
                    icon = { Icon(Icons.Default.BugReport, contentDescription = "Inspector") },
                    label = { Text("Inspect", fontSize = 10.sp) },
                )
                NavigationRailItem(
                    selected = state.sideDrawer == SideDrawerMode.AI,
                    onClick = { viewModel.toggleSideDrawer(SideDrawerMode.AI) },
                    icon = { Icon(Icons.Default.AutoAwesome, contentDescription = "AI Drawer") },
                    label = { Text("AI", fontSize = 10.sp) },
                )
                NavigationRailItem(
                    selected = state.sideDrawer == SideDrawerMode.ATLAS,
                    onClick = { viewModel.toggleSideDrawer(SideDrawerMode.ATLAS) },
                    icon = { Icon(Icons.Default.Book, contentDescription = "ATLAS") },
                    label = { Text("ATLAS", fontSize = 10.sp) },
                )
                Spacer(Modifier.weight(1f))
                NavigationRailItem(
                    selected = state.showSettings,
                    onClick = { viewModel.setShowSettings(true) },
                    icon = { Icon(Icons.Default.Settings, contentDescription = "Settings") },
                    label = { Text("Settings", fontSize = 10.sp) },
                )
            }
            VerticalDivider(color = DevDeckColors.Border)
        }

        Column(modifier = Modifier.weight(1f).fillMaxHeight()) {
            // Top Chrome Bar (collapsed to floating exit button in Fullscreen IDE mode)
            if (!state.fullscreenIde) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(DevDeckColors.Surface)
                        .padding(horizontal = 8.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    if (!isTablet) {
                        IconButton(onClick = { viewModel.setShowWorkspaces(true) }) {
                            Icon(Icons.Default.Terminal, contentDescription = "Workspaces", tint = DevDeckColors.Violet)
                        }
                    }
                    Surface(
                        onClick = { viewModel.setShowOmnibar(true) },
                        color = DevDeckColors.Bg,
                        shape = RoundedCornerShape(8.dp),
                        modifier = Modifier.weight(1f),
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(Icons.Default.Search, contentDescription = null, tint = DevDeckColors.TextMuted)
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = state.activeTab?.url?.ifBlank { state.activeTab?.title ?: "Ctrl+L Omnibar" } ?: "Ctrl+L Omnibar",
                                color = DevDeckColors.TextPrimary,
                                fontSize = 13.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }
                    IconButton(onClick = { state.activeTab?.id?.let { viewModel.webViewPool.reload(it) } }) {
                        Icon(Icons.Default.Refresh, contentDescription = "Reload", tint = DevDeckColors.TextMuted)
                    }
                    IconButton(onClick = { viewModel.toggleTouchBar() }) {
                        Icon(Icons.Default.Keyboard, contentDescription = "Touch Keys", tint = if (state.showTouchBar) DevDeckColors.Sky else DevDeckColors.TextMuted)
                    }
                    if (!isTablet) {
                        IconButton(onClick = { viewModel.toggleSideDrawer(SideDrawerMode.INSPECTOR) }) {
                            Icon(Icons.Default.BugReport, contentDescription = "Inspector", tint = DevDeckColors.Amber)
                        }
                        IconButton(onClick = { viewModel.toggleSideDrawer(SideDrawerMode.AI) }) {
                            Icon(Icons.Default.AutoAwesome, contentDescription = "AI", tint = DevDeckColors.Rose)
                        }
                        IconButton(onClick = { viewModel.toggleSideDrawer(SideDrawerMode.ATLAS) }) {
                            Icon(Icons.Default.Book, contentDescription = "ATLAS", tint = DevDeckColors.Teal)
                        }
                        IconButton(onClick = { viewModel.setShowSettings(true) }) {
                            Icon(Icons.Default.Settings, contentDescription = "Settings", tint = DevDeckColors.TextMuted)
                        }
                    }
                    IconButton(onClick = { viewModel.toggleFullscreen() }) {
                        Icon(Icons.Default.Fullscreen, contentDescription = "Fullscreen IDE", tint = DevDeckColors.Sky)
                    }
                }

                // Tab Strip
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(DevDeckColors.Bg)
                        .horizontalScroll(rememberScrollState())
                        .padding(horizontal = 8.dp, vertical = 4.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    state.tabs.forEach { tab ->
                        val active = tab.id == state.activeTab?.id
                        val accent = when (tab.type) {
                            TabType.REMOTE_IDE -> DevDeckColors.Violet
                            TabType.SSH -> DevDeckColors.Emerald
                            TabType.ATLAS_PWA -> DevDeckColors.Teal
                            TabType.PRIVATE_BROWSER -> DevDeckColors.Amber
                            TabType.BROWSER -> DevDeckColors.Sky
                        }
                        Surface(
                            color = if (active) DevDeckColors.SurfaceElevated else DevDeckColors.Surface,
                            shape = RoundedCornerShape(8.dp),
                            modifier = Modifier.clickable { viewModel.selectTab(tab.id) },
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Text(
                                    text = tab.title.take(22),
                                    color = if (active) accent else DevDeckColors.TextMuted,
                                    fontSize = 12.sp,
                                    fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                                )
                                if (!tab.isPinned) {
                                    Icon(
                                        imageVector = Icons.Default.Close,
                                        contentDescription = "Close Tab",
                                        tint = DevDeckColors.TextMuted,
                                        modifier = Modifier.clickable { viewModel.closeTab(tab.id) },
                                    )
                                }
                            }
                        }
                    }
                    IconButton(onClick = { viewModel.openTab("New Tab", "https://github.com", TabType.BROWSER) }) {
                        Icon(Icons.Default.Add, contentDescription = "New Tab", tint = DevDeckColors.Sky)
                    }
                }
            }

            // Status Banner
            state.statusBanner?.let { banner ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(DevDeckColors.SurfaceElevated)
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(banner, color = DevDeckColors.Sky, fontSize = 12.sp, modifier = Modifier.weight(1f))
                    TextButton(onClick = { viewModel.setStatus(null) }) { Text("Dismiss", fontSize = 11.sp) }
                }
            }

            // Main Workspace + Optional Split Side Drawer
            Row(modifier = Modifier.weight(1f).fillMaxWidth()) {
                Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                    val activeTab = state.activeTab
                    if (activeTab == null) {
                        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                            Button(onClick = { viewModel.setShowWorkspaces(true) }) { Text("Open a Remote IDE or Browser Tab") }
                        }
                    } else if (activeTab.type == TabType.SSH && activeTab.sshProfileId != null) {
                        SshTerminalView(
                            tabId = activeTab.id,
                            profileId = activeTab.sshProfileId,
                            onConnect = viewModel::connectSshTab,
                            onSendInput = viewModel::sendSshInput,
                            onResize = viewModel::resizeSsh,
                        )
                    } else {
                        AndroidView(
                            modifier = Modifier.fillMaxSize(),
                            factory = {
                                val wv = viewModel.webViewPool.getOrCreate(activeTab.id, activeTab.type, activeTab.url)
                                (wv.parent as? ViewGroup)?.removeView(wv)
                                wv
                            },
                            update = { container ->
                                val desired = viewModel.webViewPool.getOrCreate(activeTab.id, activeTab.type, activeTab.url)
                                if (container != desired) {
                                    (desired.parent as? ViewGroup)?.removeView(desired)
                                }
                            },
                        )
                    }

                    if (state.fullscreenIde) {
                        Surface(
                            onClick = { viewModel.toggleFullscreen() },
                            color = DevDeckColors.Surface.copy(alpha = 0.85f),
                            shape = RoundedCornerShape(16.dp),
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .padding(8.dp),
                        ) {
                            Icon(
                                Icons.Default.FullscreenExit,
                                contentDescription = "Exit Fullscreen",
                                tint = DevDeckColors.Sky,
                                modifier = Modifier.padding(6.dp),
                            )
                        }
                    }
                }

                // Side Drawer on Tablet (or overlay panel on Phone)
                if (state.sideDrawer != SideDrawerMode.NONE) {
                    VerticalDivider(color = DevDeckColors.Border)
                    val drawerModifier = if (isTablet) Modifier.width(380.dp).fillMaxHeight() else Modifier.fillMaxSize()
                    when (state.sideDrawer) {
                        SideDrawerMode.INSPECTOR -> WebInspectorPanel(
                            state = state.inspector,
                            onRefresh = viewModel::refreshInspectorData,
                            onTogglePicker = viewModel::toggleElementPicker,
                            onApplyStyle = viewModel::applyLiveStyle,
                            onRevertStyles = viewModel::revertAllLiveStyles,
                            onEvalConsole = viewModel::evalConsole,
                            onCopyForAgent = { viewModel.copyForAgent(openAiDrawer = false) },
                            onSendToAiDrawer = { viewModel.copyForAgent(openAiDrawer = true) },
                            onClipToAtlas = { viewModel.clipActivePageToAtlas() },
                            onClose = { viewModel.toggleSideDrawer(SideDrawerMode.NONE) },
                            modifier = drawerModifier,
                        )
                        SideDrawerMode.AI -> AIDrawerPanel(
                            provider = state.aiProvider,
                            optionalResponse = state.aiOptionalResponse,
                            optionalLoading = state.aiLoading,
                            lastAgentBundle = state.inspector.lastAgentBundle,
                            onSelectProvider = viewModel::setAiProvider,
                            onBundleContext = { viewModel.copyForAgent(openAiDrawer = true) },
                            onShareExternally = { text -> viewModel.shareContextExternally(context, text) },
                            onRunOptionalPrompt = viewModel::runOptionalAiPrompt,
                            onClose = { viewModel.toggleSideDrawer(SideDrawerMode.NONE) },
                            modifier = drawerModifier,
                        )
                        SideDrawerMode.ATLAS -> AtlasDrawerPanel(
                            vaultRepo = state.settings.atlasVaultRepo,
                            clipFolder = state.settings.atlasClipFolder,
                            notes = state.atlasNotes,
                            selectedNotePath = state.atlasSelectedNotePath,
                            selectedNoteContent = state.atlasSelectedNoteContent,
                            loading = state.atlasLoading,
                            onSearch = viewModel::searchAtlasNotes,
                            onOpenNote = viewModel::openAtlasNote,
                            onClipActivePage = viewModel::clipActivePageToAtlas,
                            onOpenAtlasPwa = viewModel::openOrFocusAtlasPwa,
                            onClose = { viewModel.toggleSideDrawer(SideDrawerMode.NONE) },
                            modifier = drawerModifier,
                        )
                        SideDrawerMode.NONE -> Unit
                    }
                }
            }

            // Touch Coding Bar
            if (state.showTouchBar && (state.activeTab?.type == TabType.REMOTE_IDE || state.activeTab?.type == TabType.SSH)) {
                TouchCodingBar(onKeyPressed = viewModel::sendTouchKey)
            }
        }
    }

    // Dialogs
    if (state.showOmnibar) {
        OmnibarDialog(
            initialUrl = state.activeTab?.url.orEmpty(),
            tabs = state.tabs,
            servers = state.servers,
            bookmarks = state.bookmarks,
            onNavigate = viewModel::navigateActiveTab,
            onOpenNewTab = { title, url, type -> viewModel.openTab(title, url, type) },
            onSelectTab = viewModel::selectTab,
            onDismiss = { viewModel.setShowOmnibar(false) },
        )
    }

    if (state.showWorkspaces) {
        WorkspacesDialog(
            githubUser = state.githubUser,
            codespaces = state.codespaces,
            servers = state.servers,
            sshProfiles = state.sshProfiles,
            onRefreshCodespaces = viewModel::refreshGitHubState,
            onStartCodespace = viewModel::startCodespace,
            onStopCodespace = viewModel::stopCodespace,
            onOpenTab = viewModel::openTab,
            onAddServer = viewModel::addCustomServer,
            onDeleteServer = viewModel::deleteCustomServer,
            onAddSsh = viewModel::addSshProfile,
            onDeleteSsh = viewModel::deleteSshProfile,
            onDismiss = { viewModel.setShowWorkspaces(false) },
        )
    }

    if (state.showSettings) {
        SettingsDialog(
            settings = state.settings,
            hasGitHubToken = state.hasGitHubToken,
            onSaveGitHubToken = viewModel::saveGitHubToken,
            onSaveSettings = viewModel::updateSettings,
            onExportBackup = { viewModel.exportBackupJson() },
            onImportBackup = viewModel::importBackupJson,
            onDismiss = { viewModel.setShowSettings(false) },
        )
    }

    // Reader View Dialog
    state.readerMarkdown?.let { md ->
        AlertDialog(
            onDismissRequest = viewModel::closeReaderView,
            title = { Text("Reader View", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold) },
            text = {
                Text(
                    text = md,
                    color = DevDeckColors.TextPrimary,
                    fontSize = 13.sp,
                    modifier = Modifier.verticalScroll(rememberScrollState()),
                )
            },
            confirmButton = { TextButton(onClick = viewModel::closeReaderView) { Text("Close") } },
        )
    }

    // SSH TOFU Host Key Verification Prompt (New Host or Mismatch Alert)
    state.hostKeyPrompt?.let { prompt ->
        AlertDialog(
            onDismissRequest = { prompt.onDecision(false) },
            title = {
                Text(
                    text = if (prompt.isMismatch) "WARNING: SSH Host Key Changed!" else "Trust SSH Host Key?",
                    color = if (prompt.isMismatch) DevDeckColors.Rose else DevDeckColors.Amber,
                    fontWeight = FontWeight.Bold,
                )
            },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("Host: ${prompt.host}:${prompt.port} (${prompt.keyType})", fontSize = 13.sp)
                    if (prompt.isMismatch && prompt.expectedFingerprint != null) {
                        Text("Previously pinned:\n${prompt.expectedFingerprint}", color = DevDeckColors.TextMuted, fontSize = 11.sp)
                        Text("Received now:\n${prompt.fingerprint}", color = DevDeckColors.Rose, fontSize = 11.sp)
                        Text("Only trust if you intentionally reinstalled or rotated this server's SSH host key.", color = DevDeckColors.Rose, fontSize = 12.sp)
                    } else {
                        Text("SHA-256 Fingerprint:\n${prompt.fingerprint}", color = DevDeckColors.Sky, fontSize = 11.sp)
                    }
                }
            },
            confirmButton = {
                Button(
                    onClick = { prompt.onDecision(true) },
                    colors = ButtonDefaults.buttonColors(containerColor = if (prompt.isMismatch) DevDeckColors.Rose else DevDeckColors.Emerald),
                ) {
                    Text(if (prompt.isMismatch) "Trust New Key" else "Trust & Pin", color = DevDeckColors.Bg)
                }
            },
            dismissButton = {
                TextButton(onClick = { prompt.onDecision(false) }) { Text("Reject") }
            },
        )
    }
}
