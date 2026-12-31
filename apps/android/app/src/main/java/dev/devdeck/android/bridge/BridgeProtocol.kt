package dev.devdeck.android.bridge

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.util.UUID

sealed class IncomingBridgeMessage {
    data class Response(
        val id: String,
        val ok: Boolean,
        val result: JsonObject?,
        val errorCode: String?,
        val errorMessage: String?,
    ) : IncomingBridgeMessage()

    data class Event(
        val event: String,
        val payload: JsonObject,
    ) : IncomingBridgeMessage()
}

/**
 * Encodes and decodes JSON envelopes conforming strictly to docs/BRIDGE_CONTRACT.md v1.0.0.
 */
object BridgeProtocol {
    const val VERSION = "1.0.0"

    private val json = Json { ignoreUnknownKeys = true }

    fun buildRequest(
        command: String,
        payload: JsonObject = buildJsonObject {},
        id: String = "req-${UUID.randomUUID()}",
    ): Pair<String, String> {
        val envelope = buildJsonObject {
            put("kind", JsonPrimitive("request"))
            put("version", JsonPrimitive(VERSION))
            put("id", JsonPrimitive(id))
            put("command", JsonPrimitive(command))
            put("payload", payload)
        }
        return id to envelope.toString()
    }

    fun parseIncoming(rawJson: String): IncomingBridgeMessage? {
        return runCatching {
            val obj = json.parseToJsonElement(rawJson).jsonObject
            when (obj["kind"]?.jsonPrimitive?.content) {
                "response" -> {
                    val id = obj["id"]?.jsonPrimitive?.content ?: return null
                    val ok = obj["ok"]?.jsonPrimitive?.booleanOrNull ?: false
                    val resultObj = obj["result"] as? JsonObject
                    val errorObj = obj["error"] as? JsonObject
                    IncomingBridgeMessage.Response(
                        id = id,
                        ok = ok,
                        result = resultObj,
                        errorCode = errorObj?.get("code")?.jsonPrimitive?.content,
                        errorMessage = errorObj?.get("message")?.jsonPrimitive?.content,
                    )
                }
                "event" -> {
                    val eventName = obj["event"]?.jsonPrimitive?.content ?: return null
                    val payload = obj["payload"] as? JsonObject ?: buildJsonObject {}
                    IncomingBridgeMessage.Event(event = eventName, payload = payload)
                }
                else -> null
            }
        }.getOrNull()
    }
}
