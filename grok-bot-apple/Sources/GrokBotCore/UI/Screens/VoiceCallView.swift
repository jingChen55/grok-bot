import SwiftUI

public struct VoiceCallView: View {
    @Environment(\.grokPalette) private var p
    @ObservedObject var store: GrokBotStore

    public var body: some View {
        VStack(spacing: 16) {
            // Top bar
            HStack {
                AgentKindBadge(kind: store.selectedAgent.kind, label: "语音直控 · \(store.selectedAgent.displayName)")
                Spacer()
                Button { store.voiceVisionEnabled.toggle() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.voiceVisionEnabled ? "video.fill" : "video.slash")
                            .font(.system(size: 12.5))
                        Text(store.voiceVisionEnabled ? "视觉 HUD 开" : "镜头识别")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(store.voiceVisionEnabled ? p.cyan : p.ink2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(store.voiceVisionEnabled ? p.cyanSoft : p.surface2))
                    .overlay(Capsule().stroke(store.voiceVisionEnabled ? p.cyan : p.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 8)

            if store.voiceVisionEnabled {
                VStack(spacing: 8) {
                    HStack {
                        Text("VISION HUD · 1FPS OCR").font(.system(size: 10, design: .monospaced)).foregroundColor(p.cyan)
                        Spacer()
                        Text("LOCKED 98.4%").font(.system(size: 10, design: .monospaced)).foregroundColor(p.emerald)
                    }
                    VStack(spacing: 4) {
                        Text("PC 屏幕 · 代码报错识别").font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                        Text("点击下方指令交给 \(store.selectedAgent.displayName)").font(.system(size: 10, design: .monospaced)).foregroundColor(p.cyan)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(p.cyan.opacity(0.12)))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.cyan.opacity(0.6), lineWidth: 1))
                    Text("目标 Pane: \(store.selectedWorkspace.paneRef)").font(.system(size: 10, design: .monospaced)).foregroundColor(p.ink3)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color(argb: 0xFF0A1426)))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(p.cyan.opacity(0.45), lineWidth: 1))
            }

            VoiceOrbView(stage: store.voiceStage)
                .frame(width: store.voiceVisionEnabled ? 150 : 210, height: store.voiceVisionEnabled ? 150 : 210)

            Text(store.voiceStage.rawValue)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(p.ink1)

            HStack(spacing: 8) {
                ForEach(["让 omp 检查当前仓库状态", "让 pi 跑一次单测"], id: \.self) { phrase in
                    Button { store.sendVoicePrompt(phrase) } label: {
                        Text(phrase)
                            .font(.system(size: 11.5))
                            .foregroundColor(p.ink2)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(p.surface2))
                            .overlay(Capsule().stroke(p.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 8)

            ObsidianCard(cornerRadius: 18) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(store.voiceTranscript.suffix(3).enumerated()), id: \.offset) { _, entry in
                        Text("\(entry.0 ? "你" : store.selectedAgent.displayName)：\(entry.1)")
                            .font(.system(size: 12.5))
                            .foregroundColor(entry.0 ? p.ink2 : p.ink1)
                            .lineSpacing(3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }

            // Bottom Voice Controls
            HStack(spacing: 36) {
                Button { store.voiceVisionEnabled.toggle() } label: {
                    Image(systemName: store.voiceVisionEnabled ? "video.fill" : "video.slash")
                        .font(.system(size: 19))
                        .foregroundColor(store.voiceVisionEnabled ? p.cyan : p.ink1)
                        .frame(width: 50, height: 50)
                        .background(Circle().fill(store.voiceVisionEnabled ? p.cyanSoft : p.surface2))
                }
                .buttonStyle(.plain)

                Button { store.toggleVoiceMic() } label: {
                    Image(systemName: store.voiceStage == .muted ? "mic.slash.fill" : "mic.fill")
                        .font(.system(size: 22))
                        .foregroundColor(store.voiceStage == .muted ? p.rose : p.ctaFg)
                        .frame(width: 58, height: 58)
                        .background(Circle().fill(store.voiceStage == .muted ? p.surface3 : p.ctaBg))
                }
                .buttonStyle(.plain)

                Button { store.endVoiceCall() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 56, height: 56)
                        .background(Circle().fill(Color(argb: 0xFFEF4444)))
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 10)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(p.bg)
        .onAppear {
            store.startVoiceListening()
        }
    }
}
