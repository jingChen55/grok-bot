package com.grokbot.android.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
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
import com.grokbot.android.ui.icons.GrokIcons
import com.grokbot.android.ui.state.AppThemeMode
import com.grokbot.android.ui.theme.LocalObsidianPalette
import com.grokbot.android.ui.theme.paletteFor

/**
 * 12-Theme Visual Swatch Selector Grid (supports Dark / Light filter pills).
 * Reusable both inside SettingsScreen and in the instant Quick-Switch Palette Bottom Sheet.
 */
@Composable
fun ThemePaletteGrid(
    selectedMode: AppThemeMode,
    onSelectMode: (AppThemeMode) -> Unit,
    modifier: Modifier = Modifier
) {
    val p = LocalObsidianPalette.current
    var filter by remember { mutableStateOf("ALL") } // ALL | DARK | LIGHT

    val filtered = remember(filter) {
        when (filter) {
            "DARK" -> AppThemeMode.entries.filter { it.isDark }
            "LIGHT" -> AppThemeMode.entries.filter { !it.isDark }
            else -> AppThemeMode.entries
        }
    }

    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        // Filter Tabs
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(
                "ALL" to "全部 12 套",
                "DARK" to "暗黑 8 套",
                "LIGHT" to "浅色 4 套"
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
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 5.dp)
                    )
                }
            }
        }

        // 2-Column Swatch Grid
        val rows = filtered.chunked(2)
        Column(verticalArrangement = Arrangement.spacedBy(9.dp)) {
            rows.forEach { pair ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(9.dp)
                ) {
                    pair.forEach { mode ->
                        ThemeSwatchCard(
                            mode = mode,
                            selected = mode == selectedMode,
                            onClick = { onSelectMode(mode) },
                            modifier = Modifier.weight(1f)
                        )
                    }
                    if (pair.size == 1) {
                        Spacer(modifier = Modifier.weight(1f))
                    }
                }
            }
        }
    }
}

@Composable
private fun ThemeSwatchCard(
    mode: AppThemeMode,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val cur = LocalObsidianPalette.current
    val preview = paletteFor(mode)

    Surface(
        modifier = modifier.clickable(onClick = onClick),
        shape = RoundedCornerShape(16.dp),
        color = cur.surface2,
        border = BorderStroke(
            width = if (selected) 1.6.dp else 1.dp,
            color = if (selected) cur.cyan else cur.hairline
        )
    ) {
        Column(
            modifier = Modifier.padding(10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            // Mini UI Canvas Preview Strip
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(preview.bg)
                    .border(0.75.dp, preview.hairlineStrong, RoundedCornerShape(10.dp))
                    .padding(horizontal = 8.dp, vertical = 6.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxSize(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Box(
                            modifier = Modifier
                                .width(52.dp)
                                .height(6.dp)
                                .clip(RoundedCornerShape(999.dp))
                                .background(preview.ink1.copy(alpha = 0.88f))
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Box(
                                modifier = Modifier
                                    .width(24.dp)
                                    .height(5.dp)
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(preview.cyan)
                            )
                            Box(
                                modifier = Modifier
                                    .width(18.dp)
                                    .height(5.dp)
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(preview.surface3)
                            )
                        }
                    }

                    // Mini Primary CTA Dot
                    Box(
                        modifier = Modifier
                            .size(18.dp)
                            .clip(CircleShape)
                            .background(preview.ctaBg)
                            .border(1.dp, preview.hairlineStrong, CircleShape)
                    )
                }
            }

            // Label & Swatch Dots
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = mode.label,
                        color = cur.ink1,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = mode.subtitle,
                        color = cur.ink3,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 10.sp,
                        maxLines = 1
                    )
                }
                if (selected) {
                    Icon(
                        imageVector = GrokIcons.CheckCircle,
                        contentDescription = "已选中",
                        tint = cur.cyan,
                        modifier = Modifier.size(17.dp)
                    )
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                        listOf(preview.bg, preview.cyan, preview.ctaBg).forEach { dotCol ->
                            Box(
                                modifier = Modifier
                                    .size(9.dp)
                                    .clip(CircleShape)
                                    .background(dotCol)
                                    .border(0.6.dp, cur.hairlineStrong, CircleShape)
                            )
                        }
                    }
                }
            }
        }
    }
}
