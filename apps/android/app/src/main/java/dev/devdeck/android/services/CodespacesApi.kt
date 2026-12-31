package dev.devdeck.android.services

import dev.devdeck.android.model.CodespaceInfo
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException

@Serializable
private data class CodespacesListEnvelope(
    val codespaces: List<CodespaceDto> = emptyList(),
)

@Serializable
private data class CodespaceDto(
    val name: String,
    @SerialName("display_name") val displayName: String? = null,
    val state: String = "Unknown",
    @SerialName("web_url") val webUrl: String = "",
    val repository: RepoDto? = null,
) {
    fun toModel(): CodespaceInfo = CodespaceInfo(
        name = name,
        displayName = displayName?.takeIf { it.isNotBlank() } ?: name,
        repository = repository?.fullName ?: "unknown",
        state = state,
        webUrl = webUrl,
    )
}

@Serializable
private data class RepoDto(
    @SerialName("full_name") val fullName: String = "",
)

class CodespacesApi(
    private val http: OkHttpClient = OkHttpClient(),
) {
    private val json = Json { ignoreUnknownKeys = true }
    private val jsonMedia = "application/json; charset=utf-8".toMediaType()

    private fun baseRequest(url: String, token: String): Request.Builder =
        Request.Builder()
            .url(url)
            .header("Accept", "application/vnd.github+json")
            .header("Authorization", "Bearer $token")
            .header("X-GitHub-Api-Version", "2022-11-28")

    suspend fun listCodespaces(token: String): List<CodespaceInfo> = withContext(Dispatchers.IO) {
        val req = baseRequest("https://api.github.com/user/codespaces", token).get().build()
        http.newCall(req).execute().use { res ->
            val body = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw IOException("Failed to list Codespaces (${res.code})")
            json.decodeFromString<CodespacesListEnvelope>(body).codespaces.map { it.toModel() }
        }
    }

    suspend fun startCodespace(token: String, name: String): CodespaceInfo = withContext(Dispatchers.IO) {
        val req = baseRequest("https://api.github.com/user/codespaces/$name/start", token)
            .post("{}".toRequestBody(jsonMedia))
            .build()
        http.newCall(req).execute().use { res ->
            val body = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw IOException("Failed to start Codespace (${res.code})")
            json.decodeFromString<CodespaceDto>(body).toModel()
        }
    }

    suspend fun stopCodespace(token: String, name: String): CodespaceInfo = withContext(Dispatchers.IO) {
        val req = baseRequest("https://api.github.com/user/codespaces/$name/stop", token)
            .post("{}".toRequestBody(jsonMedia))
            .build()
        http.newCall(req).execute().use { res ->
            val body = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw IOException("Failed to stop Codespace (${res.code})")
            json.decodeFromString<CodespaceDto>(body).toModel()
        }
    }

    suspend fun deleteCodespace(token: String, name: String) = withContext(Dispatchers.IO) {
        val req = baseRequest("https://api.github.com/user/codespaces/$name", token)
            .delete()
            .build()
        http.newCall(req).execute().use { res ->
            if (!res.isSuccessful) throw IOException("Failed to delete Codespace (${res.code})")
        }
    }
}
