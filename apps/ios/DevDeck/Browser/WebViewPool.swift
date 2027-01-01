import Foundation
import WebKit

/// Keeps live WKWebView instances pooled per tab ID so background Remote IDE, ATLAS PWA,
/// and preview tabs stay alive without reloading.
@MainActor
final class WebViewPool: NSObject {
    private var pool: [String: WKWebView] = [:]
    private var coordinators: [String: TabWebViewCoordinator] = [:]

    var onTitleOrUrlChanged: ((_ tabId: String, _ title: String?, _ url: String?) -> Void)?
    var onBridgeMessage: ((_ tabId: String, _ rawJson: String) -> Void)?

    private lazy var bridgeScriptSource: String = {
        guard let url = Bundle.main.url(forResource: "devdeck-bridge", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8) else {
            return ""
        }
        return source
    }()

    func getOrCreate(tabId: String, tabType: TabType, initialUrl: String) -> WKWebView {
        if let existing = pool[tabId] {
            return existing
        }

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.websiteDataStore = (tabType == .privateBrowser) ? .nonPersistent() : .default()

        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        if tabType == .remoteIDE {
            prefs.preferredContentMode = .desktop
        }
        config.defaultWebpagePreferences = prefs

        let controller = WKUserContentController()
        if !bridgeScriptSource.isEmpty {
            let script = WKUserScript(
                source: bridgeScriptSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
            controller.addUserScript(script)
        }

        let coordinator = TabWebViewCoordinator(tabId: tabId, pool: self)
        controller.add(coordinator, name: "devdeck")
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.allowsBackForwardNavigationGestures = (tabType == .browser || tabType == .privateBrowser)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.059, green: 0.067, blue: 0.082, alpha: 1.0)
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        pool[tabId] = webView
        coordinators[tabId] = coordinator

        if let url = URL(string: initialUrl), !initialUrl.isEmpty {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func loadUrl(tabId: String, urlString: String) {
        guard let url = URL(string: urlString) else { return }
        pool[tabId]?.load(URLRequest(url: url))
    }

    func reload(tabId: String) {
        pool[tabId]?.reload()
    }

    func goBack(tabId: String) {
        if let wv = pool[tabId], wv.canGoBack { wv.goBack() }
    }

    func goForward(tabId: String) {
        if let wv = pool[tabId], wv.canGoForward { wv.goForward() }
    }

    @discardableResult
    func sendBridgeCommand(tabId: String, command: String, payload: [String: Any] = [:]) -> String? {
        guard let webView = pool[tabId],
              let built = BridgeProtocol.buildRequest(command: command, payload: payload) else {
            return nil
        }
        if let jsonData = try? JSONSerialization.data(withJSONObject: [built.json]),
           let arrayStr = String(data: jsonData, encoding: .utf8) {
            // Safely pass JSON string as JS literal via single-element JSON array
            let js = "window.__devdeck && window.__devdeck.handleHostMessage((\(arrayStr))[0]);"
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
        return built.id
    }

    func dispatchKeyboardShortcut(tabId: String, shortcutId: String, platform: String = "apple") {
        sendBridgeCommand(
            tabId: tabId,
            command: "keyboard.dispatch",
            payload: ["shortcut": shortcutId, "platform": platform]
        )
    }

    func removeTab(tabId: String) {
        if let wv = pool.removeValue(forKey: tabId) {
            wv.configuration.userContentController.removeScriptMessageHandler(forName: "devdeck")
            wv.stopLoading()
        }
        coordinators.removeValue(forKey: tabId)
    }
}

@MainActor
private final class TabWebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    let tabId: String
    weak var pool: WebViewPool?

    init(tabId: String, pool: WebViewPool) {
        self.tabId = tabId
        self.pool = pool
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pool?.onTitleOrUrlChanged?(tabId, webView.title, webView.url?.absoluteString)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "devdeck", let body = message.body as? String else { return }
        pool?.onBridgeMessage?(tabId, body)
    }
}
