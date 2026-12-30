package com.grokbot.android.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.PcWorkspace
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

enum class WorkspaceSwitcherMode {
    HUB_FILTER,
    CHAT_ACTIVE
}

fun abbreviateWorkspacePath(raw: String): String {
    if (raw == "~" || raw.startsWith("~/")) return raw
    val parts = raw.split("/").filter { it.isNotEmpty() }
    if (parts.size >= 2 && (parts[0] == "Users" || parts[0] == "home")) {
        return if (parts.size == 2) "~" else "~/" + parts.drop(2).joinToString("/")
    }
    return raw
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WorkspaceSwitcherModal(
    state: GrokBotUiState,
    mode: WorkspaceSwitcherMode,
    onDismiss: () -> Unit,
    onSelectWorkspace: (PcWorkspace?) -> Unit,
    onStartNewChat: (String) -> Unit,
    onTogglePin: (String) -> Unit,
    onCreateOrAddWorkspace: (path: String, createIfMissing: Boolean, initGit: Boolean, onDone: (PcWorkspace?) -> Unit) -> Unit,
    onRemoveCustomWorkspace: (String) -> Unit
) {
    val p = LocalObsidianPalette.current
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    var searchQuery by remember { mutableStateOf("") }
    var showAddPanel by remember { mutableStateOf(false) }
    var createNewMode by remember { mutableStateOf(true) }
    var initGit by remember { mutableStateOf(true) }
    var pathInput by remember { mutableStateOf("") }
    var isSubmitting by remember { mutableStateOf(false) }
    var pendingDelete by remember { mutableStateOf<PcWorkspace?>(null) }

    val ordered = remember(state.workspaces, state.pinnedWorkspaceIds, state.recentWorkspaceIds) {
        state.orderedWorkspaces
    }
    val filtered = remember(ordered, searchQuery) {
        val q = searchQuery.trim().lowercase()
        if (q.isEmpty()) ordered
        else ordered.filter { ws ->
            ws.name.lowercase().contains(q) ||
                ws.gitBranch.lowercase().contains(q) ||
                ws.path.lowercase().contains(q) ||
                abbreviateWorkspacePath(ws.path).lowercase().contains(q)
        }
    }
    val pinnedSet = remember(state.pinnedWorkspaceIds) { state.pinnedWorkspaceIds.toSet() }
    val pinnedList = remember(filtered, pinnedSet) { filtered.filter { it.id in pinnedSet } }
    val otherList = remember(filtered, pinnedSet) { filtered.filterNot { it.id in pinnedSet } }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = p.surface1,
        contentColor = p.ink1
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .fillMaxHeight(0.86f)
                .imePadding()
        ) {
            // Header
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 4.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        text = "工作区",
                        color = p.ink1,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold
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
                            text = "${state.selectedComputer.name.removeSuffix(".local")} · 共 ${state.workspaces.size} 个工作区",
                            color = p.ink3,
                            fontSize = 11.5.sp,
                            fontFamily = FontFamily.Monospace
                        )
                    }
                }
                TextButton(onClick = onDismiss) {
                    Text("完成", color = p.cyan, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold)
                }
            }

            Spacer(Modifier.height(10.dp))

            // Search bar
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(p.surface2.copy(alpha = 0.85f))
                    .padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Icon(GrokIcons.Search, contentDescription = null, tint = p.ink3, modifier = Modifier.size(16.dp))
                Box(modifier = Modifier.weight(1f)) {
                    if (searchQuery.isEmpty()) {
                        Text("搜索工作区名称、分支或路径...", color = p.ink3, fontSize = 13.sp)
                    }
                    BasicTextField(
                        value = searchQuery,
                        onValueChange = { searchQuery = it },
                        singleLine = true,
                        textStyle = TextStyle(color = p.ink1, fontSize = 13.sp),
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

            Spacer(Modifier.height(10.dp))

            // Create / Link Workspace Folder Toggle & Panel
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Surface(
                    onClick = { showAddPanel = !showAddPanel },
                    shape = RoundedCornerShape(12.dp),
                    color = p.surface2.copy(alpha = 0.65f),
                    border = BorderStroke(
                        width = 0.8.dp,
                        color = if (showAddPanel) p.cyan.copy(alpha = 0.4f) else p.hairline
                    )
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Icon(GrokIcons.Plus, contentDescription = null, tint = p.cyan, modifier = Modifier.size(15.dp))
                            Text(
                                text = "新建 / 关联工作区文件夹",
                                color = p.ink1,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                        Icon(
                            imageVector = if (showAddPanel) GrokIcons.ChevronUp else GrokIcons.ChevronDown,
                            contentDescription = null,
                            tint = p.ink3,
                            modifier = Modifier.size(15.dp)
                        )
                    }
                }

                if (showAddPanel) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(p.surface2.copy(alpha = 0.55f))
                            .padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            ModeTogglePill(
                                label = "新建文件夹",
                                active = createNewMode,
                                modifier = Modifier.weight(1f),
                                onClick = { createNewMode = true }
                            )
                            ModeTogglePill(
                                label = "关联已有目录",
                                active = !createNewMode,
                                modifier = Modifier.weight(1f),
                                onClick = { createNewMode = false }
                            )
                        }

                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(p.surface1)
                                .padding(horizontal = 11.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Icon(GrokIcons.Folder, contentDescription = null, tint = if (createNewMode) p.cyan else p.ink3, modifier = Modifier.size(15.dp))
                            Box(modifier = Modifier.weight(1f)) {
                                if (pathInput.isEmpty()) {
                                    Text(
                                        text = if (createNewMode) "新文件夹名（如 my-app，默认建在 ~/code/）" else "~/Projects/my-app 或 /Users/...",
                                        color = p.ink3,
                                        fontSize = 12.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                                BasicTextField(
                                    value = pathInput,
                                    onValueChange = { pathInput = it },
                                    singleLine = true,
                                    textStyle = TextStyle(color = p.ink1, fontSize = 12.5.sp, fontFamily = FontFamily.Monospace),
                                    cursorBrush = SolidColor(p.cyan),
                                    modifier = Modifier.fillMaxWidth()
                                )
                            }
                            if (pathInput.isNotEmpty()) {
                                Icon(
                                    imageVector = GrokIcons.Close,
                                    contentDescription = "清空",
                                    tint = p.ink3,
                                    modifier = Modifier
                                        .size(14.dp)
                                        .clickable { pathInput = "" }
                                )
                            }
                        }

                        if (createNewMode) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text("初始化 Git 仓库 (git init)", color = p.ink2, fontSize = 12.sp)
                                Switch(checked = initGit, onCheckedChange = { initGit = it })
                            }
                        }

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Button(
                                onClick = {
                                    val raw = pathInput.trim()
                                    if (raw.isEmpty() || isSubmitting) return@Button
                                    isSubmitting = true
                                    onCreateOrAddWorkspace(raw, createNewMode, createNewMode && initGit) { created ->
                                        isSubmitting = false
                                        if (created != null) {
                                            pathInput = ""
                                            if (createNewMode) {
                                                onSelectWorkspace(created)
                                                onDismiss()
                                            }
                                        }
                                    }
                                },
                                enabled = !isSubmitting && pathInput.isNotBlank(),
                                shape = RoundedCornerShape(999.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg),
                                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp)
                            ) {
                                Text(
                                    text = if (isSubmitting) "处理中..." else if (createNewMode) "创建并切换" else "添加目录",
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.SemiBold
                                )
                            }
                            Text(
                                text = if (createNewMode) "短名称建在 ~/code/" else "支持 ~ 与绝对路径",
                                color = p.ink3,
                                fontSize = 11.sp
                            )
                        }
                    }
                }
            }

            Spacer(Modifier.height(10.dp))
            HorizontalDivider(color = p.hairline, thickness = 0.75.dp)

            // Workspace list
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(top = 6.dp, bottom = 28.dp)
            ) {
                if (mode == WorkspaceSwitcherMode.HUB_FILTER && searchQuery.isBlank()) {
                    item {
                        val allSelected = state.selectedProjectFilterId == null
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    onSelectWorkspace(null)
                                    onDismiss()
                                }
                                .padding(horizontal = 20.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            Icon(
                                imageVector = GrokIcons.Grid,
                                contentDescription = null,
                                tint = if (allSelected) p.cyan else p.ink2,
                                modifier = Modifier.size(18.dp)
                            )
                            Column(modifier = Modifier.weight(1f)) {
                                Text("全部工作区", color = p.ink1, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                Text(
                                    text = "${state.sessions.size} 个会话 · 共 ${state.workspaces.size} 个工作区",
                                    color = p.ink3,
                                    fontSize = 11.sp,
                                    fontFamily = FontFamily.Monospace
                                )
                            }
                            if (allSelected) {
                                Icon(GrokIcons.Check, contentDescription = null, tint = p.cyan, modifier = Modifier.size(18.dp))
                            }
                        }
                        HorizontalDivider(color = p.hairline, thickness = 0.6.dp, modifier = Modifier.padding(horizontal = 20.dp))
                    }
                }

                if (filtered.isEmpty()) {
                    item {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 36.dp, horizontal = 24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Text("没有匹配的工作区", color = p.ink1, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                            Text("可展开上方「新建 / 关联工作区文件夹」直接创建", color = p.ink3, fontSize = 12.sp)
                        }
                    }
                } else {
                    if (pinnedList.isNotEmpty()) {
                        item {
                            Text(
                                text = "已置顶 (${pinnedList.size})",
                                color = p.ember,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 4.dp)
                            )
                        }
                        itemsIndexed(pinnedList, key = { _, ws -> "pin_${ws.id}" }) { idx, ws ->
                            WorkspaceRowItem(
                                ws = ws,
                                sessionCount = state.sessions.count { it.workspaceId == ws.id },
                                selected = if (mode == WorkspaceSwitcherMode.CHAT_ACTIVE) state.selectedWorkspaceId == ws.id else state.selectedProjectFilterId == ws.id,
                                pinned = true,
                                showDivider = idx > 0,
                                onSelect = {
                                    onSelectWorkspace(ws)
                                    onDismiss()
                                },
                                onNewChat = {
                                    onStartNewChat(ws.id)
                                    onDismiss()
                                },
                                onTogglePin = { onTogglePin(ws.id) },
                                onDeleteCustom = if (ws.isCustom) ({ pendingDelete = ws }) else null
                            )
                        }
                    }

                    if (otherList.isNotEmpty()) {
                        item {
                            Text(
                                text = "全部工作区 (${otherList.size})",
                                color = p.ink3,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 14.dp, bottom = 4.dp)
                            )
                        }
                        itemsIndexed(otherList, key = { _, ws -> "ws_${ws.id}" }) { idx, ws ->
                            WorkspaceRowItem(
                                ws = ws,
                                sessionCount = state.sessions.count { it.workspaceId == ws.id },
                                selected = if (mode == WorkspaceSwitcherMode.CHAT_ACTIVE) state.selectedWorkspaceId == ws.id else state.selectedProjectFilterId == ws.id,
                                pinned = false,
                                showDivider = idx > 0,
                                onSelect = {
                                    onSelectWorkspace(ws)
                                    onDismiss()
                                },
                                onNewChat = {
                                    onStartNewChat(ws.id)
                                    onDismiss()
                                },
                                onTogglePin = { onTogglePin(ws.id) },
                                onDeleteCustom = if (ws.isCustom) ({ pendingDelete = ws }) else null
                            )
                        }
                    }
                }
            }
        }
    }

    pendingDelete?.let { target ->
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            containerColor = p.surface1,
            titleContentColor = p.ink1,
            textContentColor = p.ink2,
            title = { Text("移除自定义工作区？", fontWeight = FontWeight.SemiBold) },
            text = { Text("将从 Grok Bot 列表移除「${target.name}」，不会删除你磁盘上的真实文件夹。") },
            confirmButton = {
                TextButton(onClick = {
                    pendingDelete = null
                    onRemoveCustomWorkspace(target.id)
                }) {
                    Text("移除", color = p.rose, fontWeight = FontWeight.SemiBold)
                }
            },
            dismissButton = {
                TextButton(onClick = { pendingDelete = null }) {
                    Text("取消", color = p.ink2)
                }
            }
        )
    }
}

@Composable
private fun ModeTogglePill(
    label: String,
    active: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val p = LocalObsidianPalette.current
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(9.dp),
        color = if (active) p.cyanSoft else p.surface1.copy(alpha = 0.7f),
        border = BorderStroke(0.75.dp, if (active) p.cyan.copy(alpha = 0.45f) else p.hairline),
        modifier = modifier
    ) {
        Box(
            modifier = Modifier.padding(vertical = 7.dp),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = label,
                color = if (active) p.cyan else p.ink2,
                fontSize = 12.sp,
                fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium
            )
        }
    }
}

@Composable
private fun WorkspaceRowItem(
    ws: PcWorkspace,
    sessionCount: Int,
    selected: Boolean,
    pinned: Boolean,
    showDivider: Boolean,
    onSelect: () -> Unit,
    onNewChat: () -> Unit,
    onTogglePin: () -> Unit,
    onDeleteCustom: (() -> Unit)?
) {
    val p = LocalObsidianPalette.current
    Column(modifier = Modifier.fillMaxWidth()) {
        if (showDivider) {
            HorizontalDivider(
                color = p.hairline,
                thickness = 0.55.dp,
                modifier = Modifier.padding(start = 52.dp, end = 20.dp)
            )
        }
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable(onClick = onSelect)
                .padding(horizontal = 20.dp, vertical = 11.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Icon(
                imageVector = GrokIcons.Folder,
                contentDescription = null,
                tint = if (selected) p.cyan else p.ink2,
                modifier = Modifier.size(18.dp)
            )
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Text(
                        text = ws.name,
                        color = if (selected) p.cyan else p.ink1,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = ws.gitBranch,
                        color = p.ink2,
                        fontSize = 10.sp,
                        fontFamily = FontFamily.Monospace,
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(p.surface2)
                            .padding(horizontal = 6.dp, vertical = 1.5.dp)
                    )
                    if (ws.gitDirty) {
                        Box(
                            modifier = Modifier
                                .size(5.dp)
                                .clip(CircleShape)
                                .background(p.ember)
                        )
                    }
                }
                Text(
                    text = "${abbreviateWorkspacePath(ws.path)} · $sessionCount 会话",
                    color = p.ink3,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                IconButton(onClick = onTogglePin, modifier = Modifier.size(32.dp)) {
                    Icon(
                        imageVector = GrokIcons.Pin,
                        contentDescription = "置顶",
                        tint = if (pinned) p.ember else p.ink3,
                        modifier = Modifier.size(15.dp)
                    )
                }
                IconButton(onClick = onNewChat, modifier = Modifier.size(32.dp)) {
                    Icon(
                        imageVector = GrokIcons.Plus,
                        contentDescription = "新建对话",
                        tint = p.cyan,
                        modifier = Modifier.size(16.dp)
                    )
                }
                if (onDeleteCustom != null) {
                    IconButton(onClick = onDeleteCustom, modifier = Modifier.size(32.dp)) {
                        Icon(
                            imageVector = GrokIcons.Trash,
                            contentDescription = "移除自定义目录",
                            tint = p.rose,
                            modifier = Modifier.size(15.dp)
                        )
                    }
                }
            }
        }
    }
}
