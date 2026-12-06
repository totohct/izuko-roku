package com.izuko.tv.ui.widgets

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.unit.dp
import com.izuko.tv.model.DanmakuComment
import kotlin.math.abs

@Composable
fun DanmakuOverlay(
    comments: List<DanmakuComment>,
    currentPositionSec: Float,
    enabled: Boolean,
    opacityPct: Int,
    modifier: Modifier = Modifier
) {
    if (!enabled || comments.isEmpty()) return

    val alphaInt = ((opacityPct.coerceIn(15, 100) / 100f) * 255f).toInt()
    val windowSec = 9.0f
    val visibleComments = remember(comments, (currentPositionSec * 5).toInt()) {
        comments.filter { it.timeSec in (currentPositionSec - windowSec)..(currentPositionSec + 0.3f) }.take(42)
    }

    val textPaint = remember {
        android.graphics.Paint().apply {
            isAntiAlias = true
            textSize = 30f
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            setShadowLayer(4f, 1.5f, 1.5f, android.graphics.Color.BLACK)
        }
    }

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(340.dp)
    ) {
        if (visibleComments.isEmpty()) return@Canvas
        val canvasWidth = size.width
        drawIntoCanvas { canvas ->
            visibleComments.forEach { c ->
                val elapsed = currentPositionSec - c.timeSec
                val progress = (elapsed / windowSec).coerceIn(0f, 1f)
                val x = canvasWidth * (1f - progress * 1.25f)
                val lane = abs(c.text.hashCode() + c.timeSec.toInt()) % 8
                val y = 38f + lane * 38f
                textPaint.color = (alphaInt shl 24) or (c.colorInt and 0x00FFFFFF)
                canvas.nativeCanvas.drawText(c.text, x, y, textPaint)
            }
        }
    }
}
