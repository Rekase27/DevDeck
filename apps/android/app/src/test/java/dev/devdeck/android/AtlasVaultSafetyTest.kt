package dev.devdeck.android

import dev.devdeck.android.services.AtlasVaultClient
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class AtlasVaultSafetyTest {

    @Test
    fun acceptsValidMarkdownClipPaths() {
        assertEquals("DevDeck/My Clip.md", AtlasVaultClient.validateVaultPath("DevDeck/My Clip.md"))
        assertEquals("DevDeck/Sub/Note.md", AtlasVaultClient.validateVaultPath("DevDeck/Sub/Note.md"))
    }

    @Test
    fun rejectsAtlasInternalFolderAndPathTraversal() {
        val forbidden = listOf(
            ".atlas/config.md",
            ".ATLAS/canvas/board.md",
            "DevDeck/.atlas/note.md",
            ".trash/deleted.md",
            "../outside.md",
            "DevDeck/../secret.md",
            "/leading/slash.md",
            "DevDeck\\backslash.md",
            "DevDeck/no-extension.txt",
            "DevDeck/null\u0000byte.md",
            "",
        )
        for (path in forbidden) {
            assertThrows("Expected rejection for: $path", IllegalArgumentException::class.java) {
                AtlasVaultClient.validateVaultPath(path)
            }
        }
    }

    @Test
    fun parsesOwnerRepoFromShorthandOrGitHubUrl() {
        assertEquals("your-username" to "your-atlas-vault", AtlasVaultClient.parseOwnerRepo("your-username/your-atlas-vault"))
        assertEquals("your-username" to "your-atlas-vault", AtlasVaultClient.parseOwnerRepo("https://github.com/your-username/your-atlas-vault.git"))
    }
}
