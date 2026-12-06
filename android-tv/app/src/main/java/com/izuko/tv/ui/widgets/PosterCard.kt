package com.izuko.tv.ui.widgets

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Star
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.izuko.tv.model.AnimeItem
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle

@Composable
fun PosterCard(
    item: AnimeItem,
    isFocused: Boolean,
    subtitleOverride: String? = null,
    badgeOverride: String? = null,
    onClick: () -> Unit = {}
) {
    val scale = if (isFocused) 1.03f else 1f
    val borderStrokeColor = if (isFocused) CinemaColors.AccentPrimary else CinemaColors.BorderCard
    val borderStrokeWidth = if (isFocused) 2.5.dp else 1.dp
    val glowMod = if (isFocused) {
        Modifier.shadow(26.dp, RoundedCornerShape(16.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
    } else Modifier

    Column(
        modifier = Modifier
            .size(296.dp, 508.dp)
            .graphicsLayer {
                scaleX = scale
                scaleY = scale
            }
            .clickable(onClick = onClick)
    ) {
        Box(
            modifier = Modifier
                .size(296.dp, 444.dp)
                .then(glowMod)
                .clip(RoundedCornerShape(16.dp))
                .background(
                    Brush.verticalGradient(
                        listOf(item.posterAccentTop, CinemaColors.BgVoid)
                    )
                )
                .border(borderStrokeWidth, borderStrokeColor, RoundedCornerShape(16.dp))
        ) {
            // Stylized Fallback Emblem
            Column(
                modifier = Modifier
                    .align(Alignment.Center)
                    .padding(horizontal = 18.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Text(
                    text = item.kanjiBadge,
                    style = cinemaTextStyle(30.sp, Color(0x40FFFFFF), bold = true),
                    textAlign = TextAlign.Center,
                    maxLines = 1
                )
                Text(
                    text = badgeOverride ?: item.statusBadge,
                    style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300),
                    textAlign = TextAlign.Center,
                    maxLines = 1
                )
            }

            if (item.posterUrl.isNotBlank()) {
                AsyncImage(
                    model = item.posterUrl,
                    contentDescription = item.title,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            }

            // Bottom gradient scrim + Bottom-left tech pill
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .fillMaxWidth()
                    .height(190.dp)
                    .background(
                        Brush.verticalGradient(
                            listOf(Color(0x00090B10), Color(0xEC090B10))
                        )
                    )
            ) {
                val bottomTag = badgeOverride ?: if (item.isCachedOnDisk) "NVMe Direct" else "1080p HLS"
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 12.dp, bottom = 12.dp)
                        .clip(RoundedCornerShape(6.dp))
                        .background(CinemaColors.BgSurfaceOverlay90)
                        .border(
                            1.dp,
                            if (item.isCachedOnDisk) CinemaColors.StatusOnline.copy(alpha = 0.5f) else CinemaColors.BorderGlass,
                            RoundedCornerShape(6.dp)
                        )
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                ) {
                    Text(
                        text = bottomTag,
                        style = cinemaTextStyle(
                            11.sp,
                            if (item.isCachedOnDisk) CinemaColors.StatusOnline else CinemaColors.TextSlate300,
                            bold = true
                        )
                    )
                }
            }

            // Top-right glass rating pill
            if (item.score > 0.0 || item.scoreText.isNotBlank()) {
                val scoreDisplay = item.scoreText.ifBlank { String.format("%.1f", item.score) }
                Row(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(top = 12.dp, end = 12.dp)
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.BgSurfaceOverlay90)
                        .border(1.dp, CinemaColors.BorderGlass, RoundedCornerShape(999.dp))
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Star,
                        contentDescription = null,
                        tint = CinemaColors.RatingAmber,
                        modifier = Modifier.size(14.dp)
                    )
                    Text(
                        text = scoreDisplay,
                        style = cinemaTextStyle(13.sp, CinemaColors.TextWhite, bold = true)
                    )
                }
            }

            // Top-left FOCUSED badge
            if (isFocused) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopStart)
                        .padding(start = 12.dp, top = 12.dp)
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.AccentPrimary)
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                ) {
                    Text(
                        text = "FOCUSED",
                        style = cinemaTextStyle(11.sp, CinemaColors.TextOnPrimary, bold = true)
                    )
                }

                // Centered 56dp Play Circle
                Box(
                    modifier = Modifier
                        .align(Alignment.Center)
                        .size(56.dp)
                        .shadow(18.dp, CircleShape, ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                        .clip(CircleShape)
                        .background(CinemaColors.AccentPrimary)
                        .border(1.5.dp, CinemaColors.AccentFocus, CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.PlayArrow,
                        contentDescription = null,
                        tint = CinemaColors.TextOnPrimary,
                        modifier = Modifier.size(30.dp)
                    )
                }
            }
        }

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .height(64.dp)
                .padding(start = 4.dp, end = 4.dp, top = 10.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                text = item.title,
                style = cinemaTextStyle(18.sp, CinemaColors.TextWhite, bold = true),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = subtitleOverride ?: item.subtitle.ifBlank { "${item.year} · ${item.totalEpisodes} Eps" },
                style = cinemaTextStyle(14.sp, CinemaColors.TextSlate300),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}
