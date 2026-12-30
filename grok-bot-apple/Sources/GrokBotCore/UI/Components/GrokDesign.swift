import SwiftUI

struct GrokAmbientBackground: View {
    @Environment(\.grokPalette) private var p
    var accent: Color?
    var secondary: Color?

    var body: some View {
        let primary = accent ?? p.cyan
        let secondaryColor = secondary ?? p.violet
        ZStack {
            p.bg
            GeometryReader { geo in
                ZStack {
                    RadialGradient(
                        colors: [primary.opacity(p.isDark ? 0.14 : 0.075), .clear],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: max(geo.size.width * 0.95, 280)
                    )
                    RadialGradient(
                        colors: [secondaryColor.opacity(p.isDark ? 0.09 : 0.05), .clear],
                        center: .bottomTrailing,
                        startRadius: 0,
                        endRadius: max(geo.size.width * 0.88, 240)
                    )
                    LinearGradient(
                        colors: [p.innerHighlight.opacity(p.isDark ? 0.45 : 0.8), .clear, p.bg.opacity(p.isDark ? 0.55 : 0.25)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
        }
        .ignoresSafeArea()
    }
}

struct GrokPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var opacity: Double = 0.9

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? opacity : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct GrokHairline: View {
    @Environment(\.grokPalette) private var p

    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [.clear, p.hairlineStrong, p.hairline, .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: 0.75)
    }
}

struct GrokStatusDot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .overlay(Circle().stroke(color.opacity(0.24), lineWidth: size * 0.75))
            .shadow(color: color.opacity(0.55), radius: 4)
    }
}

struct GrokAgentAvatar: View {
    @Environment(\.grokPalette) private var p
    let kind: PcAgentKind
    var size: CGFloat = 36

    var body: some View {
        let accent = p.agentAccent(for: kind)
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.30), accent.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [accent.opacity(0.72), p.hairlineStrong],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            Text(kind.monogram)
                .font(.system(size: size * 0.30, weight: .bold, design: .monospaced))
                .foregroundColor(accent)
        }
        .frame(width: size, height: size)
        .shadow(color: accent.opacity(p.isDark ? 0.18 : 0.10), radius: 8, y: 3)
    }
}

struct GrokPill: View {
    @Environment(\.grokPalette) private var p
    let text: String
    let tint: Color
    var icon: String?
    var monospaced: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: monospaced ? .monospaced : .default))
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(tint.opacity(p.isDark ? 0.16 : 0.10)))
        .overlay(Capsule().strokeBorder(tint.opacity(0.24), lineWidth: 0.75))
    }
}

struct GrokSectionHeader: View {
    @Environment(\.grokPalette) private var p
    let title: String
    var detail: String?
    var icon: String?
    var tint: Color?

    var body: some View {
        let accent = tint ?? p.cyan
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(accent)
                    .grokIconTile(tint: accent, size: 23, radius: 7)
            }
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(p.ink2)
                .tracking(0.15)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(p.ink3)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(p.surface2.opacity(0.72)))
                    .overlay(Capsule().strokeBorder(p.hairline, lineWidth: 0.75))
            }
        }
    }
}

private struct GrokPanelModifier: ViewModifier {
    @Environment(\.grokPalette) private var p
    let cornerRadius: CGFloat
    let fill: Color?
    let border: Color?
    let shadow: CGFloat

    func body(content: Content) -> some View {
        let edgeColors = border.map { [$0.opacity(0.95), $0.opacity(0.42)] }
            ?? [p.specular, p.hairline, p.hairline.opacity(0.58)]
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                shape
                    .fill(fill ?? p.surface1)
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [p.innerHighlight, .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    )
                    .shadow(
                        color: shadow > 0 ? p.cardShadow : .clear,
                        radius: shadow,
                        x: 0,
                        y: shadow * 0.45
                    )
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: edgeColors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
            }
    }
}

private struct GrokGlassCapsuleModifier: ViewModifier {
    @Environment(\.grokPalette) private var p
    let fill: Color?
    let border: Color?
    let shadow: Bool

    func body(content: Content) -> some View {
        let edgeColors = border.map { [$0.opacity(0.95), $0.opacity(0.42)] }
            ?? [p.specular, p.hairlineStrong, p.hairline]
        content
            .background {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill((fill ?? p.surface1).opacity(p.isDark ? 0.72 : 0.78)))
                    .overlay(
                        Capsule().strokeBorder(
                            LinearGradient(colors: edgeColors, startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 1
                        )
                    )
                    .shadow(
                        color: shadow ? p.floatingShadow : .clear,
                        radius: shadow ? 20 : 0,
                        x: 0,
                        y: shadow ? 9 : 0
                    )
            }
    }
}

private struct GrokFloatingBarModifier: ViewModifier {
    @Environment(\.grokPalette) private var p

    func body(content: Content) -> some View {
        content
            .background {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(p.surface1.opacity(p.isDark ? 0.76 : 0.82)))
                    .overlay(
                        Capsule().strokeBorder(
                            LinearGradient(
                                colors: [p.specular, p.hairlineStrong, p.hairline.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                    )
                    .shadow(color: p.floatingShadow, radius: 26, x: 0, y: 12)
            }
    }
}

private struct GrokIconTileModifier: ViewModifier {
    @Environment(\.grokPalette) private var p
    let tint: Color
    let size: CGFloat
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(p.isDark ? 0.24 : 0.16), tint.opacity(p.isDark ? 0.10 : 0.075)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(tint.opacity(0.24), lineWidth: 0.75)
            )
    }
}

extension View {
    func grokPanel(
        cornerRadius: CGFloat = 20,
        fill: Color? = nil,
        border: Color? = nil,
        shadow: CGFloat = 14
    ) -> some View {
        modifier(GrokPanelModifier(cornerRadius: cornerRadius, fill: fill, border: border, shadow: shadow))
    }

    func grokGlassCapsule(fill: Color? = nil, border: Color? = nil, shadow: Bool = false) -> some View {
        modifier(GrokGlassCapsuleModifier(fill: fill, border: border, shadow: shadow))
    }

    func grokFloatingBar() -> some View {
        modifier(GrokFloatingBarModifier())
    }

    func grokIconTile(tint: Color, size: CGFloat = 30, radius: CGFloat = 9) -> some View {
        modifier(GrokIconTileModifier(tint: tint, size: size, radius: radius))
    }
}
