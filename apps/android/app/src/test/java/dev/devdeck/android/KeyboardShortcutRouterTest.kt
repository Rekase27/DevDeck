package dev.devdeck.android

import android.view.KeyEvent
import dev.devdeck.android.bridge.KeyRouteDecision
import dev.devdeck.android.bridge.KeyboardShortcutRouter
import dev.devdeck.android.bridge.ShellAction
import dev.devdeck.android.model.TabType
import org.junit.Assert.assertEquals
import org.junit.Test

class KeyboardShortcutRouterTest {

    @Test
    fun remoteIdeForwardsVsCodeShortcutsToWebBridge() {
        val w = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_W, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.ForwardToWebBridge("cmd+w", "pc"), w)

        val p = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_P, isCtrlPressed = false, isMetaPressed = true, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.ForwardToWebBridge("cmd+p", "apple"), p)

        val palette = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_P, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = true, isAltPressed = false)
        assertEquals(KeyRouteDecision.ForwardToWebBridge("cmd+shift+p", "pc"), palette)

        val term = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_GRAVE, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.ForwardToWebBridge("ctrl+backtick", "pc"), term)

        val esc = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_ESCAPE, isCtrlPressed = false, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.ForwardToWebBridge("esc", "pc"), esc)
    }

    @Test
    fun browserModeUsesNativeBrowserShortcuts() {
        val close = KeyboardShortcutRouter.route(TabType.BROWSER, KeyEvent.KEYCODE_W, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.TriggerShellAction(ShellAction.CLOSE_TAB), close)

        val newTab = KeyboardShortcutRouter.route(TabType.BROWSER, KeyEvent.KEYCODE_T, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.TriggerShellAction(ShellAction.NEW_TAB), newTab)
    }

    @Test
    fun globalShellShortcutsWorkEverywhereAndSshPassesRawKeysThrough() {
        val omnibar = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_L, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.TriggerShellAction(ShellAction.OPEN_OMNIBAR), omnibar)

        val ai = KeyboardShortcutRouter.route(TabType.SSH, KeyEvent.KEYCODE_J, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.TriggerShellAction(ShellAction.TOGGLE_AI_DRAWER), ai)

        val atlas = KeyboardShortcutRouter.route(TabType.REMOTE_IDE, KeyEvent.KEYCODE_A, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = true, isAltPressed = false)
        assertEquals(KeyRouteDecision.TriggerShellAction(ShellAction.TOGGLE_ATLAS_DRAWER), atlas)

        val sshCtrlC = KeyboardShortcutRouter.route(TabType.SSH, KeyEvent.KEYCODE_C, isCtrlPressed = true, isMetaPressed = false, isShiftPressed = false, isAltPressed = false)
        assertEquals(KeyRouteDecision.PassThrough, sshCtrlC)
    }
}
