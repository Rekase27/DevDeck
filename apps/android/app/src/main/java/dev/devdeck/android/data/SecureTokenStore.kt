package dev.devdeck.android.data

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

/**
 * Stores all credentials (GitHub tokens, SSH passwords/private keys, optional AI API keys)
 * exclusively in Android Keystore-backed EncryptedSharedPreferences.
 */
class SecureTokenStore(context: Context) {

    private val prefs: SharedPreferences by lazy {
        val masterKey = MasterKey.Builder(context.applicationContext)
            .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
            .build()

        EncryptedSharedPreferences.create(
            context.applicationContext,
            PREFS_NAME,
            masterKey,
            EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
        )
    }

    fun getGitHubToken(): String? = prefs.getString(KEY_GITHUB_TOKEN, null)?.takeIf { it.isNotBlank() }

    fun setGitHubToken(token: String?) {
        prefs.edit().apply {
            if (token.isNullOrBlank()) remove(KEY_GITHUB_TOKEN) else putString(KEY_GITHUB_TOKEN, token.trim())
        }.apply()
    }

    fun getOptionalAiApiKey(): String? = prefs.getString(KEY_AI_API_KEY, null)?.takeIf { it.isNotBlank() }

    fun setOptionalAiApiKey(apiKey: String?) {
        prefs.edit().apply {
            if (apiKey.isNullOrBlank()) remove(KEY_AI_API_KEY) else putString(KEY_AI_API_KEY, apiKey.trim())
        }.apply()
    }

    fun getSshSecret(profileId: String): String? =
        prefs.getString("$KEY_SSH_SECRET_PREFIX$profileId", null)?.takeIf { it.isNotBlank() }

    fun setSshSecret(profileId: String, secret: String?) {
        prefs.edit().apply {
            val key = "$KEY_SSH_SECRET_PREFIX$profileId"
            if (secret.isNullOrBlank()) remove(key) else putString(key, secret)
        }.apply()
    }

    fun getSshPassphrase(profileId: String): String? =
        prefs.getString("$KEY_SSH_PASSPHRASE_PREFIX$profileId", null)?.takeIf { it.isNotBlank() }

    fun setSshPassphrase(profileId: String, passphrase: String?) {
        prefs.edit().apply {
            val key = "$KEY_SSH_PASSPHRASE_PREFIX$profileId"
            if (passphrase.isNullOrBlank()) remove(key) else putString(key, passphrase)
        }.apply()
    }

    fun deleteSshSecrets(profileId: String) {
        prefs.edit()
            .remove("$KEY_SSH_SECRET_PREFIX$profileId")
            .remove("$KEY_SSH_PASSPHRASE_PREFIX$profileId")
            .apply()
    }

    companion object {
        private const val PREFS_NAME = "devdeck_secure_tokens"
        private const val KEY_GITHUB_TOKEN = "github_token"
        private const val KEY_AI_API_KEY = "optional_ai_api_key"
        private const val KEY_SSH_SECRET_PREFIX = "ssh_secret_"
        private const val KEY_SSH_PASSPHRASE_PREFIX = "ssh_passphrase_"
    }
}
