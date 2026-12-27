package com.grokbot.android.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.ChatSessionSummary
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.AppTab
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

/**
 * In-Chat Quick Switch Drawer (opened from Level-2 ChatScreen).
 * Lets the user jump between PC Projects & Recent Conversations or return to all Tabs
 * without leaving the active chat flow.
 */
@Composable
fun GrokNavigationDrawerSheet(
    state: GrokBotUiState,
    onNewChat: () -> Unit,
    onSelectTab: (AppTab) -> Unit,
    onSelectSession: (ChatSessionSummary) -> Unit,
    onOpenThemeSheet: () -> Unit
) {
    val p = LocalObsidianPalette.current
    var searchQuery by remember { mutableStateOf("") }
    var selectedWsFilter by remember { mutableStateOf<String?>(null) }

    val filteredSessions = remember(state.sessions, selectedWsFilter, searchQuery) {
        val q = searchQuery.trim().lowercase()
        state.sessions.filter {
            val matchWs = selectedWsFilter == null || it.workspaceId == selectedWsFilter
            val matchQ = q.isEmpty() ||
                it.title.lowercase().contains(q) ||
                it.workspaceName.lowercase().contains(q) ||
                it.paneRef.lowercase().contains(q)
            matchWs && matchQ
        }
    }

    ModalDrawerSheet(
        drawerContainerColor = p.surface1,
        drawerContentColor = p.ink1,
        modifier = Modifier.width(316.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
        ) {
            // 1. Header + New Chat
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column {
                    Text("项目与最近对话", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = p.ink1)
                    Text(
                        text = "${state.workspaces.size} 个项目 · ${state.sessions.size} 条会话",
                        fontSize = 11.sp,
                        color = p.ink3
                    )
                }

                FilledTonalButton(
                    onClick = onNewChat,
                    colors = ButtonDefaults.filledTonalButtonColors(
                        containerColor = p.ctaBg,
                        contentColor = p.ctaFg
                    ),
                    shape = RoundedCornerShape(999.dp),
                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                    modifier = Modifier.height(34.dp)
                ) {
                    Icon(GrokIcons.Compose, contentDescription = "新建对话", modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("新对话", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
            }

            // 2. Search Bar
            Surface(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 14.dp)
                    .padding(bottom = 10.dp),
                shape = RoundedCornerShape(14.dp),
                color = p.surface2,
                border = BorderStroke(1.dp, p.hairline)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp, vertical = 9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Icon(GrokIcons.Search, contentDescription = null, tint = p.ink3, modifier = Modifier.size(16.dp))
                    Box(modifier = Modifier.weight(1f)) {
                        if (searchQuery.isEmpty()) {
                            Text("搜索项目、对话或 Herdr Pane...", color = p.ink3, fontSize = 12.5.sp)
                        }
                        BasicTextField(
                            value = searchQuery,
                            onValueChange = { searchQuery = it },
                            singleLine = true,
                            textStyle = TextStyle(color = p.ink1, fontSize = 12.5.sp),
                            cursorBrush = SolidColor(p.cyan),
                            modifier = Modifier.fillMaxWidth()
                        )
                    }
                    if (searchQuery.isNotEmpty()) {
                        Icon(
                            imageVector = GrokIcons.Close,
                            contentDescription = "清空",
                            tint = p.ink3,
                            modifier = Modifier
                                .size(15.dp)
                                .clickable { searchQuery = "" }
                        )
                    }
                }
            }

            // 3. Projects + Recent Conversations
            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 12.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("PC 项目工作区", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = p.ink3)
                    if (selectedWsFilter != null) {
                        Text(
                            text = "全部",
                            fontSize = 11.sp,
                            color = p.cyan,
                            modifier = Modifier.clickable { selectedWsFilter = null }
                        )
                    }
                }

                state.workspaces.forEach { ws ->
                    val active = selectedWsFilter == ws.id
                    Surface(
                        onClick = { selectedWsFilter = if (active) null else ws.id },
                        shape = RoundedCornerShape(12.dp),
                        color = if (active) p.surface2 else Color.Transparent,
                        border = BorderStroke(1.dp, if (active) p.cyan.copy(alpha = 0.6f) else p.hairline),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 11.dp, vertical = 9.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                                modifier = Modifier.weight(1f)
                            ) {
                                Icon(
                                    imageVector = GrokIcons.Folder,
                                    contentDescription = null,
                                    tint = if (active) p.cyan else p.ink2,
                                    modifier = Modifier.size(16.dp)
                                )
                                Text(
                                    text = ws.name,
                                    color = p.ink1,
                                    fontSize = 12.5.sp,
                                    fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            Text(
                                text = ws.paneRef,
                                color = if (active) p.cyan else p.ink3,
                                fontFamily = FontFamily.Monospace,
                                fontSize = 10.sp
                            )
                        }
                    }
                }

                Spacer(Modifier.height(6.dp))
                HorizontalDivider(color = p.hairline, thickness = 0.75.dp)
                Spacer(Modifier.height(4.dp))

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("最近对话", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = p.ink3)
                    Text("${filteredSessions.size} 条", fontSize = 10.5.sp, fontFamily = FontFamily.Monospace, color = p.ink3)
                }

                filteredSessions.forEach { session ->
                    val isCurrent = state.activeSessionId == session.id
                    Surface(
                        onClick = { onSelectSession(session) },
                        shape = RoundedCornerShape(14.dp),
                        color = if (isCurrent) p.surface2 else Color.Transparent,
                        border = BorderStroke(1.dp, if (isCurrent) p.cyan.copy(alpha = 0.6f) else p.hairline),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        Column(
                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 9.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(
                                    text = session.title,
                                    fontSize = 12.5.sp,
                                    fontWeight = if (isCurrent) FontWeight.SemiBold else FontWeight.Medium,
                                    color = p.ink1,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                Text(
                                    text = session.updatedAt,
                                    fontSize = 10.sp,
                                    color = p.ink3,
                                    modifier = Modifier.padding(start = 6.dp)
                                )
                            }
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(7.dp)
                            ) {
                                AgentKindBadge(session.agentKind)
                                Text(
                                    text = "${session.workspaceName} · ${session.paneRef}",
                                    fontSize = 10.sp,
                                    color = p.ink3,
                                    fontFamily = FontFamily.Monospace,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                    }
                }

                Spacer(Modifier.height(10.dp))
            }

            // 4. Bottom Dock: Back to Conversations Hub + Palette + Approvals/Settings
            HorizontalDivider(color = p.hairline, thickness = 0.75.dp)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(p.surface1)
                    .padding(horizontal = 14.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Surface(
                    onClick = { onSelectTab(AppTab.CHAT) },
                    shape = RoundedCornerShape(12.dp),
                    color = p.surface2,
                    border = BorderStroke(1.dp, p.hairline)
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Icon(GrokIcons.Grid, contentDescription = null, tint = p.ink1, modifier = Modifier.size(15.dp))
                        Text("全部对话列表", color = p.ink1, fontSize = 12.sp, fontWeight = FontWeight.Medium)
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                    IconButton(onClick = onOpenThemeSheet) {
                        Icon(
                            imageVector = GrokIcons.Palette,
                            contentDescription = "切换配色方案",
                            tint = p.cyan,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    IconButton(onClick = { onSelectTab(AppTab.SETTINGS) }) {
                        Icon(
                            imageVector = GrokIcons.Sliders,
                            contentDescription = "设置",
                            tint = p.ink2,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                }
            }
        }
    }
}
