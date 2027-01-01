import Foundation
import UIKit
import XCTest
@testable import DevDeck

final class DevDeckTests: XCTestCase {

    // MARK: - KeyboardShortcutRouter

    func testKeyboardRouterForwardsIdeShortcuts() {
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "w", modifiers: [.command]),
            .forwardToWebBridge(shortcutId: "cmd+w", platform: "apple")
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "p", modifiers: [.command]),
            .forwardToWebBridge(shortcutId: "cmd+p", platform: "apple")
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "p", modifiers: [.command, .shift]),
            .forwardToWebBridge(shortcutId: "cmd+shift+p", platform: "apple")
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "`", modifiers: [.control]),
            .forwardToWebBridge(shortcutId: "ctrl+backtick", platform: "apple")
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: UIKeyCommand.inputEscape, modifiers: []),
            .forwardToWebBridge(shortcutId: "esc", platform: "apple")
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .atlasPWA, input: "k", modifiers: [.command]),
            .forwardToWebBridge(shortcutId: "cmd+k", platform: "apple")
        )
    }

    func testKeyboardRouterHandlesBrowserAndGlobalShellActions() {
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .browser, input: "w", modifiers: [.command]),
            .triggerShellAction(.closeTab)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .browser, input: "t", modifiers: [.command]),
            .triggerShellAction(.newTab)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .browser, input: "f", modifiers: [.command]),
            .triggerShellAction(.toggleFindInPage)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "f", modifiers: [.command]),
            .forwardToWebBridge(shortcutId: "cmd+f", platform: "apple")
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "l", modifiers: [.command]),
            .triggerShellAction(.openOmnibar)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .remoteIDE, input: "j", modifiers: [.command]),
            .triggerShellAction(.toggleAiDrawer)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .browser, input: "a", modifiers: [.command, .shift]),
            .triggerShellAction(.toggleAtlasDrawer)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .browser, input: "i", modifiers: [.command, .alternate]),
            .triggerShellAction(.toggleInspector)
        )
        XCTAssertEqual(
            KeyboardShortcutRouter.route(tabType: .ssh, input: "c", modifiers: [.control]),
            .passThrough
        )
    }

    // MARK: - BridgeProtocol

    func testBridgeProtocolBuildsValidRequestAndParsesMessages() {
        let req = BridgeProtocol.buildRequest(
            command: "keyboard.dispatch",
            payload: ["shortcutId": "cmd+p", "platform": "apple"],
            id: "req-test-1"
        )
        XCTAssertNotNil(req)
        XCTAssertEqual(req?.id, "req-test-1")
        XCTAssertTrue(req?.json.contains("\"version\":\"1.0.0\"") == true)
        XCTAssertTrue(req?.json.contains("\"command\":\"keyboard.dispatch\"") == true)

        let okResponse = """
        {"kind":"response","version":"1.0.0","id":"req-1","ok":true,"result":{"dispatched":true}}
        """
        if case let .response(id, ok, result, errorCode, _) = BridgeProtocol.parseIncoming(okResponse) {
            XCTAssertEqual(id, "req-1")
            XCTAssertTrue(ok)
            XCTAssertEqual(result?["dispatched"] as? Bool, true)
            XCTAssertNil(errorCode)
        } else {
            XCTFail("Expected response envelope")
        }

        let eventMsg = """
        {"kind":"event","version":"1.0.0","event":"bridge.ready","payload":{"bridgeVersion":"1.0.0"}}
        """
        if case let .event(name, payload) = BridgeProtocol.parseIncoming(eventMsg) {
            XCTAssertEqual(name, "bridge.ready")
            XCTAssertEqual(payload["bridgeVersion"] as? String, "1.0.0")
        } else {
            XCTFail("Expected event envelope")
        }
    }

    // MARK: - AtlasVaultService

    func testAtlasVaultPathValidationEnforcesAdditiveSafety() throws {
        XCTAssertEqual(try AtlasVaultService.validateVaultPath("DevDeck/My Clip.md"), "DevDeck/My Clip.md")

        let forbiddenPaths = [
            "",
            "/etc/passwd.md",
            "DevDeck/../secret.md",
            "DevDeck\\note.md",
            ".atlas/config.md",
            ".ATLAS/index.md",
            ".trash/old.md",
            "DevDeck/note.txt",
            "DevDeck/bad\u{0007}name.md",
        ]
        for path in forbiddenPaths {
            XCTAssertThrowsError(try AtlasVaultService.validateVaultPath(path), "Expected path to be rejected: \(path)")
        }
    }

    func testAtlasVaultParseOwnerRepo() throws {
        let parsed1 = try AtlasVaultService.parseOwnerRepo("octocat/my-vault")
        XCTAssertEqual(parsed1.owner, "octocat")
        XCTAssertEqual(parsed1.repo, "my-vault")

        let parsed2 = try AtlasVaultService.parseOwnerRepo("https://github.com/octocat/my-vault.git")
        XCTAssertEqual(parsed2.owner, "octocat")
        XCTAssertEqual(parsed2.repo, "my-vault")

        XCTAssertThrowsError(try AtlasVaultService.parseOwnerRepo("invalid-repo"))
    }

    // MARK: - KnownHostsStore (TOFU)

    func testKnownHostsStoreEnforcesTofuAndDetectsMismatch() {
        let store = KnownHostsStore(fileURL: nil, persist: false)
        let key1 = Data("ssh-ed25519-key-material-v1".utf8)
        let key2 = Data("ssh-ed25519-key-material-v2-changed".utf8)

        let first = store.verify(host: "dev.example.com", port: 22, keyType: "ssh-ed25519", keyData: key1)
        guard case .newHost(let fp1) = first else {
            return XCTFail("Expected .newHost on first connection")
        }
        XCTAssertTrue(fp1.hasPrefix("SHA256:"))

        store.pin(host: "dev.example.com", port: 22, keyType: "ssh-ed25519", keyData: key1)
        XCTAssertEqual(
            store.verify(host: "DEV.EXAMPLE.COM", port: 22, keyType: "ssh-ed25519", keyData: key1),
            .trusted
        )

        let changed = store.verify(host: "dev.example.com", port: 22, keyType: "ssh-ed25519", keyData: key2)
        if case let .mismatch(expected, actual) = changed {
            XCTAssertEqual(expected, fp1)
            XCTAssertNotEqual(expected, actual)
        } else {
            XCTFail("Expected .mismatch when host key changes")
        }
    }

    // MARK: - WorkspaceStore

    func testWorkspaceBackupEncodeDecodeRoundTrip() throws {
        var backup = WorkspaceBackup()
        backup.servers = [SavedServer(name: "Homelab", url: "https://code.example.ts.net", provider: "code-server")]
        backup.sshProfiles = [SshProfile(name: "VPS", host: "100.64.0.2", port: 22, username: "dev", authType: .privateKey)]
        backup.bookmarks = [BookmarkItem(title: "Localhost", url: "http://localhost:3000")]
        backup.settings.atlasPwaUrl = "https://your-atlas-pwa.example.com"
        backup.settings.atlasVaultRepo = "your-username/your-atlas-vault"
        backup.settings.keepScreenAwake = true

        let encoded = try WorkspaceStore.encode(backup)
        let decoded = try WorkspaceStore.decode(encoded)
        XCTAssertEqual(decoded, backup)
    }
}
