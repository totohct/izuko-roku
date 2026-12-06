package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.model.SourceRuleStatus
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend

class SourceSyncController(private val vm: MainViewModel) {
    var zone by mutableStateOf("cards") // "syncBtn" | "cards"
    var insideBorder by mutableStateOf(false)
    var cardSlot by mutableStateOf(0) // 0..5 on current page
    var page by mutableStateOf(0)

    fun pageItems(): List<SourceRuleStatus> {
        val all = vm.sourceRules
        if (all.isEmpty()) return emptyList()
        val start = page * 6
        return all.drop(start).take(6)
    }

    fun totalPages(): Int = ((vm.sourceRules.size + 5) / 6).coerceAtLeast(1)

    fun focusDefault() {
        insideBorder = false
        zone = if (vm.sourceRules.isNotEmpty()) "cards" else "syncBtn"
        cardSlot = 0
    }

    fun handleKey(key: RemoteKey): Boolean {
        val pageCount = totalPages()
        val visible = pageItems()
        if (zone == "syncBtn") {
            when (key) {
                RemoteKey.Back -> vm.showSourceSync = false
                RemoteKey.Down -> if (visible.isNotEmpty()) { zone = "cards"; insideBorder = false }
                RemoteKey.Ok -> vm.refreshSourcesFromPeer()
                else -> {}
            }
            return true
        }

        if (insideBorder) {
            when (key) {
                RemoteKey.Back -> {
                    insideBorder = false
                    return true
                }
                RemoteKey.Ok -> {
                    visible.getOrNull(cardSlot)?.let { vm.toggleSourceRule(it.id) }
                    return true
                }
                else -> {
                    // Allow directional keys to exit inner toggle and navigate cleanly
                    insideBorder = false
                }
            }
        }

        when (key) {
            RemoteKey.Back -> vm.showSourceSync = false
            RemoteKey.Left -> {
                if (cardSlot % 3 > 0) cardSlot--
                else if (page > 0) {
                    page--
                    cardSlot = (pageItems().size - 1).coerceAtLeast(0)
                }
            }
            RemoteKey.Right -> {
                if (cardSlot + 1 < visible.size) cardSlot++
                else if (page + 1 < pageCount) {
                    page++
                    cardSlot = 0
                }
            }
            RemoteKey.Up -> {
                if (cardSlot >= 3) cardSlot -= 3 else zone = "syncBtn"
            }
            RemoteKey.Down -> {
                if (cardSlot + 3 < visible.size) cardSlot += 3
            }
            RemoteKey.Ok -> {
                if (visible.isNotEmpty()) insideBorder = true
            }
            else -> {}
        }
        return true
    }
}

@Composable
fun SourceSyncScreen(vm: MainViewModel, ctrl: SourceSyncController) {
    val all = vm.sourceRules
    val activeCnt = all.count { it.enabled }
    val avgLat = if (all.isNotEmpty()) all.sumOf { it.latencyMs } / all.size else 62
    val visible = ctrl.pageItems()

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 40.dp, end = 40.dp, top = 20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // 1. Header
            Row(
                modifier = Modifier.width(1560.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box(Modifier.size(12.dp, 28.dp).clip(RoundedCornerShape(6.dp)).background(CinemaColors.StatusOnline))
                    Text("Anime Sources & Kazumi Sync · 片源與規則同步", style = cinemaTextStyle(24.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 6.dp)
                    ) {
                        Text("Repo: KazumiRules · Ready", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
                    }
                }
                val syncFoc = ctrl.zone == "syncBtn"
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (syncFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (syncFoc) 2.dp else 1.dp, if (syncFoc) CinemaColors.AccentFocus else CinemaColors.AccentPrimary, RoundedCornerShape(999.dp))
                        .clickable { vm.refreshSourcesFromPeer() }
                        .padding(horizontal = 20.dp, vertical = 10.dp)
                ) {
                    Text("Sync From PC / Phone Now", style = cinemaTextStyle(14.sp, if (syncFoc) CinemaColors.TextOnPrimary else Color.White, bold = true))
                }
            }

            // 2. Kazumi Engine Banner + 3 Metrics
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(CinemaColors.BgSurface)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(16.dp))
                    .padding(horizontal = 22.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("Kazumi Rule Parser & Scraper Engine", style = cinemaTextStyle(18.sp, CinemaColors.TextWhite, bold = true))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.StatusOnlineTint)
                                .border(1.dp, CinemaColors.StatusOnline, RoundedCornerShape(999.dp))
                                .padding(horizontal = 10.dp, vertical = 3.dp)
                        ) {
                            Text("ACTIVE", style = cinemaTextStyle(11.sp, CinemaColors.StatusOnline))
                        }
                    }
                    Text("Multi-source failover active. Standalone 5 sources always available offline.", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate400))
                }

                MetricBox("SUCCESS RATE", "99.4%", CinemaColors.StatusOnline)
                MetricBox("ACTIVE", "$activeCnt / ${all.size}", CinemaColors.AccentPrimary)
                MetricBox("AVG LATENCY", "$avgLat ms", CinemaColors.TextWhite)
            }

            // 3. Priority Queue Bar
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(CinemaColors.BgSurface)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(12.dp))
                    .padding(horizontal = 18.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text("Priority Queue Order (Active Sync)", style = cinemaTextStyle(14.sp, CinemaColors.TextWhite, bold = true))
                    val summary = all.filter { it.enabled }.mapIndexed { i, r -> "${i + 1}. ${r.name}" }.joinToString(" · ")
                    Text(summary.ifBlank { "No active sources" }, style = cinemaTextStyle(13.sp, CinemaColors.TextSlate400), maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.BgContainer)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .padding(horizontal = 14.dp, vertical = 6.dp)
                ) {
                    Text("Preferences Persisted", style = cinemaTextStyle(12.sp, CinemaColors.AccentPrimary))
                }
            }

            // 4. 3x2 Source Cards (506 x 206, 20x16 spacing)
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                for (r in 0..1) {
                    Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                        for (c in 0..2) {
                            val slot = r * 3 + c
                            val item = visible.getOrNull(slot)
                            if (item != null) {
                                val cardSelected = ctrl.zone == "cards" && ctrl.cardSlot == slot
                                val borderFoc = cardSelected && !ctrl.insideBorder
                                val innerFoc = cardSelected && ctrl.insideBorder
                                Column(
                                    modifier = Modifier
                                        .size(506.dp, 206.dp)
                                        .clip(RoundedCornerShape(16.dp))
                                        .background(if (cardSelected) CinemaColors.BgContainerHigh else CinemaColors.BgSurface)
                                        .border(if (borderFoc) 3.dp else 1.5.dp, if (borderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(16.dp))
                                        .padding(20.dp),
                                    verticalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.SpaceBetween
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(999.dp))
                                                .background(CinemaColors.BgContainer)
                                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                                .padding(horizontal = 12.dp, vertical = 4.dp)
                                        ) {
                                            Text(item.category.uppercase(), style = cinemaTextStyle(11.sp, CinemaColors.AccentPrimary, bold = true))
                                        }
                                        Box(
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(999.dp))
                                                .background(
                                                    when {
                                                        innerFoc -> CinemaColors.AccentPrimary
                                                        item.enabled -> CinemaColors.StatusOnlineTint
                                                        else -> CinemaColors.BgContainer
                                                    }
                                                )
                                                .border(
                                                    if (innerFoc) 2.dp else 1.dp,
                                                    if (innerFoc) CinemaColors.AccentFocus else if (item.enabled) CinemaColors.StatusOnline else CinemaColors.BorderCard,
                                                    RoundedCornerShape(999.dp)
                                                )
                                                .clickable { vm.toggleSourceRule(item.id) }
                                                .padding(horizontal = 14.dp, vertical = 5.dp)
                                        ) {
                                            Text(
                                                if (item.enabled) "ENABLED" else "DISABLED",
                                                style = cinemaTextStyle(
                                                    12.sp,
                                                    if (innerFoc) CinemaColors.TextOnPrimary else if (item.enabled) CinemaColors.StatusOnline else CinemaColors.TextSlate400,
                                                    bold = true
                                                )
                                            )
                                        }
                                    }

                                    Text(item.name, style = cinemaTextStyle(22.sp, CinemaColors.TextWhite, bold = true), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text("Latency: ${item.latencyMs} ms · Success: ${item.successRate}%", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate300))
                                }
                            } else {
                                Spacer(Modifier.size(506.dp, 206.dp))
                            }
                        }
                    }
                }
            }

            Box(
                modifier = Modifier
                    .align(Alignment.CenterHorizontally)
                    .clip(RoundedCornerShape(999.dp))
                    .background(CinemaColors.BgContainer)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                    .padding(horizontal = 18.dp, vertical = 5.dp)
            ) {
                Text("PAGE ${ctrl.page + 1} OF ${ctrl.totalPages()} · OK Enter Card / Toggle Source", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
            }
        }

        FloatingRemoteLegend(
            backText = "Back to Settings",
            okText = "Enter Card / Toggle",
            lrText = "Page / Card",
            udText = "Row / Sync",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}

@Composable
private fun MetricBox(label: String, value: String, valueColor: Color) {
    Column(
        modifier = Modifier
            .size(146.dp, 72.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(CinemaColors.BgContainer)
            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(12.dp)),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Text(label, style = cinemaTextStyle(11.sp, CinemaColors.TextSlate400))
        Text(value, style = cinemaTextStyle(19.sp, valueColor, bold = true))
    }
}
