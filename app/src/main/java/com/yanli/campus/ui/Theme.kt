@file:OptIn(androidx.compose.material3.ExperimentalMaterial3ExpressiveApi::class)

package com.yanli.campus.ui

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.MotionScheme
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat

/** 与 Flutter 主线一致的种子色，界面颜色统一走 MaterialTheme.colorScheme。 */
val SeedBlue = Color(0xFF3D5AFE)
val SuccessGreen = Color(0xFF2E7D5B)
val DangerRed = Color(0xFFBA1A1A)
val WarnOrange = Color(0xFF8A5100)

private val LightColors = lightColorScheme(
    primary = Color(0xFF555C8C),
    onPrimary = Color(0xFFFAF8FF),
    primaryContainer = Color(0xFFBFC6FD),
    onPrimaryContainer = Color(0xFF373F6D),
    inversePrimary = Color(0xFFBFC4EE),
    secondary = Color(0xFF5C5E72),
    onSecondary = Color(0xFFFAF8FF),
    secondaryContainer = Color(0xFFE0E1F9),
    onSecondaryContainer = Color(0xFF4E5065),
    tertiary = Color(0xFF71557C),
    onTertiary = Color(0xFFFFF7FC),
    tertiaryContainer = Color(0xFFF1CEFC),
    onTertiaryContainer = Color(0xFF5D4368),
    background = Color(0xFFF4F6FB),
    onBackground = Color(0xFF31323B),
    surface = Color(0xFFFBF8FE),
    onSurface = Color(0xFF31323B),
    surfaceVariant = Color(0xFFE3E1ED),
    onSurfaceVariant = Color(0xFF5E5E68),
    surfaceTint = Color(0xFF555C8C),
    inverseSurface = Color(0xFF303038),
    inverseOnSurface = Color(0xFFF3EFF7),
    error = Color(0xFFBA1A1A),
    onError = Color(0xFFFFFFFF),
    errorContainer = Color(0xFFFFDAD6),
    onErrorContainer = Color(0xFF410002),
    outline = Color(0xFF7A7A84),
    outlineVariant = Color(0xFFB2B1BC),
    scrim = Color(0xFF000000),
    surfaceBright = Color(0xFFFBF8FE),
    surfaceDim = Color(0xFFDBD9E0),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFFBF8FE),
    surfaceContainer = Color(0xFFF4F2FA),
    surfaceContainerHigh = Color(0xFFEDEBF4),
    surfaceContainerHighest = Color(0xFFE7E5EE),
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFFBFC4EE),
    onPrimary = Color(0xFF383E61),
    primaryContainer = Color(0xFF4B5074),
    onPrimaryContainer = Color(0xFFDFE1FF),
    inversePrimary = Color(0xFF555C8C),
    secondary = Color(0xFFC4C5DD),
    onSecondary = Color(0xFF3D3F52),
    secondaryContainer = Color(0xFF383A4D),
    onSecondaryContainer = Color(0xFFBCBED5),
    tertiary = Color(0xFFDDB9E9),
    onTertiary = Color(0xFF3E2649),
    tertiaryContainer = Color(0xFF5D4368),
    onTertiaryContainer = Color(0xFFF1CEFC),
    background = Color(0xFF10131A),
    onBackground = Color(0xFFE6E4F0),
    surface = Color(0xFF10131A),
    onSurface = Color(0xFFE6E4F0),
    surfaceVariant = Color(0xFF24252E),
    onSurfaceVariant = Color(0xFFABAAB5),
    surfaceTint = Color(0xFFBFC4EE),
    inverseSurface = Color(0xFFE6E4F0),
    inverseOnSurface = Color(0xFF303038),
    error = Color(0xFFFFB4AB),
    onError = Color(0xFF690005),
    errorContainer = Color(0xFF93000A),
    onErrorContainer = Color(0xFFFFDAD6),
    outline = Color(0xFF75747F),
    outlineVariant = Color(0xFF474750),
    scrim = Color(0xFF000000),
    surfaceBright = Color(0xFF39383F),
    surfaceDim = Color(0xFF10131A),
    surfaceContainerLowest = Color(0xFF181C26),
    surfaceContainerLow = Color(0xFF151922),
    surfaceContainer = Color(0xFF1B1E28),
    surfaceContainerHigh = Color(0xFF20242F),
    surfaceContainerHighest = Color(0xFF262A36),
)

private val AppTypography = Typography(
    displayLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 57.sp, lineHeight = 64.sp, letterSpacing = (-0.25).sp),
    displayMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 45.sp, lineHeight = 52.sp),
    displaySmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 36.sp, lineHeight = 44.sp),
    headlineLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 32.sp, lineHeight = 40.sp),
    headlineMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 27.sp, lineHeight = 34.sp),
    headlineSmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 23.sp, lineHeight = 30.sp),
    titleLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 20.sp, lineHeight = 28.sp),
    titleMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 16.sp, lineHeight = 24.sp, letterSpacing = 0.1.sp),
    titleSmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 14.sp, lineHeight = 20.sp, letterSpacing = 0.1.sp),
    bodyLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 16.sp, lineHeight = 24.sp, letterSpacing = 0.15.sp),
    bodyMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 14.sp, lineHeight = 20.sp, letterSpacing = 0.1.sp),
    bodySmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 12.sp, lineHeight = 17.sp, letterSpacing = 0.2.sp),
    labelLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 14.sp, lineHeight = 20.sp, letterSpacing = 0.1.sp),
    labelMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 12.sp, lineHeight = 16.sp, letterSpacing = 0.3.sp),
    labelSmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 11.sp, lineHeight = 15.sp, letterSpacing = 0.3.sp),
)

val AppShapes = Shapes(
    extraSmall = RoundedCornerShape(6.dp),
    small = RoundedCornerShape(10.dp),
    medium = RoundedCornerShape(14.dp),
    large = RoundedCornerShape(18.dp),
    extraLarge = RoundedCornerShape(28.dp),
)

@Composable
fun YanliTheme(mode: String, content: @Composable () -> Unit) {
    val dark = when (mode) {
        "dark" -> true
        "light" -> false
        else -> isSystemInDarkTheme()
    }
    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as Activity).window
            WindowCompat.getInsetsController(window, view).isAppearanceLightStatusBars = !dark
            WindowCompat.getInsetsController(window, view).isAppearanceLightNavigationBars = !dark
        }
    }
    MaterialTheme(
        colorScheme = if (dark) DarkColors else LightColors,
        typography = AppTypography,
        shapes = AppShapes,
        motionScheme = MotionScheme.expressive(),
        content = content,
    )
}