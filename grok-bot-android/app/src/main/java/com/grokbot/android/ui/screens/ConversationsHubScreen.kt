package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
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
import com.grokbot.android.data.protocol.PcAgentKind
import com.grokbot.android.data.protocol.PcWorkspace
import com.grokbot.android.ui.components.WorkspaceSwitcherModal
import com.grokbot.android.ui.components.WorkspaceSwitcherMode
import com.grokbot.android.ui.components.abbreviateWorkspacePath
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

/**
 * Editorial, card-bloat-free Level-1 "对话" Home Screen.
 *
 * Design principles applied:
 * - Strong typographic display header (no decorative box logo clutter).
 * - Quiet borderless search field (Spotlight-style soft surface fill).
 * - Compact tactile Project Rail where the active selection carries the single bold contrast moment.
 * - Full-bleed conversation list with crisp inset hairline dividers (no nested SaaS-card boxes).
 */
@Composable
fun ConversationsHubScreen(
    state: GrokBotUiState,
    onOpenVoice: () -> Unit,
    onSelectProjectFilter: (String?) -> Unit,
    onStartNewChatInProject: (String?) -> Unit,
    onOpenSession: (ChatSessionSummary) -> Unit,
    onTogglePinWorkspace: (String) -> Unit = {},
    onCreateOrAddWorkspace: (path: String, createIfMissing: Boolean, initGit: Boolean, onDone: (PcWorkspace?) -> Unit) -> Unit = { _, _, _, cb -> cb(null) },
    onRemoveCustomWorkspace: (String) -> Unit = {}
) {
    val p = LocalObsidianPalette.current
    var searchQuery by remember { mutableStateOf("") }
    var showWorkspaceSheet by remember { mutableStateOf(false) }

    val filteredSessions = remember(state.sessions, state.selectedProjectFilterId, searchQuery) {
        val q = searchQuery.trim().lowercase()
        state.sessions.filter { sess ->
            val matchProject = state.selectedProjectFilterId == null || sess.workspaceId == state.selectedProjectFilterId
            val matchQuery = q.isEmpty() ||
                sess.title.lowercase().contains(q) ||
                sess.lastMessagePreview.lowercase().contains(q) ||
                sess.workspaceName.lowercase().contains(q) ||
                sess.paneRef.lowercase().contains(q)
            matchProject && matchQuery
        }
    }

    val pinnedSessions = remember(filteredSessions) { filteredSessions.filter { it.pinned } }
    val recentSessions = remember(filteredSessions) { filteredSessions.filterNot { it.pinned } }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 28.dp)
        ) {
            // 1. Editorial Display Header
            item {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = 20.dp, end = 16.dp, top = 16.dp, bottom = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Column(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(3.dp)
                    ) {
                        Text(
                            text = "对话",
                            color = p.ink1,
                            fontSize = 28.sp,
                            fontWeight = FontWeight.Bold,
                            letterSpacing = (-0.6).sp
                        )
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(6.dp)
                                    .clip(CircleShape)
                                    .background(if (state.pcOnline) p.emerald else p.rose)
                            )
                            Text(
                                text = "${state.selectedComputer.name.removeSuffix(".local")}  ${state.selectedComputer.latencyMs}ms",
                                color = p.ink3,
                                fontFamily = FontFamily.Monospace,
                                fontSize = 11.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                    }

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        IconButton(onClick = onOpenVoice) {
                            Icon(
                                imageVector = GrokIcons.Waveform,
                                contentDescription = "语音通话",
                                tint = p.ink2,
                                modifier = Modifier.size(21.dp)
                            )
                        }
                        Surface(
                            onClick = { onStartNewChatInProject(state.selectedProjectFilterId) },
                            shape = RoundedCornerShape(999.dp),
                            color = p.ctaBg
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Icon(
                                    imageVector = GrokIcons.Compose,
                                    contentDescription = "新对话",
                                    tint = p.ctaFg,
                                    modifier = Modifier.size(15.dp)
                                )
                                Text(
                                    text = "新对话",
                                    color = p.ctaFg,
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1
                                )
                            }
                        }
                    }
                }
            }

            // 2. Borderless Quiet Search Bar
            item {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 20.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(p.surface2.copy(alpha = 0.78f))
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(9.dp)
                ) {
                    Icon(
                        imageVector = GrokIcons.Search,
                        contentDescription = null,
                        tint = p.ink3,
                        modifier = Modifier.size(16.dp)
                    )
                    Box(modifier = Modifier.weight(1f)) {
                        if (searchQuery.isEmpty()) {
                            Text("搜索项目或历史对话", color = p.ink3, fontSize = 13.5.sp)
                        }
                        BasicTextField(
                            value = searchQuery,
                            onValueChange = { searchQuery = it },
                            singleLine = true,
                            textStyle = TextStyle(color = p.ink1, fontSize = 13.5.sp),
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

            // 3. Redesigned Active Workspace Bar + Minimal Quick Switcher Strip
            item {
                val activeWs = state.selectedProjectFilterId?.let { id ->
                    state.workspaces.firstOrNull { it.id == id }
                }
                val quickWorkspaces = remember(state.workspaces, state.pinnedWorkspaceIds, state.recentWorkspaceIds) {
                    state.orderedWorkspaces.take(4)
                }

                Column(
                    modifier = Modifier.padding(top = 14.dp, bottom = 6.dp),
                    verticalArrangement = Arrangement.spacedBy(9.dp)
                ) {
                    // Active Workspace Bar -> Opens full Command-Palette WorkspaceSwitcherModal
                    Surface(
                        onClick = { showWorkspaceSheet = true },
                        shape = RoundedCornerShape(14.dp),
                        color = p.surface1,
                        border = BorderStroke(0.75.dp, p.hairline),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 20.dp)
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 13.dp, vertical = 11.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            Icon(
                                imageVector = if (activeWs != null) GrokIcons.Folder else GrokIcons.Grid,
                                contentDescription = null,
                                tint = p.cyan,
                                modifier = Modifier.size(17.dp)
                            )
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    Text(
                                        text = activeWs?.name ?: "全部工作区",
                                        color = p.ink1,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    if (activeWs != null) {
                                        Text(
                                            text = activeWs.gitBranch,
                                            color = p.ink2,
                                            fontSize = 10.sp,
                                            fontFamily = FontFamily.Monospace,
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(999.dp))
                                                .background(p.surface2)
                                                .padding(horizontal = 6.dp, vertical = 1.5.dp)
                                        )
                                    }
                                }
                                Text(
                                    text = if (activeWs != null) {
                                        abbreviateWorkspacePath(activeWs.path)
                                    } else {
                                        "共 ${state.workspaces.size} 个工作区 · ${state.sessions.size} 个会话"
                                    },
                                    color = p.ink3,
                                    fontSize = 11.sp,
                                    fontFamily = FontFamily.Monospace,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Text(
                                    text = "切换 / 新建",
                                    color = p.cyan,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.SemiBold
                                )
                                Icon(
                                    imageVector = GrokIcons.ChevronDown,
                                    contentDescription = null,
                                    tint = p.cyan,
                                    modifier = Modifier.size(14.dp)
                                )
                            }
                        }
                    }

                    // Single-row compact quick chips: 全部 + Top 4 Pinned/Recent + 管理/新建
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState())
                            .padding(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(7.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        val allSelected = state.selectedProjectFilterId == null
                        Surface(
                            onClick = { onSelectProjectFilter(null) },
                            shape = RoundedCornerShape(999.dp),
                            color = if (allSelected) p.ctaBg else p.surface2.copy(alpha = 0.72f)
                        ) {
                            Text(
                                text = "全部",
                                color = if (allSelected) p.ctaFg else p.ink2,
                                fontSize = 12.sp,
                                fontWeight = if (allSelected) FontWeight.SemiBold else FontWeight.Medium,
                                modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp)
                            )
                        }

                        quickWorkspaces.forEach { ws ->
                            val selected = state.selectedProjectFilterId == ws.id
                            val pinned = ws.id in state.pinnedWorkspaceIds
                            Surface(
                                onClick = { onSelectProjectFilter(if (selected) null else ws.id) },
                                shape = RoundedCornerShape(999.dp),
                                color = if (selected) p.ctaBg else p.surface2.copy(alpha = 0.72f)
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                                ) {
                                    if (pinned) {
                                        Icon(
                                            imageVector = GrokIcons.Pin,
                                            contentDescription = null,
                                            tint = if (selected) p.ctaFg else p.ember,
                                            modifier = Modifier.size(11.dp)
                                        )
                                    }
                                    Text(
                                        text = ws.name,
                                        color = if (selected) p.ctaFg else p.ink1,
                                        fontSize = 12.sp,
                                        fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium,
                                        maxLines = 1
                                    )
                                }
                            }
                        }

                        Surface(
                            onClick = { showWorkspaceSheet = true },
                            shape = RoundedCornerShape(999.dp),
                            color = p.cyanSoft,
                            border = BorderStroke(0.6.dp, p.cyan.copy(alpha = 0.35f))
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Icon(GrokIcons.Plus, contentDescription = null, tint = p.cyan, modifier = Modifier.size(12.dp))
                                Text("管理", color = p.cyan, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }

            // 4. Pinned Conversations (Clean Editorial Full-Bleed List)
            if (pinnedSessions.isNotEmpty()) {
                item {
                    Text(
                        text = "置顶",
                        color = p.ink3,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 4.dp)
                    )
                }
                itemsIndexed(pinnedSessions, key = { _, it -> "pin_${it.id}" }) { idx, session ->
                    EditorialConversationRow(
                        session = session,
                        hasPendingApproval = state.pendingApprovalCount > 0 && session.pendingApprovals > 0,
                        showTopDivider = idx > 0,
                        onClick = { onOpenSession(session) }
                    )
                }
            }

            // 5. Recent Conversations (only render header when there are non-pinned items or empty state)
            if (recentSessions.isNotEmpty() || filteredSessions.isEmpty()) {
                item {
                    Text(
                        text = if (state.selectedProjectFilterId == null) "最近" else "其他会话",
                        color = p.ink3,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 18.dp, bottom = 4.dp)
                    )
                }
            }

            if (filteredSessions.isEmpty()) {
                item {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 24.dp, vertical = 32.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Text(
                            text = if (searchQuery.isNotEmpty()) "没有找到匹配「$searchQuery」的会话" else "该项目还没有对话记录",
                            color = p.ink2,
                            fontSize = 13.5.sp
                        )
                        TextButton(onClick = { onStartNewChatInProject(state.selectedProjectFilterId) }) {
                            Text("立即发起新对话", color = p.cyan, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            } else {
                itemsIndexed(recentSessions, key = { _, it -> "rec_${it.id}" }) { idx, session ->
                    EditorialConversationRow(
                        session = session,
                        hasPendingApproval = state.pendingApprovalCount > 0 && session.pendingApprovals > 0,
                        showTopDivider = idx > 0,
                        onClick = { onOpenSession(session) }
                    )
                }
            }
        }
    }

    if (showWorkspaceSheet) {
        WorkspaceSwitcherModal(
            state = state,
            mode = WorkspaceSwitcherMode.HUB_FILTER,
            onDismiss = { showWorkspaceSheet = false },
            onSelectWorkspace = { ws -> onSelectProjectFilter(ws?.id) },
            onStartNewChat = { wsId -> onStartNewChatInProject(wsId) },
            onTogglePin = onTogglePinWorkspace,
            onCreateOrAddWorkspace = onCreateOrAddWorkspace,
            onRemoveCustomWorkspace = onRemoveCustomWorkspace
        )
    }
}

@Composable
private fun CompactProjectTile(
    workspace: PcWorkspace,
    sessionCount: Int,
    selected: Boolean,
    onSelect: () -> Unit,
    onQuickNew: () -> Unit
) {
    val p = LocalObsidianPalette.current
    val fg = if (selected) p.ctaFg else p.ink1
    val subFg = if (selected) p.ctaFg.copy(alpha = 0.72f) else p.ink3

    Surface(
        onClick = onSelect,
        shape = RoundedCornerShape(14.dp),
        color = if (selected) p.ctaBg else p.surface1,
        border = if (selected) null else BorderStroke(0.6.dp, p.hairline)
    ) {
        Row(
            modifier = Modifier.padding(start = 13.dp, end = 10.dp, top = 11.dp, bottom = 11.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        imageVector = GrokIcons.Folder,
                        contentDescription = null,
                        tint = if (selected) p.ctaFg else p.cyan,
                        modifier = Modifier.size(14.dp)
                    )
                    Text(
                        text = workspace.name,
                        color = fg,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1
                    )
                }
                Text(
                    text = "${workspace.gitBranch}  ·  $sessionCount",
                    color = subFg,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 10.5.sp,
                    maxLines = 1
                )
            }

            IconButton(
                onClick = onQuickNew,
                modifier = Modifier.size(26.dp)
            ) {
                Icon(
                    imageVector = GrokIcons.Plus,
                    contentDescription = "在 ${workspace.name} 新建对话",
                    tint = subFg,
                    modifier = Modifier.size(15.dp)
                )
            }
        }
    }
}

@Composable
private fun EditorialConversationRow(
    session: ChatSessionSummary,
    hasPendingApproval: Boolean,
    showTopDivider: Boolean,
    onClick: () -> Unit
) {
    val p = LocalObsidianPalette.current
    val accent = when (session.agentKind) {
        PcAgentKind.OMP -> p.cyan
        PcAgentKind.PI -> p.violet
        PcAgentKind.CLAUDE -> p.claudeAccent
        PcAgentKind.CODEX -> p.codexAccent
        PcAgentKind.CUSTOM -> p.ember
    }
    val shortLabel = when (session.agentKind) {
        PcAgentKind.OMP -> "omp"
        PcAgentKind.PI -> "pi"
        PcAgentKind.CLAUDE -> "CL"
        PcAgentKind.CODEX -> "CX"
        PcAgentKind.CUSTOM -> "AI"
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
    ) {
        if (showTopDivider) {
            HorizontalDivider(
                color = p.hairline,
                thickness = 0.5.dp,
                modifier = Modifier.padding(start = 70.dp, end = 20.dp)
            )
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalAlignment = Alignment.Top
        ) {
            // Borderless Soft Circular Agent Monogram (with subtle pending dot when needed)
            Box(modifier = Modifier.padding(top = 2.dp)) {
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(accent.copy(alpha = 0.12f)),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = shortLabel,
                        color = accent,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Bold
                    )
                }
                if (hasPendingApproval) {
                    Box(
                        modifier = Modifier
                            .size(9.dp)
                            .align(Alignment.TopEnd)
                            .clip(CircleShape)
                            .background(p.bg)
                            .padding(1.5.dp)
                            .clip(CircleShape)
                            .background(p.ember)
                    )
                }
            }

            // Editorial Typographic Content Column
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = session.title,
                        color = p.ink1,
                        fontSize = 15.sp,
                        fontWeight = FontWeight.SemiBold,
                        letterSpacing = (-0.2).sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f)
                    )
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(5.dp),
                        modifier = Modifier.padding(start = 10.dp)
                    ) {
                        if (session.pinned) {
                            Icon(
                                imageVector = GrokIcons.Pin,
                                contentDescription = "置顶",
                                tint = p.ink3,
                                modifier = Modifier.size(11.dp)
                            )
                        }
                        Text(
                            text = session.updatedAt,
                            color = p.ink3,
                            fontSize = 11.5.sp
                        )
                    }
                }

                Text(
                    text = session.lastMessagePreview.ifEmpty { "点击继续与 PC 智能体对话" },
                    color = p.ink2,
                    fontSize = 13.sp,
                    lineHeight = 18.5.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )

                // Quiet single metadata footer (zero gray pill clutter!)
                Row(
                    modifier = Modifier.padding(top = 1.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Text(
                        text = session.workspaceName,
                        color = p.ink3,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium
                    )
                    Text(
                        text = session.paneRef,
                        color = p.ink3.copy(alpha = 0.78f),
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.5.sp
                    )
                    if (hasPendingApproval) {
                        Spacer(Modifier.weight(1f))
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(5.5.dp)
                                    .clip(CircleShape)
                                    .background(p.ember)
                            )
                            Text(
                                text = "等待批准",
                                color = p.ember,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                    }
                }
            }
        }
    }
}
