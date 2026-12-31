package dev.devdeck.android.services

import com.jcraft.jsch.ChannelShell
import com.jcraft.jsch.JSch
import com.jcraft.jsch.Session
import com.jcraft.jsch.UserInfo
import dev.devdeck.android.data.HostTrustResult
import dev.devdeck.android.data.KnownHostsStore
import dev.devdeck.android.model.SshAuthType
import dev.devdeck.android.model.SshProfile
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import java.io.OutputStream
import java.nio.charset.StandardCharsets

interface SshSessionListener {
    fun onOutput(bytes: ByteArray)
    fun onStatus(status: String)
    fun onClosed(reason: String)
}

class JschSessionHandle(
    private val session: Session,
    private val channel: ChannelShell,
    private val stdin: OutputStream,
    private val readerJob: Job,
) {
    fun write(text: String) {
        runCatching {
            stdin.write(text.toByteArray(StandardCharsets.UTF_8))
            stdin.flush()
        }
    }

    fun resize(cols: Int, rows: Int) {
        runCatching {
            channel.setPtySize(cols.coerceAtLeast(20), rows.coerceAtLeast(8), cols * 8, rows * 16)
        }
    }

    fun disconnect() {
        readerJob.cancel()
        runCatching { channel.disconnect() }
        runCatching { session.disconnect() }
    }
}

class JschSessionManager(
    private val knownHostsStore: KnownHostsStore,
) {
    suspend fun connect(
        profile: SshProfile,
        secret: String,
        passphrase: String?,
        scope: CoroutineScope,
        listener: SshSessionListener,
        onHostKeyVerification: suspend (
            host: String,
            port: Int,
            keyType: String,
            fingerprint: String,
            expectedFingerprint: String?,
            isMismatch: Boolean,
        ) -> Boolean,
    ): JschSessionHandle = withContext(Dispatchers.IO) {
        listener.onStatus("Connecting to ${profile.username}@${profile.host}:${profile.port}...")

        val jsch = JSch()
        if (profile.authType == SshAuthType.PRIVATE_KEY) {
            jsch.addIdentity(
                profile.id,
                secret.toByteArray(StandardCharsets.UTF_8),
                null,
                passphrase?.toByteArray(StandardCharsets.UTF_8),
            )
        }

        val session = jsch.getSession(profile.username, profile.host, profile.port)
        if (profile.authType == SshAuthType.PASSWORD) {
            session.setPassword(secret)
        }

        session.setConfig("StrictHostKeyChecking", "ask")
        session.setConfig("PreferredAuthentications", "publickey,keyboard-interactive,password")
        session.serverAliveInterval = 20_000
        session.serverAliveCountMax = 3

        session.userInfo = object : UserInfo {
            override fun getPassphrase(): String? = passphrase
            override fun getPassword(): String? = if (profile.authType == SshAuthType.PASSWORD) secret else null
            override fun promptPassword(message: String?): Boolean = profile.authType == SshAuthType.PASSWORD
            override fun promptPassphrase(message: String?): Boolean = !passphrase.isNullOrEmpty()
            override fun showMessage(message: String?) {
                if (!message.isNullOrBlank()) listener.onStatus(message)
            }

            override fun promptYesNo(message: String?): Boolean {
                val hostKey = session.hostKey ?: return false
                val keyBytes = hostKey.key.toByteArray(StandardCharsets.UTF_8)
                val decoded = runCatching {
                    java.util.Base64.getDecoder().decode(hostKey.key)
                }.getOrDefault(keyBytes)

                return when (val trust = knownHostsStore.verify(profile.host, profile.port, hostKey.type, decoded)) {
                    is HostTrustResult.Trusted -> true
                    is HostTrustResult.NewHost -> {
                        val approved = runBlocking {
                            onHostKeyVerification(
                                profile.host,
                                profile.port,
                                hostKey.type,
                                trust.fingerprint,
                                null,
                                false,
                            )
                        }
                        if (approved) {
                            knownHostsStore.pinFingerprint(profile.host, profile.port, hostKey.type, trust.fingerprint)
                        }
                        approved
                    }
                    is HostTrustResult.Mismatch -> {
                        val approved = runBlocking {
                            onHostKeyVerification(
                                profile.host,
                                profile.port,
                                hostKey.type,
                                trust.actual,
                                trust.expected,
                                true,
                            )
                        }
                        if (approved) {
                            knownHostsStore.pinFingerprint(profile.host, profile.port, hostKey.type, trust.actual)
                        }
                        approved
                    }
                }
            }
        }

        session.connect(15_000)
        val channel = session.openChannel("shell") as ChannelShell
        channel.setPty(true)
        channel.setPtyType("xterm-256color")
        val input = channel.inputStream
        val output = channel.outputStream
        channel.connect(10_000)

        listener.onStatus("Connected (${profile.host}:${profile.port})")

        val readerJob = scope.launch(Dispatchers.IO) {
            val buf = ByteArray(4096)
            try {
                while (isActive && !channel.isClosed) {
                    val read = input.read(buf)
                    if (read <= 0) break
                    listener.onOutput(buf.copyOf(read))
                }
            } catch (e: Exception) {
                listener.onClosed("Disconnected: ${e.message ?: "connection closed"}")
                return@launch
            }
            listener.onClosed("Session closed.")
        }

        JschSessionHandle(session, channel, output, readerJob)
    }
}
