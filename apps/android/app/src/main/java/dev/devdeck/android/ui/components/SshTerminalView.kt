package dev.devdeck.android.ui.components

import android.annotation.SuppressLint
import android.os.Handler
import android.os.Looper
import android.webkit.JavascriptInterface
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.viewinterop.AndroidView

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun SshTerminalView(
    tabId: String,
    profileId: String,
    onConnect: (tabId: String, profileId: String, onAppendBase64: (String) -> Unit) -> Unit,
    onSendInput: (tabId: String, text: String) -> Unit,
    onResize: (tabId: String, cols: Int, rows: Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val mainHandler = remember { Handler(Looper.getMainLooper()) }

    AndroidView(
        modifier = modifier.fillMaxSize(),
        factory = { context ->
            WebView(context).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = false
                setBackgroundColor(0xFF090E1A.toInt())

                addJavascriptInterface(
                    object {
                        @JavascriptInterface
                        fun sendInput(text: String) {
                            onSendInput(tabId, text)
                        }

                        @JavascriptInterface
                        fun onResize(cols: Int, rows: Int) {
                            onResize(tabId, cols, rows)
                        }
                    },
                    "DevDeckSshBridge",
                )

                webViewClient = object : WebViewClient() {
                    override fun onPageFinished(view: WebView?, url: String?) {
                        super.onPageFinished(view, url)
                        onConnect(tabId, profileId) { b64 ->
                            mainHandler.post {
                                view?.evaluateJavascript("window.__devdeckTerm && window.__devdeckTerm.append('$b64');", null)
                            }
                        }
                    }
                }
                loadUrl("file:///android_asset/terminal/index.html")
            }
        },
    )
}
