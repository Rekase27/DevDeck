package dev.devdeck.android

import dev.devdeck.android.data.HostTrustResult
import dev.devdeck.android.data.KnownHostsStore
import org.junit.Assert.assertTrue
import org.junit.Test

class KnownHostsStoreTest {

    @Test
    fun tofuFlowDetectsNewHostTrustedAndMismatch() {
        val store = KnownHostsStore(file = null)
        val keyA = "ssh-ed25519-key-material-A".toByteArray()
        val keyB = "ssh-ed25519-key-material-B".toByteArray()

        val first = store.verify("dev.example.com", 2222, "ssh-ed25519", keyA)
        assertTrue(first is HostTrustResult.NewHost)

        store.pin("dev.example.com", 2222, "ssh-ed25519", keyA)

        val second = store.verify("dev.example.com", 2222, "ssh-ed25519", keyA)
        assertTrue(second is HostTrustResult.Trusted)

        val changed = store.verify("dev.example.com", 2222, "ssh-ed25519", keyB)
        assertTrue(changed is HostTrustResult.Mismatch)
    }
}
