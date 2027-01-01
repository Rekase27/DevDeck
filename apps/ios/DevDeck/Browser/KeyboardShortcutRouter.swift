import Foundation
import UIKit

enum ShellAction: Equatable {
    case openOmnibar
    case newTab
    case closeTab
    case toggleAiDrawer
    case toggleAtlasDrawer
    case toggleInspector
    case toggleFullscreen
    case toggleFindInPage
}

enum KeyRouteDecision: Equatable {
    case forwardToWebBridge(shortcutId: String, platform: String)
    case triggerShellAction(ShellAction)
    case passThrough
}

/// Pure hardware keyboard shortcut router matching docs/BRIDGE_CONTRACT.md v1.0.0.
/// Routes Cmd+W, Cmd+P, Cmd+Shift+P, Cmd+N, Cmd+S, Cmd+K, Cmd+B, Cmd+F, Cmd+Z, Ctrl+`, and Esc
/// directly into VS Code / ATLAS when in Remote IDE or ATLAS mode.
enum KeyboardShortcutRouter {
    static func route(
        tabType: TabType,
        input: String,
        modifiers: UIKeyModifierFlags
    ) -> KeyRouteDecision {
        let key = input.lowercased()
        let cmd = modifiers.contains(.command)
        let ctrl = modifiers.contains(.control)
        let shift = modifiers.contains(.shift)
        let alt = modifiers.contains(.alternate)

        // Global shell shortcuts
        if cmd && !shift && !alt && key == "l" { return .triggerShellAction(.openOmnibar) }
        if cmd && !shift && !alt && key == "j" { return .triggerShellAction(.toggleAiDrawer) }
        if cmd && shift && !alt && key == "a" { return .triggerShellAction(.toggleAtlasDrawer) }
        if cmd && alt && key == "i" { return .triggerShellAction(.toggleInspector) }
        if cmd && alt && key == "w" { return .triggerShellAction(.closeTab) }

        // Native SSH terminal receives raw key input directly
        if tabType == .ssh {
            return .passThrough
        }

        // Remote IDE & ATLAS PWA mode: forward editor shortcuts into shared/web-bridge
        if tabType == .remoteIDE || tabType == .atlasPWA {
            if ctrl && !cmd && !alt && key == "`" {
                return .forwardToWebBridge(shortcutId: "ctrl+backtick", platform: "apple")
            }
            if (input == UIKeyCommand.inputEscape || key == "\u{1B}") && !cmd && !alt {
                return .forwardToWebBridge(shortcutId: "esc", platform: "apple")
            }
            if cmd && !alt {
                switch (key, shift) {
                case ("w", false): return .forwardToWebBridge(shortcutId: "cmd+w", platform: "apple")
                case ("p", false): return .forwardToWebBridge(shortcutId: "cmd+p", platform: "apple")
                case ("p", true):  return .forwardToWebBridge(shortcutId: "cmd+shift+p", platform: "apple")
                case ("n", false): return .forwardToWebBridge(shortcutId: "cmd+n", platform: "apple")
                case ("s", false): return .forwardToWebBridge(shortcutId: "cmd+s", platform: "apple")
                case ("k", false): return .forwardToWebBridge(shortcutId: "cmd+k", platform: "apple")
                case ("b", false): return .forwardToWebBridge(shortcutId: "cmd+b", platform: "apple")
                case ("f", false): return .forwardToWebBridge(shortcutId: "cmd+f", platform: "apple")
                case ("f", true):  return .forwardToWebBridge(shortcutId: "cmd+shift+f", platform: "apple")
                case ("z", false): return .forwardToWebBridge(shortcutId: "cmd+z", platform: "apple")
                case ("z", true):  return .forwardToWebBridge(shortcutId: "cmd+shift+z", platform: "apple")
                default: break
                }
            }
            return .passThrough
        }

        // Standard / Private Browser mode
        if cmd && !shift && !alt {
            if key == "t" { return .triggerShellAction(.newTab) }
            if key == "w" { return .triggerShellAction(.closeTab) }
            if key == "f" { return .triggerShellAction(.toggleFindInPage) }
        }
        return .passThrough
    }
}
