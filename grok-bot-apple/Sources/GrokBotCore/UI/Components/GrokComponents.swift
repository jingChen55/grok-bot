import SwiftUI

public final class LocalValue<T>: ObservableObject {
    @Published public var value: T
    public init(_ value: T) { self.value = value }
}

public struct ObsidianCard<Content: View>: View {
    @Environment(\.grokPalette) private var p
    let cornerRadius: CGFloat
    let borderColor: Color?
    let backgroundColor: Color?
    @ViewBuilder let content: () -> Content

    public init(
        cornerRadius: CGFloat = 18,
        borderColor: Color? = nil,
        backgroundColor: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.borderColor = borderColor
        self.backgroundColor = backgroundColor
        self.content = content
    }

    public var body: some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(backgroundColor ?? p.surface1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor ?? p.hairline, lineWidth: 1)
            )
    }
}

public struct AgentKindBadge: View {
    @Environment(\.grokPalette) private var p
    let kind: PcAgentKind
    let label: String?

    public init(kind: PcAgentKind, label: String? = nil) {
        self.kind = kind
        self.label = label
    }

    public var body: some View {
        let accent = p.agentAccent(for: kind)
        HStack(spacing: 5) {
            Circle()
                .fill(accent)
                .frame(width: 6, height: 6)
            Text(label ?? kind.shortTag)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(accent)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(accent.opacity(0.14)))
    }
}

public struct ThinkingAccordionView: View {
    @Environment(\.grokPalette) private var p
    let steps: [String]
    let durationSec: Double
    let isStreaming: Bool
    @StateObject private var expanded: LocalValue<Bool>

    public init(steps: [String], durationSec: Double, isStreaming: Bool) {
        self.steps = steps
        self.durationSec = durationSec
        self.isStreaming = isStreaming
        self._expanded = StateObject(wrappedValue: LocalValue(isStreaming))
    }

    public var body: some View {
        if !steps.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { expanded.value.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(p.violet)
                        Text(isStreaming ? "思考中..." : String(format: "已思考 %.1fs · %d 步", durationSec, steps.count))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(p.ink2)
                        Image(systemName: expanded.value ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(p.ink3)
                    }
                }
                .buttonStyle(.plain)

                if expanded.value {
                    HStack(alignment: .top, spacing: 10) {
                        Rectangle()
                            .fill(p.violet.opacity(0.4))
                            .frame(width: 2)
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                                HStack(alignment: .top, spacing: 6) {
                                    Text(String(format: "%02d", idx + 1))
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundColor(p.violet)
                                    Text(step)
                                        .font(.system(size: 12))
                                        .foregroundColor(p.ink2)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(.leading, 4)
                }
            }
        }
    }
}

public struct ToolCallsTrayView: View {
    @Environment(\.grokPalette) private var p
    let traces: [ToolCallTrace]

    public var body: some View {
        if !traces.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(traces.enumerated()), id: \.element.id) { idx, trace in
                    if idx > 0 {
                        Divider().background(p.hairline).padding(.horizontal, 10)
                    }
                    HStack(spacing: 7) {
                        Circle()
                            .fill(trace.status == "success" ? p.emerald : (trace.status == "denied" || trace.status == "blocked" ? p.rose : p.cyan))
                            .frame(width: 5.5, height: 5.5)
                        Text(trace.toolName)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(p.ink1)
                        Text(trace.summary)
                            .font(.system(size: 11))
                            .foregroundColor(p.ink3)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if trace.durationMs > 0 {
                            Text("\(trace.durationMs)ms")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(p.ink3)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.surface2.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(p.hairline, lineWidth: 0.75))
        }
    }
}

public struct CodeArtifactCardView: View {
    @Environment(\.grokPalette) private var p
    let artifact: CodeArtifact
    let onExpandCanvas: (CodeArtifact) -> Void
    let onCopied: () -> Void
    @StateObject private var copied = LocalValue(false)

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Color(argb: 0xFF9CA3AF))
                    Text(artifact.filename)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(Color(argb: 0xFFD1D5DB))
                }
                Spacer()
                HStack(spacing: 10) {
                    Button {
                        AppleClipboard.copy(artifact.code)
                        copied.value = true
                        onCopied()
                    } label: {
                        Image(systemName: copied.value ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(copied.value ? p.emerald : Color(argb: 0xFF9CA3AF))
                    }
                    .buttonStyle(.plain)

                    Button {
                        onExpandCanvas(artifact)
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(p.cyan)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.05))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(artifact.code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(Color(argb: 0xFFE5E7EB))
                    .textSelection(.enabled)
                    .padding(12)
            }
        }
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.codeBg))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.hairlineStrong, lineWidth: 0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

public struct RichMarkdownView: View {
    @Environment(\.grokPalette) private var p
    let text: String

    public var body: some View {
        let cleaned = text.replacingOccurrences(of: "```", with: "")
        if let attr = try? AttributedString(markdown: cleaned, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            Text(attr)
                .font(.system(size: 14.5))
                .foregroundColor(p.ink1)
                .lineSpacing(5)
                .textSelection(.enabled)
        } else {
            Text(cleaned)
                .font(.system(size: 14.5))
                .foregroundColor(p.ink1)
                .lineSpacing(5)
                .textSelection(.enabled)
        }
    }
}

public struct VoiceOrbView: View {
    @Environment(\.grokPalette) private var p
    let stage: VoiceStage

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let baseR = min(size.width, size.height) * 0.30
                let (c1, c2): (Color, Color) = {
                    switch stage {
                    case .listening: return (p.cyan, p.violet)
                    case .thinking: return (p.violet, p.ember)
                    case .speaking: return (p.emerald, p.cyan)
                    case .muted: return (p.ink3, p.surface3)
                    }
                }()
                let amp: Double = stage == .muted ? 2.5 : (stage == .speaking ? 11.0 : 7.5)
                let speed: Double = stage == .thinking ? 3.2 : 1.9

                var path = Path()
                let pts = 90
                for i in 0...pts {
                    let angle = (Double(i) / Double(pts)) * Double.pi * 2
                    let wave = sin(angle * 3 + t * speed) * amp + cos(angle * 5 - t * speed * 1.3) * (amp * 0.55)
                    let r = baseR + wave
                    let x = center.x + cos(angle) * r
                    let y = center.y + sin(angle) * r
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                path.closeSubpath()

                let glowRect = CGRect(x: center.x - baseR * 1.4, y: center.y - baseR * 1.4, width: baseR * 2.8, height: baseR * 2.8)
                ctx.fill(
                    Path(ellipseIn: glowRect),
                    with: .radialGradient(
                        Gradient(colors: [c1.opacity(0.42), c2.opacity(0.14), .clear]),
                        center: center,
                        startRadius: 4,
                        endRadius: baseR * 1.4
                    )
                )
                ctx.stroke(path, with: .linearGradient(Gradient(colors: [c1, c2]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)), lineWidth: 3.5)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: center.x - baseR * 0.45, y: center.y - baseR * 0.45, width: baseR * 0.9, height: baseR * 0.9)),
                    with: .radialGradient(Gradient(colors: [.white.opacity(0.85), c1.opacity(0.35), .clear]), center: center, startRadius: 2, endRadius: baseR * 0.5)
                )
            }
        }
    }
}

public struct ProceduralArtworkView: View {
    let kind: String
    let enhanced: Bool

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let rect = CGRect(origin: .zero, size: size)
            switch kind {
            case "obsidian":
                ctx.fill(
                    Path(rect),
                    with: .radialGradient(
                        Gradient(colors: [enhanced ? Color(argb: 0xFF153652) : Color(argb: 0xFF0E2133), Color(argb: 0xFF04060A)]),
                        center: CGPoint(x: w * 0.35, y: h * 0.3),
                        startRadius: 4,
                        endRadius: w * 0.9
                    )
                )
                let ring = Path(ellipseIn: CGRect(x: w * 0.24, y: h * 0.18, width: w * 0.56, height: w * 0.56))
                ctx.stroke(ring, with: .color(Color(argb: 0xFF38BDF8).opacity(enhanced ? 0.8 : 0.42)), lineWidth: enhanced ? 5 : 2.5)
            case "rain":
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [Color(argb: 0xFF090612), Color(argb: 0xFF1D112E), enhanced ? Color(argb: 0xFF3D1A14) : Color(argb: 0xFF231114)]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.1, y: h * 0.14, width: w * 0.36, height: w * 0.36)), with: .color(Color(argb: 0xFFFB923C).opacity(enhanced ? 0.52 : 0.26)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.52, y: h * 0.10, width: w * 0.42, height: w * 0.42)), with: .color(Color(argb: 0xFFA78BFA).opacity(enhanced ? 0.52 : 0.26)))
                ctx.fill(Path(CGRect(x: w * 0.14, y: h * 0.44, width: w * 0.22, height: h * 0.56)), with: .color(Color(argb: 0xCC05060A)))
                ctx.fill(Path(CGRect(x: w * 0.44, y: h * 0.28, width: w * 0.24, height: h * 0.72)), with: .color(Color(argb: 0xD905060A)))
            case "monolith":
                ctx.fill(Path(rect), with: .color(Color(argb: 0xFF0D0E12)))
                var beam = Path()
                beam.move(to: CGPoint(x: w * 0.16, y: 0))
                beam.addLine(to: CGPoint(x: w * 0.72, y: 0))
                beam.addLine(to: CGPoint(x: w * 0.42, y: h))
                beam.addLine(to: CGPoint(x: 0, y: h))
                beam.closeSubpath()
                ctx.fill(beam, with: .linearGradient(Gradient(colors: [enhanced ? .white : Color(argb: 0xFFCBD5E1), Color(argb: 0xFF475569), Color(argb: 0xFF0D0E12)]), startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
                ctx.fill(Path(CGRect(x: w * 0.42, y: h * 0.20, width: w * 0.24, height: h * 0.64)), with: .color(Color(argb: 0xFF07080B)))
            default:
                ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: [Color(argb: 0xFF070B14), Color(argb: 0xFF111827)]), startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.36, y: h * 0.06, width: w * 0.64, height: w * 0.64)), with: .color(Color(argb: 0xFF34D399).opacity(enhanced ? 0.45 : 0.22)))
                ctx.fill(Path(roundedRect: CGRect(x: w * 0.22, y: h * 0.28, width: w * 0.56, height: h * 0.42), cornerRadius: 14), with: .color(Color.white.opacity(0.16)))
            }
        }
    }
}

public struct ThemePaletteGridView: View {
    @Environment(\.grokPalette) private var p
    let selectedMode: AppThemeMode
    let onSelect: (AppThemeMode) -> Void

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            section(title: "暗色主题 (8)", modes: AppThemeMode.allCases.filter { $0.isDark })
            section(title: "亮色主题 (4)", modes: AppThemeMode.allCases.filter { !$0.isDark })
        }
    }

    @ViewBuilder
    private func section(title: String, modes: [AppThemeMode]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(p.ink3)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(modes) { mode in
                    let preview = GrokPalette.palette(for: mode)
                    let isSelected = mode == selectedMode
                    Button { onSelect(mode) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 5) {
                                Circle().fill(preview.bg).frame(width: 14, height: 14)
                                    .overlay(Circle().stroke(preview.hairlineStrong, lineWidth: 0.75))
                                Circle().fill(preview.cyan).frame(width: 14, height: 14)
                                Circle().fill(preview.ctaBg).frame(width: 14, height: 14)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(p.cyan)
                                }
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.label)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(preview.ink1)
                                Text(mode.subtitle)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(preview.ink2)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(preview.surface1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isSelected ? p.cyan : preview.hairlineStrong, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
