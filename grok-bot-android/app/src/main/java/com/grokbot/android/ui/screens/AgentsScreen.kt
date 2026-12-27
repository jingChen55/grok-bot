package com.grokbot.android.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.ui.components.AgentKindBadge
import com.grokbot.android.ui.components.ObsidianCard
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

@Composable
fun AgentsScreen(
    state: GrokBotUiState,
    onSelectComputer: (String) -> Unit,
    onSelectAgent: (String) -> Unit,
    onSelectWorkspace: (String) -> Unit,
    onUpdateStyleMatrix: (Float, Float) -> Unit,
    showHeader: Boolean = true
) {
    val p = LocalObsidianPalette.current

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        if (showHeader) {
            Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp)) {
                Text("Herdr 节点 · PC 智能体矩阵", color = p.ink1, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                Text(
                    text = "${state.computers.size} 台在线电脑 · 支持 omp / pi / Claude / Codex",
                    color = p.ink2,
                    fontSize = 12.sp
                )
            }
            HorizontalDivider(color = p.hairline, thickness = 0.75.dp)
        }

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                Text("Herdr 互联电脑节点", color = p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            }

            item {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    state.computers.forEach { comp ->
                        val selected = comp.id == state.selectedComputerId
                        ObsidianCard(
                            modifier = Modifier
                                .weight(1f)
                                .clickable { onSelectComputer(comp.id) },
                            cornerRadius = 18.dp,
                            borderColor = if (selected) p.cyan else p.hairline
                        ) {
                            Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text(if (comp.online) "在线" else "离线", color = p.emerald, fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold)
                                    Text("${comp.latencyMs}ms", color = p.cyan, fontFamily = FontFamily.Monospace, fontSize = 10.5.sp)
                                }
                                Text(comp.name, color = p.ink1, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                                Text(comp.os, color = p.ink3, fontSize = 10.5.sp, maxLines = 1)
                            }
                        }
                    }
                }
            }

            item {
                ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("二维回复风格矩阵（拖拽调节）", color = p.ink1, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                            Text(
                                text = "直给 ${(state.directnessX * 100).toInt()}% · 深度 ${(state.depthY * 100).toInt()}%",
                                color = p.cyan,
                                fontFamily = FontFamily.Monospace,
                                fontSize = 11.sp
                            )
                        }

                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(152.dp)
                                .clip(RoundedCornerShape(16.dp))
                                .background(p.surface2)
                                .pointerInput(Unit) {
                                    detectDragGestures { change, _ ->
                                        change.consume()
                                        val nx = (change.position.x / size.width.toFloat()).coerceIn(0.04f, 0.96f)
                                        val ny = (1f - change.position.y / size.height.toFloat()).coerceIn(0.04f, 0.96f)
                                        onUpdateStyleMatrix(nx, ny)
                                    }
                                }
                        ) {
                            Canvas(modifier = Modifier.fillMaxSize()) {
                                drawRect(
                                    brush = Brush.radialGradient(
                                        colors = listOf(p.ember.copy(alpha = 0.16f), Color.Transparent),
                                        center = Offset(size.width * 0.85f, size.height * 0.2f),
                                        radius = size.width * 0.55f
                                    )
                                )
                                drawLine(p.hairlineStrong, Offset(0f, size.height / 2f), Offset(size.width, size.height / 2f), 1.5f)
                                drawLine(p.hairlineStrong, Offset(size.width / 2f, 0f), Offset(size.width / 2f, size.height), 1.5f)
                                val px = size.width * state.directnessX
                                val py = size.height * (1f - state.depthY)
                                val dotColor = if (state.directnessX > 0.6f) p.ember else p.cyan
                                drawCircle(dotColor.copy(alpha = 0.28f), 26f, Offset(px, py))
                                drawCircle(dotColor, 12f, Offset(px, py))
                                drawCircle(Color.White, 4f, Offset(px, py))
                            }
                            Text("深度分析", color = p.ink3, fontSize = 10.sp, modifier = Modifier.align(Alignment.TopCenter).padding(top = 6.dp))
                            Text("极简结论", color = p.ink3, fontSize = 10.sp, modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = 6.dp))
                            Text("克制严谨", color = p.ink3, fontSize = 10.sp, modifier = Modifier.align(Alignment.CenterStart).padding(start = 8.dp))
                            Text("犀利直给", color = p.ember, fontSize = 10.sp, modifier = Modifier.align(Alignment.CenterEnd).padding(end = 8.dp))
                        }
                    }
                }
            }

            item { Text("PC 端智能体运行时（Herdr Pane / 插件）", color = p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold) }

            items(state.agents, key = { it.id }) { agent ->
                val selected = agent.id == state.selectedAgentId
                ObsidianCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { onSelectAgent(agent.id) },
                    cornerRadius = 20.dp,
                    borderColor = if (selected) p.cyan else p.hairline
                ) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Text(agent.displayName, color = p.ink1, fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold)
                                AgentKindBadge(agent.kind)
                            }
                            Text(
                                text = if (selected) "当前激活" else "切换",
                                color = if (selected) p.emerald else p.cyan,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                        Text(
                            text = "${agent.runtime} · ${agent.model} · v${agent.cliVersion}",
                            color = p.ink2,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 11.sp
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            agent.capabilities.forEach { cap ->
                                Text(
                                    text = cap,
                                    color = p.ink2,
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 10.5.sp,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(p.surface2)
                                        .padding(horizontal = 8.dp, vertical = 3.dp)
                                )
                            }
                        }
                    }
                }
            }

            item {
                Spacer(Modifier.height(4.dp))
                Text("Herdr 工作区与活跃 Pane", color = p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            }

            items(state.workspaces, key = { it.id }) { ws ->
                val selected = ws.id == state.selectedWorkspaceId
                ObsidianCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { onSelectWorkspace(ws.id) },
                    cornerRadius = 18.dp,
                    borderColor = if (selected) p.emerald else p.hairline
                ) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("${ws.name} (${ws.gitBranch})", color = p.ink1, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold)
                            Text(ws.paneRef, color = p.cyan, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                        }
                        Text(ws.path, color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                    }
                }
            }
        }
    }
}
