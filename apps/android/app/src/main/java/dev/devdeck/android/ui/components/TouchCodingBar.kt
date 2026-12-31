package dev.devdeck.android.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.devdeck.android.ui.theme.DevDeckColors

private data class CodingKey(
    val label: String,
    val bridgeShortcut: String,
    val sshSeq: String,
)

private val CODING_KEYS = listOf(
    CodingKey("Esc", "esc", "\u001B"),
    CodingKey("Tab", "tab", "\t"),
    CodingKey("Ctrl+C", "ctrl+c", "\u0003"),
    CodingKey("Ctrl+D", "ctrl+d", "\u0004"),
    CodingKey("Ctrl+`", "ctrl+backtick", "`"),
    CodingKey("⌘P", "cmd+p", ""),
    CodingKey("⌘⇧P", "cmd+shift+p", ""),
    CodingKey("⌘W", "cmd+w", ""),
    CodingKey("⌘S", "cmd+s", ""),
    CodingKey("←", "arrow_left", "\u001B[D"),
    CodingKey("↓", "arrow_down", "\u001B[B"),
    CodingKey("↑", "arrow_up", "\u001B[A"),
    CodingKey("→", "arrow_right", "\u001B[C"),
)

@Composable
fun TouchCodingBar(
    onKeyPressed: (bridgeShortcut: String, sshSeq: String) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .background(DevDeckColors.Surface)
            .horizontalScroll(rememberScrollState())
            .padding(horizontal = 8.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        CODING_KEYS.forEach { key ->
            Surface(
                onClick = { onKeyPressed(key.bridgeShortcut, key.sshSeq) },
                shape = RoundedCornerShape(6.dp),
                color = DevDeckColors.SurfaceElevated,
            ) {
                Text(
                    text = key.label,
                    color = DevDeckColors.TextPrimary,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Medium,
                    fontFamily = FontFamily.Monospace,
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                )
            }
        }
    }
}
