package dev.devdeck.android.bridge

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import dev.devdeck.android.model.TabType
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap

/**
 * Keeps live WebView instances pooled per tab ID so background Remote IDE, ATLAS PWA,
 * and preview tabs stay alive without reloading when switching tabs.
 */
class WebViewTabPool(
    private val context: Context,
    private val onTitleOrUrlChanged: (tabId: String, title: String?, url: String?) -> Unit,
    private val onBridgeMessage: (tabId: String, rawJson: String) -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val pool = ConcurrentHashMap<String, WebView>()
    private val privateTabIds = ConcurrentHashMap.newKeySet<String>()
    private val bridgeScript: String by lazy {
        context.assets.open("web-bridge/devdeck-bridge.js").bufferedReader().use { it.readText() }
    }

    @SuppressLint("SetJavaScriptEnabled")
    fun getOrCreate(tabId: String, tabType: TabType, initialUrl: String): WebView {
        pool[tabId]?.let { return it }

        val webView = WebView(context.applicationContext)
        val isPrivate = tabType == TabType.PRIVATE_BROWSER
        if (isPrivate) {
            privateTabIds.add(tabId)
        }

        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = !isPrivate
            databaseEnabled = !isPrivate
            javaScriptCanOpenWindowsAutomatically = true
            setSupportMultipleWindows(false)
            loadWithOverviewMode = true
            useWideViewPort = true
            builtInZoomControls = true
            displayZoomControls = false
            cacheMode = if (isPrivate) WebSettings.LOAD_NO_CACHE else WebSettings.LOAD_DEFAULT
            if (tabType == TabType.REMOTE_IDE) {
                // Desktop user-agent hint helps code-server / Codespaces render full editor chrome on tablets
                userAgentString = userAgentString.replace("Mobile", "")
            }
        }

        CookieManager.getInstance().setAcceptCookie(!isPrivate)
        CookieManager.getInstance().setAcceptThirdPartyCookies(webView, !isPrivate)

        webView.addJavascriptInterface(
            object {
                @JavascriptInterface
                fun postMessage(rawJson: String) {
                    mainHandler.post {
                        onBridgeMessage(tabId, rawJson)
                    }
                }
            },
            "DevDeckNative",
        )

        webView.webChromeClient = object : WebChromeClient() {
            override fun onReceivedTitle(view: WebView?, title: String?) {
                onTitleOrUrlChanged(tabId, title, view?.url)
            }
        }

        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                val url = request?.url?.toString() ?: return false
                return !(url.startsWith("http://") || url.startsWith("https://") || url.startsWith("about:"))
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                super.onPageFinished(view, url)
                onTitleOrUrlChanged(tabId, view?.title, url)
                view?.evaluateJavascript(bridgeScript, null)
            }
        }

        pool[tabId] = webView
        if (initialUrl.isNotBlank()) {
            webView.loadUrl(initialUrl)
        }
        return webView
    }

    fun loadUrl(tabId: String, url: String) {
        pool[tabId]?.loadUrl(url)
    }

    fun reload(tabId: String) {
        pool[tabId]?.reload()
    }

    fun goBack(tabId: String) {
        pool[tabId]?.let { if (it.canGoBack()) it.goBack() }
    }

    fun goForward(tabId: String) {
        pool[tabId]?.let { if (it.canGoForward()) it.goForward() }
    }

    fun sendBridgeCommand(
        tabId: String,
        command: String,
        payload: JsonObject = buildJsonObject {},
    ): String? {
        val webView = pool[tabId] ?: return null
        val (requestId, jsonStr) = BridgeProtocol.buildRequest(command, payload)
        val escaped = JSONObject.quote(jsonStr)
        val js = "window.__devdeck && window.__devdeck.handleHostMessage($escaped);"
        mainHandler.post {
            webView.evaluateJavascript(js, null)
        }
        return requestId
    }

    fun dispatchKeyboardShortcut(tabId: String, shortcutId: String, platform: String = "pc") {
        sendBridgeCommand(
            tabId = tabId,
            command = "keyboard.dispatch",
            payload = buildJsonObject {
                put("shortcut", JsonPrimitive(shortcutId))
                put("platform", JsonPrimitive(platform))
            },
        )
    }

    fun removeTab(tabId: String) {
        val wv = pool.remove(tabId) ?: return
        if (privateTabIds.remove(tabId)) {
            wv.clearCache(true)
            wv.clearHistory()
            wv.clearFormData()
        }
        wv.stopLoading()
        wv.destroy()
    }

    fun destroyAll() {
        pool.keys.toList().forEach { removeTab(it) }
    }
}
