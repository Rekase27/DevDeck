import Foundation
import WebKit

/// Keeps live WKWebView instances pooled per tab ID so background Remote IDE, ATLAS PWA,
/// and preview tabs stay alive without reloading. Supports target=_blank and WKDownload.
@MainActor
final class WebViewPool: NSObject {
    private var pool: [String: WKWebView] = [:]
    private var coordinators: [String: TabWebViewCoordinator] = [:]

    var onTitleOrUrlChanged: ((_ tabId: String, _ title: String?, _ url: String?) -> Void)?
    var onBridgeMessage: ((_ tabId: String, _ rawJson: String) -> Void)?
    var onDownloadMessage: ((_ message: String) -> Void)?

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

    func canGoBack(tabId: String) -> Bool {
        pool[tabId]?.canGoBack ?? false
    }

    func canGoForward(tabId: String) -> Bool {
        pool[tabId]?.canGoForward ?? false
    }

    @discardableResult
    func sendBridgeCommand(tabId: String, command: String, payload: [String: Any] = [:]) -> String? {
        guard let webView = pool[tabId],
              let built = BridgeProtocol.buildRequest(command: command, payload: payload) else {
            return nil
        }
        if let jsonData = try? JSONSerialization.data(withJSONObject: [built.json]),
           let arrayStr = String(data: jsonData, encoding: .utf8) {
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

    func insertText(tabId: String, text: String) {
        guard let webView = pool[tabId],
              let data = try? JSONSerialization.data(withJSONObject: [text]),
              let arr = String(data: data, encoding: .utf8) else { return }
        let js = """
        (() => {
          const s = (\(arr))[0];
          const el = document.activeElement;
          if (el && (el.tagName === 'TEXTAREA' || el.tagName === 'INPUT')) {
            const start = el.selectionStart ?? el.value.length;
            const end = el.selectionEnd ?? el.value.length;
            el.value = el.value.slice(0, start) + s + el.value.slice(end);
            el.selectionStart = el.selectionEnd = start + s.length;
            el.dispatchEvent(new InputEvent('input', { bubbles: true, data: s, inputType: 'insertText' }));
          } else {
            document.execCommand('insertText', false, s);
          }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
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
private final class TabWebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, WKDownloadDelegate {
    let tabId: String
    weak var pool: WebViewPool?
    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    init(tabId: String, pool: WebViewPool) {
        self.tabId = tabId
        self.pool = pool
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pool?.onTitleOrUrlChanged?(tabId, webView.title, webView.url?.absoluteString)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = docs.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safeName = suggestedFilename.isEmpty ? "download-\(Int(Date().timeIntervalSince1970))" : suggestedFilename
        var dest = dir.appendingPathComponent(safeName)
        if FileManager.default.fileExists(atPath: dest.path) {
            dest = dir.appendingPathComponent("\(Int(Date().timeIntervalSince1970))-\(safeName)")
        }
        downloadDestinations[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let name = downloadDestinations.removeValue(forKey: ObjectIdentifier(download))?.lastPathComponent ?? "file"
        pool?.onDownloadMessage?("Downloaded \(name) to Files → DevDeck → Downloads.")
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
        pool?.onDownloadMessage?("Download failed: \(error.localizedDescription)")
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
