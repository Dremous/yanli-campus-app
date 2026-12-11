package com.yanli.campus.ui

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat

val SeedBlue = Color(0xFF3D5AFE)
val LightBackground = Color(0xFFF4F6FB)
val DarkBackground = Color(0xFF10131A)
val LightCard = Color(0xFFFFFFFF)
val DarkCard = Color(0xFF181C26)
val TextPrimary = Color(0xFF1B1F2A)
val TextSecondary = Color(0xFF6B7280)
val DarkTextPrimary = Color(0xFFE8EAF0)
val DarkTextSecondary = Color(0xFF9AA3B2)
val SuccessGreen = Color(0xFF14A36F)
val DangerRed = Color(0xFFD92D20)
val WarnOrange = Color(0xFFF79009)

private val LightColors = lightColorScheme(
    primary = SeedBlue,
    onPrimary = Color.White,
    primaryContainer = Color(0xFFE6EAFF),
    onPrimaryContainer = Color(0xFF1B2A8A),
    secondary = Color(0xFF5B6B9E),
    onSecondary = Color.White,
    background = LightBackground,
    onBackground = TextPrimary,
    surface = LightCard,
    onSurface = TextPrimary,
    surfaceVariant = Color(0xFFF0F2F8),
    onSurfaceVariant = TextSecondary,
    outline = Color(0xFFDDE1EB),
    error = DangerRed,
    onError = Color.White,
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFF8C9EFF),
    onPrimary = Color(0xFF0D1B66),
    primaryContainer = Color(0xFF28336B),
    onPrimaryContainer = Color(0xFFDDE1FF),
    secondary = Color(0xFFB3BFE3),
    onSecondary = Color(0xFF1B2545),
    background = DarkBackground,
    onBackground = DarkTextPrimary,
    surface = DarkCard,
    onSurface = DarkTextPrimary,
    surfaceVariant = Color(0xFF1E2430),
    onSurfaceVariant = DarkTextSecondary,
    outline = Color(0xFF2D3442),
    error = Color(0xFFFF8A80),
    onError = Color(0xFF3B0906),
)

val AppShapes = Shapes(
    extraSmall = RoundedCornerShape(8.dp),
    small = RoundedCornerShape(10.dp),
    medium = RoundedCornerShape(14.dp),
    large = RoundedCornerShape(18.dp),
    extraLarge = RoundedCornerShape(24.dp),
)

@Composable
fun YanliTheme(mode: String, content: @Composable () -> Unit) {
    val dark = when (mode) {
        "dark" -> true
        "light" -> false
        else -> isSystemInDarkTheme()
    }
    val colors = if (dark) DarkColors else LightColors
    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as Activity).window
            window.statusBarColor = Color.Transparent.toArgb()
            window.navigationBarColor = Color.Transparent.toArgb()
            WindowCompat.getInsetsController(window, view).isAppearanceLightStatusBars = !dark
            WindowCompat.getInsetsController(window, view).isAppearanceLightNavigationBars = !dark
        }
    }
    MaterialTheme(colorScheme = colors, shapes = AppShapes, content = content)
}
