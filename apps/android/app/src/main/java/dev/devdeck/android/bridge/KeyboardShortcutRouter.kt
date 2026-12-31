package dev.devdeck.android.bridge

import android.view.KeyEvent
import dev.devdeck.android.model.TabType

enum class ShellAction {
    OPEN_OMNIBAR,
    NEW_TAB,
    CLOSE_TAB,
    TOGGLE_AI_DRAWER,
    TOGGLE_ATLAS_DRAWER,
    TOGGLE_INSPECTOR,
    TOGGLE_FULLSCREEN,
}

sealed class KeyRouteDecision {
    data class ForwardToWebBridge(val shortcutId: String, val platform: String = "pc") : KeyRouteDecision()
    data class TriggerShellAction(val action: ShellAction) : KeyRouteDecision()
    data object PassThrough : KeyRouteDecision()
}

/**
 * Pure hardware keyboard shortcut router matching docs/BRIDGE_CONTRACT.md v1.0.0.
 * In REMOTE_IDE / ATLAS_PWA tabs, editor shortcuts (Ctrl/Cmd + W, P, Shift+P, N, S, K, B, F, Z, Ctrl+`, Esc)
 * are forwarded directly into the WebView via shared/web-bridge instead of closing or disrupting the shell.
 */
object KeyboardShortcutRouter {

    fun route(
        tabType: TabType,
        keyCode: Int,
        isCtrlPressed: Boolean,
        isMetaPressed: Boolean,
        isShiftPressed: Boolean,
        isAltPressed: Boolean,
    ): KeyRouteDecision {
        val primaryMod = isCtrlPressed || isMetaPressed
        val platform = if (isMetaPressed && !isCtrlPressed) "apple" else "pc"

        // Global shell shortcuts that work across all tab types
        if (primaryMod && !isShiftPressed && !isAltPressed && keyCode == KeyEvent.KEYCODE_L) {
            return KeyRouteDecision.TriggerShellAction(ShellAction.OPEN_OMNIBAR)
        }
        if (primaryMod && !isShiftPressed && !isAltPressed && keyCode == KeyEvent.KEYCODE_J) {
            return KeyRouteDecision.TriggerShellAction(ShellAction.TOGGLE_AI_DRAWER)
        }
        if (primaryMod && isShiftPressed && !isAltPressed && keyCode == KeyEvent.KEYCODE_A) {
            return KeyRouteDecision.TriggerShellAction(ShellAction.TOGGLE_ATLAS_DRAWER)
        }
        if (primaryMod && isAltPressed && keyCode == KeyEvent.KEYCODE_I) {
            return KeyRouteDecision.TriggerShellAction(ShellAction.TOGGLE_INSPECTOR)
        }
        if (primaryMod && isAltPressed && keyCode == KeyEvent.KEYCODE_W) {
            return KeyRouteDecision.TriggerShellAction(ShellAction.CLOSE_TAB)
        }
        if (keyCode == KeyEvent.KEYCODE_F11) {
            return KeyRouteDecision.TriggerShellAction(ShellAction.TOGGLE_FULLSCREEN)
        }

        // Native SSH tabs receive raw terminal input directly (never intercepted as WebView shortcuts)
        if (tabType == TabType.SSH) {
            return KeyRouteDecision.PassThrough
        }

        // Remote IDE & ATLAS PWA mode: forward VS Code / editor shortcuts to shared/web-bridge
        if (tabType == TabType.REMOTE_IDE || tabType == TabType.ATLAS_PWA) {
            if (isCtrlPressed && !isMetaPressed && !isAltPressed && keyCode == KeyEvent.KEYCODE_GRAVE) {
                return KeyRouteDecision.ForwardToWebBridge("ctrl+backtick", "pc")
            }
            if (keyCode == KeyEvent.KEYCODE_ESCAPE && !primaryMod && !isAltPressed) {
                return KeyRouteDecision.ForwardToWebBridge("esc", platform)
            }
            if (primaryMod && !isAltPressed) {
                val shortcut = when {
                    keyCode == KeyEvent.KEYCODE_W && !isShiftPressed -> "cmd+w"
                    keyCode == KeyEvent.KEYCODE_P && !isShiftPressed -> "cmd+p"
                    keyCode == KeyEvent.KEYCODE_P && isShiftPressed -> "cmd+shift+p"
                    keyCode == KeyEvent.KEYCODE_N && !isShiftPressed -> "cmd+n"
                    keyCode == KeyEvent.KEYCODE_S && !isShiftPressed -> "cmd+s"
                    keyCode == KeyEvent.KEYCODE_K && !isShiftPressed -> "cmd+k"
                    keyCode == KeyEvent.KEYCODE_B && !isShiftPressed -> "cmd+b"
                    keyCode == KeyEvent.KEYCODE_F && !isShiftPressed -> "cmd+f"
                    keyCode == KeyEvent.KEYCODE_F && isShiftPressed -> "cmd+shift+f"
                    keyCode == KeyEvent.KEYCODE_Z && !isShiftPressed -> "cmd+z"
                    keyCode == KeyEvent.KEYCODE_Z && isShiftPressed -> "cmd+shift+z"
                    else -> null
                }
                if (shortcut != null) {
                    return KeyRouteDecision.ForwardToWebBridge(shortcut, platform)
                }
            }
            return KeyRouteDecision.PassThrough
        }

        // Standard / Private Browser mode
        if (primaryMod && !isShiftPressed && !isAltPressed) {
            when (keyCode) {
                KeyEvent.KEYCODE_T -> return KeyRouteDecision.TriggerShellAction(ShellAction.NEW_TAB)
                KeyEvent.KEYCODE_W -> return KeyRouteDecision.TriggerShellAction(ShellAction.CLOSE_TAB)
            }
        }
        return KeyRouteDecision.PassThrough
    }
}
