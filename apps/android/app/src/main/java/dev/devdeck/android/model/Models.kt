package dev.devdeck.android.model

import kotlinx.serialization.Serializable
import java.util.UUID

@Serializable
enum class TabType {
    REMOTE_IDE,
    BROWSER,
    PRIVATE_BROWSER,
    SSH,
    ATLAS_PWA,
}

@Serializable
data class BrowserTab(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val url: String = "",
    val type: TabType,
    val sshProfileId: String? = null,
    val isPinned: Boolean = false,
)

@Serializable
data class SavedServer(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val url: String,
    val provider: String = "code-server",
)

@Serializable
enum class SshAuthType {
    PASSWORD,
    PRIVATE_KEY,
}

@Serializable
data class SshProfile(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val host: String,
    val port: Int = 22,
    val username: String,
    val authType: SshAuthType = SshAuthType.PRIVATE_KEY,
)

@Serializable
data class CodespaceInfo(
    val name: String,
    val displayName: String,
    val repository: String,
    val state: String,
    val webUrl: String,
)

@Serializable
data class BookmarkItem(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val url: String,
)

@Serializable
data class HistoryItem(
    val title: String,
    val url: String,
    val visitedAtIso: String,
)

@Serializable
data class AppSettings(
    val atlasPwaUrl: String = "",
    val atlasVaultRepo: String = "",
    val atlasVaultBranch: String = "main",
    val atlasClipFolder: String = "DevDeck",
    val keepScreenAwake: Boolean = true,
    val biometricLockEnabled: Boolean = false,
    val aiEndpointUrl: String = "",
    val aiModelName: String = "",
)

@Serializable
data class WorkspaceBackup(
    val version: Int = 1,
    val servers: List<SavedServer> = emptyList(),
    val sshProfiles: List<SshProfile> = emptyList(),
    val bookmarks: List<BookmarkItem> = emptyList(),
    val history: List<HistoryItem> = emptyList(),
    val settings: AppSettings = AppSettings(),
)

data class ConsoleLogItem(
    val id: Int,
    val timestamp: String,
    val level: String,
    val message: String,
    val source: String? = null,
)

data class NetworkLogItem(
    val id: Int,
    val timestamp: String,
    val method: String,
    val url: String,
    val status: Int,
    val ok: Boolean,
    val durationMs: Long,
    val responsePreview: String,
    val error: String? = null,
)

data class StorageItem(
    val key: String,
    val value: String,
)

data class InspectorState(
    val enabled: Boolean = false,
    val picking: Boolean = false,
    val selectedSelector: String? = null,
    val selectedTag: String? = null,
    val computedStyles: Map<String, String> = emptyMap(),
    val domSummary: String = "",
    val consoleLogs: List<ConsoleLogItem> = emptyList(),
    val networkLogs: List<NetworkLogItem> = emptyList(),
    val localStorage: List<StorageItem> = emptyList(),
    val sessionStorage: List<StorageItem> = emptyList(),
    val cookies: List<StorageItem> = emptyList(),
    val lastReplOutput: String? = null,
    val lastAgentBundle: String? = null,
)

data class HostKeyPrompt(
    val host: String,
    val port: Int,
    val keyType: String,
    val fingerprint: String,
    val expectedFingerprint: String? = null,
    val isMismatch: Boolean = false,
    val onDecision: (Boolean) -> Unit,
)

enum class SideDrawerMode {
    NONE,
    INSPECTOR,
    AI,
    ATLAS,
}
