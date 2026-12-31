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
import java.util.concurrent.TimeUnit

@Serializable
private data class ChatCompletionRequest(
    val model: String,
    val messages: List<ChatMessageDto>,
)

@Serializable
private data class ChatMessageDto(
    val role: String,
    val content: String,
)

@Serializable
private data class ChatCompletionResponse(
    val choices: List<ChatChoiceDto> = emptyList(),
)

@Serializable
private data class ChatChoiceDto(
    val message: ChatMessageDto? = null,
)

/**
 * Opt-in OpenAI-compatible / Ollama over Tailscale client.
 * DevDeck's primary AI flow uses Claude Pro / ChatGPT Plus web sessions with zero API keys.
 */
class OptionalAIClient(
    private val http: OkHttpClient = OkHttpClient.Builder()
        .readTimeout(60, TimeUnit.SECONDS)
        .build(),
) {
    private val json = Json { ignoreUnknownKeys = true }
    private val jsonMedia = "application/json; charset=utf-8".toMediaType()

    suspend fun complete(
        endpointBaseUrl: String,
        model: String,
        apiKey: String?,
        prompt: String,
    ): String = withContext(Dispatchers.IO) {
        val base = endpointBaseUrl.trim().trimEnd('/')
        require(base.startsWith("http://") || base.startsWith("https://")) {
            "AI endpoint URL must start with http:// or https://"
        }
        val url = if (base.endsWith("/chat/completions")) base else "$base/chat/completions"

        val body = ChatCompletionRequest(
            model = model.ifBlank { "llama3.2" },
            messages = listOf(
                ChatMessageDto("system", "You are a concise developer assistant inside DevDeck."),
                ChatMessageDto("user", prompt),
            ),
        )

        val builder = Request.Builder()
            .url(url)
            .post(json.encodeToString(body).toRequestBody(jsonMedia))
        if (!apiKey.isNullOrBlank()) {
            builder.header("Authorization", "Bearer $apiKey")
        }

        http.newCall(builder.build()).execute().use { res ->
            val raw = res.body?.string().orEmpty()
            if (!res.isSuccessful) throw IOException("AI endpoint error (${res.code}): ${raw.take(200)}")
            val parsed = json.decodeFromString<ChatCompletionResponse>(raw)
            parsed.choices.firstOrNull()?.message?.content?.trim().orEmpty()
        }
    }
}
