package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.KeyboardArrowDown
import androidx.compose.material.icons.outlined.KeyboardArrowUp
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.PulseStory
import com.grokbot.android.ui.components.ObsidianCard
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

@Composable
fun PulseScreen(
    state: GrokBotUiState,
    onSelectCategory: (String) -> Unit,
    onRefresh: () -> Unit,
    onInjectPrompt: (String) -> Unit
) {
    val p = LocalObsidianPalette.current
    val categories = listOf("全部", "AI & 科技", "金融市场", "热议争议")
    val filtered = if (state.pulseCategory == "全部") {
        state.pulseStories
    } else {
        state.pulseStories.filter { it.category == state.pulseCategory }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text("实时热脉 · X Pulse", color = p.ink1, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                    Text("实时流同步 · ${state.pulseSyncedLabel}更新", color = p.ink2, fontSize = 12.sp)
                }
                FilledTonalButton(
                    onClick = onRefresh,
                    colors = ButtonDefaults.filledTonalButtonColors(containerColor = p.surface2, contentColor = p.ink1),
                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp)
                ) {
                    Icon(GrokIcons.Refresh, contentDescription = null, modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(5.dp))
                    Text("刷新", fontSize = 12.sp)
                }
            }

            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                categories.forEach { cat ->
                    val on = state.pulseCategory == cat
                    Surface(
                        onClick = { onSelectCategory(cat) },
                        shape = RoundedCornerShape(999.dp),
                        color = if (on) p.ctaBg else p.surface2,
                        border = BorderStroke(1.dp, if (on) Color.Transparent else p.hairline)
                    ) {
                        Text(
                            text = cat,
                            color = if (on) p.ctaFg else p.ink2,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp)
                        )
                    }
                }
            }
        }

        HorizontalDivider(color = p.hairline, thickness = 0.75.dp)

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            items(filtered, key = { it.id }) { story ->
                PulseStoryCard(
                    story = story,
                    agentName = state.selectedAgent.displayName,
                    onDeepDive = { onInjectPrompt(story.prompt) },
                    onRoast = { onInjectPrompt("用毒舌直给风格锐评：${story.title}") }
                )
            }
        }
    }
}

@Composable
private fun PulseStoryCard(
    story: PulseStory,
    agentName: String,
    onDeepDive: () -> Unit,
    onRoast: () -> Unit
) {
    val p = LocalObsidianPalette.current
    var timelineOpen by remember { mutableStateOf(story.id == "p1") }

    ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = story.heat,
                        color = p.cyan,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .background(p.cyanSoft)
                            .padding(horizontal = 8.dp, vertical = 3.dp)
                    )
                    Text(story.delta, color = p.emerald, fontFamily = FontFamily.Monospace, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                    SparklineArea(points = story.sparkPoints, strokeColor = p.cyan, modifier = Modifier.size(width = 68.dp, height = 24.dp))
                }
                Text(story.credibility, color = p.emerald, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
            }

            Text(story.title, color = p.ink1, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, lineHeight = 21.sp)

            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                story.bullets.forEach { bullet ->
                    Text("· $bullet", color = p.ink2, fontSize = 12.5.sp, lineHeight = 18.sp)
                }
            }

            // Collapsible Verification Timeline
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(p.surface2)
                    .padding(10.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { timelineOpen = !timelineOpen },
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("核查演进时间线（${story.timeline.size} 节点）", color = p.ink2, fontSize = 11.5.sp, fontWeight = FontWeight.Medium)
                    Icon(
                        imageVector = if (timelineOpen) GrokIcons.ChevronUp else GrokIcons.ChevronDown,
                        contentDescription = null,
                        tint = p.ink3,
                        modifier = Modifier.size(16.dp)
                    )
                }
                if (timelineOpen) {
                    story.timeline.forEach { (time, desc) ->
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(time, color = p.cyan, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                            Text(desc, color = p.ink1, fontSize = 11.5.sp)
                        }
                    }
                }
            }

            // Sentiment Bar
            Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("X 舆论情感分布", color = p.ink3, fontSize = 10.5.sp)
                    Text("支持 ${story.posPct}% · 中立 ${story.neuPct}% · 质疑 ${story.negPct}%", color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 10.5.sp)
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(6.dp)
                        .clip(RoundedCornerShape(999.dp)),
                    horizontalArrangement = Arrangement.spacedBy(2.dp)
                ) {
                    Box(Modifier.weight(story.posPct.toFloat()).fillMaxHeight().background(p.emerald))
                    Box(Modifier.weight(story.neuPct.toFloat()).fillMaxHeight().background(p.ink3.copy(alpha = 0.45f)))
                    Box(Modifier.weight(story.negPct.toFloat()).fillMaxHeight().background(p.ember))
                }
            }

            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                Button(
                    onClick = onDeepDive,
                    modifier = Modifier.weight(1.3f).height(38.dp),
                    shape = RoundedCornerShape(12.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
                ) {
                    Text("交由 $agentName 深挖", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
                OutlinedButton(
                    onClick = onRoast,
                    modifier = Modifier.weight(0.9f).height(38.dp),
                    shape = RoundedCornerShape(12.dp),
                    border = BorderStroke(1.dp, p.ember.copy(alpha = 0.5f)),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = p.ember)
                ) {
                    Text("毒舌锐评", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
}

@Composable
private fun SparklineArea(
    points: List<Float>,
    strokeColor: Color,
    modifier: Modifier = Modifier
) {
    Canvas(modifier = modifier) {
        if (points.size < 2) return@Canvas
        val stepX = size.width / (points.size - 1)
        val linePath = Path()
        val areaPath = Path()
        points.forEachIndexed { idx, v ->
            val x = idx * stepX
            val y = size.height * v
            if (idx == 0) {
                linePath.moveTo(x, y)
                areaPath.moveTo(0f, size.height)
                areaPath.lineTo(x, y)
            } else {
                linePath.lineTo(x, y)
                areaPath.lineTo(x, y)
            }
        }
        areaPath.lineTo(size.width, size.height)
        areaPath.close()

        drawPath(
            path = areaPath,
            brush = Brush.verticalGradient(listOf(strokeColor.copy(alpha = 0.32f), Color.Transparent))
        )
        drawPath(
            path = linePath,
            color = strokeColor,
            style = Stroke(width = 3.2f, cap = StrokeCap.Round)
        )
        drawCircle(
            color = strokeColor,
            radius = 4f,
            center = Offset(size.width, size.height * points.last())
        )
    }
}
