import SwiftUI

public struct PulseView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    private let categories = ["全部", "AI & 科技", "金融市场", "热议争议"]

    private var filtered: [PulseStory] {
        store.pulseCategory == "全部"
            ? store.pulseStories
            : store.pulseStories.filter { $0.category == store.pulseCategory }
    }

    public var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text("实时热脉")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(p.ink1)
                                .tracking(-0.4)
                            Text("X PULSE")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(p.cyan)
                                .tracking(0.8)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(p.cyan.opacity(0.12)))
                                .overlay(Capsule().strokeBorder(p.cyan.opacity(0.24), lineWidth: 0.75))
                        }
                        HStack(spacing: 5) {
                            GrokStatusDot(color: p.emerald, size: 5.5)
                            Text("多源实时流 · \(store.pulseSyncedLabel)更新")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(p.ink2)
                        }
                    }
                    Spacer()
                    Button {
                        Task { await store.refreshPulse(silent: false) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("刷新")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundColor(p.cyan)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .grokGlassCapsule(fill: p.surface2, shadow: true)
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.94))
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(categories, id: \.self) { cat in
                            let on = store.pulseCategory == cat
                            Button {
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                    store.pulseCategory = cat
                                }
                            } label: {
                                Text(cat)
                                    .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                                    .foregroundColor(on ? p.ctaFg : p.ink2)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule()
                                            .fill(on ? p.ctaBg : p.surface1.opacity(p.isDark ? 0.60 : 0.78))
                                            .overlay(Capsule().strokeBorder(on ? p.specular : p.hairline, lineWidth: 0.8))
                                    )
                            }
                            .buttonStyle(GrokPressStyle(scale: 0.95))
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            GrokHairline()

            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(filtered) { story in
                        PulseStoryCardView(
                            story: story,
                            agentName: store.selectedAgent.displayName,
                            onDeepDive: { store.sendMessage(overridePrompt: story.prompt) },
                            onRoast: { store.sendMessage(overridePrompt: "用毒舌直给风格锐评：\(story.title)") }
                        )
                    }
                }
                .padding(16)
            }
        }
        .background(Color.clear)
    }
}

private struct PulseStoryCardView: View {
    @Environment(\.grokPalette) private var p
    let story: PulseStory
    let agentName: String
    let onDeepDive: () -> Void
    let onRoast: () -> Void
    @StateObject private var timelineOpen = LocalValue(false)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(p.ember)
                    Text(story.heat)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(p.ember)
                    Text(story.delta)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(p.emerald)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4.5)
                .background(Capsule().fill(p.ember.opacity(0.11)))
                .overlay(Capsule().strokeBorder(p.ember.opacity(0.24), lineWidth: 0.75))

                sparkline
                Spacer(minLength: 2)
                GrokPill(text: story.credibility, tint: p.emerald, icon: "checkmark.seal.fill")
            }

            HStack(spacing: 7) {
                Text(story.category)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(p.cyan)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(p.cyan.opacity(0.10)))
                Rectangle().fill(p.hairlineStrong).frame(width: 1, height: 10)
                Text("已交叉核验")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(p.ink3)
            }

            Text(story.title)
                .font(.system(size: 16.5, weight: .bold))
                .foregroundColor(p.ink1)
                .lineSpacing(3.5)
                .tracking(-0.15)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(story.bullets, id: \.self) { b in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(p.cyan.opacity(0.75))
                            .frame(width: 4, height: 4)
                            .padding(.top, 6)
                        Text(b)
                            .font(.system(size: 12.5))
                            .foregroundColor(p.ink2)
                            .lineSpacing(2.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !story.timeline.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                            timelineOpen.value.toggle()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(p.violet)
                            Text("核查演进时间线")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(p.ink2)
                            Text("\(story.timeline.count)")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(p.violet)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(p.violet.opacity(0.14)))
                            Spacer()
                            Image(systemName: timelineOpen.value ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(p.ink3)
                        }
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.99))

                    if timelineOpen.value {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(story.timeline.enumerated()), id: \.offset) { idx, row in
                                if row.count >= 2 {
                                    HStack(alignment: .top, spacing: 9) {
                                        VStack(spacing: 0) {
                                            Circle()
                                                .fill(idx == story.timeline.count - 1 ? p.cyan : p.violet.opacity(0.7))
                                                .frame(width: 5.5, height: 5.5)
                                            if idx < story.timeline.count - 1 {
                                                Rectangle()
                                                    .fill(p.hairlineStrong)
                                                    .frame(width: 1)
                                                    .frame(maxHeight: .infinity)
                                            }
                                        }
                                        .padding(.top, 4)
                                        Text(row[0])
                                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                            .foregroundColor(p.cyan)
                                            .frame(width: 58, alignment: .leading)
                                        Text(row[1])
                                            .font(.system(size: 11.5))
                                            .foregroundColor(p.ink1)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                        .padding(.top, 2)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(p.surface2.opacity(p.isDark ? 0.58 : 0.76))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(p.hairline, lineWidth: 0.75)
                        )
                )
            }

            VStack(spacing: 5) {
                HStack {
                    Text("舆论情感分布")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(p.ink3)
                    Spacer()
                    HStack(spacing: 8) {
                        legendDot(p.emerald, "支持 \(story.posPct)%")
                        legendDot(p.ink3.opacity(0.55), "中立 \(story.neuPct)%")
                        legendDot(p.ember, "质疑 \(story.negPct)%")
                    }
                }
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        Capsule()
                            .fill(LinearGradient(colors: [p.emerald, p.emerald.opacity(0.75)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(0, geo.size.width * CGFloat(story.posPct) / 100 - 1))
                        Capsule().fill(p.ink3.opacity(0.38))
                            .frame(width: max(0, geo.size.width * CGFloat(story.neuPct) / 100 - 1))
                        Capsule()
                            .fill(LinearGradient(colors: [p.ember.opacity(0.85), p.rose], startPoint: .leading, endPoint: .trailing))
                    }
                    .clipShape(Capsule())
                }
                .frame(height: 6)
            }

            HStack(spacing: 8) {
                Button(action: onDeepDive) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .semibold))
                        Text("交由 \(agentName) 深挖")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(p.ctaFg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(p.ctaBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(p.specular, lineWidth: 0.75)
                            )
                            .shadow(color: p.floatingShadow, radius: 9, y: 4)
                    )
                }
                .buttonStyle(GrokPressStyle(scale: 0.97))

                Button(action: onRoast) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("毒舌锐评")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(p.ember)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.ember.opacity(0.08)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(p.ember.opacity(0.42), lineWidth: 0.9)
                    )
                }
                .buttonStyle(GrokPressStyle(scale: 0.96))
            }
        }
        .padding(15)
        .grokPanel(cornerRadius: 21, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 13)
    }

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundColor(p.ink3)
        }
    }

    private var sparkline: some View {
        Canvas { ctx, size in
            guard story.sparkPoints.count >= 2 else { return }
            let stepX = size.width / CGFloat(story.sparkPoints.count - 1)
            var line = Path()
            var points: [CGPoint] = []
            for (i, v) in story.sparkPoints.enumerated() {
                let pt = CGPoint(x: CGFloat(i) * stepX, y: size.height * CGFloat(v))
                points.append(pt)
                if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
            }
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: 0, y: size.height))
            area.closeSubpath()
            ctx.fill(
                area,
                with: .linearGradient(
                    Gradient(colors: [p.cyan.opacity(0.26), .clear]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            ctx.stroke(line, with: .color(p.cyan), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            if let last = points.last {
                let dotRect = CGRect(x: last.x - 2.2, y: last.y - 2.2, width: 4.4, height: 4.4)
                ctx.fill(Path(ellipseIn: dotRect), with: .color(p.cyan))
            }
        }
        .frame(width: 56, height: 20)
    }
}
