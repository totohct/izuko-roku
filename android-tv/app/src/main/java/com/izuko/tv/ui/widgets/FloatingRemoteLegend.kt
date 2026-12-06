package com.izuko.tv.ui.widgets

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle

@Composable
fun FloatingRemoteLegend(
    backText: String = "Return",
    okText: String = "Select",
    lrText: String = "Browse",
    udText: String? = "Rows",
    modifier: Modifier = Modifier
) {
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(999.dp))
            .background(Color(0xF20E121B))
            .border(1.dp, CinemaColors.BorderFooter, RoundedCornerShape(999.dp))
            .padding(horizontal = 28.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(CinemaColors.BgKeycapReturn)
                    .border(1.dp, CinemaColors.BorderKeycap, RoundedCornerShape(999.dp))
                    .padding(horizontal = 10.dp, vertical = 4.dp)
            ) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                    contentDescription = null,
                    tint = CinemaColors.TextSlate200,
                    modifier = Modifier.size(15.dp)
                )
            }
            Text(backText, style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200))
        }

        Text("|", style = cinemaTextStyle(14.sp, Color(0xFF475569)))

        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(4.dp))
                    .background(CinemaColors.AccentPrimary)
                    .padding(horizontal = 10.dp, vertical = 3.dp)
            ) {
                Text("OK", style = cinemaTextStyle(12.sp, CinemaColors.TextOnPrimary, bold = true))
            }
            Text(okText, style = cinemaTextStyle(13.sp, CinemaColors.TextSlate100, bold = true))
        }

        Text("|", style = cinemaTextStyle(14.sp, Color(0xFF475569)))

        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(4.dp))
                    .background(CinemaColors.BgContainer)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(4.dp))
                    .padding(horizontal = 8.dp, vertical = 3.dp)
            ) {
                Text("◀ ▶", style = cinemaTextStyle(11.sp, CinemaColors.TextSlate200))
            }
            Text(lrText, style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200))
        }

        if (!udText.isNullOrBlank()) {
            Text("|", style = cinemaTextStyle(14.sp, Color(0xFF475569)))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(4.dp))
                        .background(CinemaColors.BgContainer)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(4.dp))
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                ) {
                    Text("▲ / ▼", style = cinemaTextStyle(11.sp, CinemaColors.TextSlate200))
                }
                Text(udText, style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200))
            }
        }
    }
}
