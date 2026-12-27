package com.grokbot.android.ui.icons

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathBuilder
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.unit.dp

/**
 * Unified Lucide / SF-Symbols-inspired geometric icon set for Grok Bot.
 * Every icon shares identical optical geometry:
 * - 24x24 viewport with balanced 2-3dp safe inset
 * - 1.75f uniform stroke width
 * - Round stroke caps & round joins
 */
object GrokIcons {

    private fun icon(
        name: String,
        block: ImageVector.Builder.() -> Unit
    ): ImageVector = ImageVector.Builder(
        name = "GrokIcons.$name",
        defaultWidth = 24.dp,
        defaultHeight = 24.dp,
        viewportWidth = 24f,
        viewportHeight = 24f
    ).apply(block).build()

    private fun ImageVector.Builder.stroke(
        strokeWidth: Float = 2.15f,
        block: PathBuilder.() -> Unit
    ) {
        path(
            fill = null,
            stroke = SolidColor(Color.Black),
            strokeLineWidth = strokeWidth,
            strokeLineCap = StrokeCap.Round,
            strokeLineJoin = StrokeJoin.Round,
            pathBuilder = block
        )
    }

    private fun ImageVector.Builder.softFill(
        alpha: Float = 0.22f,
        block: PathBuilder.() -> Unit
    ) {
        path(
            fill = SolidColor(Color.Black),
            fillAlpha = alpha,
            pathFillType = PathFillType.NonZero,
            pathBuilder = block
        )
    }

    private fun ImageVector.Builder.fillDot(cx: Float, cy: Float, r: Float = 1.15f) {
        path(
            fill = SolidColor(Color.Black),
            pathFillType = PathFillType.NonZero
        ) {
            moveTo(cx + r, cy)
            arcTo(r, r, 0f, true, true, cx - r, cy)
            arcTo(r, r, 0f, true, true, cx + r, cy)
            close()
        }
    }

    private fun PathBuilder.roundedRect(x: Float, y: Float, w: Float, h: Float, r: Float) {
        moveTo(x + r, y)
        lineTo(x + w - r, y)
        quadTo(x + w, y, x + w, y + r)
        lineTo(x + w, y + h - r)
        quadTo(x + w, y + h, x + w - r, y + h)
        lineTo(x + r, y + h)
        quadTo(x, y + h, x, y + h - r)
        lineTo(x, y + r)
        quadTo(x, y, x + r, y)
        close()
    }

    private fun PathBuilder.circlePath(cx: Float, cy: Float, r: Float) {
        moveTo(cx + r, cy)
        arcTo(r, r, 0f, true, true, cx - r, cy)
        arcTo(r, r, 0f, true, true, cx + r, cy)
        close()
    }

    // =========================================================================
    // 1. MESSAGE ACTION BAR (7 Icons — 1:1 matched to user reference style)
    // =========================================================================

    /** 1. Copy (overlapping rounded squares) */
    val Copy: ImageVector by lazy {
        icon("Copy") {
            stroke {
                roundedRect(9f, 9f, 11f, 11f, 2.2f)
            }
            stroke {
                moveTo(5.5f, 15f)
                lineTo(5f, 15f)
                quadTo(3.5f, 15f, 3.5f, 13.5f)
                lineTo(3.5f, 5f)
                quadTo(3.5f, 3.5f, 5f, 3.5f)
                lineTo(13.5f, 3.5f)
                quadTo(15f, 3.5f, 15f, 5f)
                lineTo(15f, 5.5f)
            }
        }
    }

    /** 2. Thumbs Up (clean Lucide thumbs-up) */
    val ThumbUp: ImageVector by lazy {
        icon("ThumbUp") {
            stroke {
                moveTo(7f, 10.5f)
                lineTo(7f, 20f)
            }
            stroke {
                moveTo(15f, 5.8f)
                lineTo(14f, 10f)
                lineTo(19.2f, 10f)
                quadTo(21.2f, 10f, 20.9f, 12f)
                lineTo(19.7f, 18.2f)
                quadTo(19.4f, 20f, 17.5f, 20f)
                lineTo(5.2f, 20f)
                quadTo(3.5f, 20f, 3.5f, 18.3f)
                lineTo(3.5f, 12.2f)
                quadTo(3.5f, 10.5f, 5.2f, 10.5f)
                lineTo(7.4f, 10.5f)
                lineTo(11.1f, 3.8f)
                quadTo(11.7f, 2.8f, 12.9f, 3.1f)
                quadTo(15.2f, 3.6f, 15f, 5.8f)
                close()
            }
        }
    }

    /** 3. Thumbs Down (clean Lucide thumbs-down) */
    val ThumbDown: ImageVector by lazy {
        icon("ThumbDown") {
            stroke {
                moveTo(17f, 13.5f)
                lineTo(17f, 4f)
            }
            stroke {
                moveTo(9f, 18.2f)
                lineTo(10f, 14f)
                lineTo(4.8f, 14f)
                quadTo(2.8f, 14f, 3.1f, 12f)
                lineTo(4.3f, 5.8f)
                quadTo(4.6f, 4f, 6.5f, 4f)
                lineTo(18.8f, 4f)
                quadTo(20.5f, 4f, 20.5f, 5.7f)
                lineTo(20.5f, 11.8f)
                quadTo(20.5f, 13.5f, 18.8f, 13.5f)
                lineTo(16.6f, 13.5f)
                lineTo(12.9f, 20.2f)
                quadTo(12.3f, 21.2f, 11.1f, 20.9f)
                quadTo(8.8f, 20.4f, 9f, 18.2f)
                close()
            }
        }
    }

    /** 4. Read Aloud / Speaker (clean Lucide volume-2) */
    val Volume: ImageVector by lazy {
        icon("Volume") {
            stroke {
                moveTo(11f, 5.5f)
                lineTo(6.5f, 9.2f)
                lineTo(3.8f, 9.2f)
                quadTo(3f, 9.2f, 3f, 10f)
                lineTo(3f, 14f)
                quadTo(3f, 14.8f, 3.8f, 14.8f)
                lineTo(6.5f, 14.8f)
                lineTo(11f, 18.5f)
                close()
            }
            stroke {
                moveTo(15.2f, 9.2f)
                quadTo(17.4f, 12f, 15.2f, 14.8f)
            }
            stroke {
                moveTo(18.2f, 6.8f)
                quadTo(21.8f, 12f, 18.2f, 17.2f)
            }
        }
    }

    /** 5. Branch / Fork (horizontal split right into upper & lower arrows — 1:1 with reference!) */
    val Branch: ImageVector by lazy {
        icon("Branch") {
            stroke {
                moveTo(3.5f, 12f)
                lineTo(9.5f, 12f)
                quadTo(11.5f, 12f, 13f, 10.2f)
                lineTo(18.5f, 6f)
            }
            stroke {
                moveTo(15.5f, 5.5f)
                lineTo(19f, 5.7f)
                lineTo(18.2f, 9.2f)
            }
            stroke {
                moveTo(11.2f, 12f)
                quadTo(12.6f, 12.2f, 13.8f, 13.8f)
                lineTo(18.5f, 18f)
            }
            stroke {
                moveTo(18.2f, 14.8f)
                lineTo(19f, 18.3f)
                lineTo(15.5f, 18.5f)
            }
        }
    }

    /** 6. Share / Forward Arrow (curved right arrow — 1:1 with reference!) */
    val ShareForward: ImageVector by lazy {
        icon("ShareForward") {
            stroke {
                moveTo(14.5f, 5.5f)
                lineTo(20.5f, 11f)
                lineTo(14.5f, 16.5f)
                lineTo(14.5f, 13.2f)
                quadTo(8.5f, 13.2f, 4.5f, 18.5f)
                quadTo(5.2f, 10.2f, 14.5f, 8.8f)
                close()
            }
        }
    }

    /** 7. More Horizontal Dots (...) */
    val More: ImageVector by lazy {
        icon("More") {
            fillDot(6f, 12f, 1.25f)
            fillDot(12f, 12f, 1.25f)
            fillDot(18f, 12f, 1.25f)
        }
    }

    // =========================================================================
    // 2. BOTTOM TABS & NAVIGATION
    // =========================================================================

    val Chat: ImageVector by lazy {
        icon("Chat") {
            stroke {
                moveTo(20.5f, 11.6f)
                arcTo(8.2f, 8.2f, 0f, true, true, 12.3f, 3.5f)
                arcTo(8.2f, 8.2f, 0f, false, true, 20.5f, 11.6f)
                close()
            }
            stroke {
                moveTo(6.8f, 17.6f)
                lineTo(4f, 20.2f)
                lineTo(5.1f, 16.2f)
            }
        }
    }

    val ChatActive: ImageVector by lazy {
        icon("ChatActive") {
            softFill {
                moveTo(20.5f, 11.6f)
                arcTo(8.2f, 8.2f, 0f, true, true, 12.3f, 3.5f)
                arcTo(8.2f, 8.2f, 0f, false, true, 20.5f, 11.6f)
                close()
            }
            stroke {
                moveTo(20.5f, 11.6f)
                arcTo(8.2f, 8.2f, 0f, true, true, 12.3f, 3.5f)
                arcTo(8.2f, 8.2f, 0f, false, true, 20.5f, 11.6f)
                close()
            }
            stroke {
                moveTo(6.8f, 17.6f)
                lineTo(4f, 20.2f)
                lineTo(5.1f, 16.2f)
            }
        }
    }

    val Pulse: ImageVector by lazy {
        icon("Pulse") {
            stroke {
                moveTo(2.8f, 12.5f)
                lineTo(6.8f, 12.5f)
                lineTo(9.4f, 5.5f)
                lineTo(14.2f, 18.5f)
                lineTo(16.8f, 12.5f)
                lineTo(21.2f, 12.5f)
            }
        }
    }

    val PulseActive: ImageVector by lazy {
        icon("PulseActive") {
            softFill {
                moveTo(6.8f, 12.5f)
                lineTo(9.4f, 5.5f)
                lineTo(14.2f, 18.5f)
                lineTo(16.8f, 12.5f)
                close()
            }
            stroke(2.3f) {
                moveTo(2.8f, 12.5f)
                lineTo(6.8f, 12.5f)
                lineTo(9.4f, 5.5f)
                lineTo(14.2f, 18.5f)
                lineTo(16.8f, 12.5f)
                lineTo(21.2f, 12.5f)
            }
        }
    }

    val Terminal: ImageVector by lazy {
        icon("Terminal") {
            stroke {
                roundedRect(3f, 4.5f, 18f, 15f, 3f)
            }
            stroke {
                moveTo(7.5f, 9.5f)
                lineTo(10.5f, 12f)
                lineTo(7.5f, 14.5f)
            }
            stroke {
                moveTo(12.5f, 14.5f)
                lineTo(16.5f, 14.5f)
            }
        }
    }

    val TerminalActive: ImageVector by lazy {
        icon("TerminalActive") {
            softFill {
                roundedRect(3f, 4.5f, 18f, 15f, 3f)
            }
            stroke {
                roundedRect(3f, 4.5f, 18f, 15f, 3f)
            }
            stroke {
                moveTo(7.5f, 9.5f)
                lineTo(10.5f, 12f)
                lineTo(7.5f, 14.5f)
            }
            stroke {
                moveTo(12.5f, 14.5f)
                lineTo(16.5f, 14.5f)
            }
        }
    }

    val Sparkles: ImageVector by lazy {
        icon("Sparkles") {
            stroke {
                moveTo(12f, 3f)
                quadTo(12.4f, 11.2f, 21f, 12f)
                quadTo(12.4f, 12.8f, 12f, 21f)
                quadTo(11.6f, 12.8f, 3f, 12f)
                quadTo(11.6f, 11.2f, 12f, 3f)
                close()
            }
        }
    }

    val SparklesActive: ImageVector by lazy {
        icon("SparklesActive") {
            softFill {
                moveTo(12f, 3f)
                quadTo(12.4f, 11.2f, 21f, 12f)
                quadTo(12.4f, 12.8f, 12f, 21f)
                quadTo(11.6f, 12.8f, 3f, 12f)
                quadTo(11.6f, 11.2f, 12f, 3f)
                close()
            }
            stroke {
                moveTo(12f, 3f)
                quadTo(12.4f, 11.2f, 21f, 12f)
                quadTo(12.4f, 12.8f, 12f, 21f)
                quadTo(11.6f, 12.8f, 3f, 12f)
                quadTo(11.6f, 11.2f, 12f, 3f)
                close()
            }
        }
    }

    val Sliders: ImageVector by lazy {
        icon("Sliders") {
            stroke {
                moveTo(4f, 7f)
                lineTo(9f, 7f)
                moveTo(14f, 7f)
                lineTo(20f, 7f)
                moveTo(4f, 17f)
                lineTo(10f, 17f)
                moveTo(15f, 17f)
                lineTo(20f, 17f)
            }
            stroke {
                circlePath(11.5f, 7f, 2.2f)
                circlePath(12.5f, 17f, 2.2f)
            }
        }
    }

    val SlidersActive: ImageVector by lazy {
        icon("SlidersActive") {
            softFill(0.32f) {
                circlePath(11.5f, 7f, 2.2f)
                circlePath(12.5f, 17f, 2.2f)
            }
            stroke {
                moveTo(4f, 7f)
                lineTo(9f, 7f)
                moveTo(14f, 7f)
                lineTo(20f, 7f)
                moveTo(4f, 17f)
                lineTo(10f, 17f)
                moveTo(15f, 17f)
                lineTo(20f, 17f)
            }
            stroke {
                circlePath(11.5f, 7f, 2.2f)
                circlePath(12.5f, 17f, 2.2f)
            }
        }
    }

    val ArrowLeft: ImageVector by lazy {
        icon("ArrowLeft") {
            stroke {
                moveTo(19f, 12f)
                lineTo(5.5f, 12f)
                moveTo(11.5f, 6f)
                lineTo(5.5f, 12f)
                lineTo(11.5f, 18f)
            }
        }
    }

    val ArrowUp: ImageVector by lazy {
        icon("ArrowUp") {
            stroke(2.0f) {
                moveTo(12f, 19f)
                lineTo(12f, 5.5f)
                moveTo(6.2f, 11.2f)
                lineTo(12f, 5.4f)
                lineTo(17.8f, 11.2f)
            }
        }
    }

    val ChevronRight: ImageVector by lazy {
        icon("ChevronRight") {
            stroke {
                moveTo(9.5f, 6.5f)
                lineTo(15f, 12f)
                lineTo(9.5f, 17.5f)
            }
        }
    }

    val ChevronDown: ImageVector by lazy {
        icon("ChevronDown") {
            stroke {
                moveTo(6.5f, 9.5f)
                lineTo(12f, 15f)
                lineTo(17.5f, 9.5f)
            }
        }
    }

    val ChevronUp: ImageVector by lazy {
        icon("ChevronUp") {
            stroke {
                moveTo(6.5f, 14.5f)
                lineTo(12f, 9f)
                lineTo(17.5f, 14.5f)
            }
        }
    }

    val Menu: ImageVector by lazy {
        icon("Menu") {
            stroke {
                moveTo(4f, 7f)
                lineTo(20f, 7f)
                moveTo(4f, 12f)
                lineTo(15.5f, 12f)
                moveTo(4f, 17f)
                lineTo(18f, 17f)
            }
        }
    }

    // =========================================================================
    // 3. CHAT, HUB & COMPOSER ICONS
    // =========================================================================

    val Compose: ImageVector by lazy {
        icon("Compose") {
            stroke {
                moveTo(11.5f, 4.5f)
                lineTo(6.5f, 4.5f)
                quadTo(4f, 4.5f, 4f, 7f)
                lineTo(4f, 17.5f)
                quadTo(4f, 20f, 6.5f, 20f)
                lineTo(17f, 20f)
                quadTo(19.5f, 20f, 19.5f, 17.5f)
                lineTo(19.5f, 12.5f)
            }
            stroke {
                moveTo(18.2f, 3.8f)
                quadTo(19.5f, 2.5f, 20.8f, 3.8f)
                quadTo(22.1f, 5.1f, 20.8f, 6.4f)
                lineTo(12.2f, 15f)
                lineTo(8.5f, 15.8f)
                lineTo(9.3f, 12.1f)
                close()
            }
        }
    }

    val Ghost: ImageVector by lazy {
        icon("Ghost") {
            stroke {
                moveTo(5f, 10.5f)
                arcTo(7f, 7f, 0f, false, true, 19f, 10.5f)
                lineTo(19f, 19.8f)
                lineTo(16.6f, 17.8f)
                lineTo(14.3f, 19.8f)
                lineTo(12f, 17.8f)
                lineTo(9.7f, 19.8f)
                lineTo(7.4f, 17.8f)
                lineTo(5f, 19.8f)
                close()
            }
            fillDot(9.5f, 10.5f, 1.05f)
            fillDot(14.5f, 10.5f, 1.05f)
        }
    }

    val Waveform: ImageVector by lazy {
        icon("Waveform") {
            stroke(2.0f) {
                moveTo(4.5f, 10f)
                lineTo(4.5f, 14f)
                moveTo(8.25f, 7f)
                lineTo(8.25f, 17f)
                moveTo(12f, 4.5f)
                lineTo(12f, 19.5f)
                moveTo(15.75f, 7.5f)
                lineTo(15.75f, 16.5f)
                moveTo(19.5f, 10f)
                lineTo(19.5f, 14f)
            }
        }
    }

    val Search: ImageVector by lazy {
        icon("Search") {
            stroke {
                circlePath(11f, 11f, 6.8f)
                moveTo(19.8f, 19.8f)
                lineTo(16.2f, 16.2f)
            }
        }
    }

    val Plus: ImageVector by lazy {
        icon("Plus") {
            stroke {
                moveTo(12f, 5.2f)
                lineTo(12f, 18.8f)
                moveTo(5.2f, 12f)
                lineTo(18.8f, 12f)
            }
        }
    }

    val Close: ImageVector by lazy {
        icon("Close") {
            stroke {
                moveTo(6.5f, 6.5f)
                lineTo(17.5f, 17.5f)
                moveTo(17.5f, 6.5f)
                lineTo(6.5f, 17.5f)
            }
        }
    }

    val Check: ImageVector by lazy {
        icon("Check") {
            stroke(2.0f) {
                moveTo(5f, 12.5f)
                lineTo(9.6f, 17f)
                lineTo(19f, 7.2f)
            }
        }
    }

    val CheckCircle: ImageVector by lazy {
        icon("CheckCircle") {
            stroke {
                circlePath(12f, 12f, 8.8f)
                moveTo(8.4f, 12.2f)
                lineTo(10.8f, 14.6f)
                lineTo(15.8f, 9.6f)
            }
        }
    }

    val Folder: ImageVector by lazy {
        icon("Folder") {
            stroke {
                moveTo(3.5f, 7.5f)
                quadTo(3.5f, 5.2f, 5.8f, 5.2f)
                lineTo(9.6f, 5.2f)
                lineTo(11.6f, 7.6f)
                lineTo(18.2f, 7.6f)
                quadTo(20.5f, 7.6f, 20.5f, 9.9f)
                lineTo(20.5f, 17.2f)
                quadTo(20.5f, 19.5f, 18.2f, 19.5f)
                lineTo(5.8f, 19.5f)
                quadTo(3.5f, 19.5f, 3.5f, 17.2f)
                close()
            }
        }
    }

    val Pin: ImageVector by lazy {
        icon("Pin") {
            stroke {
                moveTo(14.5f, 4.2f)
                lineTo(19.8f, 9.5f)
                lineTo(17.5f, 11.8f)
                lineTo(15.5f, 11.2f)
                lineTo(11.8f, 14.9f)
                lineTo(12.2f, 17.4f)
                lineTo(10.5f, 19.1f)
                lineTo(7.4f, 16f)
                lineTo(4.2f, 19.8f)
                lineTo(8f, 16.6f)
                lineTo(4.9f, 13.5f)
                lineTo(6.6f, 11.8f)
                lineTo(9.1f, 12.2f)
                lineTo(12.8f, 8.5f)
                lineTo(12.2f, 6.5f)
                close()
            }
        }
    }

    val Code: ImageVector by lazy {
        icon("Code") {
            stroke {
                moveTo(8.5f, 7.5f)
                lineTo(4f, 12f)
                lineTo(8.5f, 16.5f)
                moveTo(15.5f, 7.5f)
                lineTo(20f, 12f)
                lineTo(15.5f, 16.5f)
                moveTo(13.5f, 5.5f)
                lineTo(10.5f, 18.5f)
            }
        }
    }

    val Expand: ImageVector by lazy {
        icon("Expand") {
            stroke {
                moveTo(15f, 4.5f)
                lineTo(19.5f, 4.5f)
                lineTo(19.5f, 9f)
                moveTo(9f, 19.5f)
                lineTo(4.5f, 19.5f)
                lineTo(4.5f, 15f)
                moveTo(19.5f, 4.5f)
                lineTo(14f, 10f)
                moveTo(4.5f, 19.5f)
                lineTo(10f, 14f)
            }
        }
    }

    val Laptop: ImageVector by lazy {
        icon("Laptop") {
            stroke {
                roundedRect(4.5f, 5.5f, 15f, 10.5f, 2f)
            }
            stroke {
                moveTo(2.5f, 18.5f)
                lineTo(21.5f, 18.5f)
            }
        }
    }

    val Globe: ImageVector by lazy {
        icon("Globe") {
            stroke {
                circlePath(12f, 12f, 8.8f)
                moveTo(3.5f, 12f)
                lineTo(20.5f, 12f)
                moveTo(12f, 3.2f)
                quadTo(16.2f, 12f, 12f, 20.8f)
                moveTo(12f, 3.2f)
                quadTo(7.8f, 12f, 12f, 20.8f)
            }
        }
    }

    val Stop: ImageVector by lazy {
        icon("Stop") {
            path(fill = SolidColor(Color.Black)) {
                roundedRect(6.5f, 6.5f, 11f, 11f, 2.5f)
            }
        }
    }

    // =========================================================================
    // 4. SETTINGS, NODES, SECURITY & MEDIA ICONS
    // =========================================================================

    val Palette: ImageVector by lazy {
        icon("Palette") {
            stroke {
                moveTo(12f, 3.2f)
                arcTo(8.8f, 8.8f, 0f, true, false, 12f, 20.8f)
                lineTo(13.2f, 20.8f)
                quadTo(15.4f, 20.8f, 15.2f, 18.8f)
                quadTo(15f, 17f, 16.8f, 16.5f)
                lineTo(18.5f, 16.2f)
                quadTo(20.8f, 15.8f, 20.8f, 12f)
                arcTo(8.8f, 8.8f, 0f, false, false, 12f, 3.2f)
                close()
            }
            fillDot(7.8f, 11.8f, 1.05f)
            fillDot(10.2f, 8.0f, 1.05f)
            fillDot(14.5f, 8.0f, 1.05f)
        }
    }

    val Cpu: ImageVector by lazy {
        icon("Cpu") {
            stroke {
                roundedRect(6f, 6f, 12f, 12f, 2.2f)
                roundedRect(9.5f, 9.5f, 5f, 5f, 1f)
            }
            stroke {
                moveTo(9f, 3.2f); lineTo(9f, 6f)
                moveTo(15f, 3.2f); lineTo(15f, 6f)
                moveTo(9f, 18f); lineTo(9f, 20.8f)
                moveTo(15f, 18f); lineTo(15f, 20.8f)
                moveTo(3.2f, 9f); lineTo(6f, 9f)
                moveTo(3.2f, 15f); lineTo(6f, 15f)
                moveTo(18f, 9f); lineTo(20.8f, 9f)
                moveTo(18f, 15f); lineTo(20.8f, 15f)
            }
        }
    }

    val Router: ImageVector by lazy {
        icon("Router") {
            stroke {
                roundedRect(3.5f, 13.5f, 17f, 6.2f, 2f)
            }
            stroke {
                moveTo(16.5f, 13.5f)
                lineTo(16.5f, 8.5f)
                moveTo(13.2f, 6.5f)
                quadTo(16.5f, 3.8f, 19.8f, 6.5f)
            }
            fillDot(7.5f, 16.6f, 0.95f)
            fillDot(11f, 16.6f, 0.95f)
        }
    }

    val QuotaRing: ImageVector by lazy {
        icon("QuotaRing") {
            stroke {
                moveTo(20.8f, 12f)
                arcTo(8.8f, 8.8f, 0f, true, true, 12f, 3.2f)
                lineTo(12f, 12f)
                close()
            }
            stroke {
                moveTo(15f, 4.2f)
                arcTo(8.6f, 8.6f, 0f, false, true, 19.8f, 9f)
                lineTo(15f, 9f)
                close()
            }
        }
    }

    val Brain: ImageVector by lazy {
        icon("Brain") {
            stroke {
                moveTo(12f, 5.2f)
                lineTo(12f, 18.8f)
                moveTo(12f, 6.5f)
                quadTo(7.2f, 4.5f, 6.2f, 8.5f)
                quadTo(3.8f, 10.5f, 5.5f, 14f)
                quadTo(5.2f, 18.2f, 9.5f, 18.5f)
                quadTo(11.2f, 18.6f, 12f, 17.5f)
                moveTo(12f, 6.5f)
                quadTo(16.8f, 4.5f, 17.8f, 8.5f)
                quadTo(20.2f, 10.5f, 18.5f, 14f)
                quadTo(18.8f, 18.2f, 14.5f, 18.5f)
                quadTo(12.8f, 18.6f, 12f, 17.5f)
            }
        }
    }

    val ShieldCheck: ImageVector by lazy {
        icon("ShieldCheck") {
            stroke {
                moveTo(12f, 3.2f)
                lineTo(19.2f, 6.2f)
                lineTo(19.2f, 11.6f)
                quadTo(19.2f, 17.2f, 12f, 20.8f)
                quadTo(4.8f, 17.2f, 4.8f, 11.6f)
                lineTo(4.8f, 6.2f)
                close()
            }
            stroke {
                moveTo(9f, 12.2f)
                lineTo(11f, 14.2f)
                lineTo(15.2f, 9.8f)
            }
        }
    }

    val Shield: ImageVector by lazy {
        icon("Shield") {
            stroke {
                moveTo(12f, 3.2f)
                lineTo(19.2f, 6.2f)
                lineTo(19.2f, 11.6f)
                quadTo(19.2f, 17.2f, 12f, 20.8f)
                quadTo(4.8f, 17.2f, 4.8f, 11.6f)
                lineTo(4.8f, 6.2f)
                close()
            }
        }
    }

    val Info: ImageVector by lazy {
        icon("Info") {
            stroke {
                circlePath(12f, 12f, 8.8f)
                moveTo(12f, 11.2f)
                lineTo(12f, 16.2f)
            }
            fillDot(12f, 8.2f, 1.0f)
        }
    }

    val Trash: ImageVector by lazy {
        icon("Trash") {
            stroke {
                moveTo(4.5f, 6.8f)
                lineTo(19.5f, 6.8f)
                moveTo(9.2f, 6.8f)
                lineTo(9.8f, 4.2f)
                lineTo(14.2f, 4.2f)
                lineTo(14.8f, 6.8f)
                moveTo(6.8f, 6.8f)
                lineTo(7.8f, 18.8f)
                quadTo(8f, 20.2f, 9.4f, 20.2f)
                lineTo(14.6f, 20.2f)
                quadTo(16f, 20.2f, 16.2f, 18.8f)
                lineTo(17.2f, 6.8f)
            }
        }
    }

    val Bell: ImageVector by lazy {
        icon("Bell") {
            stroke {
                moveTo(17.8f, 15.2f)
                lineTo(17.8f, 10.5f)
                arcTo(5.8f, 5.8f, 0f, false, false, 6.2f, 10.5f)
                lineTo(6.2f, 15.2f)
                lineTo(4.2f, 17.5f)
                lineTo(19.8f, 17.5f)
                close()
            }
            stroke {
                moveTo(10f, 20f)
                quadTo(12f, 21.6f, 14f, 20f)
            }
        }
    }

    val Refresh: ImageVector by lazy {
        icon("Refresh") {
            stroke {
                moveTo(19.2f, 11.5f)
                arcTo(7.2f, 7.2f, 0f, true, true, 16.8f, 6.2f)
                lineTo(19.2f, 8.2f)
                moveTo(19.2f, 4.2f)
                lineTo(19.2f, 8.2f)
                lineTo(15.2f, 8.2f)
            }
        }
    }

    val Mic: ImageVector by lazy {
        icon("Mic") {
            stroke {
                roundedRect(9f, 3.5f, 6f, 10.5f, 3f)
            }
            stroke {
                moveTo(5.8f, 11.5f)
                arcTo(6.2f, 6.2f, 0f, false, false, 18.2f, 11.5f)
                moveTo(12f, 17.7f)
                lineTo(12f, 20.8f)
            }
        }
    }

    val MicOff: ImageVector by lazy {
        icon("MicOff") {
            stroke {
                roundedRect(9f, 3.5f, 6f, 10.5f, 3f)
            }
            stroke {
                moveTo(5.8f, 11.5f)
                arcTo(6.2f, 6.2f, 0f, false, false, 18.2f, 11.5f)
                moveTo(12f, 17.7f)
                lineTo(12f, 20.8f)
                moveTo(4f, 4f)
                lineTo(20f, 20f)
            }
        }
    }

    val Video: ImageVector by lazy {
        icon("Video") {
            stroke {
                roundedRect(3.2f, 6.5f, 13f, 11f, 2.5f)
            }
            stroke {
                moveTo(16.2f, 10.2f)
                lineTo(20.8f, 7.8f)
                lineTo(20.8f, 16.2f)
                lineTo(16.2f, 13.8f)
            }
        }
    }

    val VideoOff: ImageVector by lazy {
        icon("VideoOff") {
            stroke {
                roundedRect(3.2f, 6.5f, 13f, 11f, 2.5f)
            }
            stroke {
                moveTo(16.2f, 10.2f)
                lineTo(20.8f, 7.8f)
                lineTo(20.8f, 16.2f)
                lineTo(16.2f, 13.8f)
                moveTo(3.5f, 4f)
                lineTo(20.5f, 20f)
            }
        }
    }

    val Grid: ImageVector by lazy {
        icon("Grid") {
            stroke {
                roundedRect(4f, 4f, 6.5f, 6.5f, 1.5f)
                roundedRect(13.5f, 4f, 6.5f, 6.5f, 1.5f)
                roundedRect(4f, 13.5f, 6.5f, 6.5f, 1.5f)
                roundedRect(13.5f, 13.5f, 6.5f, 6.5f, 1.5f)
            }
        }
    }
}
