package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.core.I18n
import com.izuko.tv.model.AnimeItem
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend
import com.izuko.tv.ui.widgets.PosterCard
import kotlinx.coroutines.launch

class ScheduleController(private val vm: MainViewModel) {
    val filterLabels = listOf("All Sources", "Filter: NVMe", "Filter: 8.7+")
    var area by mutableStateOf("rows") // "dayTabs" | "rowAction" | "rows"
    var insideBorder by mutableStateOf(false)
    var dayIdx by mutableStateOf(0)
    var barCtrlIdx by mutableStateOf(0) // 0..6 days, 7 filterBtn
    var filterMode by mutableStateOf(0)
    var cardIdx by mutableStateOf(0)

    fun dayItems(): List<AnimeItem> {
        val raw = vm.scheduleDays[dayIdx] ?: vm.trending.filter { it.weekdayIndex == dayIdx }
        return when (filterMode) {
            1 -> raw.filter { it.isCachedOnDisk }
            2 -> raw.filter { it.score >= 8.7 }
            else -> raw
        }
    }

    fun focusDefault() {
        insideBorder = false
        cardIdx = 0
        area = if (dayItems().isNotEmpty()) "rows" else "dayTabs"
    }

    fun handleKey(key: RemoteKey): Boolean {
        val items = dayItems()
        when (area) {
            "dayTabs" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Down -> area = "rowAction"
                        RemoteKey.Ok -> { insideBorder = true; barCtrlIdx = dayIdx }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> if (barCtrlIdx > 0) barCtrlIdx--
                    RemoteKey.Right -> if (barCtrlIdx < 7) barCtrlIdx++
                    RemoteKey.Down -> { insideBorder = false; area = "rowAction" }
                    RemoteKey.Ok -> {
                        if (barCtrlIdx < 7) {
                            dayIdx = barCtrlIdx
                            cardIdx = 0
                        } else {
                            filterMode = (filterMode + 1) % 3
                            cardIdx = 0
                        }
                    }
                    else -> {}
                }
                return true
            }
            "rowAction" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> area = "dayTabs"
                        RemoteKey.Down -> if (items.isNotEmpty()) area = "rows"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; area = "dayTabs" }
                    RemoteKey.Down -> { insideBorder = false; if (items.isNotEmpty()) area = "rows" }
                    RemoteKey.Ok -> {
                        insideBorder = false
                        val dayName = I18n.weekdays(vm.config.lang).getOrElse(dayIdx) { "Today" }
                        vm.openCategoryGrid("$dayName · Schedule", items)
                    }
                    else -> {}
                }
                return true
            }
            "rows" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (cardIdx % 5 == 0) return false
                        cardIdx--
                    }
                    RemoteKey.Right -> if (cardIdx + 1 < items.size) cardIdx++
                    RemoteKey.Up -> {
                        if (cardIdx < 5) area = "rowAction" else cardIdx -= 5
                    }
                    RemoteKey.Down -> if (cardIdx + 5 < items.size) cardIdx += 5
                    RemoteKey.Ok -> items.getOrNull(cardIdx)?.let { vm.openDetails(it) }
                    else -> {}
                }
                return true
            }
        }
        return true
    }
}

@Composable
fun ScheduleScreen(vm: MainViewModel, ctrl: ScheduleController, isContentFocused: Boolean) {
    val weekdays = I18n.weekdays(vm.config.lang)
    val items = ctrl.dayItems()
    val gridState = rememberLazyGridState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(ctrl.cardIdx, items.size) {
        if (items.isNotEmpty()) {
            scope.launch { gridState.animateScrollToItem(ctrl.cardIdx.coerceIn(0, items.lastIndex)) }
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 40.dp, end = 40.dp, top = 22.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // 1. Top Header Telemetry Pills
            Row(
                modifier = Modifier.width(1560.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(12.dp, 28.dp).clip(RoundedCornerShape(6.dp)).background(CinemaColors.AccentPrimary))
                    Text("Weekly Simulcast Schedule · 新番放送表", style = cinemaTextStyle(26.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 6.dp)
                    ) {
                        Text("${vm.todayAiring.size} AIRING TODAY", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Box(Modifier.size(9.dp).clip(CircleShape).background(CinemaColors.StatusOnline))
                        Text(
                            if (vm.health.pcOnline) "Companion Queue Ready" else "Standalone Bangumi Sync",
                            style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300)
                        )
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 6.dp)
                    ) {
                        Text("7-DAY SCHEDULE", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
                    }
                }
            }

            // 2. DayTabsBorder + FilterBtn
            val dtBorderFoc = isContentFocused && ctrl.area == "dayTabs" && !ctrl.insideBorder
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (dtBorderFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (dtBorderFoc) 3.dp else 1.5.dp, if (dtBorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(14.dp))
                    .padding(horizontal = 12.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    weekdays.forEachIndexed { idx, label ->
                        val isInnerFoc = isContentFocused && ctrl.area == "dayTabs" && ctrl.insideBorder && ctrl.barCtrlIdx == idx
                        val isActive = ctrl.dayIdx == idx
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (isInnerFoc) CinemaColors.AccentPrimary else if (isActive) CinemaColors.BgContainerHigh else CinemaColors.BgContainer)
                                .border(if (isInnerFoc) 2.dp else 1.dp, if (isInnerFoc) CinemaColors.AccentFocus else if (isActive) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { ctrl.dayIdx = idx; ctrl.barCtrlIdx = idx; ctrl.cardIdx = 0 }
                                .padding(horizontal = 16.dp, vertical = 9.dp)
                        ) {
                            Text(label, style = cinemaTextStyle(14.sp, if (isInnerFoc) CinemaColors.TextOnPrimary else Color.White, bold = isInnerFoc || isActive))
                        }
                    }
                }

                val filterFoc = isContentFocused && ctrl.area == "dayTabs" && ctrl.insideBorder && ctrl.barCtrlIdx == 7
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (filterFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (filterFoc) 2.dp else 1.dp, if (filterFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable { ctrl.filterMode = (ctrl.filterMode + 1) % 3; ctrl.cardIdx = 0 }
                        .padding(horizontal = 18.dp, vertical = 9.dp)
                ) {
                    Text(ctrl.filterLabels[ctrl.filterMode], style = cinemaTextStyle(14.sp, if (filterFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = filterFoc))
                }
            }

            // 3. RowHeaderBorder
            val rhBorderFoc = isContentFocused && ctrl.area == "rowAction" && !ctrl.insideBorder
            val rhBtnFoc = isContentFocused && ctrl.area == "rowAction" && ctrl.insideBorder
            val dayTitle = weekdays.getOrElse(ctrl.dayIdx) { "Schedule" }.uppercase()
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (rhBorderFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (rhBorderFoc) 3.dp else 1.5.dp, if (rhBorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(14.dp))
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text("$dayTitle · ${items.size} RELEASES", style = cinemaTextStyle(15.sp, CinemaColors.TextWhite, bold = true))
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (rhBtnFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (rhBtnFoc) 2.dp else 1.dp, if (rhBtnFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable { vm.openCategoryGrid("$dayTitle · Schedule", items) }
                        .padding(horizontal = 16.dp, vertical = 6.dp)
                ) {
                    Text("View All Releases →", style = cinemaTextStyle(13.sp, if (rhBtnFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = rhBtnFoc))
                }
            }

            // 4. Cards Grid / Empty
            if (items.isNotEmpty()) {
                LazyVerticalGrid(
                    columns = GridCells.Fixed(5),
                    state = gridState,
                    modifier = Modifier
                        .width(1560.dp)
                        .height(770.dp),
                    contentPadding = PaddingValues(top = 12.dp, bottom = 76.dp, start = 8.dp, end = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(20.dp),
                    verticalArrangement = Arrangement.spacedBy(20.dp)
                ) {
                    itemsIndexed(items) { idx, item ->
                        PosterCard(
                            item = item,
                            isFocused = isContentFocused && ctrl.area == "rows" && idx == ctrl.cardIdx,
                            onClick = { ctrl.cardIdx = idx; ctrl.area = "rows"; vm.openDetails(item) }
                        )
                    }
                }
            } else {
                Box(
                    modifier = Modifier
                        .size(1560.dp, 260.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(CinemaColors.BgSurface)
                        .border(1.5.dp, CinemaColors.BorderCard, RoundedCornerShape(16.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Icon(Icons.Rounded.CalendarToday, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(36.dp))
                        Text("No simulcasts scheduled for this filter.", style = cinemaTextStyle(20.sp, CinemaColors.TextSlate300))
                    }
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Return",
            okText = "Select / Details",
            lrText = "Day / Card",
            udText = "Tabs / Row",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
