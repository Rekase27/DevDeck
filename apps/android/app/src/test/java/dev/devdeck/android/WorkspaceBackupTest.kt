package dev.devdeck.android

import dev.devdeck.android.data.WorkspaceRepository
import dev.devdeck.android.model.AppSettings
import dev.devdeck.android.model.BookmarkItem
import dev.devdeck.android.model.SavedServer
import dev.devdeck.android.model.SshProfile
import dev.devdeck.android.model.WorkspaceBackup
import org.junit.Assert.assertEquals
import org.junit.Test

class WorkspaceBackupTest {

    @Test
    fun jsonBackupRoundTripPreservesNonSecretWorkspaceState() {
        val original = WorkspaceBackup(
            servers = listOf(SavedServer(id = "s1", name = "Home IDE", url = "https://devdeck-ide.tailnet.ts.net")),
            sshProfiles = listOf(SshProfile(id = "ssh1", name = "Dev Box", host = "100.64.0.1", port = 2222, username = "dev")),
            bookmarks = listOf(BookmarkItem(id = "b1", title = "Docs", url = "https://developer.android.com")),
            settings = AppSettings(
                atlasPwaUrl = "https://your-atlas-pwa.example.com",
                atlasVaultRepo = "your-username/your-atlas-vault",
                atlasClipFolder = "DevDeck",
                keepScreenAwake = true,
                biometricLockEnabled = true,
            ),
        )

        val encoded = WorkspaceRepository.encodeBackup(original)
        val decoded = WorkspaceRepository.decodeBackup(encoded)
        assertEquals(original, decoded)
    }
}
