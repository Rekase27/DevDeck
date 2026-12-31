package dev.devdeck.android.ui.components

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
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
import dev.devdeck.android.model.BookmarkItem
import dev.devdeck.android.model.BrowserTab
import dev.devdeck.android.model.SavedServer
import dev.devdeck.android.model.TabType
import dev.devdeck.android.ui.theme.DevDeckColors

@Composable
fun OmnibarDialog(
    initialUrl: String,
    tabs: List<BrowserTab>,
    servers: List<SavedServer>,
    bookmarks: List<BookmarkItem>,
    onNavigate: (String) -> Unit,
    onOpenNewTab: (title: String, url: String, type: TabType) -> Unit,
    onSelectTab: (String) -> Unit,
    onDismiss: () -> Unit,
) {
    var input by remember { mutableStateOf(initialUrl) }
    val needle = input.trim().lowercase()

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Command Omnibar (Ctrl+L)", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = input,
                    onValueChange = { input = it },
                    label = { Text("URL, search, tab, or workspace") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Button(onClick = { onNavigate(input) }, modifier = Modifier.weight(1f)) { Text("Go") }
                    OutlinedButton(onClick = { onOpenNewTab(input, input, TabType.BROWSER) }, modifier = Modifier.weight(1f)) { Text("New Tab") }
                    OutlinedButton(onClick = { onOpenNewTab("Private", input, TabType.PRIVATE_BROWSER) }, modifier = Modifier.weight(1f)) { Text("Private") }
                }

                val matchingTabs = tabs.filter { needle.isEmpty() || it.title.lowercase().contains(needle) || it.url.lowercase().contains(needle) }.take(4)
                if (matchingTabs.isNotEmpty()) {
                    Text("Open Tabs", color = DevDeckColors.TextMuted, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                    matchingTabs.forEach { tab ->
                        Text(
                            text = "${tab.title} — ${tab.url}",
                            color = DevDeckColors.TextPrimary,
                            fontSize = 12.sp,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    onSelectTab(tab.id)
                                    onDismiss()
                                }
                                .padding(vertical = 4.dp),
                        )
                    }
                }

                val matchingServers = servers.filter { needle.isEmpty() || it.name.lowercase().contains(needle) || it.url.lowercase().contains(needle) }.take(3)
                if (matchingServers.isNotEmpty()) {
                    Text("Saved Remote IDEs", color = DevDeckColors.Violet, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                    matchingServers.forEach { srv ->
                        Text(
                            text = "${srv.name} (${srv.url})",
                            color = DevDeckColors.TextPrimary,
                            fontSize = 12.sp,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    onOpenNewTab(srv.name, srv.url, TabType.REMOTE_IDE)
                                    onDismiss()
                                }
                                .padding(vertical = 4.dp),
                        )
                    }
                }

                val matchingBookmarks = bookmarks.filter { needle.isEmpty() || it.title.lowercase().contains(needle) }.take(3)
                if (matchingBookmarks.isNotEmpty()) {
                    Spacer(Modifier.height(2.dp))
                    Text("Bookmarks", color = DevDeckColors.Amber, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                    matchingBookmarks.forEach { bm ->
                        Text(
                            text = bm.title,
                            color = DevDeckColors.TextPrimary,
                            fontSize = 12.sp,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { onNavigate(bm.url) }
                                .padding(vertical = 4.dp),
                        )
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Close") } },
    )
}
