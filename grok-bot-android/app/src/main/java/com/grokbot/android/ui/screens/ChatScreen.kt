package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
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
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.*
import com.grokbot.android.ui.components.*
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChatScreen(
    state: GrokBotUiState,
    onBackToList: () -> Unit,
    onSelectAgent: (String) -> Unit,
    onSelectWorkspace: (String) -> Unit,
    onToggleGhost: () -> Unit,
    onNewChat: () -> Unit,
    onInputChange: (String) -> Unit,
    onAddAttachment: (String) -> Unit,
    onRemoveAttachment: (Int) -> Unit,
    onToggleThinking: () -> Unit,
    onToggleDeepSearch: () -> Unit,
    onSend: (String?) -> Unit,
    onStop: () -> Unit,
    onOpenVoice: () -> Unit,
    onOpenApproval: (String) -> Unit,
    onOpenCodeCanvas: (CodeArtifact) -> Unit,
    onOpenCitation: (CitationCard) -> Unit,
    onOpenShareCard: (ChatMessage) -> Unit,
    onToggleReadAloud: (String, String) -> Unit = { _, _ -> },
    onPickDeviceFile: (String) -> Unit = {},
    onShowToast: (String) -> Unit,
    onStartNewChatInProject: (String) -> Unit = {},
    onTogglePinWorkspace: (String) -> Unit = {},
    onCreateOrAddWorkspace: (path: String, createIfMissing: Boolean, initGit: Boolean, onDone: (PcWorkspace?) -> Unit) -> Unit = { _, _, _, cb -> cb(null) },
    onRemoveCustomWorkspace: (String) -> Unit = {}
) {
    val p = LocalObsidianPalette.current
    val listState = rememberLazyListState()
    var showAgentSheet by remember { mutableStateOf(false) }
    var showWorkspaceSheet by remember { mutableStateOf(false) }
    var showAttachSheet by remember { mutableStateOf(false) }

    LaunchedEffect(state.messages.size, state.messages.lastOrNull()?.content?.length) {
        if (state.messages.isNotEmpty()) {
            listState.animateScrollToItem(state.messages.lastIndex)
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
            .imePadding()
    ) {
        // Top Obsidian Header
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(p.bg)
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            IconButton(onClick = onBackToList) {
                Icon(
                    imageVector = GrokIcons.ArrowLeft,
                    contentDescription = "返回对话列表",
                    tint = p.ink1,
                    modifier = Modifier.size(21.dp)
                )
            }

            // Active PC Agent & Herdr/Plugin Status Pill
            Surface(
                onClick = { showAgentSheet = true },
                shape = RoundedCornerShape(999.dp),
                color = p.surface2,
                border = BorderStroke(1.dp, p.hairlineStrong)
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(7.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .size(7.dp)
                            .clip(CircleShape)
                            .background(if (state.pcOnline) p.emerald else p.rose)
                    )
                    Text(
                        text = state.selectedAgent.displayName,
                        color = p.ink1,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1
                    )
                    Text(
                        text = "${state.selectedComputer.latencyMs}ms",
                        color = p.cyan,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.sp
                    )
                    Icon(GrokIcons.ChevronDown, contentDescription = null, tint = p.ink3, modifier = Modifier.size(15.dp))
                }
            }

            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = onToggleGhost) {
                    Icon(
                        imageVector = GrokIcons.Ghost,
                        contentDescription = "无痕对话",
                        tint = if (state.ghostMode) p.violet else p.ink2,
                        modifier = Modifier.size(20.dp)
                    )
                }
                IconButton(onClick = onNewChat) {
                    Icon(GrokIcons.Compose, contentDescription = "新建对话", tint = p.ink1, modifier = Modifier.size(20.dp))
                }
            }
        }

        HorizontalDivider(color = p.hairline, thickness = 0.5.dp)

        // Interactive PC Workspace Context Micro-Strip (1-tap Workspace Switcher)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable { showWorkspaceSheet = true }
                .padding(horizontal = 16.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp),
                modifier = Modifier.weight(1f)
            ) {
                Icon(GrokIcons.Folder, contentDescription = null, tint = p.cyan, modifier = Modifier.size(13.dp))
                Text(
                    text = "${state.selectedWorkspace.name} (${state.selectedWorkspace.gitBranch}) · ${state.selectedWorkspace.paneRef}",
                    color = p.ink2,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Icon(GrokIcons.ChevronDown, contentDescription = "切换工作区", tint = p.ink3, modifier = Modifier.size(13.dp))
            }
            Text(
                text = state.connectionConfig.transportMode.label,
                color = p.cyan,
                fontFamily = FontFamily.Monospace,
                fontSize = 10.sp,
                fontWeight = FontWeight.Medium
            )
        }

        if (state.messages.isEmpty()) {
            ColdStartEmptyView(
                state = state,
                onQuickPrompt = { prompt -> onSend(prompt) },
                onSwitchAgent = onSelectAgent,
                modifier = Modifier.weight(1f)
            )
        } else {
            LazyColumn(
                state = listState,
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth(),
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 14.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                items(state.messages, key = { it.id }) { msg ->
                    val linkedApproval = msg.pendingApprovalId?.let { id ->
                        state.approvals.firstOrNull { it.id == id }
                    }
                    MessageItem(
                        message = msg,
                        linkedApproval = linkedApproval,
                        isSpeaking = state.speakingMessageId == msg.id,
                        onOpenApproval = onOpenApproval,
                        onOpenCodeCanvas = onOpenCodeCanvas,
                        onOpenCitation = onOpenCitation,
                        onOpenShareCard = onOpenShareCard,
                        onToggleReadAloud = { onToggleReadAloud(msg.id, msg.content) },
                        onForkMessage = { onSend("基于上一条回复继续深入分析并给出落地步骤") },
                        onShowToast = onShowToast
                    )
                }
            }
        }

        if (state.inputText.startsWith("/")) {
            SlashCommandPopup(
                onPick = { cmd ->
                    when (cmd) {
                        "/omp" -> { onSelectAgent("omp-main"); onInputChange("") }
                        "/pi" -> { onSelectAgent("pi-core"); onInputChange("") }
                        "/claude" -> { onSelectAgent("claude-code"); onInputChange("") }
                        "/codex" -> { onSelectAgent("codex-cli"); onInputChange("") }
                        "/approve-test" -> onSend("请用当前 Agent 构建工程并 git push，执行前发锁屏审批给我")
                    }
                }
            )
        }

        ComposerDock(
            state = state,
            onInputChange = onInputChange,
            onOpenAttach = { showAttachSheet = true },
            onRemoveAttachment = onRemoveAttachment,
            onToggleThinking = onToggleThinking,
            onToggleDeepSearch = onToggleDeepSearch,
            onToggleSlashMenu = {
                if (state.inputText.startsWith("/")) onInputChange("") else onInputChange("/")
            },
            onSend = { onSend(null) },
            onStop = onStop,
            onOpenVoice = onOpenVoice
        )
    }

    if (showAgentSheet) {
        ModalBottomSheet(
            onDismissRequest = { showAgentSheet = false },
            containerColor = p.surface1,
            contentColor = p.ink1
        ) {
            AgentAndWorkspaceSheet(
                state = state,
                onSelectAgent = { onSelectAgent(it); showAgentSheet = false },
                onOpenWorkspaceManager = {
                    showAgentSheet = false
                    showWorkspaceSheet = true
                }
            )
        }
    }

    if (showWorkspaceSheet) {
        WorkspaceSwitcherModal(
            state = state,
            mode = WorkspaceSwitcherMode.CHAT_ACTIVE,
            onDismiss = { showWorkspaceSheet = false },
            onSelectWorkspace = { ws -> if (ws != null) onSelectWorkspace(ws.id) },
            onStartNewChat = { wsId -> onStartNewChatInProject(wsId) },
            onTogglePin = onTogglePinWorkspace,
            onCreateOrAddWorkspace = onCreateOrAddWorkspace,
            onRemoveCustomWorkspace = onRemoveCustomWorkspace
        )
    }

    if (showAttachSheet) {
        ModalBottomSheet(
            onDismissRequest = { showAttachSheet = false },
            containerColor = p.surface1,
            contentColor = p.ink1
        ) {
            AttachmentPickerSheet(
                onPick = { file ->
                    onAddAttachment(file)
                    showAttachSheet = false
                },
                onPickDeviceFile = { mimeType ->
                    showAttachSheet = false
                    onPickDeviceFile(mimeType)
                }
            )
        }
    }
}

@Composable
private fun ColdStartEmptyView(
    state: GrokBotUiState,
    onQuickPrompt: (String) -> Unit,
    onSwitchAgent: (String) -> Unit,
    modifier: Modifier = Modifier
) {
    val p = LocalObsidianPalette.current
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Box(modifier = Modifier.size(44.dp), contentAlignment = Alignment.Center) {
            Icon(GrokIcons.Terminal, contentDescription = null, tint = p.ink1, modifier = Modifier.size(28.dp))
        }
        Spacer(Modifier.height(14.dp))
        Text("直连 PC 端智能体 · Herdr / 插件", color = p.ink1, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(6.dp))
        Text(
            text = "${state.selectedAgent.displayName} · ${state.selectedWorkspace.paneRef}",
            color = p.ink2,
            fontSize = 12.sp,
            fontFamily = FontFamily.Monospace
        )
        Spacer(Modifier.height(20.dp))

        val quickCards = listOf(
            Triple("oh-my-pi (omp)", "用 omp 审查当前仓库并跑单测（推送前发手机审批）", "omp-main"),
            Triple("pi Coding Agent", "让 pi 插件扫描工作区并发锁竞争点", "pi-core"),
            Triple("Codex CLI", "用 Codex 检查 Git diff 并生成最小修复补丁", "codex-cli")
        )
        Column(verticalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
            quickCards.forEach { (agentTitle, prompt, agentId) ->
                ObsidianCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable {
                            onSwitchAgent(agentId)
                            onQuickPrompt(prompt)
                        },
                    cornerRadius = 18.dp
                ) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(agentTitle, color = p.cyan, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                        Text(prompt, color = p.ink1, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                    }
                }
            }
        }
    }
}

@Composable
private fun MessageItem(
    message: ChatMessage,
    linkedApproval: ApprovalRequest?,
    isSpeaking: Boolean,
    onOpenApproval: (String) -> Unit,
    onOpenCodeCanvas: (CodeArtifact) -> Unit,
    onOpenCitation: (CitationCard) -> Unit,
    onOpenShareCard: (ChatMessage) -> Unit,
    onToggleReadAloud: () -> Unit,
    onForkMessage: () -> Unit,
    onShowToast: (String) -> Unit
) {
    val p = LocalObsidianPalette.current
    val clipboard = LocalClipboardManager.current
    var copied by remember(message.id) { mutableStateOf(false) }
    var vote by remember(message.id) { mutableIntStateOf(0) } // 0 = none, 1 = up, -1 = down
    var showMoreMenu by remember(message.id) { mutableStateOf(false) }

    if (message.isUser) {
        Column(modifier = Modifier.fillMaxWidth(), horizontalAlignment = Alignment.End) {
            Surface(
                shape = RoundedCornerShape(topStart = 20.dp, topEnd = 20.dp, bottomStart = 20.dp, bottomEnd = 6.dp),
                color = p.userBubble,
                border = BorderStroke(0.75.dp, p.hairline),
                modifier = Modifier.widthIn(max = 306.dp)
            ) {
                Text(
                    text = message.content,
                    color = p.ink1,
                    fontSize = 14.5.sp,
                    lineHeight = 22.sp,
                    modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp)
                )
            }
            Spacer(Modifier.height(4.dp))
            Text(message.timestamp, color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 10.sp)
        }
        return
    }

    val agentAccent = when (message.agentKind) {
        PcAgentKind.OMP -> p.cyan
        PcAgentKind.PI -> p.violet
        PcAgentKind.CLAUDE -> p.claudeAccent
        PcAgentKind.CODEX -> p.codexAccent
        PcAgentKind.CUSTOM -> p.ember
    }

    Column(modifier = Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(9.dp)) {
        // Minimal Editorial Agent Header
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(
                    modifier = Modifier
                        .size(7.dp)
                        .clip(CircleShape)
                        .background(agentAccent)
                )
                Text(
                    text = message.agentName,
                    color = p.ink1,
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.SemiBold
                )
                if (message.paneRef.isNotEmpty()) {
                    Text(
                        text = "· ${message.paneRef}",
                        color = p.ink3,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.5.sp
                    )
                }
            }
            Text(message.timestamp, color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 10.sp)
        }

        ThinkingAccordion(
            steps = message.thinkingTrace,
            durationSec = message.thinkingSeconds,
            isStreaming = message.isStreaming
        )

        ToolCallsStrip(traces = message.toolCalls)

        CitationShelf(citations = message.citations, onClickCitation = onOpenCitation)

        if (linkedApproval != null) {
            val isPending = linkedApproval.status == ApprovalStatus.PENDING
            val tint = when (linkedApproval.status) {
                ApprovalStatus.PENDING -> p.ember
                ApprovalStatus.APPROVED -> p.emerald
                ApprovalStatus.DENIED, ApprovalStatus.EXPIRED -> p.rose
            }
            ObsidianCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { onOpenApproval(linkedApproval.id) },
                cornerRadius = 14.dp,
                borderColor = tint.copy(alpha = 0.45f),
                backgroundColor = tint.copy(alpha = 0.08f)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text(
                            text = when (linkedApproval.status) {
                                ApprovalStatus.PENDING -> "PC 端已暂停 · 等待手机端审批放行"
                                ApprovalStatus.APPROVED -> "已授权执行"
                                ApprovalStatus.DENIED -> "已拒绝拦截"
                                ApprovalStatus.EXPIRED -> "授权已超时"
                            },
                            color = tint,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                        Text(
                            text = linkedApproval.commandPreview,
                            color = p.ink1,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 11.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    if (isPending) {
                        Spacer(Modifier.width(8.dp))
                        Surface(shape = RoundedCornerShape(10.dp), color = p.ctaBg) {
                            Text(
                                text = "去审批",
                                color = p.ctaFg,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp)
                            )
                        }
                    }
                }
            }
        }

        if (message.content.isNotEmpty()) {
            val formatted = remember(message.content, p) { formatRichMarkdown(message.content, p) }
            Text(text = formatted, color = p.ink1, fontSize = 15.sp, lineHeight = 24.sp)
        }

        message.codeArtifact?.let {
            CodeArtifactCard(artifact = it, onExpandCanvas = onOpenCodeCanvas)
        }

        // Minimal 7-Icon Outline Action Bar (Copy / Like / Dislike / Read Aloud / Branch / Share / More)
        if (!message.isStreaming) {
            Row(
                modifier = Modifier.padding(top = 2.dp),
                horizontalArrangement = Arrangement.spacedBy(2.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                // 1. Copy
                MessageIconAction(
                    icon = if (copied) GrokIcons.Check else GrokIcons.Copy,
                    contentDescription = "复制",
                    tint = if (copied) p.emerald else p.ink2,
                    onClick = {
                        clipboard.setText(AnnotatedString(message.content))
                        copied = true
                        onShowToast("已复制全文")
                    }
                )
                // 2. Thumbs Up
                MessageIconAction(
                    icon = GrokIcons.ThumbUp,
                    contentDescription = "赞同",
                    tint = if (vote == 1) p.cyan else p.ink2,
                    onClick = {
                        vote = if (vote == 1) 0 else 1
                        if (vote == 1) onShowToast("已反馈有帮助")
                    }
                )
                // 3. Thumbs Down
                MessageIconAction(
                    icon = GrokIcons.ThumbDown,
                    contentDescription = "踩",
                    tint = if (vote == -1) p.rose else p.ink2,
                    onClick = {
                        vote = if (vote == -1) 0 else -1
                        if (vote == -1) onShowToast("已记录反馈，将优化回答")
                    }
                )
                // 4. Read Aloud (Native Android TTS)
                MessageIconAction(
                    icon = GrokIcons.Volume,
                    contentDescription = "朗读",
                    tint = if (isSpeaking) p.cyan else p.ink2,
                    onClick = onToggleReadAloud
                )
                // 5. Branch / Fork
                MessageIconAction(
                    icon = GrokIcons.Branch,
                    contentDescription = "分叉继续",
                    tint = p.ink2,
                    onClick = {
                        onShowToast("已从此节点分叉继续追问")
                        onForkMessage()
                    }
                )
                // 6. Share / Forward
                MessageIconAction(
                    icon = GrokIcons.ShareForward,
                    contentDescription = "分享导出",
                    tint = p.ink2,
                    onClick = { onOpenShareCard(message) }
                )
                // 7. More (...)
                Box {
                    MessageIconAction(
                        icon = GrokIcons.More,
                        contentDescription = "更多操作",
                        tint = p.ink2,
                        onClick = { showMoreMenu = true }
                    )
                    DropdownMenu(
                        expanded = showMoreMenu,
                        onDismissRequest = { showMoreMenu = false },
                        containerColor = p.surface1
                    ) {
                        DropdownMenuItem(
                            text = { Text("导出极简情报卡", color = p.ink1, fontSize = 13.sp) },
                            leadingIcon = { Icon(GrokIcons.ShareForward, contentDescription = null, tint = p.ink2, modifier = Modifier.size(17.dp)) },
                            onClick = {
                                showMoreMenu = false
                                onOpenShareCard(message)
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("复制 Markdown 原文", color = p.ink1, fontSize = 13.sp) },
                            leadingIcon = { Icon(GrokIcons.Copy, contentDescription = null, tint = p.ink2, modifier = Modifier.size(17.dp)) },
                            onClick = {
                                showMoreMenu = false
                                clipboard.setText(AnnotatedString(message.content))
                                onShowToast("已复制 Markdown 原文")
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("从此分支追问", color = p.ink1, fontSize = 13.sp) },
                            leadingIcon = { Icon(GrokIcons.Branch, contentDescription = null, tint = p.ink2, modifier = Modifier.size(17.dp)) },
                            onClick = {
                                showMoreMenu = false
                                onForkMessage()
                            }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun MessageIconAction(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    contentDescription: String,
    tint: Color,
    onClick: () -> Unit
) {
    IconButton(
        onClick = onClick,
        modifier = Modifier.size(34.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = tint.copy(alpha = 0.88f),
            modifier = Modifier.size(18.dp)
        )
    }
}

@Composable
private fun SlashCommandPopup(onPick: (String) -> Unit) {
    val p = LocalObsidianPalette.current
    val items = listOf(
        "/omp" to "切换到 PC 端 oh-my-pi (Herdr Pane)",
        "/pi" to "切换到 PC 端 pi Coding Agent (插件)",
        "/claude" to "切换到 PC 端 Claude Code",
        "/codex" to "切换到 PC 端 Codex CLI",
        "/approve-test" to "触发高风险 Shell 审批与锁屏通知"
    )
    ObsidianCard(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 6.dp),
        cornerRadius = 18.dp,
        borderColor = p.hairlineStrong
    ) {
        Column(modifier = Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            items.forEach { (cmd, desc) ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(p.surface2)
                        .clickable { onPick(cmd) }
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Text(cmd, color = p.cyan, fontFamily = FontFamily.Monospace, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                    Text(desc, color = p.ink2, fontSize = 12.sp)
                }
            }
        }
    }
}

@Composable
private fun ComposerDock(
    state: GrokBotUiState,
    onInputChange: (String) -> Unit,
    onOpenAttach: () -> Unit,
    onRemoveAttachment: (Int) -> Unit,
    onToggleThinking: () -> Unit,
    onToggleDeepSearch: () -> Unit,
    onToggleSlashMenu: () -> Unit,
    onSend: () -> Unit,
    onStop: () -> Unit,
    onOpenVoice: () -> Unit
) {
    val p = LocalObsidianPalette.current
    val hasText = state.inputText.isNotBlank()

    Surface(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 8.dp),
        shape = RoundedCornerShape(24.dp),
        color = p.surface1,
        border = BorderStroke(1.dp, p.hairlineStrong)
    ) {
        Column(modifier = Modifier.padding(horizontal = 12.dp, vertical = 10.dp)) {
            if (state.attachments.isNotEmpty()) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState())
                        .padding(bottom = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    state.attachments.forEachIndexed { idx, file ->
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = p.surface2,
                            border = BorderStroke(1.dp, p.hairline)
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Text(file, color = p.ink1, fontSize = 11.sp)
                                Text(
                                    text = "×",
                                    color = p.ink3,
                                    fontSize = 13.sp,
                                    modifier = Modifier.clickable { onRemoveAttachment(idx) }
                                )
                            }
                        }
                    }
                }
            }

            Box(modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp, vertical = 4.dp)) {
                if (state.inputText.isEmpty()) {
                    Text(
                        text = "发指令给 ${state.selectedAgent.displayName}，或输入 / 切 omp·pi·codex·claude...",
                        color = p.ink3,
                        fontSize = 13.5.sp
                    )
                }
                BasicTextField(
                    value = state.inputText,
                    onValueChange = onInputChange,
                    textStyle = TextStyle(color = p.ink1, fontSize = 14.sp, lineHeight = 20.sp),
                    cursorBrush = SolidColor(p.cyan),
                    maxLines = 4,
                    modifier = Modifier.fillMaxWidth()
                )
            }

            Spacer(Modifier.height(6.dp))

            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(
                        onClick = onOpenAttach,
                        modifier = Modifier.size(32.dp)
                    ) {
                        Icon(GrokIcons.Plus, contentDescription = "附件", tint = p.ink2, modifier = Modifier.size(19.dp))
                    }
                    CapabilityChip(
                        icon = GrokIcons.Terminal,
                        label = "指令",
                        active = state.inputText.startsWith("/"),
                        activeColor = p.cyan,
                        onClick = onToggleSlashMenu
                    )
                    CapabilityChip(GrokIcons.Sparkles, "Think", state.thinkingEnabled, p.violet, onToggleThinking)
                    CapabilityChip(GrokIcons.Globe, "DeepSearch", state.deepSearchEnabled, p.cyan, onToggleDeepSearch)
                }

                Spacer(Modifier.width(8.dp))

                Surface(
                    onClick = {
                        when {
                            state.isStreaming -> onStop()
                            hasText -> onSend()
                            else -> onOpenVoice()
                        }
                    },
                    shape = CircleShape,
                    color = p.ctaBg,
                    modifier = Modifier.size(36.dp)
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(
                            imageVector = when {
                                state.isStreaming -> GrokIcons.Stop
                                hasText -> GrokIcons.ArrowUp
                                else -> GrokIcons.Waveform
                            },
                            contentDescription = "Action",
                            tint = p.ctaFg,
                            modifier = Modifier.size(18.dp)
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun CapabilityChip(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    active: Boolean,
    activeColor: Color,
    onClick: () -> Unit
) {
    val p = LocalObsidianPalette.current
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(if (active) activeColor.copy(alpha = 0.13f) else Color.Transparent)
            .border(0.75.dp, if (active) activeColor.copy(alpha = 0.42f) else p.hairline, RoundedCornerShape(999.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 9.dp, vertical = 5.5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = if (active) activeColor else p.ink3,
            modifier = Modifier.size(13.5.dp)
        )
        Text(label, color = if (active) activeColor else p.ink2, fontSize = 11.5.sp, fontWeight = FontWeight.Medium)
    }
}

@Composable
private fun AttachmentPickerSheet(
    onPick: (String) -> Unit,
    onPickDeviceFile: (String) -> Unit
) {
    val p = LocalObsidianPalette.current
    val options = listOf(
        Triple("拍照识图", "拍报错终端、白板或架构草图", "image/*"),
        Triple("相册选图", "从手机相册选择真实图片或截图", "image/*"),
        Triple("导入文档 / 日志", "从手机选择真实日志、代码或文档发给 PC Agent", "*/*"),
        Triple("粘贴 X 帖子链接", "拉取原帖与评论串做交叉核查", "x.com/i/status/18729")
    )
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text("挂载多模态上下文", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = p.ink1)
        options.forEach { (title, desc, actionValue) ->
            ObsidianCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable {
                        if (actionValue == "image/*" || actionValue == "*/*") {
                            onPickDeviceFile(actionValue)
                        } else {
                            onPick(actionValue)
                        }
                    },
                cornerRadius = 16.dp
            ) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(title, color = p.ink1, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold)
                    Text(desc, color = p.ink2, fontSize = 11.5.sp)
                }
            }
        }
    }
}

@Composable
private fun AgentAndWorkspaceSheet(
    state: GrokBotUiState,
    onSelectAgent: (String) -> Unit,
    onOpenWorkspaceManager: () -> Unit
) {
    val p = LocalObsidianPalette.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text("选择 PC 端智能体（Herdr / 插件）", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = p.ink1)
        state.agents.forEach { agent ->
            val selected = agent.id == state.selectedAgentId
            ObsidianCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { onSelectAgent(agent.id) },
                cornerRadius = 18.dp,
                borderColor = if (selected) p.ink1 else p.hairline,
                backgroundColor = if (selected) p.surface2 else p.surface1
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(agent.displayName, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = p.ink1)
                            AgentKindBadge(agent.kind)
                        }
                        Text("${agent.runtime} · ${agent.model}", fontSize = 11.5.sp, color = p.ink2, fontFamily = FontFamily.Monospace)
                    }
                    if (selected) {
                        Icon(GrokIcons.CheckCircle, contentDescription = null, tint = p.emerald, modifier = Modifier.size(18.dp))
                    }
                }
            }
        }

        Spacer(Modifier.height(4.dp))
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(14.dp))
                .background(p.surface2)
                .border(0.75.dp, p.hairline, RoundedCornerShape(14.dp))
                .clickable(onClick = onOpenWorkspaceManager)
                .padding(horizontal = 14.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Icon(GrokIcons.Folder, contentDescription = null, tint = p.cyan, modifier = Modifier.size(17.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text("管理、新建或切换工作区...", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = p.ink1)
                Text(
                    text = "${state.selectedWorkspace.name} · 共 ${state.workspaces.count()} 个工作区",
                    fontSize = 11.sp,
                    color = p.ink3,
                    fontFamily = FontFamily.Monospace,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Icon(GrokIcons.ChevronRight, contentDescription = null, tint = p.ink3, modifier = Modifier.size(16.dp))
        }
    }
}
