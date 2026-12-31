package dev.devdeck.android.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

object DevDeckColors {
    val Bg = Color(0xFF0B1020)
    val Surface = Color(0xFF131B2E)
    val SurfaceElevated = Color(0xFF1A2540)
    val Border = Color(0xFF24304D)
    val TextPrimary = Color(0xFFF8FAFC)
    val TextMuted = Color(0xFF94A3B8)
    val Sky = Color(0xFF38BDF8)
    val Violet = Color(0xFFA78BFA)
    val Emerald = Color(0xFF34D399)
    val Amber = Color(0xFFFBBF24)
    val Rose = Color(0xFFFB7185)
    val Teal = Color(0xFF2DD4BF)
}

private val DevDeckColorScheme = darkColorScheme(
    primary = DevDeckColors.Sky,
    onPrimary = Color(0xFF041221),
    secondary = DevDeckColors.Violet,
    onSecondary = Color(0xFF130B29),
    tertiary = DevDeckColors.Teal,
    onTertiary = Color(0xFF041F1C),
    background = DevDeckColors.Bg,
    onBackground = DevDeckColors.TextPrimary,
    surface = DevDeckColors.Surface,
    onSurface = DevDeckColors.TextPrimary,
    surfaceVariant = DevDeckColors.SurfaceElevated,
    onSurfaceVariant = DevDeckColors.TextMuted,
    outline = DevDeckColors.Border,
    error = DevDeckColors.Rose,
    onError = Color(0xFF2A0710),
)

@Composable
fun DevDeckTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = DevDeckColorScheme,
        content = content,
    )
}
