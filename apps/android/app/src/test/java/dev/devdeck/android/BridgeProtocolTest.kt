package dev.devdeck.android

import dev.devdeck.android.bridge.BridgeProtocol
import dev.devdeck.android.bridge.IncomingBridgeMessage
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BridgeProtocolTest {

    @Test
    fun buildsValidV1RequestEnvelope() {
        val (id, raw) = BridgeProtocol.buildRequest(
            command = "keyboard.dispatch",
            payload = buildJsonObject { put("shortcut", JsonPrimitive("cmd+p")) },
            id = "req-42",
        )
        assertEquals("req-42", id)
        assertTrue(raw.contains("\"kind\":\"request\""))
        assertTrue(raw.contains("\"version\":\"1.0.0\""))
        assertTrue(raw.contains("\"command\":\"keyboard.dispatch\""))
        assertTrue(raw.contains("\"shortcut\":\"cmd+p\""))
    }

    @Test
    fun parsesResponseAndEventEnvelopes() {
        val okMsg = BridgeProtocol.parseIncoming(
            """{"kind":"response","version":"1.0.0","id":"req-1","ok":true,"result":{"enabled":true}}""",
        ) as IncomingBridgeMessage.Response
        assertEquals("req-1", okMsg.id)
        assertTrue(okMsg.ok)

        val errMsg = BridgeProtocol.parseIncoming(
            """{"kind":"response","version":"1.0.0","id":"req-2","ok":false,"error":{"code":"SECURITY_ERROR","message":"Forbidden"}}""",
        ) as IncomingBridgeMessage.Response
        assertFalse(errMsg.ok)
        assertEquals("SECURITY_ERROR", errMsg.errorCode)

        val event = BridgeProtocol.parseIncoming(
            """{"kind":"event","version":"1.0.0","event":"bridge.ready","payload":{"version":"1.0.0"}}""",
        ) as IncomingBridgeMessage.Event
        assertEquals("bridge.ready", event.event)
    }
}
