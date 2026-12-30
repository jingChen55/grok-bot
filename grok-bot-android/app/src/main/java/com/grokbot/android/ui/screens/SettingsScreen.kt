package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.PcTransportMode
import com.grokbot.android.data.protocol.QuotaMetric
import com.grokbot.android.system.AppUpdateManager
import com.grokbot.android.ui.components.ObsidianCard
import com.grokbot.android.ui.components.ThemePaletteGrid
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.AppThemeMode
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.state.SettingsSubpage
import com.grokbot.android.ui.theme.LocalObsidianPalette
import com.grokbot.android.ui.theme.paletteFor

/**
 * Two-Level Grouped Settings Architecture:
 * - Level 1 (state.settingsSubpage == null): Clean grouped settings list WITH the 5 Bottom Tabs.
 * - Level 2 (state.settingsSubpage != null): Dedicated detail page WITHOUT Bottom Tabs (top-left ← back).
 *   Includes PC Nodes & Agents Matrix (migrated out of bottom tabs), 12 Color Schemes, Gateway,
 *   Quota Rings, Memory Ledger, Security Policies, and Protocol Info.
 */
@Composable
fun SettingsScreen(
    state: GrokBotUiState,
    onOpenSubpage: (SettingsSubpage) -> Unit,
    onBackToSettingsList: () -> Unit,
    onSelectComputer: (String) -> Unit,
    onSelectAgent: (String) -> Unit,
    onSelectWorkspace: (String) -> Unit,
    onUpdateStyleMatrix: (Float, Float) -> Unit,
    onUpdateConnection: (String, String, PcTransportMode, Boolean) -> Unit,
    onTestConnection: () -> Unit,
    onSetThemeMode: (AppThemeMode) -> Unit,
    onToggleBiometric: () -> Unit,
    onToggleAutoApproveReadOnly: () -> Unit,
    onToggleMemory: () -> Unit,
    onDeleteMemory: (String) -> Unit,
    onCheckForUpdates: () -> Unit = {},
    onInstallUpdate: () -> Unit = {},
    onOpenReleasesPage: () -> Unit = {}
) {
    val sub = state.settingsSubpage
    if (sub != null) {
        SettingsSubpageView(
            subpage = sub,
            state = state,
            onBack = onBackToSettingsList,
            onSelectComputer = onSelectComputer,
            onSelectAgent = onSelectAgent,
            onSelectWorkspace = onSelectWorkspace,
            onUpdateStyleMatrix = onUpdateStyleMatrix,
            onUpdateConnection = onUpdateConnection,
            onTestConnection = onTestConnection,
            onSetThemeMode = onSetThemeMode,
            onToggleBiometric = onToggleBiometric,
            onToggleAutoApproveReadOnly = onToggleAutoApproveReadOnly,
            onToggleMemory = onToggleMemory,
            onDeleteMemory = onDeleteMemory,
            onCheckForUpdates = onCheckForUpdates,
            onInstallUpdate = onInstallUpdate,
            onOpenReleasesPage = onOpenReleasesPage
        )
    } else {
        SettingsGroupedListHub(
            state = state,
            onOpenSubpage = onOpenSubpage
        )
    }
}

@Composable
private fun SettingsGroupedListHub(
    state: GrokBotUiState,
    onOpenSubpage: (SettingsSubpage) -> Unit
) {
    val p = LocalObsidianPalette.current
    val previewPalette = paletteFor(state.themeMode)
    val deepSearchQuota = state.quotas.firstOrNull { it.label.contains("DeepSearch", ignoreCase = true) }
    val agentShort = state.selectedAgent.id.substringBefore("-")

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        // Level-1 Header
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text("设置", color = p.ink1, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                Text("节点、网关、配色与安全偏好", color = p.ink2, fontSize = 12.sp)
            }
            Surface(
                shape = RoundedCornerShape(999.dp),
                color = if (state.pcOnline) p.emeraldSoft else p.roseSoft
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .size(6.dp)
                            .clip(CircleShape)
                            .background(if (state.pcOnline) p.emerald else p.rose)
                    )
                    Text(
                        text = if (state.pcOnline) "${state.selectedComputer.latencyMs}ms 在线" else "离线",
                        color = if (state.pcOnline) p.emerald else p.rose,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                }
            }
        }
        HorizontalDivider(color = p.hairline, thickness = 0.75.dp)

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 14.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // Compact PC Host Status Card -> Gateway
            item {
                ObsidianCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { onOpenSubpage(SettingsSubpage.GATEWAY) },
                    cornerRadius = 20.dp
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                            modifier = Modifier.weight(1f)
                        ) {
                            Surface(
                                shape = RoundedCornerShape(14.dp),
                                color = p.ctaBg,
                                modifier = Modifier.size(42.dp)
                            ) {
                                Box(contentAlignment = Alignment.Center) {
                                    Text("K7", color = p.ctaFg, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = state.selectedComputer.name,
                                    color = p.ink1,
                                    fontSize = 14.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = "${state.connectionConfig.transportMode.label} · ${state.computers.size} 台节点在线",
                                    color = p.ink2,
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 11.sp,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                        Icon(
                            imageVector = GrokIcons.ChevronRight,
                            contentDescription = null,
                            tint = p.ink3,
                            modifier = Modifier.size(18.dp)
                        )
                    }
                }
            }

            // Group 1: 外观与体验
            item {
                SettingsGroupSection(title = "外观与体验") {
                    SettingsListRow(
                        icon = GrokIcons.Palette,
                        iconTint = p.ember,
                        title = "配色方案",
                        showDivider = false,
                        onClick = { onOpenSubpage(SettingsSubpage.APPEARANCE) },
                        trailingContent = {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Box(
                                        modifier = Modifier
                                            .size(9.dp)
                                            .clip(CircleShape)
                                            .background(previewPalette.cyan)
                                    )
                                    Box(
                                        modifier = Modifier
                                            .size(9.dp)
                                            .clip(CircleShape)
                                            .background(previewPalette.ctaBg)
                                    )
                                }
                                Text(state.themeMode.label, color = p.ink2, fontSize = 12.5.sp)
                            }
                        }
                    )
                }
            }

            // Group 2: PC 节点与连接 (includes migrated PC Nodes & Agents Matrix)
            item {
                SettingsGroupSection(title = "PC 节点与连接") {
                    SettingsListRow(
                        icon = GrokIcons.Cpu,
                        iconTint = p.cyan,
                        title = "PC 节点与智能体矩阵",
                        showDivider = false,
                        onClick = { onOpenSubpage(SettingsSubpage.NODES) },
                        trailingContent = {
                            Text(
                                text = "${state.computers.size} 台在线 · $agentShort",
                                color = p.cyan,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Medium
                            )
                        }
                    )
                    SettingsListRow(
                        icon = GrokIcons.Router,
                        iconTint = p.emerald,
                        title = "PC 网关与接入方式",
                        showDivider = true,
                        onClick = { onOpenSubpage(SettingsSubpage.GATEWAY) },
                        trailingContent = {
                            Text(
                                text = if (state.connectionConfig.useMockGateway) "Mock 演示" else "真实直连",
                                color = p.ink2,
                                fontSize = 12.5.sp
                            )
                        }
                    )
                    SettingsListRow(
                        icon = GrokIcons.QuotaRing,
                        iconTint = p.violet,
                        title = "能力配额与用量",
                        showDivider = true,
                        onClick = { onOpenSubpage(SettingsSubpage.QUOTAS) },
                        trailingContent = {
                            Text(
                                text = deepSearchQuota?.let { "DeepSearch ${it.percent}%" } ?: "${state.quotas.size} 项",
                                color = p.ink2,
                                fontFamily = FontFamily.Monospace,
                                fontSize = 12.sp
                            )
                        }
                    )
                }
            }

            // Group 3: 记忆与安全
            item {
                SettingsGroupSection(title = "记忆与安全") {
                    SettingsListRow(
                        icon = GrokIcons.Brain,
                        iconTint = p.violet,
                        title = "长期个人记忆",
                        showDivider = false,
                        onClick = { onOpenSubpage(SettingsSubpage.MEMORY) },
                        trailingContent = {
                            Text(
                                text = if (state.memoryEnabled) "已开启 · ${state.memories.size} 条" else "已关闭",
                                color = p.ink2,
                                fontSize = 12.5.sp
                            )
                        }
                    )
                    SettingsListRow(
                        icon = GrokIcons.ShieldCheck,
                        iconTint = p.ember,
                        title = "安全与审批策略",
                        showDivider = true,
                        onClick = { onOpenSubpage(SettingsSubpage.SECURITY) },
                        trailingContent = {
                            Text(
                                text = if (state.requireBiometricForHighRisk) "高危拦截确认" else "全部直通",
                                color = p.ink2,
                                fontSize = 12.5.sp
                            )
                        }
                    )
                }
            }

            // Group 4: 系统
            item {
                SettingsGroupSection(title = "系统") {
                    SettingsListRow(
                        icon = GrokIcons.Info,
                        iconTint = p.ink2,
                        title = "协议与版本信息",
                        showDivider = false,
                        onClick = { onOpenSubpage(SettingsSubpage.ABOUT) },
                        trailingContent = {
                            val newer = state.availableRelease
                            if (newer != null) {
                                Text(
                                    text = "发现 ${newer.tag}",
                                    color = p.emerald,
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(999.dp))
                                        .background(p.emeraldSoft)
                                        .padding(horizontal = 8.dp, vertical = 3.dp)
                                )
                            } else {
                                Text(
                                    text = "v${AppUpdateManager.currentVersion} · GitHub",
                                    color = p.ink3,
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 12.sp
                                )
                            }
                        }
                    )
                }
            }
        }
    }
}

@Composable
private fun SettingsGroupSection(
    title: String,
    content: @Composable ColumnScope.() -> Unit
) {
    val p = LocalObsidianPalette.current
    Column(verticalArrangement = Arrangement.spacedBy(7.dp)) {
        Text(
            text = title,
            color = p.ink3,
            fontSize = 11.5.sp,
            fontWeight = FontWeight.SemiBold,
            modifier = Modifier.padding(horizontal = 6.dp)
        )
        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 20.dp) {
            content()
        }
    }
}

@Composable
private fun SettingsListRow(
    icon: ImageVector,
    iconTint: Color,
    title: String,
    showDivider: Boolean,
    onClick: () -> Unit,
    trailingContent: @Composable () -> Unit
) {
    val p = LocalObsidianPalette.current
    Column(modifier = Modifier.fillMaxWidth()) {
        if (showDivider) {
            HorizontalDivider(
                color = p.hairline,
                thickness = 0.75.dp,
                modifier = Modifier.padding(start = 48.dp)
            )
        }
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable(onClick = onClick)
                .padding(horizontal = 15.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                modifier = Modifier.weight(1f)
            ) {
                // Clean box-free Soft Bold icon!
                Icon(icon, contentDescription = null, tint = iconTint, modifier = Modifier.size(20.dp))
                Text(
                    text = title,
                    color = p.ink1,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Medium,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                trailingContent()
                Icon(
                    imageVector = GrokIcons.ChevronRight,
                    contentDescription = null,
                    tint = p.ink3,
                    modifier = Modifier.size(16.dp)
                )
            }
        }
    }
}

@Composable
private fun SettingsSubpageHeader(
    title: String,
    subtitle: String,
    onBack: () -> Unit,
    trailing: (@Composable () -> Unit)? = null
) {
    val p = LocalObsidianPalette.current
    Column(modifier = Modifier.fillMaxWidth().background(p.bg)) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            IconButton(onClick = onBack) {
                Icon(
                    imageVector = GrokIcons.ArrowLeft,
                    contentDescription = "返回设置列表",
                    tint = p.ink1,
                    modifier = Modifier.size(21.dp)
                )
            }
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    color = p.ink1,
                    fontSize = 16.5.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = subtitle,
                    color = p.ink2,
                    fontSize = 11.5.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (trailing != null) {
                Box(modifier = Modifier.padding(end = 8.dp)) {
                    trailing()
                }
            }
        }
        HorizontalDivider(color = p.hairline, thickness = 0.75.dp)
    }
}

@Composable
private fun SettingsSubpageView(
    subpage: SettingsSubpage,
    state: GrokBotUiState,
    onBack: () -> Unit,
    onSelectComputer: (String) -> Unit,
    onSelectAgent: (String) -> Unit,
    onSelectWorkspace: (String) -> Unit,
    onUpdateStyleMatrix: (Float, Float) -> Unit,
    onUpdateConnection: (String, String, PcTransportMode, Boolean) -> Unit,
    onTestConnection: () -> Unit,
    onSetThemeMode: (AppThemeMode) -> Unit,
    onToggleBiometric: () -> Unit,
    onToggleAutoApproveReadOnly: () -> Unit,
    onToggleMemory: () -> Unit,
    onDeleteMemory: (String) -> Unit,
    onCheckForUpdates: () -> Unit,
    onInstallUpdate: () -> Unit,
    onOpenReleasesPage: () -> Unit
) {
    val p = LocalObsidianPalette.current
    var urlInput by remember { mutableStateOf(state.connectionConfig.baseUrl) }
    var tokenInput by remember { mutableStateOf(state.connectionConfig.pairingToken) }
    LaunchedEffect(state.connectionConfig.baseUrl) {
        if (state.connectionConfig.baseUrl != urlInput) urlInput = state.connectionConfig.baseUrl
    }
    LaunchedEffect(state.connectionConfig.pairingToken) {
        if (state.connectionConfig.pairingToken != tokenInput) tokenInput = state.connectionConfig.pairingToken
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        SettingsSubpageHeader(
            title = subpage.title,
            subtitle = subpage.subtitle,
            onBack = onBack,
            trailing = when (subpage) {
                SettingsSubpage.APPEARANCE -> ({
                    Text(
                        text = state.themeMode.label,
                        color = p.cyan,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(p.cyanSoft)
                            .padding(horizontal = 10.dp, vertical = 4.dp)
                    )
                })
                SettingsSubpage.GATEWAY -> ({
                    Text(
                        text = if (state.pcOnline) "${state.selectedComputer.latencyMs}ms" else "离线",
                        color = if (state.pcOnline) p.emerald else p.rose,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.sp,
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (state.pcOnline) p.emeraldSoft else p.roseSoft)
                            .padding(horizontal = 9.dp, vertical = 4.dp)
                    )
                })
                else -> null
            }
        )

        when (subpage) {
            SettingsSubpage.APPEARANCE -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp)
                ) {
                    item {
                        ThemePaletteGrid(
                            selectedMode = state.themeMode,
                            onSelectMode = onSetThemeMode
                        )
                    }
                }
            }

            SettingsSubpage.NODES -> {
                AgentsScreen(
                    state = state,
                    onSelectComputer = onSelectComputer,
                    onSelectAgent = onSelectAgent,
                    onSelectWorkspace = onSelectWorkspace,
                    onUpdateStyleMatrix = onUpdateStyleMatrix,
                    showHeader = false
                )
            }

            SettingsSubpage.GATEWAY -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text("传输协议", color = p.ink1, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                    Text(
                                        text = if (state.connectionConfig.useMockGateway) "Mock 演示中" else "真实直连",
                                        color = p.cyan,
                                        fontFamily = FontFamily.Monospace,
                                        fontSize = 11.5.sp
                                    )
                                }

                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                                    PcTransportMode.entries.forEach { mode ->
                                        val active = state.connectionConfig.transportMode == mode
                                        Box(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(RoundedCornerShape(12.dp))
                                                .background(if (active) p.ctaBg else p.surface2)
                                                .clickable {
                                                    onUpdateConnection(urlInput, tokenInput, mode, state.connectionConfig.useMockGateway)
                                                }
                                                .padding(vertical = 10.dp),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text(mode.label, color = if (active) p.ctaFg else p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                                        }
                                    }
                                }

                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("内置 Mock 网关演示", color = p.ink1, fontSize = 13.sp)
                                        Text("关闭后直连 LAN / Tailscale 真实 PC 节点", color = p.ink3, fontSize = 11.sp)
                                    }
                                    Switch(
                                        checked = state.connectionConfig.useMockGateway,
                                        onCheckedChange = {
                                            onUpdateConnection(urlInput, tokenInput, state.connectionConfig.transportMode, it)
                                        }
                                    )
                                }

                                OutlinedTextField(
                                    value = urlInput,
                                    onValueChange = {
                                        urlInput = it
                                        onUpdateConnection(it, tokenInput, state.connectionConfig.transportMode, state.connectionConfig.useMockGateway)
                                    },
                                    label = { Text("PC 网关地址（Tailscale / LAN IP）") },
                                    singleLine = true,
                                    modifier = Modifier.fillMaxWidth()
                                )

                                OutlinedTextField(
                                    value = tokenInput,
                                    onValueChange = {
                                        tokenInput = it
                                        onUpdateConnection(urlInput, it, state.connectionConfig.transportMode, state.connectionConfig.useMockGateway)
                                    },
                                    label = { Text("Pairing Bearer Token") },
                                    singleLine = true,
                                    visualTransformation = PasswordVisualTransformation(),
                                    modifier = Modifier.fillMaxWidth()
                                )

                                Button(
                                    onClick = onTestConnection,
                                    modifier = Modifier.fillMaxWidth().height(44.dp),
                                    shape = RoundedCornerShape(14.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
                                ) {
                                    Text("测试连接并同步 PC 智能体", fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }
                }
            }

            SettingsSubpage.QUOTAS -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                Text("能力配额环形仪表", color = p.ink1, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                                    state.quotas.take(2).forEach { q ->
                                        QuotaRingTile(metric = q, modifier = Modifier.weight(1f))
                                    }
                                }
                                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                                    state.quotas.drop(2).take(2).forEach { q ->
                                        QuotaRingTile(metric = q, modifier = Modifier.weight(1f))
                                    }
                                }
                            }
                        }
                    }
                }
            }

            SettingsSubpage.MEMORY -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 20.dp) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(16.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("启用跨会话长期记忆", color = p.ink1, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                    Text("透明可见，支持单条立即擦除", color = p.ink3, fontSize = 11.5.sp)
                                }
                                Switch(checked = state.memoryEnabled, onCheckedChange = { onToggleMemory() })
                            }
                        }
                    }

                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 20.dp) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                Text("记忆台账 (${state.memories.size})", color = p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                                if (state.memories.isEmpty()) {
                                    Text("已清空所有长期记忆", color = p.ink3, fontSize = 12.5.sp)
                                } else {
                                    state.memories.forEach { mem ->
                                        Row(
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .clip(RoundedCornerShape(14.dp))
                                                .background(p.surface2)
                                                .padding(11.dp),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.SpaceBetween
                                        ) {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(mem.text, color = p.ink1, fontSize = 12.5.sp, lineHeight = 18.sp)
                                                Text("更新于 ${mem.updatedAt}", color = p.ink3, fontSize = 10.5.sp)
                                            }
                                            IconButton(onClick = { onDeleteMemory(mem.id) }) {
                                                Icon(GrokIcons.Trash, contentDescription = "删除", tint = p.rose, modifier = Modifier.size(18.dp))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            SettingsSubpage.SECURITY -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("高风险命令执行前拦截审批", color = p.ink1, fontSize = 13.5.sp, fontWeight = FontWeight.Medium)
                                        Text("Shell / git push / 删除前推送手机一键批准或拒绝（无需生物识别）", color = p.ink3, fontSize = 11.sp)
                                    }
                                    Switch(checked = state.requireBiometricForHighRisk, onCheckedChange = { onToggleBiometric() })
                                }
                                HorizontalDivider(color = p.hairline)
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("只读工具调用自动放行", color = p.ink1, fontSize = 13.5.sp, fontWeight = FontWeight.Medium)
                                        Text("Read / Grep / GitStatus 无需审批打断", color = p.ink3, fontSize = 11.sp)
                                    }
                                    Switch(checked = state.autoApproveReadOnly, onCheckedChange = { onToggleAutoApproveReadOnly() })
                                }
                            }
                        }
                    }
                }
            }

            SettingsSubpage.ABOUT -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(16.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                listOf(
                                    "应用版本" to "v${AppUpdateManager.currentVersion} (Jetpack Compose)",
                                    "更新源" to "GitHub Releases (${AppUpdateManager.GITHUB_REPO})",
                                    "网关协议" to "PC Gateway Protocol v2.2",
                                    "在线主机" to "${state.selectedComputer.name} (${state.selectedComputer.latencyMs}ms)",
                                    "传输模式" to state.connectionConfig.transportMode.label,
                                    "当前配色" to "${state.themeMode.label} (${state.themeMode.subtitle})"
                                ).forEachIndexed { idx, (k, v) ->
                                    if (idx > 0) HorizontalDivider(color = p.hairline)
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                        verticalAlignment = Alignment.CenterVertically
                                    ) {
                                        Text(k, color = p.ink2, fontSize = 13.sp)
                                        Text(v, color = p.ink1, fontFamily = FontFamily.Monospace, fontSize = 11.5.sp, fontWeight = FontWeight.Medium)
                                    }
                                }
                            }
                        }
                    }

                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 22.dp) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                Text("应用版本更新", color = p.ink1, fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold)
                                Text(state.updateStatusText, color = p.ink2, fontSize = 12.sp)

                                state.updateDownloadProgress?.let { progress ->
                                    LinearProgressIndicator(
                                        progress = { progress },
                                        modifier = Modifier.fillMaxWidth().height(5.dp).clip(RoundedCornerShape(999.dp)),
                                        color = p.cyan,
                                        trackColor = p.surface2
                                    )
                                }

                                state.availableRelease?.notes?.takeIf { it.isNotBlank() }?.let { notes ->
                                    Text(
                                        text = notes.take(240),
                                        color = p.ink3,
                                        fontSize = 11.5.sp,
                                        lineHeight = 17.sp,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(p.surface2)
                                            .padding(10.dp)
                                    )
                                }

                                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                                    if (state.availableRelease != null) {
                                        Button(
                                            onClick = onInstallUpdate,
                                            enabled = state.updateDownloadProgress == null,
                                            modifier = Modifier.weight(1f).height(42.dp),
                                            shape = RoundedCornerShape(12.dp),
                                            colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
                                        ) {
                                            Text("下载并安装新版 APK", fontWeight = FontWeight.SemiBold, fontSize = 12.5.sp)
                                        }
                                    } else {
                                        Button(
                                            onClick = onCheckForUpdates,
                                            enabled = !state.updateChecking,
                                            modifier = Modifier.weight(1f).height(42.dp),
                                            shape = RoundedCornerShape(12.dp),
                                            colors = ButtonDefaults.buttonColors(containerColor = p.ctaBg, contentColor = p.ctaFg)
                                        ) {
                                            Text(
                                                if (state.updateChecking) "检查中..." else "检查 GitHub 新版本",
                                                fontWeight = FontWeight.SemiBold,
                                                fontSize = 12.5.sp
                                            )
                                        }
                                    }

                                    OutlinedButton(
                                        onClick = onOpenReleasesPage,
                                        modifier = Modifier.height(42.dp),
                                        shape = RoundedCornerShape(12.dp),
                                        border = BorderStroke(1.dp, p.hairlineStrong)
                                    ) {
                                        Text("Releases", color = p.ink2, fontFamily = FontFamily.Monospace, fontSize = 12.sp)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun QuotaRingTile(
    metric: QuotaMetric,
    modifier: Modifier = Modifier
) {
    val p = LocalObsidianPalette.current
    val accent = when (metric.accentKey) {
        "cyan" -> p.cyan
        "violet" -> p.violet
        "emerald" -> p.emerald
        else -> p.ember
    }
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .background(p.surface2)
            .padding(12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Box(modifier = Modifier.size(56.dp), contentAlignment = Alignment.Center) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                drawArc(
                    color = p.surface3,
                    startAngle = 0f,
                    sweepAngle = 360f,
                    useCenter = false,
                    style = Stroke(width = 9f, cap = StrokeCap.Round)
                )
                drawArc(
                    color = accent,
                    startAngle = -90f,
                    sweepAngle = 360f * (metric.percent / 100f),
                    useCenter = false,
                    style = Stroke(width = 9f, cap = StrokeCap.Round)
                )
            }
            Text("${metric.percent}%", color = p.ink1, fontFamily = FontFamily.Monospace, fontSize = 11.sp, fontWeight = FontWeight.Bold)
        }
        Text(metric.label, color = p.ink1, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
        Text("${metric.usedLabel}/${metric.totalLabel}", color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 10.5.sp)
    }
}
