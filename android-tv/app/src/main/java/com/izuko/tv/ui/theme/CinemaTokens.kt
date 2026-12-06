package com.izuko.tv.ui.theme

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.R

object CinemaColors {
    val BgVoid = Color(0xFF090B10)
    val BgRail = Color(0xF2090B10)
    val BgSurface = Color(0xFF0E121B)
    val BgHeaderBar = Color(0xFF121723)
    val BgSurfaceOverlay95 = Color(0xF20E121B)
    val BgSurfaceOverlay90 = Color(0xE60E121B)
    val BgContainer = Color(0xFF151B28)
    val BgContainerHigh = Color(0xFF1E2536)
    val BgKeycapReturn = Color(0xFF1A202C)
    val BgModalScrim = Color(0xD905070C)

    val BorderShell = Color(0xFF1B2232)
    val BorderCard = Color(0xFF232B3E)
    val BorderFooter = Color(0xFF1F273A)
    val BorderKeycap = Color(0xFF2D3748)
    val BorderGlass = Color(0x1AFFFFFF)

    val AccentPrimary = Color(0xFF6C8CFF)
    val AccentFocus = Color(0xFF85A1FF)
    val BrandRose = Color(0xFFE11D48)
    val BrandRoseTo = Color(0xFFF43F5E)
    val StatusOnline = Color(0xFF34D399)
    val StatusOnlineTint = Color(0x1A34D399)
    val StatusWarn = Color(0xFFFBBF24)
    val StatusDanger = Color(0xFFF87171)
    val RatingAmber = Color(0xFFFFD166)

    val TextWhite = Color(0xFFFFFFFF)
    val TextSlate100 = Color(0xFFF8FAFC)
    val TextSlate200 = Color(0xFFE2E8F0)
    val TextSlate300 = Color(0xFFCBD5E1)
    val TextSlate400 = Color(0xFF94A3B8)
    val TextSlate500 = Color(0xFF64748B)
    val TextOnPrimary = Color(0xFF090B10)
}

val CjkFontFamily = FontFamily(
    Font(R.font.cjk, FontWeight.Normal),
    Font(R.font.cjk, FontWeight.Bold)
)

fun cinemaTextStyle(
    size: TextUnit = 16.sp,
    color: Color = CinemaColors.TextWhite,
    bold: Boolean = false
): TextStyle = TextStyle(
    fontFamily = CjkFontFamily,
    fontSize = size,
    fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal,
    color = color
)

/**
 * Scales the canonical 1920x1080 logical Cinema coordinate system identically to MAUI's ProjectorStagePage.
 */
@Composable
fun CinemaStageBox(
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit
) {
    BoxWithConstraints(
        modifier = modifier
            .fillMaxSize()
            .background(CinemaColors.BgVoid),
        contentAlignment = Alignment.Center
    ) {
        val density = LocalDensity.current
        val wPx = with(density) { maxWidth.toPx() }
        val hPx = with(density) { maxHeight.toPx() }
        val scale = minOf(wPx / 1920f, hPx / 1080f).coerceAtLeast(0.1f)
        CompositionLocalProvider(LocalDensity provides Density(density = scale, fontScale = 1f)) {
            Box(
                modifier = Modifier
                    .size(1920.dp, 1080.dp)
                    .background(CinemaColors.BgVoid)
                    .clipToBounds()
            ) {
                content()
            }
        }
    }
}
