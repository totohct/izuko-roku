package com.izuko.tv.ui.screens

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.AnimeItem
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend
import com.izuko.tv.ui.widgets.PosterCard
import com.izuko.tv.ui.widgets.ResumeCard
import kotlinx.coroutines.launch

class WatchlistController(private val vm: MainViewModel) {
    val tabNames = listOf("Watching", "Plan", "Completed", "History")
    val seasonLabels = listOf("Filter: All Seasons", "Filter: 2025+", "Filter: 2023–2024")
    var area by mutableStateOf("resumeRow") // "tabs" | "row1Header" | "resumeRow" | "row2Header" | "grid"
    var insideBorder by mutableStateOf(false)
    var tabIdx by mutableStateOf(0)
    var tabCursorIdx by mutableStateOf(0)
    var seasonMode by mutableStateOf(0)
    var resumeIdx by mutableStateOf(0)
    var gridIdx by mutableStateOf(0)

    fun pinnedItems(): List<AnimeItem> {
        val base = when (tabIdx) {
            1 -> vm.watchlist.filter { it.watchlistBucket == "Plan" }
            2 -> vm.watchlist.filter { it.watchlistBucket == "Completed" }
            3 -> vm.watchHistory.map { it.anime }
            else -> (vm.watchlist + vm.bgmCollections).distinctBy { it.id }.ifEmpty { vm.trending.take(8) }
        }
        return when (seasonMode) {
            1 -> base.filter { it.year >= 2025 }
            2 -> base.filter { it.year in 2023..2024 }
            else -> base
        }
    }

    fun focusDefault() {
        insideBorder = false
        resumeIdx = 0
        gridIdx = 0
        area = when {
            vm.watchHistory.isNotEmpty() -> "resumeRow"
            pinnedItems().isNotEmpty() -> "grid"
            else -> "tabs"
        }
    }

    fun handleKey(key: RemoteKey): Boolean {
        val resCount = vm.watchHistory.size
        val pinned = pinnedItems()
        when (area) {
            "tabs" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Down -> area = "row1Header"
                        RemoteKey.Ok -> { insideBorder = true; tabCursorIdx = tabIdx }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> if (tabCursorIdx > 0) tabCursorIdx--
                    RemoteKey.Right -> if (tabCursorIdx < 3) tabCursorIdx++
                    RemoteKey.Down -> { insideBorder = false; area = "row1Header" }
                    RemoteKey.Ok -> {
                        tabIdx = tabCursorIdx
                        gridIdx = 0
                        insideBorder = false
                        area = if (resCount > 0) "resumeRow" else if (pinnedItems().isNotEmpty()) "grid" else "tabs"
                    }
                    else -> {}
                }
                return true
            }
            "row1Header" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> area = "tabs"
                        RemoteKey.Down -> area = if (resCount > 0) "resumeRow" else "row2Header"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; area = "tabs" }
                    RemoteKey.Down -> { insideBorder = false; area = if (resCount > 0) "resumeRow" else "row2Header" }
                    RemoteKey.Ok -> {
                        insideBorder = false
                        vm.modalState.open("Clear Watch History?", "Remove all recent resume positions from history?", listOf("Clear History", "Cancel"), defaultIdx = 1) { pick ->
                            if (pick == 0) vm.clearWatchHistory()
                        }
                    }
                    else -> {}
                }
                return true
            }
            "resumeRow" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (resumeIdx <= 0) return false
                        resumeIdx--
                    }
                    RemoteKey.Right -> if (resumeIdx + 1 < resCount) resumeIdx++
                    RemoteKey.Up -> area = "row1Header"
                    RemoteKey.Down -> area = "row2Header"
                    RemoteKey.Ok -> {
                        vm.watchHistory.getOrNull(resumeIdx)?.let { r ->
                            vm.launchPlayback(r.anime, r.episodeNumber, initialPosSec = r.positionSec)
                        }
                    }
                    else -> {}
                }
                return true
            }
            "row2Header" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> area = if (resCount > 0) "resumeRow" else "row1Header"
                        RemoteKey.Down -> if (pinned.isNotEmpty()) area = "grid"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; area = if (resCount > 0) "resumeRow" else "row1Header" }
                    RemoteKey.Down -> { insideBorder = false; if (pinned.isNotEmpty()) area = "grid" }
                    RemoteKey.Ok -> { seasonMode = (seasonMode + 1) % 3; gridIdx = 0 }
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
                    RemoteKey.Right -> if (gridIdx + 1 < pinned.size) gridIdx++
                    RemoteKey.Up -> {
                        if (gridIdx < 5) area = "row2Header" else gridIdx -= 5
                    }
                    RemoteKey.Down -> if (gridIdx + 5 < pinned.size) gridIdx += 5
                    RemoteKey.Ok -> pinned.getOrNull(gridIdx)?.let { vm.openDetails(it) }
                    else -> {}
                }
                return true
            }
        }
        return true
    }
}

@Composable
fun WatchlistScreen(vm: MainViewModel, ctrl: WatchlistController, isContentFocused: Boolean) {
    val pinned = ctrl.pinnedItems()
    val resumeListState = rememberLazyListState()
    val gridState = rememberLazyGridState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(ctrl.resumeIdx, vm.watchHistory.size) {
        if (vm.watchHistory.isNotEmpty()) {
            scope.launch { resumeListState.animateScrollToItem(ctrl.resumeIdx.coerceIn(0, vm.watchHistory.lastIndex)) }
        }
    }
    LaunchedEffect(ctrl.gridIdx, pinned.size) {
        if (pinned.isNotEmpty()) {
            scope.launch { gridState.animateScrollToItem(ctrl.gridIdx.coerceIn(0, pinned.lastIndex)) }
        }
    }

    val scrollY by animateDpAsState(
        targetValue = if (isContentFocused && (ctrl.area == "row2Header" || ctrl.area == "grid")) (-140).dp else 0.dp,
        label = "watchlistScroll"
    )

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .offset(y = scrollY)
                .padding(start = 40.dp, end = 40.dp, top = 22.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // 1. TabsHeaderBorder
            val tabsFoc = isContentFocused && ctrl.area == "tabs" && !ctrl.insideBorder
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (tabsFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (tabsFoc) 3.dp else 1.5.dp, if (tabsFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(14.dp))
                    .padding(horizontal = 14.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Text("My Watchlist & History · 收藏與紀錄", style = cinemaTextStyle(22.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 12.dp, vertical = 5.dp)
                    ) {
                        Text("${pinned.size} TITLES · SYNCED", style = cinemaTextStyle(12.sp, CinemaColors.StatusOnline))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    ctrl.tabNames.forEachIndexed { idx, name ->
                        val innerFoc = isContentFocused && ctrl.area == "tabs" && ctrl.insideBorder && ctrl.tabCursorIdx == idx
                        val active = ctrl.tabIdx == idx
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (innerFoc) CinemaColors.AccentPrimary else if (active) CinemaColors.BgContainerHigh else CinemaColors.BgContainer)
                                .border(if (innerFoc) 2.dp else 1.dp, if (innerFoc) CinemaColors.AccentFocus else if (active) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { ctrl.tabIdx = idx; ctrl.tabCursorIdx = idx; ctrl.gridIdx = 0 }
                                .padding(horizontal = 16.dp, vertical = 8.dp)
                        ) {
                            Text(name, style = cinemaTextStyle(14.sp, if (innerFoc) CinemaColors.TextOnPrimary else Color.White, bold = innerFoc || active))
                        }
                    }
                }
            }

            // 2. Row 1 Header: Continue Watching
            val r1BorderFoc = isContentFocused && ctrl.area == "row1Header" && !ctrl.insideBorder
            val clearFoc = isContentFocused && ctrl.area == "row1Header" && ctrl.insideBorder
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (r1BorderFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (r1BorderFoc) 3.dp else 1.5.dp, if (r1BorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(10.dp, 22.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.AccentPrimary))
                    Text("Continue Watching · 繼續觀看", style = cinemaTextStyle(20.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 12.dp, vertical = 4.dp)
                    ) {
                        Text("ROW 1 OF 2", style = cinemaTextStyle(11.sp, CinemaColors.TextSlate300))
                    }
                }
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (clearFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (clearFoc) 2.dp else 1.dp, if (clearFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable {
                            vm.modalState.open("Clear Watch History?", "Remove all recent resume positions from history?", listOf("Clear History", "Cancel"), 1) {
                                if (it == 0) vm.clearWatchHistory()
                            }
                        }
                        .padding(horizontal = 16.dp, vertical = 6.dp)
                ) {
                    Text("Clear History →", style = cinemaTextStyle(13.sp, if (clearFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = clearFoc))
                }
            }

            if (vm.watchHistory.isNotEmpty()) {
                LazyRow(
                    state = resumeListState,
                    modifier = Modifier
                        .width(1560.dp)
                        .height(236.dp),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(20.dp)
                ) {
                    itemsIndexed(vm.watchHistory) { idx, item ->
                        ResumeCard(
                            item = item,
                            isFocused = isContentFocused && ctrl.area == "resumeRow" && idx == ctrl.resumeIdx,
                            onClick = { ctrl.resumeIdx = idx; vm.launchPlayback(item.anime, item.episodeNumber, initialPosSec = item.positionSec) }
                        )
                    }
                }
            } else {
                Box(
                    modifier = Modifier
                        .size(1560.dp, 210.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(CinemaColors.BgSurface)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(16.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Text("No recent watch history · Start watching from Explore", style = cinemaTextStyle(18.sp, CinemaColors.TextSlate400))
                }
            }

            // 3. Row 2 Header: Pinned Series
            val r2BorderFoc = isContentFocused && ctrl.area == "row2Header" && !ctrl.insideBorder
            val seasonFoc = isContentFocused && ctrl.area == "row2Header" && ctrl.insideBorder
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (r2BorderFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (r2BorderFoc) 3.dp else 1.5.dp, if (r2BorderFoc) CinemaColors.StatusOnline else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(10.dp, 22.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.StatusOnline))
                    Text("Pinned Series · 我的追番清單", style = cinemaTextStyle(20.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 12.dp, vertical = 4.dp)
                    ) {
                        Text("ROW 2 OF 2", style = cinemaTextStyle(11.sp, CinemaColors.TextSlate300))
                    }
                }
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (seasonFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (seasonFoc) 2.dp else 1.dp, if (seasonFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable { ctrl.seasonMode = (ctrl.seasonMode + 1) % 3; ctrl.gridIdx = 0 }
                        .padding(horizontal = 16.dp, vertical = 6.dp)
                ) {
                    Text(ctrl.seasonLabels[ctrl.seasonMode], style = cinemaTextStyle(13.sp, if (seasonFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = seasonFoc))
                }
            }

            if (pinned.isNotEmpty()) {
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
                    itemsIndexed(pinned) { idx, item ->
                        PosterCard(
                            item = item,
                            isFocused = isContentFocused && ctrl.area == "grid" && idx == ctrl.gridIdx,
                            onClick = { ctrl.gridIdx = idx; ctrl.area = "grid"; vm.openDetails(item) }
                        )
                    }
                }
            } else {
                Box(
                    modifier = Modifier
                        .size(1560.dp, 320.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(CinemaColors.BgSurface)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(16.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Text("No anime in this bucket yet", style = cinemaTextStyle(20.sp, CinemaColors.TextSlate400))
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Return to Rail",
            okText = "Resume / Details",
            lrText = "Tabs / Cards",
            udText = "Sections",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
