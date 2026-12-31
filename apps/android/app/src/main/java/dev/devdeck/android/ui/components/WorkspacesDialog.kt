package dev.devdeck.android.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.devdeck.android.model.CodespaceInfo
import dev.devdeck.android.model.SavedServer
import dev.devdeck.android.model.SshAuthType
import dev.devdeck.android.model.SshProfile
import dev.devdeck.android.model.TabType
import dev.devdeck.android.ui.theme.DevDeckColors

@Composable
fun WorkspacesDialog(
    githubUser: String?,
    codespaces: List<CodespaceInfo>,
    servers: List<SavedServer>,
    sshProfiles: List<SshProfile>,
    onRefreshCodespaces: () -> Unit,
    onStartCodespace: (String) -> Unit,
    onStopCodespace: (String) -> Unit,
    onOpenTab: (title: String, url: String, type: TabType, sshProfileId: String?) -> Unit,
    onAddServer: (name: String, url: String, provider: String) -> Unit,
    onDeleteServer: (String) -> Unit,
    onAddSsh: (SshProfile, secret: String, passphrase: String?) -> Unit,
    onDeleteSsh: (String) -> Unit,
    onDismiss: () -> Unit,
) {
    var serverName by remember { mutableStateOf("") }
    var serverUrl by remember { mutableStateOf("") }
    var sshName by remember { mutableStateOf("") }
    var sshHost by remember { mutableStateOf("") }
    var sshPort by remember { mutableStateOf("22") }
    var sshUser by remember { mutableStateOf("dev") }
    var sshAuthType by remember { mutableStateOf(SshAuthType.PRIVATE_KEY) }
    var sshSecret by remember { mutableStateOf("") }
    var sshPassphrase by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Remote Workspaces & SSH", color = DevDeckColors.Violet, fontWeight = FontWeight.Bold) },
        text = {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(
                        text = if (githubUser != null) "GitHub Codespaces (@$githubUser)" else "GitHub Codespaces (add token in Settings)",
                        color = DevDeckColors.Sky,
                        fontWeight = FontWeight.Bold,
                        fontSize = 13.sp,
                    )
                    TextButton(onClick = onRefreshCodespaces) { Text("Refresh", fontSize = 11.sp) }
                }
                codespaces.forEach { cs ->
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(cs.displayName, fontWeight = FontWeight.Medium, fontSize = 13.sp)
                            Text("${cs.repository} · ${cs.state}", color = DevDeckColors.TextMuted, fontSize = 11.sp)
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            TextButton(onClick = { onOpenTab(cs.displayName, cs.webUrl, TabType.REMOTE_IDE, null) }) { Text("Open") }
                            if (cs.state.equals("Available", ignoreCase = true)) {
                                TextButton(onClick = { onStopCodespace(cs.name) }) { Text("Stop") }
                            } else {
                                TextButton(onClick = { onStartCodespace(cs.name) }) { Text("Start") }
                            }
                        }
                    }
                }

                HorizontalDivider(color = DevDeckColors.Border)
                Text("Custom Servers (code-server, Coder, Gitpod)", color = DevDeckColors.Violet, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                servers.forEach { srv ->
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(srv.name, fontWeight = FontWeight.Medium, fontSize = 13.sp)
                            Text(srv.url, color = DevDeckColors.TextMuted, fontSize = 11.sp)
                        }
                        Row {
                            TextButton(onClick = { onOpenTab(srv.name, srv.url, TabType.REMOTE_IDE, null) }) { Text("Open") }
                            TextButton(onClick = { onDeleteServer(srv.id) }) { Text("Del") }
                        }
                    }
                }
                OutlinedTextField(value = serverName, onValueChange = { serverName = it }, label = { Text("Server label") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = serverUrl, onValueChange = { serverUrl = it }, label = { Text("https://code.example.com or *.ts.net") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                Button(onClick = {
                    if (serverName.isNotBlank() && serverUrl.isNotBlank()) {
                        onAddServer(serverName, serverUrl, "code-server")
                        serverName = ""
                        serverUrl = ""
                    }
                }) { Text("Save Custom Server") }

                HorizontalDivider(color = DevDeckColors.Border)
                Text("SSH Servers (Keystore + TOFU)", color = DevDeckColors.Emerald, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                sshProfiles.forEach { profile ->
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(profile.name, fontWeight = FontWeight.Medium, fontSize = 13.sp)
                            Text("${profile.username}@${profile.host}:${profile.port}", color = DevDeckColors.TextMuted, fontSize = 11.sp)
                        }
                        Row {
                            TextButton(onClick = { onOpenTab("SSH: ${profile.name}", "", TabType.SSH, profile.id) }) { Text("Connect") }
                            TextButton(onClick = { onDeleteSsh(profile.id) }) { Text("Del") }
                        }
                    }
                }
                OutlinedTextField(value = sshName, onValueChange = { sshName = it }, label = { Text("SSH label") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    OutlinedTextField(value = sshHost, onValueChange = { sshHost = it }, label = { Text("Host") }, singleLine = true, modifier = Modifier.weight(2f))
                    OutlinedTextField(value = sshPort, onValueChange = { sshPort = it }, label = { Text("Port") }, singleLine = true, modifier = Modifier.weight(1f))
                }
                OutlinedTextField(value = sshUser, onValueChange = { sshUser = it }, label = { Text("Username") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    FilterChip(selected = sshAuthType == SshAuthType.PRIVATE_KEY, onClick = { sshAuthType = SshAuthType.PRIVATE_KEY }, label = { Text("Private Key") })
                    FilterChip(selected = sshAuthType == SshAuthType.PASSWORD, onClick = { sshAuthType = SshAuthType.PASSWORD }, label = { Text("Password") })
                }
                OutlinedTextField(
                    value = sshSecret,
                    onValueChange = { sshSecret = it },
                    label = { Text(if (sshAuthType == SshAuthType.PRIVATE_KEY) "Private key (PEM / OpenSSH)" else "Password") },
                    modifier = Modifier.fillMaxWidth(),
                    maxLines = 4,
                )
                if (sshAuthType == SshAuthType.PRIVATE_KEY) {
                    OutlinedTextField(value = sshPassphrase, onValueChange = { sshPassphrase = it }, label = { Text("Key passphrase (optional)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                }
                OutlinedButton(onClick = {
                    if (sshName.isNotBlank() && sshHost.isNotBlank() && sshSecret.isNotBlank()) {
                        val profile = SshProfile(
                            name = sshName.trim(),
                            host = sshHost.trim(),
                            port = sshPort.toIntOrNull() ?: 22,
                            username = sshUser.trim().ifBlank { "dev" },
                            authType = sshAuthType,
                        )
                        onAddSsh(profile, sshSecret, sshPassphrase.ifBlank { null })
                        sshName = ""
                        sshHost = ""
                        sshSecret = ""
                        sshPassphrase = ""
                    }
                }) { Text("Save SSH Profile") }
                Spacer(Modifier.height(4.dp))
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Done") } },
    )
}
