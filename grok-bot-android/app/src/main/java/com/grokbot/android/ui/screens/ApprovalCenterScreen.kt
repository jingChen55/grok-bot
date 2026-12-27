package com.grokbot.android.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.ApprovalRequest
import com.grokbot.android.data.protocol.ApprovalStatus
import com.grokbot.android.data.protocol.PcBackgroundRun
import com.grokbot.android.ui.components.AgentKindBadge
import com.grokbot.android.ui.components.ObsidianCard
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.GrokBotUiState
import com.grokbot.android.ui.theme.LocalObsidianPalette

/**
 * Unified "任务与审批 (Runs & Approvals)" Tab:
 * - Pins high-risk PC tool approvals at the very top when action is needed.
 * - Continuously displays live background PC agent runs (omp / pi / Codex / Claude) with progress & logs,
 *   plus historical approval & execution audit logs so the tab is always valuable even with 0 pending approvals.
 */
@Composable
fun ApprovalCenterScreen(
    state: GrokBotUiState,
    onApproveWithBiometric: (ApprovalRequest, String) -> Unit,
    onDeny: (ApprovalRequest) -> Unit,
    onCancelRun: (String) -> Unit,
    onTriggerLockScreenTestNotification: () -> Unit
) {
    val p = LocalObsidianPalette.current
    var filter by remember { mutableStateOf("ALL") } // ALL | PENDING | RUNNING | AUDIT

    val pendingApprovals = remember(state.approvals) {
        state.approvals.filter { it.status == ApprovalStatus.PENDING }
    }
    val resolvedApprovals = remember(state.approvals) {
        state.approvals.filter { it.status != ApprovalStatus.PENDING }
    }
    val activeRuns = remember(state.backgroundRuns) {
        state.backgroundRuns.filter { it.status == "running" || it.status == "waiting_approval" }
    }
    val completedRuns = remember(state.backgroundRuns) {
        state.backgroundRuns.filter { it.status == "completed" || it.status == "blocked" }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.bg)
    ) {
        // Header
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text("PC 任务与审批", color = p.ink1, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                Text(
                    text = "待审 ${pendingApprovals.size} · 运行中 ${activeRuns.size} · Herdr 实时流",
                    color = p.ink2,
                    fontSize = 12.sp
                )
            }
            FilledTonalButton(
                onClick = onTriggerLockScreenTestNotification,
                colors = ButtonDefaults.filledTonalButtonColors(
                    containerColor = p.cyanSoft,
                    contentColor = p.cyan
                ),
                contentPadding = PaddingValues(horizontal = 11.dp, vertical = 6.dp),
                modifier = Modifier.height(34.dp)
            ) {
                Icon(GrokIcons.Bell, contentDescription = null, modifier = Modifier.size(15.dp))
                Spacer(Modifier.width(5.dp))
                Text("发锁屏通知", fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
            }
        }

        // Filter Pills
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = 16.dp)
                .padding(bottom = 10.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            listOf(
                "ALL" to "全部",
                "PENDING" to "待审批 (${pendingApprovals.size})",
                "RUNNING" to "运行中 (${activeRuns.size})",
                "AUDIT" to "审计日志"
            ).forEach { (key, label) ->
                val active = filter == key
                Surface(
                    onClick = { filter = key },
                    shape = RoundedCornerShape(999.dp),
                    color = if (active) p.ctaBg else p.surface2,
                    border = BorderStroke(1.dp, if (active) Color.Transparent else p.hairline)
                ) {
                    Text(
                        text = label,
                        color = if (active) p.ctaFg else p.ink2,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp)
                    )
                }
            }
        }

        HorizontalDivider(color = p.hairline, thickness = 0.75.dp)

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // Section 1: High-Risk Pending Approvals (Pinned Top)
            if ((filter == "ALL" || filter == "PENDING") && pendingApprovals.isNotEmpty()) {
                item {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .size(7.dp)
                                .clip(CircleShape)
                                .background(p.ember)
                        )
                        Text(
                            text = "需你批准 · 高危工具拦截 (${pendingApprovals.size})",
                            color = p.ember,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }
                items(pendingApprovals, key = { "pend_${it.id}" }) { req ->
                    ApprovalCard(
                        request = req,
                        onApprove = { scope -> onApproveWithBiometric(req, scope) },
                        onDeny = { onDeny(req) }
                    )
                }
            } else if (filter == "PENDING" && pendingApprovals.isEmpty()) {
                item {
                    ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 18.dp) {
                        Row(
                            modifier = Modifier.padding(18.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            Icon(GrokIcons.CheckCircle, contentDescription = null, tint = p.emerald, modifier = Modifier.size(20.dp))
                            Text("当前没有待处理的高危审批", color = p.ink2, fontSize = 13.sp)
                        }
                    }
                }
            }

            // Section 2: Active Background PC Runs
            if (filter == "ALL" || filter == "RUNNING") {
                item {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = if (pendingApprovals.isNotEmpty() && filter == "ALL") 4.dp else 0.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("PC 后台运行任务", color = p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        Text("${activeRuns.size} 项活跃", color = p.cyan, fontFamily = FontFamily.Monospace, fontSize = 11.sp)
                    }
                }
                if (activeRuns.isEmpty()) {
                    item {
                        ObsidianCard(modifier = Modifier.fillMaxWidth(), cornerRadius = 18.dp) {
                            Text(
                                text = "当前没有正在运行的后台任务",
                                color = p.ink3,
                                fontSize = 12.5.sp,
                                modifier = Modifier.padding(16.dp)
                            )
                        }
                    }
                } else {
                    items(activeRuns, key = { "run_${it.id}" }) { run ->
                        BackgroundRunCard(run = run, onCancel = { onCancelRun(run.id) })
                    }
                }
            }

            // Section 3: Historical Execution & Approval Audit Logs
            if (filter == "ALL" || filter == "AUDIT") {
                item {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 4.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("执行与审批审计日志", color = p.ink2, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        Text(
                            text = "${completedRuns.size + resolvedApprovals.size} 条记录",
                            color = p.ink3,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 11.sp
                        )
                    }
                }

                items(completedRuns, key = { "done_${it.id}" }) { run ->
                    BackgroundRunCard(run = run, onCancel = null)
                }

                items(resolvedApprovals, key = { "res_${it.id}" }) { req ->
                    ApprovalCard(
                        request = req,
                        onApprove = { scope -> onApproveWithBiometric(req, scope) },
                        onDeny = { onDeny(req) }
                    )
                }
            }
        }
    }
}

@Composable
private fun BackgroundRunCard(
    run: PcBackgroundRun,
    onCancel: (() -> Unit)?
) {
    val p = LocalObsidianPalette.current
    val (statusLabel, statusColor) = when (run.status) {
        "running" -> "运行中 ${(run.progress * 100).toInt()}%" to p.cyan
        "waiting_approval" -> "等待审批" to p.ember
        "completed" -> "已完成" to p.emerald
        else -> "已终止" to p.rose
    }

    ObsidianCard(
        modifier = Modifier.fillMaxWidth(),
        cornerRadius = 18.dp,
        borderColor = when (run.status) {
            "waiting_approval" -> p.ember.copy(alpha = 0.45f)
            "running" -> p.cyan.copy(alpha = 0.4f)
            else -> p.hairline
        }
    ) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.weight(1f)
                ) {
                    AgentKindBadge(run.agentKind)
                    Text(
                        text = run.title,
                        color = p.ink1,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Text(
                    text = statusLabel,
                    color = statusColor,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold
                )
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "${run.workspaceName} · ${run.paneRef}",
                    color = p.ink3,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 10.5.sp
                )
                Text(
                    text = "耗时 ${run.elapsedLabel}",
                    color = p.ink3,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 10.5.sp
                )
            }

            if (run.status == "running" || run.status == "waiting_approval") {
                LinearProgressIndicator(
                    progress = { run.progress },
                    color = statusColor,
                    trackColor = p.surface3,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(4.dp)
                        .clip(RoundedCornerShape(999.dp))
                )
            }

            Surface(
                shape = RoundedCornerShape(10.dp),
                color = p.codeBg,
                border = BorderStroke(1.dp, p.hairline),
                modifier = Modifier.fillMaxWidth()
            ) {
                Text(
                    text = run.logTail,
                    color = when (run.status) {
                        "completed" -> p.emerald
                        "waiting_approval" -> p.ember
                        "blocked" -> p.rose
                        else -> Color(0xFFD1D5DB)
                    },
                    fontFamily = FontFamily.Monospace,
                    fontSize = 11.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp)
                )
            }

            if (run.status == "running" && onCancel != null) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.End
                ) {
                    TextButton(
                        onClick = onCancel,
                        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 2.dp),
                        modifier = Modifier.height(28.dp)
                    ) {
                        Text("终止任务 (SIGINT)", color = p.rose, fontSize = 11.sp, fontWeight = FontWeight.Medium)
                    }
                }
            }
        }
    }
}

@Composable
fun ApprovalCard(
    request: ApprovalRequest,
    onApprove: (String) -> Unit,
    onDeny: () -> Unit
) {
    val p = LocalObsidianPalette.current
    val riskColor = when (request.riskLevel.name) {
        "HIGH" -> p.ember
        "MEDIUM" -> p.violet
        else -> p.emerald
    }

    ObsidianCard(
        modifier = Modifier.fillMaxWidth(),
        cornerRadius = 20.dp,
        borderColor = if (request.status == ApprovalStatus.PENDING) riskColor.copy(alpha = 0.55f) else p.hairline
    ) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(GrokIcons.Shield, contentDescription = null, tint = riskColor, modifier = Modifier.size(16.dp))
                    Text(request.agentName, color = p.ink1, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                    Text(
                        text = request.riskLevel.name,
                        color = riskColor,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(6.dp))
                            .background(riskColor.copy(alpha = 0.14f))
                            .padding(horizontal = 6.dp, vertical = 2.dp)
                    )
                }
                Text(
                    text = when (request.status) {
                        ApprovalStatus.PENDING -> "待审批"
                        ApprovalStatus.APPROVED -> "已放行"
                        ApprovalStatus.DENIED -> "已拒绝"
                        ApprovalStatus.EXPIRED -> "已超时"
                    },
                    color = when (request.status) {
                        ApprovalStatus.PENDING -> p.ember
                        ApprovalStatus.APPROVED -> p.emerald
                        ApprovalStatus.DENIED -> p.rose
                        ApprovalStatus.EXPIRED -> p.ink3
                    },
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold
                )
            }

            Text(request.title, color = p.ink1, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)

            Surface(
                shape = RoundedCornerShape(12.dp),
                color = p.codeBg,
                border = BorderStroke(1.dp, p.hairlineStrong),
                modifier = Modifier.fillMaxWidth()
            ) {
                Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        text = "$ ${request.commandPreview}",
                        color = p.emerald,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 11.5.sp,
                        lineHeight = 17.sp
                    )
                    Text(
                        text = "cwd: ${request.workspacePath}",
                        color = p.ink3,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.5.sp
                    )
                }
            }

            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                request.scopes.forEach { scope ->
                    Text(
                        text = scope,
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

            if (request.status == ApprovalStatus.PENDING) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    OutlinedButton(
                        onClick = onDeny,
                        modifier = Modifier.weight(1f).height(42.dp),
                        shape = RoundedCornerShape(14.dp),
                        border = BorderStroke(1.dp, p.rose.copy(alpha = 0.55f))
                    ) {
                        Text("拒绝拦截", color = p.rose, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                    }
                    Button(
                        onClick = { onApprove("once") },
                        modifier = Modifier.weight(1.3f).height(42.dp),
                        shape = RoundedCornerShape(14.dp),
                        colors = ButtonDefaults.buttonColors(
                            containerColor = p.ctaBg,
                            contentColor = p.ctaFg
                        )
                    ) {
                        Icon(GrokIcons.Check, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(
                            text = "批准执行",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }
            }
        }
    }
}
