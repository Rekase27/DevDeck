package dev.devdeck.android

import android.annotation.SuppressLint
import android.os.Bundle
import android.view.KeyEvent
import android.view.WindowManager
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.lifecycleScope
import dev.devdeck.android.services.BiometricLockHelper
import dev.devdeck.android.ui.DevDeckScreen
import dev.devdeck.android.ui.DevDeckViewModel
import dev.devdeck.android.ui.theme.DevDeckTheme
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

class MainActivity : FragmentActivity() {

    private val viewModel: DevDeckViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        lifecycleScope.launch {
            viewModel.uiState
                .map { it.settings.keepScreenAwake }
                .distinctUntilChanged()
                .collect { keepAwake ->
                    if (keepAwake) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
        }

        if (viewModel.uiState.value.isLocked) {
            triggerBiometricUnlock()
        }

        setContent {
            DevDeckTheme {
                DevDeckScreen(
                    viewModel = viewModel,
                    onRequestBiometricUnlock = ::triggerBiometricUnlock,
                )
            }
        }
    }

    @SuppressLint("RestrictedApi")
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN) {
            val handled = viewModel.handleHardwareKey(
                keyCode = event.keyCode,
                isCtrl = event.isCtrlPressed,
                isMeta = event.isMetaPressed,
                isShift = event.isShiftPressed,
                isAlt = event.isAltPressed,
            )
            if (handled) return true
        }
        return super.dispatchKeyEvent(event)
    }

    private fun triggerBiometricUnlock() {
        BiometricLockHelper.authenticate(this) { ok ->
            if (ok) viewModel.unlockApp()
        }
    }
}
