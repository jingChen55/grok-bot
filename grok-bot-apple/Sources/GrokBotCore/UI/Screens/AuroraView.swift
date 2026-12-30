import SwiftUI

public struct AuroraView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    private let styles = ["电影摄影", "胶片暗调", "瑞士海报", "UI 概念", "建筑极简"]
    private let ratios = ["1:1", "16:9", "9:16", "4:3"]
    private let columns = [GridItem(.flexible(), spacing: 11), GridItem(.flexible(), spacing: 11)]

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text("Aurora 工坊")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(p.ink1)
                            .tracking(-0.4)
                        Text("v2.5")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(p.violet)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(p.violet.opacity(0.12)))
                            .overlay(Capsule().strokeBorder(p.violet.opacity(0.24), lineWidth: 0.75))
                    }
                    Text("原生光影与对话联调")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(p.ink2)
                }
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: "photo.stack.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(p.violet)
                    Text("\(store.auroraArtworks.count)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(p.ink1)
                    Text("已生成")
                        .font(.system(size: 10))
                        .foregroundColor(p.ink3)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .grokGlassCapsule(fill: p.surface2)
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            GrokHairline()

            ScrollView {
                VStack(spacing: 14) {
                    promptStudio
                    gallery
                }
                .padding(16)
            }
        }
        .background(Color.clear)
    }

    private var promptStudio: some View {
        VStack(spacing: 11) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(p.violet)
                    .grokIconTile(tint: p.violet, size: 30, radius: 9)
                TextField("描述画面光影、材质与镜头语言...", text: $store.auroraPrompt, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(2...4)
                    .font(.system(size: 13.5))
                    .foregroundColor(p.ink1)
                    .padding(.top, 1)

                Button { store.enhanceAuroraPrompt() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("润色")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(p.violet)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(p.violet.opacity(0.12)))
                    .overlay(Capsule().strokeBorder(p.violet.opacity(0.26), lineWidth: 0.75))
                }
                .buttonStyle(GrokPressStyle(scale: 0.94))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(styles, id: \.self) { st in
                        let on = store.auroraStyle == st
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                store.auroraStyle = st
                            }
                        } label: {
                            Text(st)
                                .font(.system(size: 11, weight: on ? .semibold : .medium))
                                .foregroundColor(on ? p.ctaFg : p.ink2)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(on ? p.ctaBg : p.surface2.opacity(0.80))
                                        .overlay(Capsule().strokeBorder(on ? p.specular : p.hairline, lineWidth: 0.75))
                                )
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.95))
                    }
                }
            }

            GrokHairline()

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(ratios, id: \.self) { r in
                        let on = store.auroraRatio == r
                        Button { store.auroraRatio = r } label: {
                            Text(r)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(on ? p.cyan : p.ink2)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(on ? p.cyan.opacity(0.13) : Color.clear)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(on ? p.cyan.opacity(0.55) : p.hairline, lineWidth: 0.8)
                                )
                        }
                        .buttonStyle(GrokPressStyle(scale: 0.93))
                    }

                    Button {
                        store.auroraQuality = store.auroraQuality == "2K" ? "HD" : "2K"
                    } label: {
                        Text(store.auroraQuality)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(p.violet)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.violet.opacity(0.12)))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.violet.opacity(0.26), lineWidth: 0.75))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.93))
                }

                Spacer(minLength: 4)

                Button { store.generateAuroraArtwork() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.auroraGenerating ? "hourglass" : "sparkles")
                            .font(.system(size: 11, weight: .semibold))
                        Text(store.auroraGenerating ? "采样中..." : "立即生成")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(p.ctaFg)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(p.ctaBg)
                            .overlay(Capsule().strokeBorder(p.specular, lineWidth: 0.75))
                            .shadow(color: p.floatingShadow, radius: 9, y: 4)
                    )
                }
                .buttonStyle(GrokPressStyle(scale: 0.95))
                .disabled(store.auroraGenerating)
                .opacity(store.auroraGenerating ? 0.72 : 1)
            }
        }
        .padding(14)
        .grokPanel(cornerRadius: 21, fill: p.surface1.opacity(p.isDark ? 0.90 : 0.96), shadow: 13)
    }

    private var gallery: some View {
        LazyVGrid(columns: columns, spacing: 11) {
            ForEach(store.auroraArtworks) { art in
                Button { store.activeLightboxArtwork = art } label: {
                    ZStack(alignment: .bottomLeading) {
                        ProceduralArtworkView(kind: art.kind, enhanced: true)
                            .aspectRatio(1, contentMode: .fill)

                        LinearGradient(
                            colors: [.clear, .clear, Color.black.opacity(0.86)],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        VStack(alignment: .leading, spacing: 4) {
                            Text(art.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
                            HStack(spacing: 5) {
                                Text(art.style)
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundColor(.white.opacity(0.88))
                                    .padding(.horizontal, 5.5)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.white.opacity(0.14)))
                                Spacer(minLength: 2)
                                Text(art.ratio)
                                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.82))
                            }
                        }
                        .padding(10)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: p.cardShadow, radius: 12, y: 6)
                }
                .buttonStyle(GrokPressStyle(scale: 0.97))
            }
        }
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
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(artwork.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(p.ink1)
                    Text("Seed \(artwork.seed) · CFG \(String(format: "%.1f", artwork.cfg)) · \(artwork.steps) steps")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.ink3)
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(p.ink2)
                        .frame(width: 30, height: 30)
                        .grokGlassCapsule(fill: p.surface2)
                }
                .buttonStyle(GrokPressStyle(scale: 0.92))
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
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.95), .white.opacity(0.65)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 2)
                        .shadow(color: .black.opacity(0.4), radius: 4)
                        .position(x: geo.size.width * split.value, y: geo.size.height / 2)

                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.75), lineWidth: 1.2))
                        .overlay(
                            Image(systemName: "arrow.left.and.right")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(.white)
                        )
                        .frame(width: 32, height: 32)
                        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                        .position(x: geo.size.width * split.value, y: geo.size.height / 2)

                    VStack {
                        HStack {
                            Text("原始")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.white.opacity(0.9))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.black.opacity(0.45)))
                            Spacer()
                            Text("2K 精修")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(p.cyan.opacity(0.72)))
                        }
                        Spacer()
                    }
                    .padding(10)
                }
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.30), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.22), radius: 14, y: 7)
            }
            .frame(height: 220)

            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(p.cyan)
                Slider(value: $split.value, in: 0.1...0.9).tint(p.cyan)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("PROMPT")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(p.ink3)
                    .tracking(0.6)
                Text(artwork.prompt)
                    .font(.system(size: 12))
                    .foregroundColor(p.ink2)
                    .lineSpacing(2.5)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(p.surface2.opacity(0.70))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(p.hairline, lineWidth: 0.75)
                    )
            )

            HStack(spacing: 10) {
                Button {
                    onClose()
                    onGenerateVariant()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "dice")
                            .font(.system(size: 11, weight: .semibold))
                        Text("图生变体")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundColor(p.ink1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .grokGlassCapsule(fill: p.surface2)
                }
                .buttonStyle(GrokPressStyle(scale: 0.97))

                Button { onSendToChat(artwork) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 11, weight: .semibold))
                        Text("带图进对话精修")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundColor(p.ctaFg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(p.ctaBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(p.specular, lineWidth: 0.75)
                            )
                    )
                }
                .buttonStyle(GrokPressStyle(scale: 0.97))
            }
        }
        .padding(20)
        .background(
            ZStack {
                GrokAmbientBackground(accent: p.violet, secondary: p.cyan)
                p.surface1.opacity(0.78)
            }
        )
    }
}
