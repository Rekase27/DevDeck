package dev.devdeck.android.data

import dev.devdeck.android.model.WorkspaceBackup
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

class WorkspaceRepository(
    private val storageFile: File,
) {
    fun load(): WorkspaceBackup {
        if (!storageFile.exists()) return WorkspaceBackup()
        return runCatching {
            decodeBackup(storageFile.readText())
        }.getOrDefault(WorkspaceBackup())
    }

    fun save(backup: WorkspaceBackup) {
        storageFile.parentFile?.mkdirs()
        storageFile.writeText(encodeBackup(backup))
    }

    companion object {
        private val json = Json {
            prettyPrint = true
            ignoreUnknownKeys = true
            encodeDefaults = true
        }

        fun encodeBackup(backup: WorkspaceBackup): String = json.encodeToString(backup)

        fun decodeBackup(raw: String): WorkspaceBackup = json.decodeFromString(raw)
    }
}
