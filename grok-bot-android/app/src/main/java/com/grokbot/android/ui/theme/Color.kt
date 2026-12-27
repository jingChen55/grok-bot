package com.grokbot.android.ui.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import com.grokbot.android.ui.state.AppThemeMode

@Immutable
data class ObsidianPalette(
    val isDark: Boolean,
    val bg: Color,
    val surface1: Color,
    val surface2: Color,
    val surface3: Color,
    val hairline: Color,
    val hairlineStrong: Color,
    val ink1: Color,
    val ink2: Color,
    val ink3: Color,
    val ctaBg: Color,
    val ctaFg: Color,
    val userBubble: Color,
    val cyan: Color,
    val cyanSoft: Color,
    val violet: Color,
    val violetSoft: Color,
    val ember: Color,
    val emberSoft: Color,
    val emerald: Color,
    val emeraldSoft: Color,
    val rose: Color,
    val roseSoft: Color,
    val claudeAccent: Color,
    val codexAccent: Color,
    val codeBg: Color
)

// 1. 极曜纯黑 (OLED Pure Black)
val OledObsidianPalette = ObsidianPalette(
    isDark = true,
    bg = Color(0xFF000000),
    surface1 = Color(0xFF0B0C10),
    surface2 = Color(0xFF14161D),
    surface3 = Color(0xFF1E212B),
    hairline = Color(0x18FFFFFF),
    hairlineStrong = Color(0x2EFFFFFF),
    ink1 = Color(0xFFF7F8FA),
    ink2 = Color(0xFF98A0B0),
    ink3 = Color(0xFF5E6676),
    ctaBg = Color(0xFFFFFFFF),
    ctaFg = Color(0xFF050608),
    userBubble = Color(0xFF1C202B),
    cyan = Color(0xFF38BDF8),
    cyanSoft = Color(0x2238BDF8),
    violet = Color(0xFFA78BFA),
    violetSoft = Color(0x24A78BFA),
    ember = Color(0xFFFB923C),
    emberSoft = Color(0x26FB923C),
    emerald = Color(0xFF34D399),
    emeraldSoft = Color(0x2434D399),
    rose = Color(0xFFF87171),
    roseSoft = Color(0x24F87171),
    claudeAccent = Color(0xFFF59E0B),
    codexAccent = Color(0xFF34D399),
    codeBg = Color(0xFF08090D)
)

// 2. 石墨钛灰 (Titanium Graphite)
val GraphiteObsidianPalette = OledObsidianPalette.copy(
    bg = Color(0xFF0F1116),
    surface1 = Color(0xFF161922),
    surface2 = Color(0xFF1F232F),
    surface3 = Color(0xFF282D3C),
    userBubble = Color(0xFF262B3A),
    cyan = Color(0xFF60A5FA),
    cyanSoft = Color(0x2460A5FA)
)

// 3. 深海星蓝 (Deep Midnight)
val MidnightPalette = OledObsidianPalette.copy(
    bg = Color(0xFF050A14),
    surface1 = Color(0xFF0B1324),
    surface2 = Color(0xFF13203A),
    surface3 = Color(0xFF1C2E52),
    hairline = Color(0x2060A5FA),
    hairlineStrong = Color(0x3D60A5FA),
    ink1 = Color(0xFFF0F6FF),
    ink2 = Color(0xFF93A8CC),
    ink3 = Color(0xFF586E94),
    ctaBg = Color(0xFF38BDF8),
    ctaFg = Color(0xFF030B17),
    userBubble = Color(0xFF162848),
    cyan = Color(0xFF22D3EE),
    cyanSoft = Color(0x2422D3EE),
    codeBg = Color(0xFF040812)
)

// 4. 极客翡翠 (Terminal Emerald)
val EmeraldTerminalPalette = OledObsidianPalette.copy(
    bg = Color(0xFF040B09),
    surface1 = Color(0xFF091612),
    surface2 = Color(0xFF10241E),
    surface3 = Color(0xFF17352B),
    hairline = Color(0x2034D399),
    hairlineStrong = Color(0x3D34D399),
    ink1 = Color(0xFFECFDF5),
    ink2 = Color(0xFF8BB7A7),
    ink3 = Color(0xFF4F7A6B),
    ctaBg = Color(0xFF34D399),
    ctaFg = Color(0xFF03150E),
    userBubble = Color(0xFF132C24),
    cyan = Color(0xFF2DD4BF),
    cyanSoft = Color(0x242DD4BF),
    codeBg = Color(0xFF040907)
)

// 5. 熔岩琥珀 (Solar Ember)
val SolarAmberPalette = OledObsidianPalette.copy(
    bg = Color(0xFF0C0907),
    surface1 = Color(0xFF16110E),
    surface2 = Color(0xFF221A14),
    surface3 = Color(0xFF31251C),
    hairline = Color(0x22FB923C),
    hairlineStrong = Color(0x40FB923C),
    ink1 = Color(0xFFFFF7ED),
    ink2 = Color(0xFFBBA390),
    ink3 = Color(0xFF7C6656),
    ctaBg = Color(0xFFFB923C),
    ctaFg = Color(0xFF140903),
    userBubble = Color(0xFF2B1F17),
    cyan = Color(0xFFFBBF24),
    cyanSoft = Color(0x24FBBF24),
    codeBg = Color(0xFF090705)
)

// 6. 星云冷紫 (Nebula Violet)
val NebulaVioletPalette = OledObsidianPalette.copy(
    bg = Color(0xFF090712),
    surface1 = Color(0xFF120E22),
    surface2 = Color(0xFF1D1736),
    surface3 = Color(0xFF2A214B),
    hairline = Color(0x24A78BFA),
    hairlineStrong = Color(0x42A78BFA),
    ink1 = Color(0xFFF5F3FF),
    ink2 = Color(0xFFA99EC7),
    ink3 = Color(0xFF6B608A),
    ctaBg = Color(0xFFC4B5FD),
    ctaFg = Color(0xFF110A24),
    userBubble = Color(0xFF231C40),
    cyan = Color(0xFFA78BFA),
    cyanSoft = Color(0x26A78BFA),
    violet = Color(0xFFE879F9),
    violetSoft = Color(0x24E879F9),
    codeBg = Color(0xFF07050E)
)

// 7. 绯红碳纤 (Crimson Carbon)
val CrimsonCarbonPalette = OledObsidianPalette.copy(
    bg = Color(0xFF0C0709),
    surface1 = Color(0xFF160E12),
    surface2 = Color(0xFF24161D),
    surface3 = Color(0xFF342029),
    hairline = Color(0x24F43F5E),
    hairlineStrong = Color(0x42F43F5E),
    ink1 = Color(0xFFFFF1F2),
    ink2 = Color(0xFFB899A2),
    ink3 = Color(0xFF7B5D66),
    ctaBg = Color(0xFFFB7185),
    ctaFg = Color(0xFF18060A),
    userBubble = Color(0xFF2D1922),
    cyan = Color(0xFFF43F5E),
    cyanSoft = Color(0x24F43F5E),
    codeBg = Color(0xFF090507)
)

// 8. 北欧冰霜 (Nord Frost)
val NordFrostPalette = OledObsidianPalette.copy(
    bg = Color(0xFF1A1F29),
    surface1 = Color(0xFF222835),
    surface2 = Color(0xFF2B3344),
    surface3 = Color(0xFF364055),
    hairline = Color(0x2088C0D0),
    hairlineStrong = Color(0x3A88C0D0),
    ink1 = Color(0xFFECEFF4),
    ink2 = Color(0xFFB0BACB),
    ink3 = Color(0xFF768298),
    ctaBg = Color(0xFF88C0D0),
    ctaFg = Color(0xFF131822),
    userBubble = Color(0xFF2E384B),
    cyan = Color(0xFF88C0D0),
    cyanSoft = Color(0x2688C0D0),
    violet = Color(0xFFB48EAD),
    violetSoft = Color(0x26B48EAD),
    emerald = Color(0xFFA3BE8C),
    emeraldSoft = Color(0x26A3BE8C),
    ember = Color(0xFFD08770),
    emberSoft = Color(0x26D08770),
    codeBg = Color(0xFF151922)
)

// 9. 日光纸白 (Daylight Crisp)
val DaylightPalette = ObsidianPalette(
    isDark = false,
    bg = Color(0xFFF8F9FB),
    surface1 = Color(0xFFFFFFFF),
    surface2 = Color(0xFFF1F3F7),
    surface3 = Color(0xFFE6E9F0),
    hairline = Color(0x160F172A),
    hairlineStrong = Color(0x2B0F172A),
    ink1 = Color(0xFF0B0D12),
    ink2 = Color(0xFF535C6E),
    ink3 = Color(0xFF858E9F),
    ctaBg = Color(0xFF0B0D12),
    ctaFg = Color(0xFFFFFFFF),
    userBubble = Color(0xFFECEFF5),
    cyan = Color(0xFF0284C7),
    cyanSoft = Color(0x1A0284C7),
    violet = Color(0xFF7C3AED),
    violetSoft = Color(0x1A7C3AED),
    ember = Color(0xFFEA580C),
    emberSoft = Color(0x1AEA580C),
    emerald = Color(0xFF059669),
    emeraldSoft = Color(0x1A059669),
    rose = Color(0xFFDC2626),
    roseSoft = Color(0x1ADC2626),
    claudeAccent = Color(0xFFD97706),
    codexAccent = Color(0xFF059669),
    codeBg = Color(0xFF0E1117)
)

// 10. 暖纸象牙 (Warm Ivory)
val WarmSandPalette = DaylightPalette.copy(
    bg = Color(0xFFF7F4EE),
    surface1 = Color(0xFFFFFDF9),
    surface2 = Color(0xFFEFEAE0),
    surface3 = Color(0xFFE4DDD0),
    hairline = Color(0x1A44403C),
    hairlineStrong = Color(0x3044403C),
    ink1 = Color(0xFF1C1917),
    ink2 = Color(0xFF57534E),
    ink3 = Color(0xFF8C857D),
    ctaBg = Color(0xFF292524),
    ctaFg = Color(0xFFFFFDF9),
    userBubble = Color(0xFFECE5D8),
    cyan = Color(0xFFB45309),
    cyanSoft = Color(0x1AB45309),
    codeBg = Color(0xFF171412)
)

// 11. 青瓷薄荷 (Mint Porcelain)
val MintPorcelainPalette = DaylightPalette.copy(
    bg = Color(0xFFF1F7F5),
    surface1 = Color(0xFFFFFFFF),
    surface2 = Color(0xFFE4F0EC),
    surface3 = Color(0xFFD5E6E0),
    hairline = Color(0x1A064E3B),
    hairlineStrong = Color(0x30064E3B),
    ink1 = Color(0xFF062E24),
    ink2 = Color(0xFF3A6257),
    ink3 = Color(0xFF6B8E84),
    ctaBg = Color(0xFF047857),
    ctaFg = Color(0xFFFFFFFF),
    userBubble = Color(0xFFDFEFEA),
    cyan = Color(0xFF0D9488),
    cyanSoft = Color(0x1A0D9488),
    codeBg = Color(0xFF081410)
)

// 12. 晨雾蔷薇 (Mist Rose)
val RoseQuartzPalette = DaylightPalette.copy(
    bg = Color(0xFFFAF4F6),
    surface1 = Color(0xFFFFFFFF),
    surface2 = Color(0xFFF3E6EB),
    surface3 = Color(0xFFE9D7DF),
    hairline = Color(0x1A881337),
    hairlineStrong = Color(0x30881337),
    ink1 = Color(0xFF2B101B),
    ink2 = Color(0xFF6E4758),
    ink3 = Color(0xFF9C7686),
    ctaBg = Color(0xFFBE123C),
    ctaFg = Color(0xFFFFFFFF),
    userBubble = Color(0xFFF1E2E8),
    cyan = Color(0xFFE11D48),
    cyanSoft = Color(0x1AE11D48),
    codeBg = Color(0xFF160B10)
)

fun paletteFor(mode: AppThemeMode): ObsidianPalette = when (mode) {
    AppThemeMode.OLED -> OledObsidianPalette
    AppThemeMode.GRAPHITE -> GraphiteObsidianPalette
    AppThemeMode.MIDNIGHT -> MidnightPalette
    AppThemeMode.EMERALD -> EmeraldTerminalPalette
    AppThemeMode.SOLAR -> SolarAmberPalette
    AppThemeMode.NEBULA -> NebulaVioletPalette
    AppThemeMode.CRIMSON -> CrimsonCarbonPalette
    AppThemeMode.NORD -> NordFrostPalette
    AppThemeMode.DAYLIGHT -> DaylightPalette
    AppThemeMode.WARM_SAND -> WarmSandPalette
    AppThemeMode.MINT -> MintPorcelainPalette
    AppThemeMode.ROSE -> RoseQuartzPalette
}

val LocalObsidianPalette = staticCompositionLocalOf { OledObsidianPalette }
