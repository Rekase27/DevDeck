package dev.devdeck.android.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.devdeck.android.model.AppSettings
import dev.devdeck.android.ui.theme.DevDeckColors

@Composable
fun SettingsDialog(
    settings: AppSettings,
    hasGitHubToken: Boolean,
    onSaveGitHubToken: (String) -> Unit,
    onSaveSettings: (AppSettings, optionalAiApiKey: String?) -> Unit,
    onExportBackup: () -> Unit,
    onImportBackup: (String) -> Unit,
    onDismiss: () -> Unit,
) {
    var githubToken by remember { mutableStateOf("") }
    var atlasPwaUrl by remember { mutableStateOf(settings.atlasPwaUrl) }
    var atlasVaultRepo by remember { mutableStateOf(settings.atlasVaultRepo) }
    var atlasVaultBranch by remember { mutableStateOf(settings.atlasVaultBranch) }
    var atlasClipFolder by remember { mutableStateOf(settings.atlasClipFolder) }
    var keepAwake by remember { mutableStateOf(settings.keepScreenAwake) }
    var biometricLock by remember { mutableStateOf(settings.biometricLockEnabled) }
    var aiEndpoint by remember { mutableStateOf(settings.aiEndpointUrl) }
    var aiModel by remember { mutableStateOf(settings.aiModelName) }
    var aiApiKey by remember { mutableStateOf("") }
    var backupImportText by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("DevDeck Settings", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold) },
        text = {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text("GitHub Auth (Android Keystore)", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                Text(
                    if (hasGitHubToken) "Status: Token stored securely in Keystore." else "Status: No GitHub token saved.",
                    color = DevDeckColors.TextMuted,
                    fontSize = 11.sp,
                )
                OutlinedTextField(
                    value = githubToken,
                    onValueChange = { githubToken = it },
                    label = { Text("GitHub PAT (codespace + repo scopes)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Button(onClick = {
                    if (githubToken.isNotBlank()) {
                        onSaveGitHubToken(githubToken)
                        githubToken = ""
                    }
                }) { Text("Save Token to Keystore") }

                HorizontalDivider(color = DevDeckColors.Border)
                Text("ATLAS Second Brain (Configurable)", color = DevDeckColors.Teal, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                OutlinedTextField(value = atlasPwaUrl, onValueChange = { atlasPwaUrl = it }, label = { Text("ATLAS PWA URL (https://your-atlas-pwa.example.com)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = atlasVaultRepo, onValueChange = { atlasVaultRepo = it }, label = { Text("Vault Repo (your-username/your-atlas-vault)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    OutlinedTextField(value = atlasVaultBranch, onValueChange = { atlasVaultBranch = it }, label = { Text("Branch") }, singleLine = true, modifier = Modifier.weight(1f))
                    OutlinedTextField(value = atlasClipFolder, onValueChange = { atlasClipFolder = it }, label = { Text("Clip folder") }, singleLine = true, modifier = Modifier.weight(1f))
                }

                HorizontalDivider(color = DevDeckColors.Border)
                Text("Security & Reliability", color = DevDeckColors.Emerald, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Keep Screen Awake", fontSize = 13.sp)
                    Switch(checked = keepAwake, onCheckedChange = { keepAwake = it })
                }
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    Text("Biometric App Lock", fontSize = 13.sp)
                    Switch(checked = biometricLock, onCheckedChange = { biometricLock = it })
                }

                HorizontalDivider(color = DevDeckColors.Border)
                Text("Optional Ollama / OpenAI-Compatible AI", color = DevDeckColors.Violet, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                OutlinedTextField(value = aiEndpoint, onValueChange = { aiEndpoint = it }, label = { Text("Endpoint URL (e.g. http://host:11434/v1)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = aiModel, onValueChange = { aiModel = it }, label = { Text("Model name") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = aiApiKey, onValueChange = { aiApiKey = it }, label = { Text("Optional API key (Keystore)") }, singleLine = true, modifier = Modifier.fillMaxWidth())

                HorizontalDivider(color = DevDeckColors.Border)
                Text("Local JSON Backup (No Cloud Lock-In)", color = DevDeckColors.Amber, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                OutlinedButton(onClick = onExportBackup, modifier = Modifier.fillMaxWidth()) {
                    Text("Copy JSON Backup to Clipboard")
                }
                OutlinedTextField(
                    value = backupImportText,
                    onValueChange = { backupImportText = it },
                    label = { Text("Paste Backup JSON to Import") },
                    modifier = Modifier.fillMaxWidth(),
                    maxLines = 3,
                )
                OutlinedButton(onClick = {
                    if (backupImportText.isNotBlank()) {
                        onImportBackup(backupImportText)
                        backupImportText = ""
                    }
                }) { Text("Import Backup JSON") }
            }
        },
        confirmButton = {
            Button(onClick = {
                onSaveSettings(
                    AppSettings(
                        atlasPwaUrl = atlasPwaUrl.trim(),
                        atlasVaultRepo = atlasVaultRepo.trim(),
                        atlasVaultBranch = atlasVaultBranch.trim().ifBlank { "main" },
                        atlasClipFolder = atlasClipFolder.trim().ifBlank { "DevDeck" },
                        keepScreenAwake = keepAwake,
                        biometricLockEnabled = biometricLock,
                        aiEndpointUrl = aiEndpoint.trim(),
                        aiModelName = aiModel.trim(),
                    ),
                    aiApiKey.takeIf { it.isNotBlank() },
                )
                onDismiss()
            }) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}
