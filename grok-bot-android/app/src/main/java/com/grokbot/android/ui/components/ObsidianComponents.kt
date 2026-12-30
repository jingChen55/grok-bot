package com.grokbot.android.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import com.grokbot.android.ui.theme.ObsidianPalette
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.grokbot.android.data.protocol.CitationCard
import com.grokbot.android.data.protocol.CodeArtifact
import com.grokbot.android.data.protocol.PcAgentKind
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.data.protocol.ToolCallTrace
import com.grokbot.android.ui.theme.LocalObsidianPalette

fun formatRichMarkdown(raw: String, palette: ObsidianPalette): AnnotatedString {
    // Normalize headings, bullets, blockquotes, and rules cleanly before inline spans
    val normalized = raw
        .replace(Regex("(?m)^#{1,6}\\s+(.+)$")) { "**${it.groupValues[1].trim()}**" }
        .replace(Regex("(?m)^\\s*[-*]\\s+")) { "• " }
        .replace(Regex("(?m)^>\\s?(.*)$")) { "│ ${it.groupValues[1]}" }
        .replace(Regex("(?m)^(?:---|\\*\\*\\*|___)\\s*$")) { "────────────" }
    val fenceRegex = Regex("""```[a-zA-Z0-9_+-]*\n([\s\S]*?)```""")
    val inlineRegex = Regex("""(\*\*[^*]+\*\*|`[^`\n]+`)""")

    fun AnnotatedString.Builder.appendInline(segment: String) {
        var lastIndex = 0
        for (match in inlineRegex.findAll(segment)) {
            if (match.range.first > lastIndex) {
                append(segment.substring(lastIndex, match.range.first))
            }
            val token = match.value
            if (token.startsWith("**") && token.endsWith("**")) {
                withStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = palette.ink1)) {
                    append(token.removePrefix("**").removeSuffix("**"))
                }
            } else if (token.startsWith("`") && token.endsWith("`")) {
                withStyle(
                    SpanStyle(
                        fontFamily = FontFamily.Monospace,
                        color = palette.cyan,
                        background = palette.cyanSoft,
                        fontWeight = FontWeight.Medium
                    )
                ) {
                    append(" ${token.removePrefix("`").removeSuffix("`")} ")
                }
            } else {
                append(token)
            }
            lastIndex = match.range.last + 1
        }
        if (lastIndex < segment.length) {
            append(segment.substring(lastIndex))
        }
    }

    return buildAnnotatedString {
        var cursor = 0
        for (fence in fenceRegex.findAll(normalized)) {
            if (fence.range.first > cursor) {
                appendInline(normalized.substring(cursor, fence.range.first))
            }
            val codeBody = fence.groupValues[1].trimEnd()
            withStyle(
                SpanStyle(
                    fontFamily = FontFamily.Monospace,
                    color = palette.ink2,
                    fontSize = 12.5.sp
                )
            ) {
                append(codeBody)
            }
            cursor = fence.range.last + 1
        }
        if (cursor < normalized.length) {
            appendInline(normalized.substring(cursor))
        }
    }
}

@Composable
fun ObsidianCard(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 20.dp,
    borderColor: Color? = null,
    backgroundColor: Color? = null,
    content: @Composable ColumnScope.() -> Unit
) {
    val p = LocalObsidianPalette.current
    Surface(
        modifier = modifier,
        shape = RoundedCornerShape(cornerRadius),
        color = backgroundColor ?: p.surface1,
        border = BorderStroke(1.dp, borderColor ?: p.hairline)
    ) {
        Column(content = content)
    }
}

@Composable
fun AgentKindBadge(kind: PcAgentKind, label: String? = null) {
    val p = LocalObsidianPalette.current
    val accent = when (kind) {
        PcAgentKind.OMP -> p.cyan
        PcAgentKind.PI -> p.violet
        PcAgentKind.CLAUDE -> p.claudeAccent
        PcAgentKind.CODEX -> p.codexAccent
        PcAgentKind.CUSTOM -> p.ember
    }
    val text = label ?: when (kind) {
        PcAgentKind.OMP -> "omp"
        PcAgentKind.PI -> "pi"
        PcAgentKind.CLAUDE -> "Claude"
        PcAgentKind.CODEX -> "Codex"
        PcAgentKind.CUSTOM -> "Custom"
    }
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(accent.copy(alpha = 0.14f))
            .padding(horizontal = 8.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Box(
            modifier = Modifier
                .size(6.dp)
                .clip(CircleShape)
                .background(accent)
        )
        Text(
            text = text,
            color = accent,
            fontSize = 11.sp,
            fontWeight = FontWeight.SemiBold
        )
    }
}

@Composable
fun ThinkingAccordion(
    steps: List<String>,
    durationSec: Float,
    isStreaming: Boolean
) {
    if (steps.isEmpty()) return
    val p = LocalObsidianPalette.current
    var expanded by remember { mutableStateOf(isStreaming) }

    Column(
        modifier = Modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(10.dp))
                .clickable { expanded = !expanded }
                .padding(horizontal = 4.dp, vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Icon(
                imageVector = GrokIcons.Sparkles,
                contentDescription = null,
                tint = p.violet,
                modifier = Modifier.size(14.dp)
            )
            Text(
                text = if (isStreaming) {
                    "思考推演中 · ${steps.size} 步"
                } else {
                    "已思考 ${"%.1f".format(durationSec)}s · ${steps.size} 步"
                },
                color = p.ink2,
                fontSize = 12.sp,
                fontWeight = FontWeight.Medium
            )
            Icon(
                imageVector = if (expanded) GrokIcons.ChevronUp else GrokIcons.ChevronDown,
                contentDescription = null,
                tint = p.ink3,
                modifier = Modifier.size(15.dp)
            )
        }
        if (expanded) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Box(
                    modifier = Modifier
                        .width(1.5.dp)
                        .heightIn(min = 24.dp)
                        .background(p.hairlineStrong)
                )
                Column(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    steps.forEachIndexed { idx, step ->
                        Row(horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                            Text(
                                text = "0${idx + 1}",
                                color = p.violet.copy(alpha = 0.85f),
                                fontFamily = FontFamily.Monospace,
                                fontSize = 10.5.sp
                            )
                            Text(
                                text = step,
                                color = p.ink2,
                                fontSize = 12.sp,
                                lineHeight = 18.sp
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun ToolCallsStrip(traces: List<ToolCallTrace>) {
    if (traces.isEmpty()) return
    val p = LocalObsidianPalette.current
    var expanded by remember(traces.first().id) { mutableStateOf(false) }
    val hasRunning = traces.any { it.status == "running" }
    val hasError = traces.any { it.status == "denied" || it.status == "blocked" }
    val totalMs = traces.sumOf { it.durationMs.coerceAtLeast(0) }
    val durationLabel = when {
        totalMs >= 1000 -> String.format("%.1fs", totalMs / 1000f)
        totalMs > 0 -> "${totalMs}ms"
        else -> ""
    }
    val summaryText = remember(traces) {
        val active = traces.lastOrNull { it.status == "running" }
        if (active != null) {
            "执行中 · ${active.toolName}（共 ${traces.size} 步）"
        } else {
            val grouped = traces.groupingBy { it.toolName }.eachCount()
                .entries.take(2).joinToString(" / ") { (name, cnt) -> if (cnt > 1) "$name ×$cnt" else name }
            "已调用 ${traces.size} 次工具 · $grouped"
        }
    }
    val dotColor = when {
        hasRunning -> p.cyan
        hasError -> p.rose
        else -> p.emerald
    }

    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(999.dp))
                .background(p.surface2)
                .border(0.75.dp, p.hairline, RoundedCornerShape(999.dp))
                .clickable { expanded = !expanded }
                .padding(horizontal = 10.dp, vertical = 5.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(6.dp)
                    .clip(CircleShape)
                    .background(dotColor)
            )
            Text(
                text = summaryText,
                color = p.ink2,
                fontSize = 11.5.sp,
                fontWeight = FontWeight.Medium,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            if (durationLabel.isNotEmpty()) {
                Text(
                    text = durationLabel,
                    color = p.ink3,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 10.sp
                )
            }
            Icon(
                imageVector = if (expanded) GrokIcons.ChevronUp else GrokIcons.ChevronDown,
                contentDescription = null,
                tint = p.ink3,
                modifier = Modifier.size(14.dp)
            )
        }

        if (expanded) {
            Surface(
                modifier = Modifier.fillMaxWidth(),
                shape = RoundedCornerShape(12.dp),
                color = p.surface1,
                border = BorderStroke(0.75.dp, p.hairline)
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 220.dp)
                        .verticalScroll(rememberScrollState())
                ) {
                    traces.forEachIndexed { idx, trace ->
                        if (idx > 0) {
                            HorizontalDivider(
                                color = p.hairline,
                                thickness = 0.5.dp,
                                modifier = Modifier.padding(horizontal = 10.dp)
                            )
                        }
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(7.dp)
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(5.5.dp)
                                    .clip(CircleShape)
                                    .background(if (trace.status == "success") p.emerald else if (trace.status == "denied" || trace.status == "blocked") p.rose else p.cyan)
                            )
                            Text(
                                text = trace.toolName,
                                color = p.ink1,
                                fontFamily = FontFamily.Monospace,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Medium
                            )
                            Text(
                                text = trace.summary,
                                color = p.ink3,
                                fontSize = 11.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f)
                            )
                            if (trace.durationMs > 0) {
                                Text(
                                    text = "${trace.durationMs}ms",
                                    color = p.ink3,
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 10.sp
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun CitationShelf(
    citations: List<CitationCard>,
    onClickCitation: (CitationCard) -> Unit
) {
    if (citations.isEmpty()) return
    val p = LocalObsidianPalette.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        citations.forEachIndexed { idx, card ->
            ObsidianCard(
                modifier = Modifier
                    .width(198.dp)
                    .clickable { onClickCitation(card) },
                cornerRadius = 14.dp
            ) {
                Column(modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(card.handle, color = p.ink1, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                        Text("${idx + 1} · ${card.timeAgo}", color = p.ink3, fontFamily = FontFamily.Monospace, fontSize = 10.sp)
                    }
                    Text(card.text, color = p.ink2, fontSize = 11.sp, maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 15.5.sp)
                }
            }
        }
    }
}

@Composable
fun CodeArtifactCard(
    artifact: CodeArtifact,
    onExpandCanvas: ((CodeArtifact) -> Unit)? = null
) {
    val p = LocalObsidianPalette.current
    val clipboard = LocalClipboardManager.current
    var copied by remember { mutableStateOf(false) }

    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(14.dp),
        color = p.codeBg,
        border = BorderStroke(0.75.dp, p.hairlineStrong)
    ) {
        Column {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(Color(0x0BFFFFFF))
                    .padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(GrokIcons.Code, contentDescription = null, tint = Color(0xFF9CA3AF), modifier = Modifier.size(14.dp))
                    Text(artifact.filename, color = Color(0xFFD1D5DB), fontFamily = FontFamily.Monospace, fontSize = 11.5.sp)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
                    IconButton(
                        onClick = {
                            clipboard.setText(AnnotatedString(artifact.code))
                            copied = true
                        },
                        modifier = Modifier.size(30.dp)
                    ) {
                        Icon(
                            imageVector = if (copied) GrokIcons.Check else GrokIcons.Copy,
                            contentDescription = "复制源码",
                            tint = if (copied) p.emerald else Color(0xFF9CA3AF),
                            modifier = Modifier.size(15.dp)
                        )
                    }

                    if (onExpandCanvas != null) {
                        IconButton(
                            onClick = { onExpandCanvas(artifact) },
                            modifier = Modifier.size(30.dp)
                        ) {
                            Icon(
                                imageVector = GrokIcons.Expand,
                                contentDescription = "全屏 Canvas",
                                tint = p.cyan,
                                modifier = Modifier.size(15.dp)
                            )
                        }
                    }
                }
            }
            Text(
                text = artifact.code,
                color = Color(0xFFE5E7EB),
                fontFamily = FontFamily.Monospace,
                fontSize = 11.5.sp,
                lineHeight = 18.sp,
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState())
                    .padding(12.dp)
            )
        }
    }
}

/**
 * Unified top header for secondary workspaces opened from the Navigation Drawer.
 * Provides a Drawer menu button (with pending approval badge dot), title/subtitle,
 * optional page action, and a quick button to jump straight back to Chat.
 */
@Composable
fun SubpageTopBar(
    title: String,
    subtitle: String,
    pendingApprovalCount: Int = 0,
    onOpenDrawer: () -> Unit,
    onBackToChat: () -> Unit,
    trailingAction: (@Composable RowScope.() -> Unit)? = null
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
            IconButton(onClick = onOpenDrawer) {
                BadgedBox(
                    badge = {
                        if (pendingApprovalCount > 0) {
                            Badge(containerColor = p.ember)
                        }
                    }
                ) {
                    Icon(
                        imageVector = GrokIcons.Menu,
                        contentDescription = "打开抽屉",
                        tint = p.ink1
                    )
                }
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

            if (trailingAction != null) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                    content = trailingAction
                )
            }

            IconButton(onClick = onBackToChat) {
                Icon(
                    imageVector = GrokIcons.Chat,
                    contentDescription = "返回对话",
                    tint = p.cyan,
                    modifier = Modifier.size(20.dp)
                )
            }
        }
        HorizontalDivider(color = p.hairline, thickness = 0.75.dp)
    }
}
