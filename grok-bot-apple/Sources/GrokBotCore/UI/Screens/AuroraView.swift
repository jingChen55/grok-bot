import SwiftUI

public struct AuroraView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    private let styles = ["电影摄影", "胶片暗调", "瑞士海报", "UI 概念", "建筑极简"]
    private let ratios = ["1:1", "16:9", "9:16", "4:3"]
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Aurora 生图工坊")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(p.ink1)
                    Text("Aurora v2.5 · 原生光影与对话联调")
                        .font(.system(size: 12))
                        .foregroundColor(p.ink2)
                }
                Spacer()
                Text("已生成 \(store.auroraArtworks.count)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(p.ink2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(p.surface2))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider().background(p.hairline)

            ScrollView {
                VStack(spacing: 14) {
                    ObsidianCard(cornerRadius: 20) {
                        VStack(spacing: 10) {
                            HStack(alignment: .top, spacing: 8) {
                                TextField("描述画面光影、材质与镜头语言...", text: $store.auroraPrompt, axis: .vertical)
                                    .textFieldStyle(.plain)
                                    .lineLimit(2...4)
                                    .font(.system(size: 13))
                                    .foregroundColor(p.ink1)

                                Button { store.enhanceAuroraPrompt() } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "sparkles").font(.system(size: 11, weight: .semibold))
                                        Text("润色").font(.system(size: 11, weight: .semibold))
                                    }
                                    .foregroundColor(p.violet)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(p.violetSoft))
                                }
                                .buttonStyle(.plain)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(styles, id: \.self) { st in
                                        let on = store.auroraStyle == st
                                        Button { store.auroraStyle = st } label: {
                                            Text(st)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundColor(on ? p.ctaFg : p.ink2)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(Capsule().fill(on ? p.ctaBg : p.surface2))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            Divider().background(p.hairline)

                            HStack {
                                HStack(spacing: 5) {
                                    ForEach(ratios, id: \.self) { r in
                                        let on = store.auroraRatio == r
                                        Button { store.auroraRatio = r } label: {
                                            Text(r)
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundColor(on ? p.cyan : p.ink2)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 4)
                                                .background(RoundedRectangle(cornerRadius: 7).fill(on ? p.cyanSoft : Color.clear))
                                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(on ? p.cyan : p.hairline, lineWidth: 1))
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    Button {
                                        store.auroraQuality = store.auroraQuality == "2K" ? "HD" : "2K"
                                    } label: {
                                        Text(store.auroraQuality)
                                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                            .foregroundColor(p.violet)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 4)
                                            .background(RoundedRectangle(cornerRadius: 7).fill(p.violetSoft))
                                    }
                                    .buttonStyle(.plain)
                                }

                                Spacer()

                                Button { store.generateAuroraArtwork() } label: {
                                    Text(store.auroraGenerating ? "采样中..." : "立即生成")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(p.ctaFg)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 11).fill(p.ctaBg))
                                }
                                .buttonStyle(.plain)
                                .disabled(store.auroraGenerating)
                            }
                        }
                        .padding(14)
                    }

                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(store.auroraArtworks) { art in
                            Button { store.activeLightboxArtwork = art } label: {
                                ZStack(alignment: .bottomLeading) {
                                    ProceduralArtworkView(kind: art.kind, enhanced: true)
                                        .aspectRatio(1, contentMode: .fill)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(art.title)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        HStack {
                                            Text(art.style).font(.system(size: 10)).foregroundColor(.white.opacity(0.8))
                                            Spacer()
                                            Text(art.ratio).font(.system(size: 10, design: .monospaced)).foregroundColor(.white.opacity(0.8))
                                        }
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(LinearGradient(colors: [.clear, .black.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(p.bg)
    }
}

public struct AuroraLightboxSheet: View {
    @Environment(\.grokPalette) private var p
    let artwork: AuroraArtwork
    let onSendToChat: (AuroraArtwork) -> Void
    let onGenerateVariant: () -> Void
    let onClose: () -> Void
    @StateObject private var split = LocalValue(0.55)

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(artwork.title).font(.system(size: 16, weight: .bold)).foregroundColor(p.ink1)
                    Text("Seed \(artwork.seed) · CFG \(String(format: "%.1f", artwork.cfg)) · \(artwork.steps) steps")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(p.ink3)
                }
                Spacer()
                Text("2K 精修对比").font(.system(size: 11, weight: .semibold)).foregroundColor(p.cyan)
            }

            GeometryReader { geo in
                ZStack {
                    ProceduralArtworkView(kind: artwork.kind, enhanced: false)
                    ProceduralArtworkView(kind: artwork.kind, enhanced: true)
                        .mask(
                            HStack(spacing: 0) {
                                Rectangle().frame(width: geo.size.width * split.value)
                                Spacer(minLength: 0)
                            }
                        )
                    Rectangle()
                        .fill(Color.white.opacity(0.9))
                        .frame(width: 2)
                        .position(x: geo.size.width * split.value, y: geo.size.height / 2)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .frame(height: 210)

            Slider(value: $split.value, in: 0.1...0.9).tint(p.cyan)

            Text(artwork.prompt)
                .font(.system(size: 12))
                .foregroundColor(p.ink2)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(p.surface2))

            HStack(spacing: 10) {
                Button {
                    onClose()
                    onGenerateVariant()
                } label: {
                    Text("图生变体")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(p.ink1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.hairlineStrong, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button { onSendToChat(artwork) } label: {
                    Text("带图进对话精修")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(p.ctaFg)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(p.ctaBg))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(p.surface1)
    }
}
