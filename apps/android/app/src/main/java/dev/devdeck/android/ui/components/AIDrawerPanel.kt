package dev.devdeck.android.ui.components

import android.annotation.SuppressLint
import android.webkit.CookieManager
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import dev.devdeck.android.ui.theme.DevDeckColors

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun AIDrawerPanel(
    provider: String,
    optionalResponse: String,
    optionalLoading: Boolean,
    lastAgentBundle: String?,
    onSelectProvider: (String) -> Unit,
    onBundleContext: () -> Unit,
    onShareExternally: (String) -> Unit,
    onRunOptionalPrompt: (String) -> Unit,
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    var promptText by remember { mutableStateOf("") }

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
            Text("AI Side Drawer (Pro / Plus)", color = DevDeckColors.Rose, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            TextButton(onClick = onClose) { Text("Close", fontSize = 12.sp) }
        }

        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            FilterChip(selected = provider == "claude", onClick = { onSelectProvider("claude") }, label = { Text("Claude Pro") })
            FilterChip(selected = provider == "chatgpt", onClick = { onSelectProvider("chatgpt") }, label = { Text("ChatGPT Plus") })
            FilterChip(selected = provider == "optional_api", onClick = { onSelectProvider("optional_api") }, label = { Text("Ollama / API") })
        }

        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Button(onClick = onBundleContext, modifier = Modifier.weight(1f)) {
                Text("Bundle & Copy Context", fontSize = 11.sp)
            }
            OutlinedButton(
                onClick = { onShareExternally(lastAgentBundle ?: "DevDeck context") },
                modifier = Modifier.weight(1f),
            ) {
                Text("Share Sheet", fontSize = 11.sp)
            }
        }
        Spacer(Modifier.height(8.dp))

        if (provider == "optional_api") {
            OutlinedTextField(
                value = promptText,
                onValueChange = { promptText = it },
                label = { Text("Prompt for Ollama / BYOK endpoint") },
                modifier = Modifier.fillMaxWidth(),
                minLines = 3,
            )
            Spacer(Modifier.height(6.dp))
            Button(
                onClick = { if (promptText.isNotBlank()) onRunOptionalPrompt(promptText) },
                enabled = !optionalLoading,
            ) {
                Text(if (optionalLoading) "Running..." else "Send to Endpoint")
            }
            Spacer(Modifier.height(8.dp))
            Text(
                text = optionalResponse.ifBlank { "Configure an Ollama (Tailscale) or OpenAI-compatible URL in Settings to use automated prompts." },
                color = DevDeckColors.TextPrimary,
                fontSize = 12.sp,
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState()),
            )
        } else {
            val targetUrl = if (provider == "claude") "https://claude.ai" else "https://chatgpt.com"
            AndroidView(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f),
                factory = { ctx ->
                    WebView(ctx).apply {
                        settings.javaScriptEnabled = true
                        settings.domStorageEnabled = true
                        settings.databaseEnabled = true
                        CookieManager.getInstance().setAcceptCookie(true)
                        CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)
                        webViewClient = WebViewClient()
                        loadUrl(targetUrl)
                    }
                },
                update = { wv ->
                    if (wv.url?.startsWith(targetUrl) != true) {
                        wv.loadUrl(targetUrl)
                    }
                },
            )
        }
    }
}
