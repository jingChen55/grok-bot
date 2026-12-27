package com.grokbot.android.ui.theme

import android.app.Activity
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.grokbot.android.ui.state.AppThemeMode

private val GrokTypography = Typography(
    titleLarge = TextStyle(
        fontWeight = FontWeight.Bold,
        fontSize = 18.sp,
        lineHeight = 24.sp,
        letterSpacing = (-0.3).sp
    ),
    titleMedium = TextStyle(
        fontWeight = FontWeight.SemiBold,
        fontSize = 15.sp,
        lineHeight = 21.sp,
        letterSpacing = (-0.2).sp
    ),
    bodyMedium = TextStyle(
        fontWeight = FontWeight.Normal,
        fontSize = 14.sp,
        lineHeight = 22.sp
    ),
    bodySmall = TextStyle(
        fontWeight = FontWeight.Normal,
        fontSize = 12.sp,
        lineHeight = 18.sp
    ),
    labelMedium = TextStyle(
        fontWeight = FontWeight.Medium,
        fontSize = 12.sp,
        lineHeight = 16.sp
    ),
    labelSmall = TextStyle(
        fontFamily = FontFamily.Monospace,
        fontWeight = FontWeight.Medium,
        fontSize = 11.sp,
        lineHeight = 14.sp
    )
)

@Composable
fun GrokBotTheme(
    mode: AppThemeMode,
    content: @Composable () -> Unit
) {
    val palette = paletteFor(mode)
    val view = LocalView.current
    if (!view.isInEditMode) {
        SideEffect {
            val window = (view.context as? Activity)?.window ?: return@SideEffect
            val controller = WindowCompat.getInsetsController(window, view)
            controller.isAppearanceLightStatusBars = !palette.isDark
            controller.isAppearanceLightNavigationBars = !palette.isDark
        }
    }

    val colorScheme = if (palette.isDark) {
        darkColorScheme(
            primary = palette.ctaBg,
            onPrimary = palette.ctaFg,
            background = palette.bg,
            onBackground = palette.ink1,
            surface = palette.surface1,
            onSurface = palette.ink1,
            surfaceVariant = palette.surface2,
            onSurfaceVariant = palette.ink2,
            outline = palette.hairlineStrong
        )
    } else {
        lightColorScheme(
            primary = palette.ctaBg,
            onPrimary = palette.ctaFg,
            background = palette.bg,
            onBackground = palette.ink1,
            surface = palette.surface1,
            onSurface = palette.ink1,
            surfaceVariant = palette.surface2,
            onSurfaceVariant = palette.ink2,
            outline = palette.hairlineStrong
        )
    }

    CompositionLocalProvider(LocalObsidianPalette provides palette) {
        MaterialTheme(
            colorScheme = colorScheme,
            typography = GrokTypography,
            content = content
        )
    }
}
