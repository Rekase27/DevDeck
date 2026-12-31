package dev.devdeck.android.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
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
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.devdeck.android.services.VaultNoteSummary
import dev.devdeck.android.ui.theme.DevDeckColors

@Composable
fun AtlasDrawerPanel(
    vaultRepo: String,
    clipFolder: String,
    notes: List<VaultNoteSummary>,
    selectedNotePath: String?,
    selectedNoteContent: String,
    loading: Boolean,
    onSearch: (String) -> Unit,
    onOpenNote: (String) -> Unit,
    onClipActivePage: (String) -> Unit,
    onOpenAtlasPwa: () -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var query by remember { mutableStateOf("") }
    var clipNoteText by remember { mutableStateOf("") }

    Column(
        modifier = modifier
            .fillMaxSize()
            .background(DevDeckColors.Surface)
            .padding(10.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text("ATLAS Second Brain", color = DevDeckColors.Teal, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            TextButton(onClick = onClose) { Text("Close", fontSize = 12.sp) }
        }

        Text(
            text = if (vaultRepo.isBlank()) "Configure Vault Repo in Settings" else "Repo: $vaultRepo  ·  Clip folder: $clipFolder/",
            color = DevDeckColors.TextMuted,
            fontSize = 11.sp,
        )
        Spacer(Modifier.height(6.dp))

        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Button(
                onClick = { onClipActivePage(clipNoteText) },
                colors = ButtonDefaults.buttonColors(containerColor = DevDeckColors.Teal),
                modifier = Modifier.weight(1f),
            ) {
                Text("Clip Page to ATLAS", color = DevDeckColors.Bg, fontSize = 11.sp, fontWeight = FontWeight.Bold)
            }
            OutlinedButton(onClick = onOpenAtlasPwa, modifier = Modifier.weight(1f)) {
                Text("Open ATLAS PWA", fontSize = 11.sp)
            }
        }
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = clipNoteText,
            onValueChange = { clipNoteText = it },
            label = { Text("Optional note for clip") },
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )
        Spacer(Modifier.height(8.dp))

        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                label = { Text("Search vault notes") },
                singleLine = true,
                modifier = Modifier.weight(1f),
            )
            Button(onClick = { onSearch(query) }, enabled = !loading) { Text("Search") }
        }
        Spacer(Modifier.height(8.dp))

        if (selectedNotePath != null) {
            Text(selectedNotePath, color = DevDeckColors.Teal, fontWeight = FontWeight.Bold, fontSize = 12.sp)
            Spacer(Modifier.height(4.dp))
            Text(
                text = selectedNoteContent,
                color = DevDeckColors.TextPrimary,
                fontFamily = FontFamily.Monospace,
                fontSize = 11.sp,
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState()),
            )
        } else {
            LazyColumn(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                items(notes) { note ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { onOpenNote(note.path) }
                            .padding(vertical = 6.dp),
                    ) {
                        Text(note.title, color = DevDeckColors.TextPrimary, fontWeight = FontWeight.Medium, fontSize = 13.sp)
                        Text(note.path, color = DevDeckColors.TextMuted, fontSize = 11.sp)
                    }
                    HorizontalDivider(color = DevDeckColors.Border)
                }
            }
        }
    }
}
