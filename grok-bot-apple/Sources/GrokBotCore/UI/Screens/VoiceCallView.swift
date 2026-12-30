import SwiftUI

public struct VoiceCallView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    private var stageAccent: Color {
        switch store.voiceStage {
        case .listening: return p.cyan
        case .thinking: return p.violet
        case .speaking: return p.emerald
        case .muted: return p.ink3
        }
    }

    private var stageSecondary: Color {
        switch store.voiceStage {
        case .listening: return p.violet
        case .thinking: return p.ember
        case .speaking: return p.cyan
        case .muted: return p.surface3
        }
    }

    public var body: some View {
        ZStack {
            GrokAmbientBackground(accent: stageAccent, secondary: stageSecondary)

            VStack(spacing: 14) {
                topBar

                Spacer(minLength: 4)

                if store.voiceVisionEnabled {
                    visionHUD
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                orbStage

                stageLabel

                suggestionRow

                Spacer(minLength: 4)

                transcriptCard

                bottomControls
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .onAppear {
            store.startVoiceListening()
        }
        .onDisappear {
            store.voiceController.stopRecording(submit: false)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            AgentKindBadge(kind: store.selectedAgent.kind, label: "语音直控 · \(store.selectedAgent.displayName)")
            Spacer()
            Button {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    store.voiceVisionEnabled.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.voiceVisionEnabled ? "video.fill" : "video.slash")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(store.voiceVisionEnabled ? "视觉 HUD 开" : "镜头识别")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(store.voiceVisionEnabled ? p.cyan : p.ink2)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .grokGlassCapsule(
                    fill: store.voiceVisionEnabled ? p.cyan.opacity(0.14) : p.surface2,
                    border: store.voiceVisionEnabled ? p.cyan.opacity(0.40) : nil
                )
            }
            .buttonStyle(GrokPressStyle(scale: 0.94))
        }
    }

    private var visionHUD: some View {
        VStack(spacing: 8) {
            HStack {
                HStack(spacing: 5) {
                    Circle().fill(p.cyan).frame(width: 5, height: 5)
                    Text("VISION HUD · 1FPS OCR")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(p.cyan)
                }
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "scope")
                        .font(.system(size: 9, weight: .semibold))
                    Text("LOCKED 98.4%")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                }
                .foregroundColor(p.emerald)
            }
            HStack(spacing: 9) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(p.cyan)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PC 屏幕 · 代码报错识别")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                    Text("点击下方指令交给 \(store.selectedAgent.displayName)")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundColor(p.cyan.opacity(0.9))
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(p.cyan.opacity(0.12))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(p.cyan.opacity(0.45), lineWidth: 0.9)
            )
            Text("目标 Pane: \(store.selectedWorkspace.paneRef)")
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundColor(p.ink3)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(argb: 0xFF08111F).opacity(0.93))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [p.cyan.opacity(0.55), p.cyan.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: p.cyan.opacity(0.18), radius: 16, y: 7)
        )
    }

    private var orbStage: some View {
        let orbSize: CGFloat = store.voiceVisionEnabled ? 150 : 214
        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [stageAccent.opacity(0.20), stageSecondary.opacity(0.08), .clear],
                        center: .center,
                        startRadius: 20,
                        endRadius: orbSize * 0.78
                    )
                )
                .frame(width: orbSize * 1.55, height: orbSize * 1.55)

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [stageAccent.opacity(0.24), stageSecondary.opacity(0.10), .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
                .frame(width: orbSize * 1.24, height: orbSize * 1.24)
                .rotationEffect(.degrees(24))

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [.clear, stageSecondary.opacity(0.20), stageAccent.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.1
                )
                .frame(width: orbSize * 1.44, height: orbSize * 1.44)

            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            p.surface1.opacity(0.38),
                            p.surface2.opacity(0.14),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: orbSize * 0.96, height: orbSize * 0.96)
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [p.specular, p.hairlineStrong, .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: stageAccent.opacity(0.16), radius: 22, y: 8)

            VoiceOrbView(stage: store.voiceStage)
                .frame(width: orbSize, height: orbSize)
        }
        .frame(width: orbSize * 1.55, height: orbSize * 1.55)
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: store.voiceVisionEnabled)
    }

    private var stageLabel: some View {
        HStack(spacing: 7) {
            GrokStatusDot(color: stageAccent, size: 6)
            Text(store.voiceStage.rawValue)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(p.ink1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .grokGlassCapsule(fill: p.surface1, border: stageAccent.opacity(0.26), shadow: true)
    }

    private var suggestionRow: some View {
        HStack(spacing: 8) {
            ForEach(["让 omp 检查当前仓库状态", "让 pi 跑一次单测"], id: \.self) { phrase in
                Button { store.sendVoicePrompt(phrase) } label: {
                    Text(phrase)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(p.ink2)
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .grokGlassCapsule(fill: p.surface2)
                }
                .buttonStyle(GrokPressStyle(scale: 0.95))
            }
        }
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "quote.bubble.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(p.cyan)
                Text("实时转写")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(p.ink3)
                Spacer()
                Text("LIVE")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundColor(p.emerald)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(p.emerald.opacity(0.12)))
            }
            ForEach(Array(store.voiceTranscript.suffix(3).enumerated()), id: \.offset) { _, entry in
                HStack(alignment: .top, spacing: 7) {
                    Text(entry.0 ? "你" : store.selectedAgent.displayName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(entry.0 ? p.cyan : p.violet)
                        .frame(width: 48, alignment: .leading)
                    Text(entry.1)
                        .font(.system(size: 12.5))
                        .foregroundColor(entry.0 ? p.ink2 : p.ink1)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .grokPanel(cornerRadius: 18, fill: p.surface1.opacity(p.isDark ? 0.84 : 0.92), shadow: 11)
    }

    private var bottomControls: some View {
        HStack(spacing: 34) {
            Button { store.voiceVisionEnabled.toggle() } label: {
                Image(systemName: store.voiceVisionEnabled ? "video.fill" : "video.slash")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(store.voiceVisionEnabled ? p.cyan : p.ink1)
                    .frame(width: 50, height: 50)
                    .grokGlassCapsule(
                        fill: store.voiceVisionEnabled ? p.cyan.opacity(0.14) : p.surface2,
                        border: store.voiceVisionEnabled ? p.cyan.opacity(0.36) : nil,
                        shadow: true
                    )
            }
            .buttonStyle(GrokPressStyle(scale: 0.92))

            Button { store.toggleVoiceMic() } label: {
                Image(systemName: store.voiceStage == .muted ? "mic.slash.fill" : "mic.fill")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(store.voiceStage == .muted ? p.rose : p.ctaFg)
                    .frame(width: 60, height: 60)
                    .background(
                        Circle()
                            .fill(store.voiceStage == .muted ? p.surface3 : p.ctaBg)
                            .overlay(Circle().strokeBorder(p.specular, lineWidth: 1))
                            .shadow(color: p.floatingShadow, radius: 14, y: 6)
                    )
            }
            .buttonStyle(GrokPressStyle(scale: 0.92))

            Button { store.endVoiceCall() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 54, height: 54)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(argb: 0xFFF87171), Color(argb: 0xFFDC2626)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
                            .shadow(color: Color.red.opacity(0.34), radius: 14, y: 6)
                    )
            }
            .buttonStyle(GrokPressStyle(scale: 0.92))
        }
        .padding(.bottom, 4)
    }
}
