package dev.devdeck.android.data

import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File
import java.security.MessageDigest
import java.util.Base64

@Serializable
data class KnownHostRecord(
    val hostPort: String,
    val keyType: String,
    val sha256Fingerprint: String,
)

sealed class HostTrustResult {
    data object Trusted : HostTrustResult()
    data class NewHost(val fingerprint: String) : HostTrustResult()
    data class Mismatch(val expected: String, val actual: String) : HostTrustResult()
}

/**
 * Trust-On-First-Use (TOFU) SSH host-key pinning store.
 * Never silently accepts changed host keys.
 */
class KnownHostsStore(
    private val file: File? = null,
) {
    private val records = LinkedHashMap<String, KnownHostRecord>()
    private val json = Json { prettyPrint = true; ignoreUnknownKeys = true }

    init {
        loadFromDisk()
    }

    fun verify(host: String, port: Int, keyType: String, hostKeyBytes: ByteArray): HostTrustResult {
        val id = hostKeyId(host, port)
        val fingerprint = sha256Fingerprint(hostKeyBytes)
        val existing = records[id] ?: return HostTrustResult.NewHost(fingerprint)
        return if (existing.sha256Fingerprint == fingerprint && existing.keyType == keyType) {
            HostTrustResult.Trusted
        } else {
            HostTrustResult.Mismatch(expected = existing.sha256Fingerprint, actual = fingerprint)
        }
    }

    fun pin(host: String, port: Int, keyType: String, hostKeyBytes: ByteArray): String {
        val fingerprint = sha256Fingerprint(hostKeyBytes)
        pinFingerprint(host, port, keyType, fingerprint)
        return fingerprint
    }

    fun pinFingerprint(host: String, port: Int, keyType: String, fingerprint: String) {
        val id = hostKeyId(host, port)
        records[id] = KnownHostRecord(hostPort = id, keyType = keyType, sha256Fingerprint = fingerprint)
        saveToDisk()
    }

    fun allRecords(): List<KnownHostRecord> = records.values.toList()

    private fun loadFromDisk() {
        val target = file ?: return
        if (!target.exists()) return
        runCatching {
            val list = json.decodeFromString<List<KnownHostRecord>>(target.readText())
            records.clear()
            list.forEach { records[it.hostPort] = it }
        }
    }

    private fun saveToDisk() {
        val target = file ?: return
        target.parentFile?.mkdirs()
        target.writeText(json.encodeToString(records.values.toList()))
    }

    companion object {
        fun hostKeyId(host: String, port: Int): String = "${host.trim().lowercase()}:$port"

        fun sha256Fingerprint(keyBytes: ByteArray): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(keyBytes)
            val encoded = Base64.getEncoder().withoutPadding().encodeToString(digest)
            return "SHA256:$encoded"
        }
    }
}
