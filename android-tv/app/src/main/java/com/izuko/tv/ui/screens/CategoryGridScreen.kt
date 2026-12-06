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
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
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
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend
import com.izuko.tv.ui.widgets.PosterCard
import kotlinx.coroutines.launch

class CategoryGridController(private val vm: MainViewModel) {
    val filters = listOf("All / Popular", "8.8+ Rated", "2024+", "NVMe Cached", "Episodes 24+")
    var zone by mutableStateOf("grid") // "backBtn" | "filters" | "grid" | "empty"
    var insideBorder by mutableStateOf(false)
    var activeFilterIdx by mutableStateOf(0)
    var cursorFilterIdx by mutableStateOf(0)
    var gridIdx by mutableStateOf(0)

    fun filteredItems(): List<AnimeItem> {
        val raw = vm.categoryItems
        return when (activeFilterIdx) {
            1 -> raw.filter { it.score >= 8.8 }.sortedByDescending { it.score }
            2 -> raw.filter { it.year >= 2024 }
            3 -> raw.filter { it.isCachedOnDisk }
            4 -> raw.filter { it.totalEpisodes >= 24 }
            else -> raw
        }
    }

    fun focusDefault() {
        insideBorder = false
        gridIdx = 0
        zone = if (filteredItems().isNotEmpty()) "grid" else "filters"
    }

    fun handleKey(key: RemoteKey): Boolean {
        val items = filteredItems()
        when (zone) {
            "backBtn" -> {
                when (key) {
                    RemoteKey.Left -> return false
                    RemoteKey.Down -> { insideBorder = false; zone = "filters" }
                    RemoteKey.Ok, RemoteKey.Back -> vm.showCategoryGrid = false
                    else -> {}
                }
                return true
            }
            "filters" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Back -> vm.showCategoryGrid = false
                        RemoteKey.Left -> return false
                        RemoteKey.Up -> zone = "backBtn"
                        RemoteKey.Down -> zone = if (items.isNotEmpty()) "grid" else "empty"
                        RemoteKey.Ok -> { insideBorder = true; cursorFilterIdx = activeFilterIdx }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> if (cursorFilterIdx > 0) cursorFilterIdx--
                    RemoteKey.Right -> if (cursorFilterIdx + 1 < filters.size) cursorFilterIdx++
                    RemoteKey.Up -> { insideBorder = false; zone = "backBtn" }
                    RemoteKey.Down -> { insideBorder = false; zone = if (items.isNotEmpty()) "grid" else "empty" }
                    RemoteKey.Ok -> {
                        activeFilterIdx = cursorFilterIdx
                        gridIdx = 0
                        insideBorder = false
                        zone = if (filteredItems().isNotEmpty()) "grid" else "empty"
                    }
                    else -> {}
                }
                return true
            }
            "empty" -> {
                when (key) {
                    RemoteKey.Up -> zone = "filters"
                    RemoteKey.Left -> return false
                    RemoteKey.Back -> vm.showCategoryGrid = false
                    RemoteKey.Ok -> { activeFilterIdx = 0; cursorFilterIdx = 0; focusDefault() }
                    else -> {}
                }
                return true
            }
            "grid" -> {
                when (key) {
                    RemoteKey.Back -> vm.showCategoryGrid = false
                    RemoteKey.Left -> {
                        if (gridIdx % 5 == 0) return false
                        gridIdx--
                    }
                    RemoteKey.Right -> if (gridIdx + 1 < items.size) gridIdx++
                    RemoteKey.Up -> {
                        if (gridIdx < 5) zone = "filters" else gridIdx -= 5
                    }
                    RemoteKey.Down -> if (gridIdx + 5 < items.size) gridIdx += 5
                    RemoteKey.Ok -> items.getOrNull(gridIdx)?.let { vm.openDetails(it) }
                    else -> {}
                }
                return true
            }
        }
        return true
    }
}

@Composable
fun CategoryGridScreen(vm: MainViewModel, ctrl: CategoryGridController, isContentFocused: Boolean) {
    val items = ctrl.filteredItems()
    val gridState = rememberLazyGridState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(ctrl.gridIdx, items.size) {
        if (items.isNotEmpty()) {
            scope.launch { gridState.animateScrollToItem(ctrl.gridIdx.coerceIn(0, items.lastIndex)) }
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 40.dp, end = 40.dp, top = 26.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    val backFoc = isContentFocused && ctrl.zone == "backBtn"
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (backFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                            .border(if (backFoc) 2.dp else 1.dp, if (backFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable { vm.showCategoryGrid = false }
                            .padding(horizontal = 18.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Icon(Icons.AutoMirrored.Rounded.ArrowBack, null, tint = if (backFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, modifier = Modifier.size(18.dp))
                        Text("Return to Explore", style = cinemaTextStyle(14.sp, if (backFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = backFoc))
                    }
                    Text(vm.categoryTitle, style = cinemaTextStyle(30.sp, CinemaColors.TextWhite, bold = true))
                }

                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.BgContainer)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .padding(horizontal = 16.dp, vertical = 8.dp)
                ) {
                    Text("${items.size} TITLES", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate300))
                }
            }

            // Filter Strip Border
            val fBorderFoc = isContentFocused && ctrl.zone == "filters" && !ctrl.insideBorder
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (fBorderFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (fBorderFoc) 3.dp else 1.5.dp, if (fBorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(14.dp))
                    .padding(horizontal = 12.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                ctrl.filters.forEachIndexed { idx, lbl ->
                    val isInnerFoc = isContentFocused && ctrl.zone == "filters" && ctrl.insideBorder && idx == ctrl.cursorFilterIdx
                    val isActive = idx == ctrl.activeFilterIdx
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (isInnerFoc) CinemaColors.AccentPrimary else if (isActive) CinemaColors.BgContainerHigh else CinemaColors.BgContainer)
                            .border(if (isInnerFoc) 2.dp else 1.dp, if (isInnerFoc) CinemaColors.AccentFocus else if (isActive) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable {
                                ctrl.activeFilterIdx = idx
                                ctrl.cursorFilterIdx = idx
                                ctrl.focusDefault()
                            }
                            .padding(horizontal = 18.dp, vertical = 8.dp)
                    ) {
                        Text(lbl, style = cinemaTextStyle(14.sp, if (isInnerFoc) CinemaColors.TextOnPrimary else Color.White, bold = isInnerFoc || isActive))
                    }
                }
            }

            if (items.isNotEmpty()) {
                LazyVerticalGrid(
                    columns = GridCells.Fixed(5),
                    state = gridState,
                    modifier = Modifier
                        .width(1560.dp)
                        .height(820.dp),
                    contentPadding = PaddingValues(top = 12.dp, bottom = 76.dp, start = 8.dp, end = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(20.dp),
                    verticalArrangement = Arrangement.spacedBy(20.dp)
                ) {
                    itemsIndexed(items) { idx, item ->
                        PosterCard(
                            item = item,
                            isFocused = isContentFocused && ctrl.zone == "grid" && idx == ctrl.gridIdx,
                            onClick = { ctrl.gridIdx = idx; ctrl.zone = "grid"; vm.openDetails(item) }
                        )
                    }
                }
            } else {
                val emptyFoc = isContentFocused && ctrl.zone == "empty"
                Box(
                    modifier = Modifier
                        .size(1560.dp, 260.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(CinemaColors.BgSurface)
                        .border(1.5.dp, CinemaColors.BorderCard, RoundedCornerShape(16.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        Text("No titles match this filter.", style = cinemaTextStyle(22.sp, CinemaColors.TextWhite))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (emptyFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(1.dp, if (emptyFoc) Color.White else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { ctrl.activeFilterIdx = 0; ctrl.focusDefault() }
                                .padding(horizontal = 24.dp, vertical = 10.dp)
                        ) {
                            Text("Reset Filters", style = cinemaTextStyle(16.sp, if (emptyFoc) CinemaColors.TextOnPrimary else Color.White, bold = true))
                        }
                    }
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Return to Explore",
            okText = "Select Anime",
            lrText = "Browse",
            udText = "Rows / Filters",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
