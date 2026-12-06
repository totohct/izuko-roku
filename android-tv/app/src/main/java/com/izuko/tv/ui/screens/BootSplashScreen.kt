package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend

class BootSplashController(private val vm: MainViewModel) {
    var cardIdx by mutableStateOf(0)

    fun handleKey(key: RemoteKey): Boolean {
        when (key) {
            RemoteKey.Left -> if (cardIdx > 0) cardIdx--
            RemoteKey.Right -> if (cardIdx < 3) cardIdx++
            RemoteKey.Back -> vm.dismissBootSplash()
            RemoteKey.Ok -> when (cardIdx) {
                0, 1 -> openPairingModal()
                else -> vm.dismissBootSplash()
            }
            else -> {}
        }
        return true
    }

    fun openPairingModal() {
        vm.modalState.open(
            "Companion PC & Mobile Pairing",
            "Target: Android TV 10-Foot Projector UI\nPC Companion URL: ${vm.config.pcUrl.ifBlank { "(Auto-discovering LAN)" }}\nPhone URL: ${vm.config.phoneUrl.ifBlank { "(Standby)" }}",
            listOf("Auto-Discover LAN", "Enter Explore Now", "Close"),
            defaultIdx = 1
        ) { pick ->
            if (pick == 0) vm.testLanPing()
            else if (pick == 1) vm.dismissBootSplash()
        }
    }
}

@Composable
fun BootSplashScreen(vm: MainViewModel, ctrl: BootSplashController) {
    val h = vm.health
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(CinemaColors.BgVoid)
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(260.dp)
                .background(Brush.verticalGradient(listOf(Color(0x336C8CFF), Color(0x00090B10))))
        )
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 76.dp)
                .height(1.dp)
                .background(Color(0xAA1B2232))
        )

        // Top Telemetry Pills
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 48.dp, vertical = 24.dp),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(CinemaColors.BgSurfaceOverlay90)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Box(Modifier.size(10.dp).clip(CircleShape).background(CinemaColors.StatusOnline))
                Text(
                    "Android TV Cinema Engine · Native Compose + Media3",
                    style = cinemaTextStyle(13.sp, CinemaColors.TextSlate300)
                )
            }

            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(CinemaColors.BgSurfaceOverlay90)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Icon(Icons.Rounded.WifiTethering, null, tint = CinemaColors.StatusOnline, modifier = Modifier.size(16.dp))
                Text("HCT TV · LAN Auto-Discovery", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate300))
            }
        }

        // Center Stack
        Column(
            modifier = Modifier
                .align(Alignment.Center)
                .offset(y = (-20).dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(24.dp)
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Box(
                    modifier = Modifier
                        .size(76.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(Brush.linearGradient(listOf(CinemaColors.BrandRose, CinemaColors.BrandRoseTo))),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Tv, null, tint = Color.White, modifier = Modifier.size(42.dp))
                }
                Text("HCT TV", style = cinemaTextStyle(42.sp, CinemaColors.TextWhite, bold = true))
                Text("CINEMA OS · 影院系統啟動中", style = cinemaTextStyle(16.sp, CinemaColors.AccentPrimary))
                Row(
                    modifier = Modifier
                        .padding(top = 8.dp)
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.BgContainer)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .padding(horizontal = 24.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Box(Modifier.size(10.dp).clip(CircleShape).background(CinemaColors.AccentPrimary))
                    Text("10-Foot Cinema Theater & Companion Telemetry Ready", style = cinemaTextStyle(15.sp, CinemaColors.TextSlate200))
                }
            }

            // 4 Telemetry Cards (4 x 372 + 3 x 24 = 1560)
            val cards = listOf(
                Triple("PC Companion", if (h.pcOnline) "${h.pcName} · Online" else "Standalone Ready", if (h.pcOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn),
                Triple("Mobile Peer", if (h.phoneOnline) "Phone Connected" else "Standby Mode", if (h.phoneOnline) CinemaColors.StatusOnline else CinemaColors.TextSlate400),
                Triple("Catalog & Sources", vm.bootCatalogDetail, CinemaColors.AccentPrimary),
                Triple("Continue to Explore", "Press OK to Enter Cinema UI", CinemaColors.StatusOnline)
            )
            val icons: List<ImageVector> = listOf(Icons.Rounded.Computer, Icons.Rounded.Smartphone, Icons.Rounded.MovieFilter, Icons.Rounded.PlayArrow)

            Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
                cards.forEachIndexed { idx, (title, sub, dotColor) ->
                    val focused = idx == ctrl.cardIdx
                    Column(
                        modifier = Modifier
                            .size(372.dp, 190.dp)
                            .graphicsLayer {
                                val s = if (focused) 1.03f else 1f
                                scaleX = s
                                scaleY = s
                            }
                            .then(
                                if (focused) Modifier.shadow(24.dp, RoundedCornerShape(18.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                                else Modifier
                            )
                            .clip(RoundedCornerShape(18.dp))
                            .background(if (focused) Color(0xFF1A2338) else CinemaColors.BgContainer)
                            .border(if (focused) 2.5.dp else 1.dp, if (focused) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(18.dp))
                            .clickable {
                                ctrl.cardIdx = idx
                                ctrl.handleKey(RemoteKey.Ok)
                            }
                            .padding(22.dp),
                        verticalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Box(
                                modifier = Modifier
                                    .size(38.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (focused) CinemaColors.AccentPrimary else CinemaColors.BgSurface),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(icons[idx], null, tint = if (focused) CinemaColors.TextOnPrimary else dotColor, modifier = Modifier.size(20.dp))
                            }
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(CinemaColors.BgSurface)
                                    .padding(horizontal = 10.dp, vertical = 4.dp)
                            ) {
                                Text(
                                    if (focused) "FOCUSED" else "CARD ${idx + 1}",
                                    style = cinemaTextStyle(11.sp, if (focused) CinemaColors.AccentPrimary else CinemaColors.TextSlate400, bold = focused)
                                )
                            }
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(title, style = cinemaTextStyle(19.sp, CinemaColors.TextWhite, bold = true))
                            Text(sub, style = cinemaTextStyle(13.sp, dotColor))
                        }
                    }
                }
            }

            // Progress Track
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(
                    modifier = Modifier
                        .size(920.dp, 8.dp)
                        .clip(RoundedCornerShape(4.dp))
                        .background(CinemaColors.BgContainer)
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxHeight()
                            .width((920f * vm.bootProgress).dp)
                            .clip(RoundedCornerShape(4.dp))
                            .background(CinemaColors.AccentPrimary)
                    )
                }
                Text(
                    "Press OK on Card 4 (or Back) to enter Explore · Pair Offline Peers on Card 1/2",
                    style = cinemaTextStyle(15.sp, CinemaColors.TextSlate400),
                    textAlign = TextAlign.Center
                )
            }
        }

        FloatingRemoteLegend(
            backText = "Enter App",
            okText = "Pair / Continue",
            lrText = "Select Card",
            udText = null,
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 20.dp)
        )
    }
}
