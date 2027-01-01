import SwiftUI
import UIKit
import WebKit

/// Hosts the active WKWebView inside a UIViewController that captures hardware keyboard shortcuts
/// using high-priority UIKeyCommand (wantsPriorityOverSystemBehavior = true) so Cmd+W, Cmd+P,
/// Cmd+Shift+P, Esc, and Ctrl+` reach VS Code / ATLAS instead of being hijacked by iPadOS.
struct KeyboardForwardingWebView: UIViewControllerRepresentable {
    let webView: WKWebView
    let tabType: TabType
    let onKeyCommand: (_ input: String, _ modifiers: UIKeyModifierFlags) -> Void

    func makeUIViewController(context: Context) -> KeyboardForwardingHostController {
        let vc = KeyboardForwardingHostController()
        vc.attach(webView: webView)
        vc.tabType = tabType
        vc.onKeyCommand = onKeyCommand
        return vc
    }

    func updateUIViewController(_ uiViewController: KeyboardForwardingHostController, context: Context) {
        uiViewController.tabType = tabType
        uiViewController.onKeyCommand = onKeyCommand
        uiViewController.attach(webView: webView)
    }
}

final class KeyboardForwardingHostController: UIViewController {
    var tabType: TabType = .browser
    var onKeyCommand: ((_ input: String, _ modifiers: UIKeyModifierFlags) -> Void)?
    private weak var currentWebView: WKWebView?

    override var canBecomeFirstResponder: Bool { true }

    func attach(webView: WKWebView) {
        guard currentWebView !== webView else { return }
        currentWebView?.removeFromSuperview()
        currentWebView = webView

        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
    }

    override var keyCommands: [UIKeyCommand]? {
        let specs: [(String, UIKeyModifierFlags, String)] = [
            ("l", .command, "Command Omnibar"),
            ("j", .command, "AI Side Drawer"),
            ("a", [.command, .shift], "ATLAS Vault Drawer"),
            ("i", [.command, .alternate], "Web Inspector"),
            ("w", [.command, .alternate], "Close DevDeck Tab"),
            ("w", .command, "Close File / Tab"),
            ("p", .command, "Quick Open"),
            ("p", [.command, .shift], "Command Palette"),
            ("n", .command, "New File"),
            ("s", .command, "Save"),
            ("k", .command, "Chord / Clear"),
            ("b", .command, "Toggle Sidebar"),
            ("f", .command, "Find"),
            ("f", [.command, .shift], "Find in Files"),
            ("z", .command, "Undo"),
            ("z", [.command, .shift], "Redo"),
            ("t", .command, "New Browser Tab"),
            ("`", .control, "Toggle Terminal"),
            (UIKeyCommand.inputEscape, [], "Escape"),
        ]

        return specs.map { input, modifiers, title in
            let cmd = UIKeyCommand(
                title: title,
                action: #selector(handleCapturedKeyCommand(_:)),
                input: input,
                modifierFlags: modifiers
            )
            cmd.wantsPriorityOverSystemBehavior = true
            return cmd
        }
    }

    @objc private func handleCapturedKeyCommand(_ sender: UIKeyCommand) {
        guard let input = sender.input else { return }
        onKeyCommand?(input, sender.modifierFlags)
    }
}
