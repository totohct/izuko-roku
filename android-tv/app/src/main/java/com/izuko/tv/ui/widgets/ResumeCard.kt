package com.izuko.tv.ui.widgets

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.izuko.tv.model.ResumeEpisodeItem
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle

@Composable
fun ResumeCard(
    item: ResumeEpisodeItem,
    isFocused: Boolean,
    onClick: () -> Unit = {}
) {
    val scale = if (isFocused) 1.03f else 1f
    val borderStrokeColor = if (isFocused) CinemaColors.AccentPrimary else CinemaColors.BorderCard
    val borderStrokeWidth = if (isFocused) 2.5.dp else 1.dp
    val glowMod = if (isFocused) {
        Modifier.shadow(22.dp, RoundedCornerShape(16.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
    } else Modifier

    Box(
        modifier = Modifier
            .size(375.dp, 220.dp)
            .graphicsLayer {
                scaleX = scale
                scaleY = scale
            }
            .then(glowMod)
            .clip(RoundedCornerShape(16.dp))
            .background(
                Brush.linearGradient(
                    listOf(item.anime.posterAccentTop, CinemaColors.BgVoid)
                )
            )
            .border(borderStrokeWidth, borderStrokeColor, RoundedCornerShape(16.dp))
            .clickable(onClick = onClick)
    ) {
        val img = item.thumbUrl.ifBlank { item.anime.posterUrl }
        if (img.isNotBlank()) {
            AsyncImage(
                model = img,
                contentDescription = item.anime.title,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        }

        Box(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .height(130.dp)
                .background(Brush.verticalGradient(listOf(Color(0x00090B10), Color(0xF2090B10))))
        )

        // Top-left EP + Source pill
        Box(
            modifier = Modifier
                .align(Alignment.TopStart)
                .padding(start = 14.dp, top = 14.dp)
                .clip(RoundedCornerShape(999.dp))
                .background(CinemaColors.BgSurfaceOverlay90)
                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                .padding(horizontal = 10.dp, vertical = 4.dp)
        ) {
            Text(
                text = "EP ${item.episodeNumber} · ${item.sourceTag}",
                style = cinemaTextStyle(12.sp, CinemaColors.AccentPrimary),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }

        // Top-right remaining time pill
        Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(top = 14.dp, end = 14.dp)
                .clip(RoundedCornerShape(999.dp))
                .background(CinemaColors.BgSurfaceOverlay90)
                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                .padding(horizontal = 10.dp, vertical = 4.dp)
        ) {
            Text(
                text = item.remainingText,
                style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300),
                maxLines = 1
            )
        }

        // Center Play Circle
        Box(
            modifier = Modifier
                .align(Alignment.Center)
                .padding(bottom = 18.dp)
                .size(48.dp)
                .clip(CircleShape)
                .background(if (isFocused) CinemaColors.AccentPrimary else Color(0xCC151B28))
                .border(1.5.dp, if (isFocused) CinemaColors.AccentFocus else CinemaColors.AccentPrimary, CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                imageVector = Icons.Rounded.PlayArrow,
                contentDescription = null,
                tint = if (isFocused) CinemaColors.TextOnPrimary else CinemaColors.AccentPrimary,
                modifier = Modifier.size(22.dp)
            )
        }

        Column(
            modifier = Modifier
                .align(Alignment.BottomStart)
                .fillMaxWidth()
                .padding(start = 14.dp, end = 14.dp, bottom = 14.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Text(
                text = item.anime.title,
                style = cinemaTextStyle(16.sp, CinemaColors.TextWhite, bold = true),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = item.episodeTitle,
                style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Box(
                modifier = Modifier
                    .width(345.dp)
                    .height(6.dp)
                    .clip(RoundedCornerShape(3.dp))
                    .background(CinemaColors.BgContainerHigh)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxHeight()
                        .width((345f * item.progressRatio).dp.coerceAtLeast(12.dp))
                        .clip(RoundedCornerShape(3.dp))
                        .background(CinemaColors.AccentPrimary)
                )
            }
        }
    }
}
