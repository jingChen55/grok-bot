package com.grokbot.android.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.grokbot.android.data.protocol.ApprovalRequest
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.screens.*
import com.grokbot.android.ui.state.AppTab
import com.grokbot.android.ui.state.AppThemeMode
import com.grokbot.android.ui.state.GrokBotViewModel
import com.grokbot.android.ui.theme.GrokBotTheme
import com.grokbot.android.ui.theme.LocalObsidianPalette
import kotlinx.coroutines.delay

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GrokBotApp(
    viewModel: GrokBotViewModel,
    onPersistTheme: (AppThemeMode) -> Unit,
    onRequestBiometricApproval: (ApprovalRequest, String) -> Unit,
    onShowLockScreenNotification: (ApprovalRequest) -> Unit,
    onToggleReadAloud: (String, String) -> Unit = { _, _ -> },
    onShareExternal: (String) -> Unit = {},
    onPickDeviceFile: (String) -> Unit = {},
    onVoiceStageChange: (com.grokbot.android.ui.state.VoiceStage) -> Unit = viewModel::setVoiceStage,
    onCancelVoice: () -> Unit = {},
    onSpeakVoiceReply: (String) -> Unit = {}
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    val clipboard = LocalClipboardManager.current

    val selectTheme: (AppThemeMode) -> Unit = { mode ->
        viewModel.setThemeMode(mode)
        onPersistTheme(mode)
        viewModel.showToast("已切换配色：${mode.label}")
    }

    LaunchedEffect(state.bannerToast) {
        if (state.bannerToast != null) {
            delay(2200)
            viewModel.clearToast()
        }
    }

    GrokBotTheme(mode = state.themeMode) {
        val p = LocalObsidianPalette.current
        val showBottomTabs = !state.inChatDetail && state.settingsSubpage == null && state.activeTab != AppTab.VOICE

        BackHandler(
            enabled = state.inChatDetail ||
                state.settingsSubpage != null ||
                state.activeTab != AppTab.CHAT
        ) {
            when {
                state.inChatDetail -> viewModel.exitChatDetail()
                state.settingsSubpage != null -> viewModel.exitSettingsSubpage()
                else -> viewModel.selectTab(AppTab.CHAT)
            }
        }

        // Golden 5 Level-1 Bottom Tabs: 对话 / 热脉 / 任务(审批+运行) / 生图 / 设置
        // Level-2 Active Chat Detail, Settings Subpages & Voice Screen hide Bottom Tabs cleanly.
        Scaffold(
            containerColor = p.bg,
            bottomBar = {
                if (showBottomTabs) {
                    val navTabs = listOf(AppTab.CHAT, AppTab.PULSE, AppTab.APPROVALS, AppTab.AURORA, AppTab.SETTINGS)
                    Surface(
                        color = p.surface1,
                        border = BorderStroke(0.75.dp, p.hairline)
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .navigationBarsPadding()
                                .padding(horizontal = 10.dp, vertical = 6.dp),
                            horizontalArrangement = Arrangement.SpaceAround,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            navTabs.forEach { tab ->
                                val selected = state.activeTab == tab
                                val icon = when (tab) {
                                    AppTab.CHAT -> if (selected) GrokIcons.ChatActive else GrokIcons.Chat
                                    AppTab.PULSE -> if (selected) GrokIcons.PulseActive else GrokIcons.Pulse
                                    AppTab.APPROVALS -> if (selected) GrokIcons.TerminalActive else GrokIcons.Terminal
                                    AppTab.AURORA -> if (selected) GrokIcons.SparklesActive else GrokIcons.Sparkles
                                    AppTab.AGENTS -> GrokIcons.Cpu
                                    AppTab.SETTINGS -> if (selected) GrokIcons.SlidersActive else GrokIcons.Sliders
                                    AppTab.VOICE -> GrokIcons.Waveform
                                }
                                Column(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(12.dp))
                                        .clickable { viewModel.selectTab(tab) }
                                        .padding(horizontal = 14.dp, vertical = 6.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(3.dp)
                                ) {
                                    BadgedBox(
                                        badge = {
                                            if (tab == AppTab.APPROVALS && state.pendingApprovalCount > 0) {
                                                Badge(containerColor = p.ember, contentColor = Color.White) {
                                                    Text("${state.pendingApprovalCount}")
                                                }
                                            }
                                        }
                                    ) {
                                        Icon(
                                            imageVector = icon,
                                            contentDescription = tab.label,
                                            tint = if (selected) p.cyan else p.ink3,
                                            modifier = Modifier.size(20.dp)
                                        )
                                    }
                                    Text(
                                        text = tab.label,
                                        color = if (selected) p.ink1 else p.ink3,
                                        fontSize = 10.sp,
                                        fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal
                                    )
                                }
                            }
                        }
                    }
                }
            }
        ) { innerPadding ->
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
            ) {
                when (state.activeTab) {
                    AppTab.CHAT -> if (state.inChatDetail) {
                        ChatScreen(
                            state = state,
                            onBackToList = viewModel::exitChatDetail,
                            onSelectAgent = viewModel::selectAgent,
                            onSelectWorkspace = viewModel::selectWorkspace,
                            onToggleGhost = viewModel::toggleGhostMode,
                            onNewChat = viewModel::newChat,
                            onInputChange = viewModel::updateInputText,
                            onAddAttachment = viewModel::addAttachment,
                            onRemoveAttachment = viewModel::removeAttachment,
                            onToggleThinking = viewModel::toggleThinking,
                            onToggleDeepSearch = viewModel::toggleDeepSearch,
                            onSend = { prompt ->
                                viewModel.sendMessage(
                                    overridePrompt = prompt,
                                    onApprovalRequested = onShowLockScreenNotification
                                )
                            },
                            onStop = viewModel::stopStreaming,
                            onOpenVoice = { viewModel.selectTab(AppTab.VOICE) },
                            onOpenApproval = { id -> viewModel.openApprovalSheet(id) },
                            onOpenCodeCanvas = viewModel::openCodeCanvas,
                            onOpenCitation = viewModel::openCitation,
                            onOpenShareCard = viewModel::openShareCard,
                            onToggleReadAloud = onToggleReadAloud,
                            onPickDeviceFile = onPickDeviceFile,
                            onShowToast = viewModel::showToast,
                            onStartNewChatInProject = { wsId -> viewModel.startNewChatInProject(wsId) },
                            onTogglePinWorkspace = viewModel::togglePinWorkspace,
                            onCreateOrAddWorkspace = { path, createNew, initGit, cb ->
                                viewModel.addCustomWorkspace(path, createNew, initGit, cb)
                            },
                            onRemoveCustomWorkspace = viewModel::removeCustomWorkspace
                        )
                    } else {
                        ConversationsHubScreen(
                            state = state,
                            onOpenVoice = { viewModel.selectTab(AppTab.VOICE) },
                            onSelectProjectFilter = viewModel::setProjectFilter,
                            onStartNewChatInProject = viewModel::startNewChatInProject,
                            onOpenSession = viewModel::selectSession,
                            onTogglePinWorkspace = viewModel::togglePinWorkspace,
                            onCreateOrAddWorkspace = { path, createNew, initGit, cb ->
                                viewModel.addCustomWorkspace(path, createNew, initGit, cb)
                            },
                            onRemoveCustomWorkspace = viewModel::removeCustomWorkspace
                        )
                    }

                    AppTab.PULSE -> PulseScreen(
                        state = state,
                        onSelectCategory = viewModel::setPulseCategory,
                        onRefresh = viewModel::refreshPulse,
                        onInjectPrompt = { prompt ->
                            viewModel.sendMessage(prompt, onShowLockScreenNotification)
                        }
                    )

                    AppTab.APPROVALS -> ApprovalCenterScreen(
                        state = state,
                        onApproveWithBiometric = onRequestBiometricApproval,
                        onDeny = { req ->
                            viewModel.resolveApproval(req.id, approve = false, biometricVerified = false)
                        },
                        onCancelRun = viewModel::cancelBackgroundRun,
                        onTriggerLockScreenTestNotification = {
                            viewModel.createTestApprovalAsync(onShowLockScreenNotification)
                        }
                    )

                        AppTab.AURORA -> AuroraScreen(
                            state = state,
                            onUpdatePrompt = viewModel::updateAuroraPrompt,
                            onEnhancePrompt = viewModel::enhanceAuroraPrompt,
                            onSelectStyle = viewModel::setAuroraStyle,
                            onSelectRatio = viewModel::setAuroraRatio,
                            onToggleQuality = viewModel::toggleAuroraQuality,
                            onGenerate = viewModel::generateAuroraArtwork,
                            onOpenLightbox = viewModel::openLightbox
                        )

                        AppTab.VOICE -> {
                            LaunchedEffect(Unit) {
                                onVoiceStageChange(com.grokbot.android.ui.state.VoiceStage.LISTENING)
                            }
                            VoiceScreen(
                                state = state,
                                onSetStage = onVoiceStageChange,
                                onToggleVision = viewModel::toggleVoiceVision,
                                onSimulateUtterance = { phrase ->
                                    viewModel.sendVoicePrompt(phrase, onSpeakVoiceReply)
                                },
                                onEndCall = {
                                    onCancelVoice()
                                    viewModel.selectTab(AppTab.CHAT)
                                }
                            )
                        }

                        AppTab.AGENTS -> AgentsScreen(
                            state = state,
                            onSelectComputer = viewModel::selectComputer,
                            onSelectAgent = viewModel::selectAgent,
                            onSelectWorkspace = viewModel::selectWorkspace,
                            onUpdateStyleMatrix = viewModel::updateStyleMatrix
                        )

                        AppTab.SETTINGS -> {
                            val appCtx = androidx.compose.ui.platform.LocalContext.current
                            SettingsScreen(
                                state = state,
                                onOpenSubpage = viewModel::openSettingsSubpage,
                                onBackToSettingsList = viewModel::exitSettingsSubpage,
                                onSelectComputer = viewModel::selectComputer,
                                onSelectAgent = viewModel::selectAgent,
                                onSelectWorkspace = viewModel::selectWorkspace,
                                onUpdateStyleMatrix = viewModel::updateStyleMatrix,
                                onUpdateConnection = viewModel::updateConnectionConfig,
                                onTestConnection = viewModel::testConnection,
                                onSetThemeMode = selectTheme,
                                onToggleBiometric = viewModel::toggleBiometricPolicy,
                                onToggleAutoApproveReadOnly = viewModel::toggleAutoApproveReadOnly,
                                onToggleMemory = viewModel::toggleMemoryEnabled,
                                onDeleteMemory = viewModel::deleteMemory,
                                onCheckForUpdates = { viewModel.checkForUpdates(silent = false) },
                                onInstallUpdate = { viewModel.installLatestUpdate(appCtx) },
                                onOpenReleasesPage = { viewModel.openReleasesPage(appCtx) }
                            )
                        }
                    }

                    state.bannerToast?.let { toast ->
                        Surface(
                            shape = RoundedCornerShape(999.dp),
                            color = p.ctaBg,
                            shadowElevation = 8.dp,
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .padding(top = 12.dp)
                        ) {
                            Text(
                                text = toast,
                                color = p.ctaFg,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)
                            )
                        }
                    }
                }
            }

            // 1. Approval Modal Bottom Sheet
            val sheetApproval = state.activeApprovalSheetId?.let { id -> state.approvals.firstOrNull { it.id == id } }
            if (sheetApproval != null) {
                ModalBottomSheet(
                    onDismissRequest = { viewModel.openApprovalSheet(null) },
                    containerColor = p.surface1,
                    contentColor = p.ink1
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Text("PC 端工具执行授权", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = p.ink1)
                        ApprovalCard(
                            request = sheetApproval,
                            onApprove = { scopeStr -> onRequestBiometricApproval(sheetApproval, scopeStr) },
                            onDeny = { viewModel.resolveApproval(sheetApproval.id, approve = false, biometricVerified = false) }
                        )
                    }
                }
            }

            // 2. Full-Screen Code Canvas Sheet
            state.activeCodeCanvas?.let { artifact ->
                ModalBottomSheet(
                    onDismissRequest = { viewModel.openCodeCanvas(null) },
                    containerColor = p.codeBg,
                    contentColor = Color(0xFFF3F4F6)
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Column {
                                Text(artifact.filename, fontFamily = FontFamily.Monospace, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Color.White)
                                Text("Code Canvas · ${artifact.language}", fontSize = 11.sp, color = Color(0xFF9CA3AF))
                            }
                            Button(
                                onClick = {
                                    clipboard.setText(AnnotatedString(artifact.code))
                                    viewModel.showToast("已复制全部源码")
                                },
                                colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = Color.Black)
                            ) {
                                Text("复制源码", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                            }
                        }
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(min = 180.dp, max = 380.dp)
                                .verticalScroll(rememberScrollState())
                                .horizontalScroll(rememberScrollState())
                                .clip(RoundedCornerShape(14.dp))
                                .background(Color(0x0DFFFFFF))
                                .padding(12.dp)
                        ) {
                            artifact.code.lines().forEachIndexed { idx, line ->
                                Text(
                                    text = "${(idx + 1).toString().padStart(2, ' ')}  $line",
                                    color = Color(0xFFE5E7EB),
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 12.sp,
                                    lineHeight = 19.sp
                                )
                            }
                        }
                    }
                }
            }

            // 3. Citation Source Preview Sheet
            state.activeCitation?.let { cite ->
                ModalBottomSheet(
                    onDismissRequest = { viewModel.openCitation(null) },
                    containerColor = p.surface1,
                    contentColor = p.ink1
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Column {
                                Text(cite.authorName, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = p.ink1)
                                Text("${cite.handle} · ${cite.timeAgo}", fontSize = 11.5.sp, color = p.ink3)
                            }
                            Text(cite.sentimentTag, color = p.cyan, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                        }
                        Text(
                            text = cite.text,
                            color = p.ink1,
                            fontSize = 13.5.sp,
                            lineHeight = 21.sp,
                            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(p.surface2).padding(12.dp)
                        )
                        Button(
                            onClick = {
                                viewModel.openCitation(null)
                                viewModel.sendMessage("进一步核查 ${cite.handle} 这条观点的细节", onShowLockScreenNotification)
                            },
                            modifier = Modifier.fillMaxWidth(),
                            colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
                        ) {
                            Text("追问此信源", fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }

            // 4. Share X Card Sheet
            state.activeShareMessage?.let { msg ->
                ModalBottomSheet(
                    onDismissRequest = { viewModel.openShareCard(null) },
                    containerColor = p.surface1,
                    contentColor = p.ink1
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 28.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Text("导出极简情报卡", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = p.ink1)
                        Surface(
                            shape = RoundedCornerShape(18.dp),
                            color = Color(0xFF090B10),
                            border = BorderStroke(1.dp, Color(0x26FFFFFF)),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                Text("${msg.agentName.uppercase()} · ${msg.paneRef.ifEmpty { "HERDR" }}", color = Color(0xFF94A3B8), fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                                Text(msg.content.take(180), color = Color.White, fontSize = 13.sp, lineHeight = 19.sp)
                            }
                        }
                        Button(
                            onClick = {
                                clipboard.setText(AnnotatedString(msg.content))
                                viewModel.openShareCard(null)
                                onShareExternal(msg.content)
                            },
                            modifier = Modifier.fillMaxWidth(),
                            colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
                        ) {
                            Text("保存高清长图并复制", fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
            }

            // 5. Aurora Lightbox Sheet (Before/After Comparison)
            state.activeLightboxArtwork?.let { art ->
                ModalBottomSheet(
                    onDismissRequest = { viewModel.openLightbox(null) },
                    containerColor = p.surface1,
                    contentColor = p.ink1
                ) {
                    AuroraLightboxContent(
                        artwork = art,
                        onSendToChat = viewModel::sendArtworkToChat,
                        onGenerateVariant = viewModel::generateAuroraArtwork,
                        onClose = { viewModel.openLightbox(null) }
                    )
                }
            }
        }
    }
