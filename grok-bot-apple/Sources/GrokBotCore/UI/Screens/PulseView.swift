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
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("实时热脉 · X Pulse")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(p.ink1)
                        Text("多源实时流 · \(store.pulseSyncedLabel)更新")
                            .font(.system(size: 12))
                            .foregroundColor(p.ink2)
                    }
                    Spacer()
                    Button {
                        Task { await store.refreshPulse(silent: false) }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12, weight: .semibold))
                            Text("刷新")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(p.ink1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(p.surface2))
                    }
                    .buttonStyle(.plain)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(categories, id: \.self) { cat in
                            let on = store.pulseCategory == cat
                            Button { store.pulseCategory = cat } label: {
                                Text(cat)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(on ? p.ctaFg : p.ink2)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(on ? p.ctaBg : p.surface2))
                                    .overlay(Capsule().stroke(on ? Color.clear : p.hairline, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider().background(p.hairline)

            ScrollView {
                LazyVStack(spacing: 12) {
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
        .background(p.bg)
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
        ObsidianCard(cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    HStack(spacing: 7) {
                        Text(story.heat)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(p.cyan)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 7).fill(p.cyanSoft))
                        Text(story.delta)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(p.emerald)
                        sparkline
                    }
                    Spacer()
                    Text(story.credibility)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(p.emerald)
                }

                Text(story.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(p.ink1)
                    .lineSpacing(3)

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(story.bullets, id: \.self) { b in
                        Text("· \(b)")
                            .font(.system(size: 12.5))
                            .foregroundColor(p.ink2)
                    }
                }

                if !story.timeline.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            withAnimation { timelineOpen.value.toggle() }
                        } label: {
                            HStack {
                                Text("核查演进时间线（\(story.timeline.count) 节点）")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(p.ink2)
                                Spacer()
                                Image(systemName: timelineOpen.value ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(p.ink3)
                            }
                        }
                        .buttonStyle(.plain)

                        if timelineOpen.value {
                            ForEach(Array(story.timeline.enumerated()), id: \.offset) { _, row in
                                if row.count >= 2 {
                                    HStack(alignment: .top, spacing: 8) {
                                        Text(row[0])
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(p.cyan)
                                        Text(row[1])
                                            .font(.system(size: 11.5))
                                            .foregroundColor(p.ink1)
                                    }
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(p.surface2))
                }

                // Sentiment Bar
                VStack(spacing: 4) {
                    HStack {
                        Text("舆论情感分布")
                            .font(.system(size: 10.5))
                            .foregroundColor(p.ink3)
                        Spacer()
                        Text("支持 \(story.posPct)% · 中立 \(story.neuPct)% · 质疑 \(story.negPct)%")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(p.ink3)
                    }
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            Rectangle().fill(p.emerald).frame(width: geo.size.width * CGFloat(story.posPct) / 100)
                            Rectangle().fill(p.ink3.opacity(0.45)).frame(width: geo.size.width * CGFloat(story.neuPct) / 100)
                            Rectangle().fill(p.ember)
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 6)
                }

                HStack(spacing: 8) {
                    Button(action: onDeepDive) {
                        Text("交由 \(agentName) 深挖")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(p.ctaFg)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 11).fill(p.ctaBg))
                    }
                    .buttonStyle(.plain)

                    Button(action: onRoast) {
                        Text("毒舌锐评")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(p.ember)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .overlay(RoundedRectangle(cornerRadius: 11).stroke(p.ember.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
    }

    private var sparkline: some View {
        Canvas { ctx, size in
            guard story.sparkPoints.count >= 2 else { return }
            let stepX = size.width / CGFloat(story.sparkPoints.count - 1)
            var line = Path()
            for (i, v) in story.sparkPoints.enumerated() {
                let pt = CGPoint(x: CGFloat(i) * stepX, y: size.height * CGFloat(v))
                if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
            }
            ctx.stroke(line, with: .color(p.cyan), lineWidth: 2)
        }
        .frame(width: 54, height: 20)
    }
}
