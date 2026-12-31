package dev.devdeck.android.ui.components

import androidx.compose.foundation.background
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
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.ScrollableTabRow
import androidx.compose.material3.Tab
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.devdeck.android.model.InspectorState
import dev.devdeck.android.ui.theme.DevDeckColors

@Composable
fun WebInspectorPanel(
    state: InspectorState,
    onRefresh: () -> Unit,
    onTogglePicker: () -> Unit,
    onApplyStyle: (selector: String, property: String, value: String) -> Unit,
    onRevertStyles: () -> Unit,
    onEvalConsole: (String) -> Unit,
    onCopyForAgent: () -> Unit,
    onSendToAiDrawer: () -> Unit,
    onClipToAtlas: () -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var tabIndex by remember { mutableIntStateOf(0) }
    val tabs = listOf("Elements", "Styles", "Console", "Network", "Storage")
    var cssProp by remember { mutableStateOf("background-color") }
    var cssVal by remember { mutableStateOf("#1e293b") }
    var replExpr by remember { mutableStateOf("") }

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
            Text("Web Inspector", color = DevDeckColors.Amber, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                TextButton(onClick = onRefresh) { Text("Refresh", fontSize = 12.sp) }
                TextButton(onClick = onClose) { Text("Close", fontSize = 12.sp) }
            }
        }

        // Action strip: Copy for Agent, Send to AI, Clip to ATLAS
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Button(
                onClick = onCopyForAgent,
                colors = ButtonDefaults.buttonColors(containerColor = DevDeckColors.Amber),
                modifier = Modifier.weight(1f),
            ) {
                Text("Copy for Agent", color = DevDeckColors.Bg, fontSize = 11.sp, fontWeight = FontWeight.Bold)
            }
            OutlinedButton(onClick = onSendToAiDrawer, modifier = Modifier.weight(1f)) {
                Text("Send to AI", fontSize = 11.sp)
            }
            OutlinedButton(onClick = onClipToAtlas, modifier = Modifier.weight(1f)) {
                Text("Clip ATLAS", fontSize = 11.sp)
            }
        }

        Spacer(Modifier.height(6.dp))
        ScrollableTabRow(
            selectedTabIndex = tabIndex,
            containerColor = DevDeckColors.Surface,
            edgePadding = 0.dp,
        ) {
            tabs.forEachIndexed { idx, label ->
                Tab(
                    selected = tabIndex == idx,
                    onClick = { tabIndex = idx },
                    text = { Text(label, fontSize = 12.sp) },
                )
            }
        }
        HorizontalDivider(color = DevDeckColors.Border)
        Spacer(Modifier.height(8.dp))

        when (tabIndex) {
            0 -> {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = onTogglePicker) {
                        Text(if (state.picking) "Stop Picker" else "Tap to Inspect", fontSize = 12.sp)
                    }
                    state.selectedSelector?.let {
                        Text("Selected: $it", color = DevDeckColors.Sky, fontSize = 12.sp, fontFamily = FontFamily.Monospace)
                    }
                }
                Spacer(Modifier.height(8.dp))
                LazyColumn(modifier = Modifier.weight(1f)) {
                    item {
                        Text(
                            text = state.domSummary.ifBlank { "Tap Refresh to capture bounded DOM snapshot." },
                            color = DevDeckColors.TextPrimary,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 11.sp,
                        )
                    }
                }
            }
            1 -> {
                val selector = state.selectedSelector ?: "body"
                Text("Target: $selector", color = DevDeckColors.Sky, fontFamily = FontFamily.Monospace, fontSize = 12.sp)
                Spacer(Modifier.height(6.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    OutlinedTextField(
                        value = cssProp,
                        onValueChange = { cssProp = it },
                        label = { Text("Property") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedTextField(
                        value = cssVal,
                        onValueChange = { cssVal = it },
                        label = { Text("Value") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                }
                Spacer(Modifier.height(6.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = { onApplyStyle(selector, cssProp, cssVal) }) { Text("Apply CSS") }
                    OutlinedButton(onClick = onRevertStyles) { Text("Revert All") }
                }
                Spacer(Modifier.height(8.dp))
                LazyColumn(modifier = Modifier.weight(1f)) {
                    items(state.computedStyles.entries.toList()) { (k, v) ->
                        Text("$k: $v;", color = DevDeckColors.TextMuted, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                    }
                }
            }
            2 -> {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    OutlinedTextField(
                        value = replExpr,
                        onValueChange = { replExpr = it },
                        label = { Text("JS REPL expression") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    Button(onClick = {
                        if (replExpr.isNotBlank()) {
                            onEvalConsole(replExpr)
                            replExpr = ""
                        }
                    }) { Text("Run") }
                }
                state.lastReplOutput?.let {
                    Spacer(Modifier.height(4.dp))
                    Text("=> $it", color = DevDeckColors.Emerald, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                }
                Spacer(Modifier.height(6.dp))
                LazyColumn(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    items(state.consoleLogs.reversed()) { log ->
                        val color = when (log.level) {
                            "error" -> DevDeckColors.Rose
                            "warn" -> DevDeckColors.Amber
                            else -> DevDeckColors.TextPrimary
                        }
                        Text(
                            "[${log.level.uppercase()}] ${log.message}",
                            color = color,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 11.sp,
                        )
                    }
                }
            }
            3 -> {
                LazyColumn(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(state.networkLogs.reversed()) { req ->
                        val color = if (req.ok) DevDeckColors.Emerald else DevDeckColors.Rose
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(DevDeckColors.SurfaceElevated)
                                .padding(8.dp),
                        ) {
                            Text(
                                "${req.method} ${req.status} (${req.durationMs}ms)",
                                color = color,
                                fontWeight = FontWeight.Bold,
                                fontFamily = FontFamily.Monospace,
                                fontSize = 11.sp,
                            )
                            Text(req.url, color = DevDeckColors.TextPrimary, fontSize = 11.sp)
                            if (req.responsePreview.isNotBlank()) {
                                Text(req.responsePreview.take(160), color = DevDeckColors.TextMuted, fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                            }
                        }
                    }
                }
            }
            4 -> {
                LazyColumn(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    item { Text("localStorage (${state.localStorage.size})", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold, fontSize = 12.sp) }
                    items(state.localStorage) { entry ->
                        Text("${entry.key} = ${entry.value}", color = DevDeckColors.TextPrimary, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                    }
                    item {
                        Spacer(Modifier.height(6.dp))
                        Text("sessionStorage (${state.sessionStorage.size})", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                    items(state.sessionStorage) { entry ->
                        Text("${entry.key} = ${entry.value}", color = DevDeckColors.TextPrimary, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                    }
                    item {
                        Spacer(Modifier.height(6.dp))
                        Text("cookies (${state.cookies.size})", color = DevDeckColors.Sky, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                    items(state.cookies) { entry ->
                        Text("${entry.key} = ${entry.value}", color = DevDeckColors.TextPrimary, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                    }
                }
            }
        }
    }
}
