package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Storage
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.AnimeItem
import com.izuko.tv.model.DownloadTransferItem
import com.izuko.tv.model.NavTab
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend
import com.izuko.tv.ui.widgets.PosterCard
import kotlinx.coroutines.launch

class DownloadsController(private val vm: MainViewModel) {
    var focusZone by mutableStateOf("grid") // "refreshBtn" | "activeHeader" | "transfers" | "manageBtn" | "grid" | "emptyCta"
    var insideBorder by mutableStateOf(false)
    var transferIdx by mutableStateOf(0)
    var gridIdx by mutableStateOf(0)
    var emptyCtaIdx by mutableStateOf(0)

    fun activeTransfers(): List<DownloadTransferItem> = vm.downloads.filter { !it.isCompleted }
    fun completedDownloads(): List<DownloadTransferItem> = vm.downloads.filter { it.isCompleted }

    fun focusDefault() {
        insideBorder = false
        gridIdx = 0
        focusZone = when {
            completedDownloads().isNotEmpty() -> "grid"
            activeTransfers().isNotEmpty() -> "transfers"
            else -> "emptyCta"
        }
    }

    fun handleKey(key: RemoteKey): Boolean {
        val active = activeTransfers()
        val cached = completedDownloads()
        when (focusZone) {
            "emptyCta" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> if (emptyCtaIdx == 0) return false else emptyCtaIdx = 0
                    RemoteKey.Right -> emptyCtaIdx = 1
                    RemoteKey.Ok -> {
                        if (emptyCtaIdx == 0) vm.selectNavTab(NavTab.Explore)
                        else vm.refreshDownloads()
                    }
                    else -> {}
                }
                return true
            }
            "refreshBtn" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Down -> focusZone = "activeHeader"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Down -> { insideBorder = false; focusZone = "activeHeader" }
                    RemoteKey.Ok -> { insideBorder = false; vm.refreshDownloads() }
                    else -> {}
                }
                return true
            }
            "activeHeader" -> {
                when (key) {
                    RemoteKey.Left, RemoteKey.Back -> return false
                    RemoteKey.Up -> focusZone = "refreshBtn"
                    RemoteKey.Down -> focusZone = if (active.isNotEmpty()) "transfers" else "manageBtn"
                    else -> {}
                }
                return true
            }
            "transfers" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (transferIdx <= 0) return false
                        transferIdx--
                    }
                    RemoteKey.Right -> if (transferIdx + 1 < active.size) transferIdx++
                    RemoteKey.Up -> focusZone = "activeHeader"
                    RemoteKey.Down -> focusZone = "manageBtn"
                    RemoteKey.Ok -> {
                        val tr = active.getOrNull(transferIdx)
                        if (tr != null) {
                            vm.modalState.open(
                                "${tr.animeTitle} · ${tr.episodeRange}",
                                "Companion Transfer (${tr.peerRole.uppercase()}) · ${tr.speedText}",
                                listOf("Refresh Queue", "Close"),
                                defaultIdx = 0
                            ) { idx -> if (idx == 0) vm.refreshDownloads() }
                        }
                    }
                    else -> {}
                }
                return true
            }
            "manageBtn" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> focusZone = if (active.isNotEmpty()) "transfers" else "activeHeader"
                        RemoteKey.Down -> if (cached.isNotEmpty()) focusZone = "grid"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; focusZone = if (active.isNotEmpty()) "transfers" else "activeHeader" }
                    RemoteKey.Down -> { insideBorder = false; if (cached.isNotEmpty()) focusZone = "grid" }
                    RemoteKey.Ok -> {
                        insideBorder = false
                        vm.modalState.open(
                            "Companion LAN Storage",
                            "Connected Peers: PC=${if (vm.health.pcOnline) "Online" else "Offline"} · Phone=${if (vm.health.phoneOnline) "Online" else "Offline"}\nCached Episodes: ${cached.size}",
                            listOf("Refresh", "Close"),
                            0
                        ) { idx -> if (idx == 0) vm.refreshDownloads() }
                    }
                    else -> {}
                }
                return true
            }
            "grid" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (gridIdx % 5 == 0) return false
                        gridIdx--
                    }
                    RemoteKey.Right -> if (gridIdx + 1 < cached.size) gridIdx++
                    RemoteKey.Up -> {
                        if (gridIdx < 5) focusZone = "manageBtn" else gridIdx -= 5
                    }
                    RemoteKey.Down -> if (gridIdx + 5 < cached.size) gridIdx += 5
                    RemoteKey.Ok -> cached.getOrNull(gridIdx)?.let { vm.launchDownloadedItem(it) }
                    else -> {}
                }
                return true
            }
        }
        return true
    }
}

@Composable
fun DownloadsScreen(vm: MainViewModel, ctrl: DownloadsController, isContentFocused: Boolean) {
    val active = ctrl.activeTransfers()
    val cached = ctrl.completedDownloads()
    val gridState = rememberLazyGridState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(ctrl.gridIdx, cached.size) {
        if (cached.isNotEmpty()) {
            scope.launch { gridState.animateScrollToItem(ctrl.gridIdx.coerceIn(0, cached.lastIndex)) }
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        if (active.isEmpty() && cached.isEmpty()) {
            // Empty State
            Box(
                modifier = Modifier
                    .size(1120.dp, 460.dp)
                    .align(Alignment.Center)
                    .clip(RoundedCornerShape(20.dp))
                    .background(CinemaColors.BgSurface)
                    .border(1.5.dp, CinemaColors.BorderCard, RoundedCornerShape(20.dp))
                    .padding(36.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) {
                    Icon(Icons.Rounded.CloudDownload, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(48.dp))
                    Text("No Local LAN Downloads Yet · 目前沒有局域網下載內容", style = cinemaTextStyle(24.sp, CinemaColors.TextWhite, bold = true))
                    Text("Connect PC or Phone Companion, or queue episodes from Details -> Download.", style = cinemaTextStyle(15.sp, CinemaColors.TextSlate400))
                    Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                        val c0Foc = isContentFocused && ctrl.focusZone == "emptyCta" && ctrl.emptyCtaIdx == 0
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (c0Foc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (c0Foc) 2.dp else 1.dp, if (c0Foc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { vm.selectNavTab(NavTab.Explore) }
                                .padding(horizontal = 24.dp, vertical = 12.dp)
                        ) {
                            Text("Explore Trending Anime", style = cinemaTextStyle(15.sp, if (c0Foc) CinemaColors.TextOnPrimary else Color.White, bold = true))
                        }
                        val c1Foc = isContentFocused && ctrl.focusZone == "emptyCta" && ctrl.emptyCtaIdx == 1
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (c1Foc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (c1Foc) 2.dp else 1.dp, if (c1Foc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { vm.refreshDownloads() }
                                .padding(horizontal = 24.dp, vertical = 12.dp)
                        ) {
                            Text("Scan Companion LAN", style = cinemaTextStyle(15.sp, if (c1Foc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = c1Foc))
                        }
                    }
                }
            }
        } else {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(start = 40.dp, end = 40.dp, top = 20.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                // 1. Storage Telemetry Card Border
                val stBorderFoc = isContentFocused && ctrl.focusZone == "refreshBtn" && !ctrl.insideBorder
                val refBtnFoc = isContentFocused && ctrl.focusZone == "refreshBtn" && ctrl.insideBorder
                Column(
                    modifier = Modifier
                        .width(1560.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(CinemaColors.BgSurface)
                        .border(if (stBorderFoc) 3.dp else 1.5.dp, if (stBorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(16.dp))
                        .padding(horizontal = 20.dp, vertical = 14.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Box(
                                modifier = Modifier
                                    .size(40.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(CinemaColors.BgContainer)
                                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(10.dp)),
                                contentAlignment = Alignment.Center
                            ) {
                                Icon(Icons.Rounded.Storage, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(22.dp))
                            }
                            Column {
                                Text("HCT TV LAN Cache · ${vm.health.pcName}", style = cinemaTextStyle(18.sp, CinemaColors.TextWhite, bold = true))
                                Text("Zero-Buffer LAN Direct Cache · PC & Phone Companion", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400))
                            }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(CinemaColors.BgContainer)
                                    .border(1.dp, if (vm.health.pcOnline || vm.health.phoneOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn, RoundedCornerShape(999.dp))
                                    .padding(horizontal = 12.dp, vertical = 4.dp)
                            ) {
                                Text(if (vm.health.pcOnline) "Companion Connected" else "Offline Cache", style = cinemaTextStyle(11.sp, if (vm.health.pcOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn))
                            }
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(if (refBtnFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                    .border(if (refBtnFoc) 2.dp else 1.dp, if (refBtnFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                    .clickable { vm.refreshDownloads() }
                                    .padding(horizontal = 16.dp, vertical = 6.dp)
                            ) {
                                Text("Refresh Cache", style = cinemaTextStyle(13.sp, if (refBtnFoc) CinemaColors.TextOnPrimary else Color.White, bold = refBtnFoc))
                            }
                        }
                    }

                    // Capacity bar
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(10.dp)
                            .clip(RoundedCornerShape(5.dp))
                            .background(CinemaColors.BgContainer)
                    ) {
                        Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                            val fillW = (cached.size * 72).coerceIn(80, 920)
                            Box(Modifier.size(fillW.dp, 10.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.AccentPrimary))
                            if (active.isNotEmpty()) {
                                Box(Modifier.size((active.size * 60).coerceIn(40, 240).dp, 10.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.StatusOnline))
                            }
                        }
                    }
                }

                // 2. Active Transfers Header Border
                val actFoc = isContentFocused && ctrl.focusZone == "activeHeader"
                Row(
                    modifier = Modifier
                        .width(1560.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (actFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                        .border(if (actFoc) 3.dp else 1.5.dp, if (actFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                        .padding(horizontal = 16.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Box(Modifier.size(10.dp, 22.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.AccentPrimary))
                        Text("Active Transfers · 下載佇列 (${active.size})", style = cinemaTextStyle(19.sp, CinemaColors.TextWhite, bold = true))
                    }
                    Text("ROW 1 OF 2", style = cinemaTextStyle(11.sp, CinemaColors.TextSlate300))
                }

                if (active.isNotEmpty()) {
                    Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                        active.take(2).forEachIndexed { idx, tr ->
                            val foc = isContentFocused && ctrl.focusZone == "transfers" && idx == ctrl.transferIdx
                            Column(
                                modifier = Modifier
                                    .width(770.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (foc) CinemaColors.BgContainerHigh else CinemaColors.BgSurface)
                                    .border(if (foc) 2.5.dp else 1.dp, if (foc) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                                    .padding(16.dp),
                                verticalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text("${tr.animeTitle} · ${tr.episodeRange}", style = cinemaTextStyle(16.sp, CinemaColors.TextWhite, bold = true))
                                    Text(tr.speedText, style = cinemaTextStyle(13.sp, CinemaColors.StatusOnline))
                                }
                                Box(Modifier.fillMaxWidth().height(8.dp).clip(RoundedCornerShape(4.dp)).background(CinemaColors.BgContainer)) {
                                    Box(Modifier.fillMaxWidth(tr.progress.coerceIn(0.04f, 1f)).fillMaxHeight().clip(RoundedCornerShape(4.dp)).background(CinemaColors.AccentPrimary))
                                }
                            }
                        }
                    }
                } else {
                    Box(
                        modifier = Modifier
                            .size(1560.dp, 52.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(CinemaColors.BgSurface)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(12.dp))
                            .padding(horizontal = 20.dp),
                        contentAlignment = Alignment.CenterStart
                    ) {
                        Text("✓ 0 Active Transfers — All Cached Items Ready for Zero-Latency Playback", style = cinemaTextStyle(14.sp, CinemaColors.TextSlate300))
                    }
                }

                // 3. Cached on Disk Header Border
                val cHdrFoc = isContentFocused && ctrl.focusZone == "manageBtn" && !ctrl.insideBorder
                val mngFoc = isContentFocused && ctrl.focusZone == "manageBtn" && ctrl.insideBorder
                Row(
                    modifier = Modifier
                        .width(1560.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (cHdrFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                        .border(if (cHdrFoc) 3.dp else 1.5.dp, if (cHdrFoc) CinemaColors.StatusOnline else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                        .padding(horizontal = 16.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Box(Modifier.size(10.dp, 22.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.StatusOnline))
                        Text("Cached on Disk · 可離線零緩衝播放", style = cinemaTextStyle(19.sp, CinemaColors.TextWhite, bold = true))
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (mngFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                            .border(if (mngFoc) 2.dp else 1.dp, if (mngFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable { vm.refreshDownloads() }
                            .padding(horizontal = 16.dp, vertical = 6.dp)
                    ) {
                        Text("Manage Storage (${cached.size}) →", style = cinemaTextStyle(13.sp, if (mngFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = mngFoc))
                    }
                }

                LazyVerticalGrid(
                    columns = GridCells.Fixed(5),
                    state = gridState,
                    modifier = Modifier
                        .width(1560.dp)
                        .height(540.dp),
                    contentPadding = PaddingValues(top = 12.dp, bottom = 76.dp, start = 8.dp, end = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(20.dp),
                    verticalArrangement = Arrangement.spacedBy(20.dp)
                ) {
                    itemsIndexed(cached) { idx, dl ->
                        val cardItem = AnimeItem(
                            id = dl.subjectId,
                            title = dl.animeTitle,
                            posterUrl = dl.posterUrl,
                            score = dl.score.toDoubleOrNull() ?: 0.0,
                            scoreText = dl.score,
                            statusBadge = "${dl.episodeRange} Cached"
                        )
                        PosterCard(
                            item = cardItem,
                            isFocused = isContentFocused && ctrl.focusZone == "grid" && idx == ctrl.gridIdx,
                            subtitleOverride = "${dl.peerRole.uppercase()} · ${dl.episodeTitle}",
                            badgeOverride = "Disk Direct",
                            onClick = { ctrl.gridIdx = idx; vm.launchDownloadedItem(dl) }
                        )
                    }
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Return to Rail",
            okText = "Play / Action",
            lrText = "Browse",
            udText = "Sections",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
