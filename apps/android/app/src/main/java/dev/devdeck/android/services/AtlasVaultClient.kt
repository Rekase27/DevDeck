package dev.devdeck.android.services

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException
import java.net.URLEncoder
import java.nio.charset.StandardCharsets
import java.util.Base64

@Serializable
data class VaultNoteSummary(
    val path: String,
    val title: String,
    val sha: String,
)

@Serializable
private data class GitTreeResponse(
    val tree: List<GitTreeEntry> = emptyList(),
)

@Serializable
private data class GitTreeEntry(
    val path: String = "",
    val type: String = "",
    val sha: String = "",
)

@Serializable
private data class ContentsGetResponse(
    val content: String = "",
    val sha: String = "",
)

@Serializable
private data class ContentsPutBody(
    val message: String,
    val content: String,
    val branch: String,
    val sha: String? = null,
)

/**
 * Strictly additive-only GitHub Vault connector for ATLAS.
 * - Never exposes delete or rename methods.
 * - Rejects any path containing "..", backslashes, leading "/", control chars, or ".atlas" segments.
 */
class AtlasVaultClient(
    private val http: OkHttpClient = OkHttpClient(),
) {
    private val json = Json { ignoreUnknownKeys = true; encodeDefaults = false }
    private val jsonMedia = "application/json; charset=utf-8".toMediaType()

    private fun apiRequest(url: String, token: String): Request.Builder =
        Request.Builder()
            .url(url)
            .header("Accept", "application/vnd.github+json")
            .header("Authorization", "Bearer $token")
            .header("X-GitHub-Api-Version", "2022-11-28")

    suspend fun searchNotes(
        ownerRepo: String,
        branch: String,
        token: String,
        query: String,
    ): List<VaultNoteSummary> = withContext(Dispatchers.IO) {
        val (owner, repo) = parseOwnerRepo(ownerRepo)
        val url = "https://api.github.com/repos/$owner/$repo/git/trees/$branch?recursive=1"
        val req = apiRequest(url, token).get().build()

        http.newCall(req).execute().use { res ->
            val body = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw IOException("Failed to read vault tree (${res.code})")
            val entries = json.decodeFromString<GitTreeResponse>(body).tree
            val needle = query.trim().lowercase()
            entries
                .asSequence()
                .filter { it.type == "blob" && it.path.endsWith(".md", ignoreCase = true) }
                .filter { !it.path.startsWith(".atlas/", ignoreCase = true) && !it.path.startsWith(".trash/", ignoreCase = true) }
                .filter { needle.isEmpty() || it.path.lowercase().contains(needle) }
                .take(80)
                .map { entry ->
                    val name = entry.path.substringAfterLast('/').removeSuffix(".md")
                    VaultNoteSummary(path = entry.path, title = name, sha = entry.sha)
                }
                .toList()
        }
    }

    suspend fun readNote(
        ownerRepo: String,
        branch: String,
        token: String,
        path: String,
    ): String = withContext(Dispatchers.IO) {
        val safePath = validateVaultPath(path)
        val (owner, repo) = parseOwnerRepo(ownerRepo)
        val encodedPath = encodePathSegments(safePath)
        val url = "https://api.github.com/repos/$owner/$repo/contents/$encodedPath?ref=$branch"
        val req = apiRequest(url, token).get().build()

        http.newCall(req).execute().use { res ->
            val body = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw IOException("Failed to read note (${res.code})")
            val dto = json.decodeFromString<ContentsGetResponse>(body)
            val cleaned = dto.content.replace("\n", "").replace("\r", "")
            String(Base64.getDecoder().decode(cleaned), StandardCharsets.UTF_8)
        }
    }

    /**
     * Additive-only note write. If the exact file already exists, writes a timestamped copy
     * instead of overwriting existing notes.
     */
    suspend fun clipNote(
        ownerRepo: String,
        branch: String,
        token: String,
        relativePath: String,
        markdown: String,
        commitMessage: String = "Clip note from DevDeck",
    ): String = withContext(Dispatchers.IO) {
        val safePath = validateVaultPath(relativePath)
        val (owner, repo) = parseOwnerRepo(ownerRepo)
        val encodedPath = encodePathSegments(safePath)
        val url = "https://api.github.com/repos/$owner/$repo/contents/$encodedPath"

        // Check if file exists so we never overwrite an existing note silently.
        val checkReq = apiRequest("$url?ref=$branch", token).get().build()
        val finalPath = http.newCall(checkReq).execute().use { res ->
            if (res.isSuccessful) {
                val stem = safePath.removeSuffix(".md")
                val suffix = System.currentTimeMillis() / 1000
                validateVaultPath("$stem ($suffix).md")
            } else {
                safePath
            }
        }

        val finalUrl = "https://api.github.com/repos/$owner/$repo/contents/${encodePathSegments(finalPath)}"
        val payload = ContentsPutBody(
            message = commitMessage,
            content = Base64.getEncoder().encodeToString(markdown.toByteArray(StandardCharsets.UTF_8)),
            branch = branch,
        )
        val putReq = apiRequest(finalUrl, token)
            .put(json.encodeToString(payload).toRequestBody(jsonMedia))
            .build()

        http.newCall(putReq).execute().use { res ->
            if (!res.isSuccessful) {
                throw IOException("Failed to clip note to ATLAS (${res.code})")
            }
        }
        finalPath
    }

    companion object {
        fun parseOwnerRepo(input: String): Pair<String, String> {
            val cleaned = input.trim()
                .removePrefix("https://github.com/")
                .removePrefix("http://github.com/")
                .removeSuffix(".git")
                .trim('/')
            val parts = cleaned.split('/')
            require(parts.size == 2 && parts[0].isNotBlank() && parts[1].isNotBlank()) {
                "Vault repository must be in owner/repo format."
            }
            return parts[0] to parts[1]
        }

        /**
         * Enforces DevDeck's additive-only vault safety rules:
         * - No leading "/", backslashes, "..", control characters, empty segments, or ".atlas" segments.
         * - Must end with ".md".
         */
        fun validateVaultPath(rawPath: String): String {
            val trimmed = rawPath.trim()
            require(trimmed.isNotEmpty()) { "Vault path cannot be empty." }
            require(!trimmed.startsWith("/")) { "Vault path must be relative (no leading '/')." }
            require(!trimmed.contains("\\")) { "Vault path cannot contain backslashes." }
            require(!trimmed.contains("..")) { "Vault path cannot contain '..' traversal." }
            require(trimmed.none { it.code < 0x20 || it.code == 0x7F }) {
                "Vault path contains invalid control characters."
            }

            val segments = trimmed.split('/')
            for (seg in segments) {
                require(seg.isNotEmpty() && seg != "." && seg != "..") {
                    "Vault path contains invalid segment: '$seg'"
                }
                require(!seg.equals(".atlas", ignoreCase = true) && !seg.equals(".trash", ignoreCase = true)) {
                    "Writes to reserved folder '$seg' are forbidden."
                }
            }
            require(trimmed.endsWith(".md", ignoreCase = true)) {
                "Vault notes must end with .md."
            }
            return segments.joinToString("/")
        }

        private fun encodePathSegments(path: String): String =
            path.split('/').joinToString("/") { segment ->
                URLEncoder.encode(segment, StandardCharsets.UTF_8.name()).replace("+", "%20")
            }
    }
}
