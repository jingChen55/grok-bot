package com.grokbot.android.ui.components

import android.graphics.RuntimeShader
import android.os.Build
import androidx.compose.animation.core.*
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import com.grokbot.android.ui.state.VoiceStage
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

private const val VOICE_ORB_AGSL = """
    uniform float2 resolution;
    uniform float time;
    uniform float intensity;
    uniform float3 primaryCol;
    uniform float3 secondaryCol;

    half4 main(float2 fragCoord) {
        float2 uv = (fragCoord - 0.5 * resolution) / min(resolution.x, resolution.y);
        float r = length(uv);
        float angle = atan(uv.y, uv.x);
        float wave = sin(angle * 4.0 + time * 2.2) * 0.032 * intensity
                   + cos(angle * 6.0 - time * 1.7) * 0.018 * intensity;

        float ring = exp(-abs(r - (0.28 + wave)) * 28.0);
        float core = smoothstep(0.24 + wave * 0.5, 0.0, r);
        float halo = exp(-r * 3.8) * 0.55;

        float3 col = mix(secondaryCol, primaryCol, 0.5 + 0.5 * sin(angle + time));
        float edgeMask = smoothstep(0.50, 0.34, r);
        float3 finalCol = (col * (halo + ring * 1.35) + mix(col, float3(1.0), 0.72) * core) * edgeMask;
        float alpha = clamp((halo + ring + core) * edgeMask, 0.0, 1.0);
        return half4(finalCol, alpha);
    }
"""

/**
 * High-performance Voice Orb:
 * - On Android 13+ (API 33+): executes directly on GPU via AGSL RuntimeShader (near-zero CPU cost).
 * - On Android 8-12: gracefully falls back to hardware-accelerated Compose Canvas rings & spectrum ticks.
 */
@Composable
fun VoiceOrbCanvas(
    stage: VoiceStage,
    modifier: Modifier = Modifier
) {
    val infiniteTransition = rememberInfiniteTransition(label = "voice_orb")
    val phase by infiniteTransition.animateFloat(
        initialValue = 0f,
        targetValue = (2f * PI).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 4200, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "orb_phase"
    )

    val (primary, secondary, intensity) = when (stage) {
        VoiceStage.LISTENING -> Triple(Color(0xFF38BDF8), Color(0xFF818CF8), 0.85f)
        VoiceStage.THINKING -> Triple(Color(0xFFA78BFA), Color(0xFF38BDF8), 1.15f)
        VoiceStage.SPEAKING -> Triple(Color(0xFF34D399), Color(0xFF38BDF8), 1.45f)
        VoiceStage.MUTED -> Triple(Color(0xFF64748B), Color(0xFF334155), 0.25f)
    }

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        val shader = remember { RuntimeShader(VOICE_ORB_AGSL) }
        Canvas(modifier = modifier) {
            shader.setFloatUniform("resolution", size.width, size.height)
            shader.setFloatUniform("time", phase * 2f)
            shader.setFloatUniform("intensity", intensity)
            shader.setFloatUniform("primaryCol", primary.red, primary.green, primary.blue)
            shader.setFloatUniform("secondaryCol", secondary.red, secondary.green, secondary.blue)
            drawRect(brush = ShaderBrush(shader))
        }
    } else {
        Canvas(modifier = modifier) {
            val cx = size.width / 2f
            val cy = size.height / 2f
            val baseR = size.minDimension * 0.24f

            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(primary.copy(alpha = 0.35f), Color.Transparent),
                    center = Offset(cx, cy),
                    radius = size.minDimension * 0.48f
                ),
                radius = size.minDimension * 0.48f,
                center = Offset(cx, cy)
            )

            // 32 perimeter audio ticks
            for (i in 0 until 32) {
                val ang = (i / 32f) * (2f * PI.toFloat()) + phase * 0.3f
                val mag = (6f + kotlin.math.abs(sin(i * 0.8f + phase * 2f)) * 14f * intensity)
                val r1 = baseR * 1.42f
                val r2 = r1 + mag
                drawLine(
                    color = primary.copy(alpha = 0.45f),
                    start = Offset(cx + cos(ang) * r1, cy + sin(ang) * r1),
                    end = Offset(cx + cos(ang) * r2, cy + sin(ang) * r2),
                    strokeWidth = 3f,
                    cap = StrokeCap.Round
                )
            }

            // 2 fluid orbital rings
            for (layer in 0..1) {
                val path = Path()
                val ringR = baseR * (1.06f + layer * 0.16f)
                for (step in 0..64) {
                    val a = (step / 64f) * (2f * PI.toFloat())
                    val wave = sin(a * (3 + layer) + phase * if (layer == 0) 2f else -1.5f) * 10f * intensity
                    val r = ringR + wave
                    val x = cx + cos(a) * r
                    val y = cy + sin(a) * r
                    if (step == 0) path.moveTo(x, y) else path.lineTo(x, y)
                }
                path.close()
                drawPath(
                    path = path,
                    color = if (layer == 0) primary else secondary.copy(alpha = 0.72f),
                    style = Stroke(width = 3.5f - layer)
                )
            }

            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(Color.White, primary, secondary),
                    center = Offset(cx - baseR * 0.25f, cy - baseR * 0.25f),
                    radius = baseR * 0.9f
                ),
                radius = baseR * 0.72f,
                center = Offset(cx, cy)
            )
        }
    }
}
