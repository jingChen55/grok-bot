package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.AuroraArtwork
import com.grokbot.android.ui.components.ObsidianCard
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

@Composable
fun AuroraScreen(
    state: GrokBotUiState,
    onUpdatePrompt: (String) -> Unit,
    onEnhancePrompt: () -> Unit,
    onSelectStyle: (String) -> Unit,
    onSelectRatio: (String) -> Unit,
    onToggleQuality: () -> Unit,
    onGenerate: () -> Unit,
    onOpenLightbox: (AuroraArtwork) -> Unit
) {
    val p = LocalObsidianPalette.current
    val styles = listOf("电影摄影", "胶片暗调", "瑞士海报", "UI 概念", "建筑极简")
    val ratios = listOf("1:1", "16:9", "9:16", "4:3")

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text("Aurora 生图工坊", color = p.ink1, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                Text("Aurora v2.5 · 原生光影与对话联调", color = p.ink2, fontSize = 12.sp)
            }
            Text(
                text = "余 58/100",
                color = p.ink2,
                fontFamily = FontFamily.Monospace,
                fontSize = 11.sp,
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(p.surface2)
                    .padding(horizontal = 10.dp, vertical = 4.dp)
            )
        }

        HorizontalDivider(color = p.hairline, thickness = 0.75.dp)

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Top) {
                        BasicTextField(
                            value = state.auroraPrompt,
                            onValueChange = onUpdatePrompt,
                            textStyle = TextStyle(color = p.ink1, fontSize = 13.sp, lineHeight = 19.sp),
                            cursorBrush = SolidColor(p.cyan),
                            maxLines = 3,
                            modifier = Modifier.weight(1f)
                        )
                        Surface(
                            onClick = onEnhancePrompt,
                            shape = RoundedCornerShape(10.dp),
                            color = p.violetSoft
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 5.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Icon(GrokIcons.Sparkles, contentDescription = null, tint = p.violet, modifier = Modifier.size(13.dp))
                                Text("润色", color = p.violet, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }

                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        styles.forEach { st ->
                            val on = state.auroraStyle == st
                            Surface(
                                onClick = { onSelectStyle(st) },
                                shape = RoundedCornerShape(999.dp),
                                color = if (on) p.ctaBg else p.surface2
                            ) {
                                Text(
                                    text = st,
                                    color = if (on) p.ctaFg else p.ink2,
                                    fontSize = 11.5.sp,
                                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp)
                                )
                            }
                        }
                    }

                    HorizontalDivider(color = p.hairline)

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                            ratios.forEach { r ->
                                val on = state.auroraRatio == r
                                Surface(
                                    onClick = { onSelectRatio(r) },
                                    shape = RoundedCornerShape(8.dp),
                                    color = if (on) p.cyanSoft else Color.Transparent,
                                    border = BorderStroke(1.dp, if (on) p.cyan else p.hairline)
                                ) {
                                    Text(
                                        text = r,
                                        color = if (on) p.cyan else p.ink2,
                                        fontFamily = FontFamily.Monospace,
                                        fontSize = 10.5.sp,
                                        modifier = Modifier.padding(horizontal = 7.dp, vertical = 4.dp)
                                    )
                                }
                            }
                            Surface(
                                onClick = onToggleQuality,
                                shape = RoundedCornerShape(8.dp),
                                color = p.violetSoft,
                                border = BorderStroke(1.dp, p.hairline)
                            ) {
                                Text(
                                    text = state.auroraQuality,
                                    color = p.violet,
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 10.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    modifier = Modifier.padding(horizontal = 7.dp, vertical = 4.dp)
                                )
                            }
                        }

                        Button(
                            onClick = onGenerate,
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg),
                            contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp),
                            modifier = Modifier.height(34.dp)
                        ) {
                            Text(if (state.auroraGenerating) "采样中..." else "立即生成", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }

            LazyVerticalGrid(
                columns = GridCells.Fixed(2),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
                modifier = Modifier.weight(1f)
            ) {
                items(state.auroraArtworks, key = { it.id }) { art ->
                    Box(
                        modifier = Modifier
                            .aspectRatio(1f)
                            .clip(RoundedCornerShape(20.dp))
                            .clickable { onOpenLightbox(art) }
                    ) {
                        ProceduralArtworkCanvas(kind = art.kind, enhanced = true, modifier = Modifier.fillMaxSize())
                        Column(
                            modifier = Modifier
                                .align(Alignment.BottomStart)
                                .fillMaxWidth()
                                .background(Brush.verticalGradient(listOf(Color.Transparent, Color(0xCC000000))))
                                .padding(10.dp)
                        ) {
                            Text(art.title, color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(art.style, color = Color(0xCCFFFFFF), fontSize = 10.sp)
                                Text(art.ratio, color = Color(0xCCFFFFFF), fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun AuroraLightboxContent(
    artwork: AuroraArtwork,
    onSendToChat: (AuroraArtwork) -> Unit,
    onGenerateVariant: () -> Unit,
    onClose: () -> Unit
) {
    val p = LocalObsidianPalette.current
    var split by remember { mutableFloatStateOf(0.55f) }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp)
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Column {
                Text(artwork.title, color = p.ink1, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                Text("Seed ${artwork.seed} · CFG ${artwork.cfg} · ${artwork.steps} steps", color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
            }
            Text("2K 精修对比", color = p.cyan, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
        }

        // Interactive Before/After Comparison Canvas (concentric clipRect alignment)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(210.dp)
                .clip(RoundedCornerShape(18.dp))
        ) {
            ProceduralArtworkCanvas(kind = artwork.kind, enhanced = false, modifier = Modifier.fillMaxSize())
            ProceduralArtworkCanvas(
                kind = artwork.kind,
                enhanced = true,
                modifier = Modifier
                    .fillMaxSize()
                    .drawWithContent {
                        clipRect(right = size.width * split) {
                            this@drawWithContent.drawContent()
                        }
                    }
            )
            // Crisp vertical split divider line
            Canvas(modifier = Modifier.fillMaxSize()) {
                val x = size.width * split
                drawLine(Color.White.copy(alpha = 0.9f), Offset(x, 0f), Offset(x, size.height), strokeWidth = 3f)
            }
            Text(
                text = "2K 精修",
                color = Color.White,
                fontSize = 10.sp,
                modifier = Modifier
                    .align(Alignment.TopStart)
                    .padding(8.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(Color(0x99000000))
                    .padding(horizontal = 6.dp, vertical = 2.dp)
            )
            Text(
                text = "初稿",
                color = Color.White,
                fontSize = 10.sp,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(8.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(Color(0x99000000))
                    .padding(horizontal = 6.dp, vertical = 2.dp)
            )
        }

        Slider(
            value = split,
            onValueChange = { split = it },
            valueRange = 0.1f..0.9f,
            colors = SliderDefaults.colors(thumbColor = p.cyan, activeTrackColor = p.cyan)
        )

        Text(
            text = artwork.prompt,
            color = p.ink2,
            fontSize = 12.sp,
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .background(p.surface2)
                .padding(10.dp)
        )

        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            OutlinedButton(
                onClick = {
                    onClose()
                    onGenerateVariant()
                },
                modifier = Modifier.weight(1f).height(40.dp),
                shape = RoundedCornerShape(12.dp)
            ) {
                Text("图生变体", fontSize = 12.sp)
            }
            Button(
                onClick = { onSendToChat(artwork) },
                modifier = Modifier.weight(1.3f).height(40.dp),
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
            ) {
                Text("带图进对话精修", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
fun ProceduralArtworkCanvas(
    kind: String,
    enhanced: Boolean,
    modifier: Modifier = Modifier
) {
    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        when (kind) {
            "obsidian" -> {
                drawRect(
                    brush = Brush.radialGradient(
                        colors = listOf(if (enhanced) Color(0xFF153652) else Color(0xFF0E2133), Color(0xFF04060A)),
                        center = Offset(w * 0.35f, h * 0.3f),
                        radius = w * 0.9f
                    )
                )
                drawCircle(
                    color = Color(0xFF38BDF8).copy(alpha = if (enhanced) 0.78f else 0.42f),
                    radius = w * 0.28f,
                    center = Offset(w * 0.52f, h * 0.46f),
                    style = Stroke(width = if (enhanced) 6f else 3f)
                )
                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(Color.White, Color(0xFF38BDF8), Color.Transparent),
                        center = Offset(w * 0.52f, h * 0.46f),
                        radius = w * 0.18f
                    ),
                    radius = w * 0.18f,
                    center = Offset(w * 0.52f, h * 0.46f)
                )
            }
            "rain" -> {
                drawRect(
                    brush = Brush.linearGradient(
                        colors = listOf(Color(0xFF090612), Color(0xFF1D112E), if (enhanced) Color(0xFF3D1A14) else Color(0xFF231114))
                    )
                )
                drawCircle(Color(0xFFFB923C).copy(alpha = if (enhanced) 0.55f else 0.3f), w * 0.18f, Offset(w * 0.28f, h * 0.32f))
                drawCircle(Color(0xFFA78BFA).copy(alpha = if (enhanced) 0.55f else 0.3f), w * 0.22f, Offset(w * 0.74f, h * 0.30f))
                drawRect(Color(0xCC05060A), topLeft = Offset(w * 0.12f, h * 0.42f), size = Size(w * 0.22f, h * 0.58f))
                drawRect(Color(0xD905060A), topLeft = Offset(w * 0.42f, h * 0.26f), size = Size(w * 0.24f, h * 0.74f))
            }
            "monolith" -> {
                drawRect(Color(0xFF0D0E12))
                val beam = Path().apply {
                    moveTo(w * 0.16f, 0f)
                    lineTo(w * 0.72f, 0f)
                    lineTo(w * 0.42f, h)
                    lineTo(0f, h)
                    close()
                }
                drawPath(
                    path = beam,
                    brush = Brush.linearGradient(listOf(if (enhanced) Color.White else Color(0xFFCBD5E1), Color(0xFF475569), Color(0xFF0D0E12)))
                )
                drawRect(Color(0xFF07080B), topLeft = Offset(w * 0.42f, h * 0.2f), size = Size(w * 0.24f, h * 0.64f))
            }
            else -> {
                drawRect(Brush.linearGradient(listOf(Color(0xFF070B14), Color(0xFF111827))))
                drawCircle(Color(0xFF34D399).copy(alpha = if (enhanced) 0.45f else 0.24f), w * 0.32f, Offset(w * 0.68f, h * 0.36f))
                drawRoundRect(
                    color = Color(0x26FFFFFF),
                    topLeft = Offset(w * 0.22f, h * 0.28f),
                    size = Size(w * 0.56f, h * 0.42f),
                    cornerRadius = androidx.compose.ui.geometry.CornerRadius(24f, 24f)
                )
            }
        }
    }
}
