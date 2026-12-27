package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Mic
import androidx.compose.material.icons.outlined.MicOff
import androidx.compose.material.icons.outlined.Videocam
import androidx.compose.material.icons.outlined.VideocamOff
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.ui.components.AgentKindBadge
import com.grokbot.android.ui.components.ObsidianCard
import com.grokbot.android.ui.components.VoiceOrbCanvas
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.state.VoiceStage
import com.grokbot.android.ui.theme.LocalObsidianPalette

@Composable
fun VoiceScreen(
    state: GrokBotUiState,
    onSetStage: (VoiceStage) -> Unit,
    onToggleVision: () -> Unit,
    onSimulateUtterance: (String) -> Unit,
    onEndCall: () -> Unit
) {
    val p = LocalObsidianPalette.current

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
            .padding(horizontal = 20.dp, vertical = 14.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            AgentKindBadge(state.selectedAgent.kind, "语音直控 · ${state.selectedAgent.displayName}")
            Surface(
                onClick = onToggleVision,
                shape = RoundedCornerShape(999.dp),
                color = if (state.voiceVisionEnabled) p.cyanSoft else p.surface2,
                border = BorderStroke(1.dp, if (state.voiceVisionEnabled) p.cyan else p.hairline)
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    Icon(
                        imageVector = if (state.voiceVisionEnabled) GrokIcons.Video else GrokIcons.VideoOff,
                        contentDescription = null,
                        tint = if (state.voiceVisionEnabled) p.cyan else p.ink2,
                        modifier = Modifier.size(15.dp)
                    )
                    Text(
                        text = if (state.voiceVisionEnabled) "视觉 HUD 开" else "镜头识别",
                        color = if (state.voiceVisionEnabled) p.cyan else p.ink2,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium
                    )
                }
            }
        }

        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
            // Optional Live Vision Camera HUD
            if (state.voiceVisionEnabled) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(176.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(
                            Brush.radialGradient(
                                listOf(Color(0xFF10223A), Color(0xFF060A12))
                            )
                        )
                        .border(1.dp, p.cyan.copy(alpha = 0.55f), RoundedCornerShape(22.dp))
                        .padding(14.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().align(Alignment.TopCenter),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text("VISION HUD · 1FPS OCR", color = p.cyan, fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                        Text("LOCKED 98.4%", color = p.emerald, fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                    }
                    Column(
                        modifier = Modifier
                            .align(Alignment.Center)
                            .clip(RoundedCornerShape(14.dp))
                            .background(p.cyan.copy(alpha = 0.12f))
                            .border(1.dp, p.cyan.copy(alpha = 0.7f), RoundedCornerShape(14.dp))
                            .padding(horizontal = 16.dp, vertical = 10.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        Text("PC 屏幕 · TypeScript / Gradle 报错", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        Text("TS2345 · 点击下方语音指令交给 ${state.selectedAgent.displayName}", color = Color(0xFF7DD3FC), fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                    }
                    Text(
                        text = "目标 Pane: ${state.selectedWorkspace.paneRef}",
                        color = Color(0xFF94A3B8),
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.sp,
                        modifier = Modifier.align(Alignment.BottomCenter)
                    )
                }
                Spacer(Modifier.height(10.dp))
            }

            VoiceOrbCanvas(
                stage = state.voiceStage,
                modifier = Modifier.size(if (state.voiceVisionEnabled) 156.dp else 224.dp)
            )
            Spacer(Modifier.height(8.dp))
            Text(state.voiceStage.label, color = p.ink1, fontSize = 13.5.sp, fontWeight = FontWeight.Medium)
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("让 omp 修复屏幕上的报错", "让 pi 跑一次单测").forEach { phrase ->
                    Surface(
                        shape = RoundedCornerShape(999.dp),
                        color = p.surface2,
                        border = BorderStroke(1.dp, p.hairline),
                        modifier = Modifier.clickable { onSimulateUtterance(phrase) }
                    ) {
                        Text(phrase, color = p.ink2, fontSize = 11.5.sp, modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp))
                    }
                }
            }
        }

        Column(verticalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.fillMaxWidth()) {
            ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 18.dp) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                    state.voiceTranscript.takeLast(3).forEach { (isUser, line) ->
                        Text(
                            text = "${if (isUser) "你" else state.selectedAgent.displayName}：$line",
                            color = if (isUser) p.ink2 else p.ink1,
                            fontSize = 12.5.sp,
                            lineHeight = 19.sp
                        )
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceEvenly,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Surface(
                    onClick = onToggleVision,
                    shape = CircleShape,
                    color = if (state.voiceVisionEnabled) p.cyanSoft else p.surface2,
                    modifier = Modifier.size(52.dp)
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(
                            imageVector = if (state.voiceVisionEnabled) GrokIcons.Video else GrokIcons.VideoOff,
                            contentDescription = "镜头",
                            tint = if (state.voiceVisionEnabled) p.cyan else p.ink1,
                            modifier = Modifier.size(22.dp)
                        )
                    }
                }

                Surface(
                    onClick = {
                        val next = if (state.voiceStage == VoiceStage.MUTED) VoiceStage.LISTENING else VoiceStage.MUTED
                        onSetStage(next)
                    },
                    shape = CircleShape,
                    color = if (state.voiceStage == VoiceStage.MUTED) p.surface3 else p.ctaBg,
                    modifier = Modifier.size(58.dp)
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(
                            imageVector = if (state.voiceStage == VoiceStage.MUTED) GrokIcons.MicOff else GrokIcons.Mic,
                            contentDescription = "静音",
                            tint = if (state.voiceStage == VoiceStage.MUTED) p.rose else p.ctaFg,
                            modifier = Modifier.size(24.dp)
                        )
                    }
                }

                Surface(
                    onClick = onEndCall,
                    shape = CircleShape,
                    color = Color(0xFFEF4444),
                    modifier = Modifier.size(58.dp)
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(GrokIcons.Close, contentDescription = "结束", tint = Color.White, modifier = Modifier.size(22.dp))
                    }
                }
            }
        }
    }
}
