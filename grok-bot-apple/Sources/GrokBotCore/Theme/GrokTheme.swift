import SwiftUI

public enum AppThemeMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case OLED
    case GRAPHITE
    case MIDNIGHT
    case EMERALD
    case SOLAR
    case NEBULA
    case CRIMSON
    case NORD
    case DAYLIGHT
    case WARM_SAND
    case MINT
    case ROSE

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .OLED: return "极曜纯黑"
        case .GRAPHITE: return "石墨钛灰"
        case .MIDNIGHT: return "深海星蓝"
        case .EMERALD: return "极客翡翠"
        case .SOLAR: return "熔岩琥珀"
        case .NEBULA: return "星云冷紫"
        case .CRIMSON: return "绯红碳纤"
        case .NORD: return "北欧冰霜"
        case .DAYLIGHT: return "日光纸白"
        case .WARM_SAND: return "暖纸象牙"
        case .MINT: return "青瓷薄荷"
        case .ROSE: return "晨雾蔷薇"
        }
    }

    public var subtitle: String {
        switch self {
        case .OLED: return "OLED Pure"
        case .GRAPHITE: return "Titanium"
        case .MIDNIGHT: return "Midnight"
        case .EMERALD: return "Terminal"
        case .SOLAR: return "Solar Ember"
        case .NEBULA: return "Nebula"
        case .CRIMSON: return "Crimson"
        case .NORD: return "Nord Frost"
        case .DAYLIGHT: return "Daylight"
        case .WARM_SAND: return "Warm Ivory"
        case .MINT: return "Porcelain"
        case .ROSE: return "Mist Rose"
        }
    }

    public var isDark: Bool {
        switch self {
        case .DAYLIGHT, .WARM_SAND, .MINT, .ROSE: return false
        default: return true
        }
    }
}

public extension Color {
    init(argb: UInt32) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

public struct GrokPalette: Sendable {
    public let isDark: Bool
    public let bg: Color
    public let surface1: Color
    public let surface2: Color
    public let surface3: Color
    public let hairline: Color
    public let hairlineStrong: Color
    public let ink1: Color
    public let ink2: Color
    public let ink3: Color
    public let ctaBg: Color
    public let ctaFg: Color
    public let userBubble: Color
    public let cyan: Color
    public let cyanSoft: Color
    public let violet: Color
    public let violetSoft: Color
    public let ember: Color
    public let emberSoft: Color
    public let emerald: Color
    public let emeraldSoft: Color
    public let rose: Color
    public let roseSoft: Color
    public let claudeAccent: Color
    public let codexAccent: Color
    public let codeBg: Color

    public func agentAccent(for kind: PcAgentKind) -> Color {
        switch kind {
        case .OMP: return cyan
        case .PI: return violet
        case .CLAUDE: return claudeAccent
        case .CODEX: return codexAccent
        case .CUSTOM: return ember
        }
    }

    public func accent(forKey key: String) -> Color {
        switch key {
        case "cyan": return cyan
        case "violet": return violet
        case "emerald": return emerald
        default: return ember
        }
    }

    public var specular: Color {
        isDark ? Color.white.opacity(0.18) : Color.white.opacity(0.96)
    }

    public var innerHighlight: Color {
        isDark ? Color.white.opacity(0.055) : Color.white.opacity(0.42)
    }

    public var cardShadow: Color {
        isDark ? Color.black.opacity(0.42) : Color.black.opacity(0.08)
    }

    public var floatingShadow: Color {
        isDark ? Color.black.opacity(0.58) : Color.black.opacity(0.16)
    }

    public var mutedSurface: Color {
        surface2.opacity(isDark ? 0.72 : 0.86)
    }

    public static let oled = GrokPalette(
        isDark: true,
        bg: Color(argb: 0xFF000000),
        surface1: Color(argb: 0xFF0B0C10),
        surface2: Color(argb: 0xFF14161D),
        surface3: Color(argb: 0xFF1E212B),
        hairline: Color(argb: 0x18FFFFFF),
        hairlineStrong: Color(argb: 0x2EFFFFFF),
        ink1: Color(argb: 0xFFF7F8FA),
        ink2: Color(argb: 0xFF98A0B0),
        ink3: Color(argb: 0xFF5E6676),
        ctaBg: Color(argb: 0xFFFFFFFF),
        ctaFg: Color(argb: 0xFF050608),
        userBubble: Color(argb: 0xFF1C202B),
        cyan: Color(argb: 0xFF38BDF8),
        cyanSoft: Color(argb: 0x2238BDF8),
        violet: Color(argb: 0xFFA78BFA),
        violetSoft: Color(argb: 0x24A78BFA),
        ember: Color(argb: 0xFFFB923C),
        emberSoft: Color(argb: 0x26FB923C),
        emerald: Color(argb: 0xFF34D399),
        emeraldSoft: Color(argb: 0x2434D399),
        rose: Color(argb: 0xFFF87171),
        roseSoft: Color(argb: 0x24F87171),
        claudeAccent: Color(argb: 0xFFF59E0B),
        codexAccent: Color(argb: 0xFF34D399),
        codeBg: Color(argb: 0xFF08090D)
    )

    public static func palette(for mode: AppThemeMode) -> GrokPalette {
        switch mode {
        case .OLED:
            return .oled
        case .GRAPHITE:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF0F1116), surface1: Color(argb: 0xFF161922),
                surface2: Color(argb: 0xFF1F232F), surface3: Color(argb: 0xFF282D3C),
                hairline: Color(argb: 0x18FFFFFF), hairlineStrong: Color(argb: 0x2EFFFFFF),
                ink1: Color(argb: 0xFFF7F8FA), ink2: Color(argb: 0xFF98A0B0), ink3: Color(argb: 0xFF5E6676),
                ctaBg: Color(argb: 0xFFFFFFFF), ctaFg: Color(argb: 0xFF050608), userBubble: Color(argb: 0xFF262B3A),
                cyan: Color(argb: 0xFF60A5FA), cyanSoft: Color(argb: 0x2460A5FA),
                violet: Color(argb: 0xFFA78BFA), violetSoft: Color(argb: 0x24A78BFA),
                ember: Color(argb: 0xFFFB923C), emberSoft: Color(argb: 0x26FB923C),
                emerald: Color(argb: 0xFF34D399), emeraldSoft: Color(argb: 0x2434D399),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFF34D399),
                codeBg: Color(argb: 0xFF08090D)
            )
        case .MIDNIGHT:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF050A14), surface1: Color(argb: 0xFF0B1324),
                surface2: Color(argb: 0xFF13203A), surface3: Color(argb: 0xFF1C2E52),
                hairline: Color(argb: 0x2060A5FA), hairlineStrong: Color(argb: 0x3D60A5FA),
                ink1: Color(argb: 0xFFF0F6FF), ink2: Color(argb: 0xFF93A8CC), ink3: Color(argb: 0xFF586E94),
                ctaBg: Color(argb: 0xFF38BDF8), ctaFg: Color(argb: 0xFF030B17), userBubble: Color(argb: 0xFF162848),
                cyan: Color(argb: 0xFF22D3EE), cyanSoft: Color(argb: 0x2422D3EE),
                violet: Color(argb: 0xFFA78BFA), violetSoft: Color(argb: 0x24A78BFA),
                ember: Color(argb: 0xFFFB923C), emberSoft: Color(argb: 0x26FB923C),
                emerald: Color(argb: 0xFF34D399), emeraldSoft: Color(argb: 0x2434D399),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFF34D399),
                codeBg: Color(argb: 0xFF040812)
            )
        case .EMERALD:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF040B09), surface1: Color(argb: 0xFF091612),
                surface2: Color(argb: 0xFF10241E), surface3: Color(argb: 0xFF17352B),
                hairline: Color(argb: 0x2034D399), hairlineStrong: Color(argb: 0x3D34D399),
                ink1: Color(argb: 0xFFECFDF5), ink2: Color(argb: 0xFF8BB7A7), ink3: Color(argb: 0xFF4F7A6B),
                ctaBg: Color(argb: 0xFF34D399), ctaFg: Color(argb: 0xFF03150E), userBubble: Color(argb: 0xFF132C24),
                cyan: Color(argb: 0xFF2DD4BF), cyanSoft: Color(argb: 0x242DD4BF),
                violet: Color(argb: 0xFFA78BFA), violetSoft: Color(argb: 0x24A78BFA),
                ember: Color(argb: 0xFFFB923C), emberSoft: Color(argb: 0x26FB923C),
                emerald: Color(argb: 0xFF34D399), emeraldSoft: Color(argb: 0x2434D399),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFF34D399),
                codeBg: Color(argb: 0xFF040907)
            )
        case .SOLAR:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF0C0907), surface1: Color(argb: 0xFF16110E),
                surface2: Color(argb: 0xFF221A14), surface3: Color(argb: 0xFF31251C),
                hairline: Color(argb: 0x22FB923C), hairlineStrong: Color(argb: 0x40FB923C),
                ink1: Color(argb: 0xFFFFF7ED), ink2: Color(argb: 0xFFBBA390), ink3: Color(argb: 0xFF7C6656),
                ctaBg: Color(argb: 0xFFFB923C), ctaFg: Color(argb: 0xFF140903), userBubble: Color(argb: 0xFF2B1F17),
                cyan: Color(argb: 0xFFFBBF24), cyanSoft: Color(argb: 0x24FBBF24),
                violet: Color(argb: 0xFFA78BFA), violetSoft: Color(argb: 0x24A78BFA),
                ember: Color(argb: 0xFFFB923C), emberSoft: Color(argb: 0x26FB923C),
                emerald: Color(argb: 0xFF34D399), emeraldSoft: Color(argb: 0x2434D399),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFF34D399),
                codeBg: Color(argb: 0xFF090705)
            )
        case .NEBULA:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF090712), surface1: Color(argb: 0xFF120E22),
                surface2: Color(argb: 0xFF1D1736), surface3: Color(argb: 0xFF2A214B),
                hairline: Color(argb: 0x24A78BFA), hairlineStrong: Color(argb: 0x42A78BFA),
                ink1: Color(argb: 0xFFF5F3FF), ink2: Color(argb: 0xFFA99EC7), ink3: Color(argb: 0xFF6B608A),
                ctaBg: Color(argb: 0xFFC4B5FD), ctaFg: Color(argb: 0xFF110A24), userBubble: Color(argb: 0xFF231C40),
                cyan: Color(argb: 0xFFA78BFA), cyanSoft: Color(argb: 0x26A78BFA),
                violet: Color(argb: 0xFFE879F9), violetSoft: Color(argb: 0x24E879F9),
                ember: Color(argb: 0xFFFB923C), emberSoft: Color(argb: 0x26FB923C),
                emerald: Color(argb: 0xFF34D399), emeraldSoft: Color(argb: 0x2434D399),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFF34D399),
                codeBg: Color(argb: 0xFF07050E)
            )
        case .CRIMSON:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF0C0709), surface1: Color(argb: 0xFF160E12),
                surface2: Color(argb: 0xFF24161D), surface3: Color(argb: 0xFF342029),
                hairline: Color(argb: 0x24F43F5E), hairlineStrong: Color(argb: 0x42F43F5E),
                ink1: Color(argb: 0xFFFFF1F2), ink2: Color(argb: 0xFFB899A2), ink3: Color(argb: 0xFF7B5D66),
                ctaBg: Color(argb: 0xFFFB7185), ctaFg: Color(argb: 0xFF18060A), userBubble: Color(argb: 0xFF2D1922),
                cyan: Color(argb: 0xFFF43F5E), cyanSoft: Color(argb: 0x24F43F5E),
                violet: Color(argb: 0xFFA78BFA), violetSoft: Color(argb: 0x24A78BFA),
                ember: Color(argb: 0xFFFB923C), emberSoft: Color(argb: 0x26FB923C),
                emerald: Color(argb: 0xFF34D399), emeraldSoft: Color(argb: 0x2434D399),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFF34D399),
                codeBg: Color(argb: 0xFF090507)
            )
        case .NORD:
            return GrokPalette(
                isDark: true,
                bg: Color(argb: 0xFF1A1F29), surface1: Color(argb: 0xFF222835),
                surface2: Color(argb: 0xFF2B3344), surface3: Color(argb: 0xFF364055),
                hairline: Color(argb: 0x2088C0D0), hairlineStrong: Color(argb: 0x3A88C0D0),
                ink1: Color(argb: 0xFFECEFF4), ink2: Color(argb: 0xFFB0BACB), ink3: Color(argb: 0xFF768298),
                ctaBg: Color(argb: 0xFF88C0D0), ctaFg: Color(argb: 0xFF131822), userBubble: Color(argb: 0xFF2E384B),
                cyan: Color(argb: 0xFF88C0D0), cyanSoft: Color(argb: 0x2688C0D0),
                violet: Color(argb: 0xFFB48EAD), violetSoft: Color(argb: 0x26B48EAD),
                ember: Color(argb: 0xFFD08770), emberSoft: Color(argb: 0x26D08770),
                emerald: Color(argb: 0xFFA3BE8C), emeraldSoft: Color(argb: 0x26A3BE8C),
                rose: Color(argb: 0xFFF87171), roseSoft: Color(argb: 0x24F87171),
                claudeAccent: Color(argb: 0xFFF59E0B), codexAccent: Color(argb: 0xFFA3BE8C),
                codeBg: Color(argb: 0xFF151922)
            )
        case .DAYLIGHT:
            return GrokPalette(
                isDark: false,
                bg: Color(argb: 0xFFF8F9FB), surface1: Color(argb: 0xFFFFFFFF),
                surface2: Color(argb: 0xFFF1F3F7), surface3: Color(argb: 0xFFE6E9F0),
                hairline: Color(argb: 0x160F172A), hairlineStrong: Color(argb: 0x2B0F172A),
                ink1: Color(argb: 0xFF0B0D12), ink2: Color(argb: 0xFF535C6E), ink3: Color(argb: 0xFF858E9F),
                ctaBg: Color(argb: 0xFF0B0D12), ctaFg: Color(argb: 0xFFFFFFFF), userBubble: Color(argb: 0xFFECEFF5),
                cyan: Color(argb: 0xFF0284C7), cyanSoft: Color(argb: 0x1A0284C7),
                violet: Color(argb: 0xFF7C3AED), violetSoft: Color(argb: 0x1A7C3AED),
                ember: Color(argb: 0xFFEA580C), emberSoft: Color(argb: 0x1AEA580C),
                emerald: Color(argb: 0xFF059669), emeraldSoft: Color(argb: 0x1A059669),
                rose: Color(argb: 0xFFDC2626), roseSoft: Color(argb: 0x1ADC2626),
                claudeAccent: Color(argb: 0xFFD97706), codexAccent: Color(argb: 0xFF059669),
                codeBg: Color(argb: 0xFF0E1117)
            )
        case .WARM_SAND:
            return GrokPalette(
                isDark: false,
                bg: Color(argb: 0xFFF7F4EE), surface1: Color(argb: 0xFFFFFDF9),
                surface2: Color(argb: 0xFFEFEAE0), surface3: Color(argb: 0xFFE4DDD0),
                hairline: Color(argb: 0x1A44403C), hairlineStrong: Color(argb: 0x3044403C),
                ink1: Color(argb: 0xFF1C1917), ink2: Color(argb: 0xFF57534E), ink3: Color(argb: 0xFF8C857D),
                ctaBg: Color(argb: 0xFF292524), ctaFg: Color(argb: 0xFFFFFDF9), userBubble: Color(argb: 0xFFECE5D8),
                cyan: Color(argb: 0xFFB45309), cyanSoft: Color(argb: 0x1AB45309),
                violet: Color(argb: 0xFF7C3AED), violetSoft: Color(argb: 0x1A7C3AED),
                ember: Color(argb: 0xFFEA580C), emberSoft: Color(argb: 0x1AEA580C),
                emerald: Color(argb: 0xFF059669), emeraldSoft: Color(argb: 0x1A059669),
                rose: Color(argb: 0xFFDC2626), roseSoft: Color(argb: 0x1ADC2626),
                claudeAccent: Color(argb: 0xFFD97706), codexAccent: Color(argb: 0xFF059669),
                codeBg: Color(argb: 0xFF171412)
            )
        case .MINT:
            return GrokPalette(
                isDark: false,
                bg: Color(argb: 0xFFF1F7F5), surface1: Color(argb: 0xFFFFFFFF),
                surface2: Color(argb: 0xFFE4F0EC), surface3: Color(argb: 0xFFD5E6E0),
                hairline: Color(argb: 0x1A064E3B), hairlineStrong: Color(argb: 0x30064E3B),
                ink1: Color(argb: 0xFF062E24), ink2: Color(argb: 0xFF3A6257), ink3: Color(argb: 0xFF6B8E84),
                ctaBg: Color(argb: 0xFF047857), ctaFg: Color(argb: 0xFFFFFFFF), userBubble: Color(argb: 0xFFDFEFEA),
                cyan: Color(argb: 0xFF0D9488), cyanSoft: Color(argb: 0x1A0D9488),
                violet: Color(argb: 0xFF7C3AED), violetSoft: Color(argb: 0x1A7C3AED),
                ember: Color(argb: 0xFFEA580C), emberSoft: Color(argb: 0x1AEA580C),
                emerald: Color(argb: 0xFF059669), emeraldSoft: Color(argb: 0x1A059669),
                rose: Color(argb: 0xFFDC2626), roseSoft: Color(argb: 0x1ADC2626),
                claudeAccent: Color(argb: 0xFFD97706), codexAccent: Color(argb: 0xFF059669),
                codeBg: Color(argb: 0xFF081410)
            )
        case .ROSE:
            return GrokPalette(
                isDark: false,
                bg: Color(argb: 0xFFFAF4F6), surface1: Color(argb: 0xFFFFFFFF),
                surface2: Color(argb: 0xFFF3E6EB), surface3: Color(argb: 0xFFE9D7DF),
                hairline: Color(argb: 0x1A881337), hairlineStrong: Color(argb: 0x30881337),
                ink1: Color(argb: 0xFF2B101B), ink2: Color(argb: 0xFF6E4758), ink3: Color(argb: 0xFF9C7686),
                ctaBg: Color(argb: 0xFFBE123C), ctaFg: Color(argb: 0xFFFFFFFF), userBubble: Color(argb: 0xFFF1E2E8),
                cyan: Color(argb: 0xFFE11D48), cyanSoft: Color(argb: 0x1AE11D48),
                violet: Color(argb: 0xFF7C3AED), violetSoft: Color(argb: 0x1A7C3AED),
                ember: Color(argb: 0xFFEA580C), emberSoft: Color(argb: 0x1AEA580C),
                emerald: Color(argb: 0xFF059669), emeraldSoft: Color(argb: 0x1A059669),
                rose: Color(argb: 0xFFDC2626), roseSoft: Color(argb: 0x1ADC2626),
                claudeAccent: Color(argb: 0xFFD97706), codexAccent: Color(argb: 0xFF059669),
                codeBg: Color(argb: 0xFF160B10)
            )
        }
    }
}

private struct GrokPaletteKey: EnvironmentKey {
    static let defaultValue: GrokPalette = .oled
}

public extension EnvironmentValues {
    var grokPalette: GrokPalette {
        get { self[GrokPaletteKey.self] }
        set { self[GrokPaletteKey.self] = newValue }
    }
}
