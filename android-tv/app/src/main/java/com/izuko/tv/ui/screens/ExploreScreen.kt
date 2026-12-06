package com.izuko.tv.ui.screens

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.izuko.tv.core.I18n
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend
import com.izuko.tv.ui.widgets.PosterCard
import kotlinx.coroutines.launch

class ExploreController(private val vm: MainViewModel) {
    var zone by mutableStateOf("row0Cards") // "hero" | "row0Header" | "row0Cards" | "row1Header" | "row1Cards"
    var insideBorder by mutableStateOf(false)
    var heroBtnIdx by mutableStateOf(0) // 0:Play, 1:Details, 2:Anime4K, 3:Watchlist
    var row0Col by mutableStateOf(0)
    var row1Col by mutableStateOf(0)

    fun focusDefault() {
        insideBorder = false
        zone = if (vm.trending.isNotEmpty()) "row0Cards" else "hero"
    }

    fun handleKey(key: RemoteKey): Boolean {
        val tCount = vm.trending.size
        val aCount = vm.todayAiring.size
        when (zone) {
            "hero" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Down -> zone = "row0Header"
                        RemoteKey.Ok -> { insideBorder = true; heroBtnIdx = 0 }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> if (heroBtnIdx > 0) heroBtnIdx--
                    RemoteKey.Right -> if (heroBtnIdx < 3) heroBtnIdx++
                    RemoteKey.Down -> { insideBorder = false; zone = "row0Header" }
                    RemoteKey.Ok -> {
                        val hero = vm.trending.firstOrNull() ?: return true
                        when (heroBtnIdx) {
                            0 -> vm.launchPlayback(hero, 1)
                            1 -> vm.openDetails(hero)
                            2 -> vm.toggleAnime4k()
                            3 -> vm.toggleWatchlist(hero)
                        }
                    }
                    else -> {}
                }
                return true
            }
            "row0Header" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> zone = "hero"
                        RemoteKey.Down -> zone = if (tCount > 0) "row0Cards" else "row1Header"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; zone = "hero" }
                    RemoteKey.Down -> { insideBorder = false; zone = if (tCount > 0) "row0Cards" else "row1Header" }
                    RemoteKey.Ok -> { insideBorder = false; vm.openCategoryGrid(I18n.t(vm.config.lang, "trending"), vm.trending) }
                    else -> {}
                }
                return true
            }
            "row0Cards" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (row0Col <= 0) return false
                        row0Col--
                    }
                    RemoteKey.Right -> if (row0Col + 1 < tCount) row0Col++
                    RemoteKey.Up -> zone = "row0Header"
                    RemoteKey.Down -> zone = "row1Header"
                    RemoteKey.Ok -> vm.trending.getOrNull(row0Col)?.let { vm.openDetails(it) }
                    else -> {}
                }
                return true
            }
            "row1Header" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> zone = if (tCount > 0) "row0Cards" else "row0Header"
                        RemoteKey.Down -> if (aCount > 0) zone = "row1Cards"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; zone = if (tCount > 0) "row0Cards" else "row0Header" }
                    RemoteKey.Down -> { insideBorder = false; if (aCount > 0) zone = "row1Cards" }
                    RemoteKey.Ok -> {
                        insideBorder = false
                        vm.selectNavTab(com.izuko.tv.model.NavTab.Schedule)
                    }
                    else -> {}
                }
                return true
            }
            "row1Cards" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (row1Col <= 0) return false
                        row1Col--
                    }
                    RemoteKey.Right -> if (row1Col + 1 < aCount) row1Col++
                    RemoteKey.Up -> zone = "row1Header"
                    RemoteKey.Ok -> vm.todayAiring.getOrNull(row1Col)?.let { vm.openDetails(it) }
                    else -> {}
                }
                return true
            }
        }
        return true
    }
}

@Composable
fun ExploreScreen(vm: MainViewModel, ctrl: ExploreController, isContentFocused: Boolean) {
    val hero = vm.trending.firstOrNull()
    val row0ListState = rememberLazyListState()
    val row1ListState = rememberLazyListState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(ctrl.row0Col, vm.trending.size) {
        if (vm.trending.isNotEmpty()) {
            scope.launch { row0ListState.animateScrollToItem(ctrl.row0Col.coerceIn(0, vm.trending.lastIndex)) }
        }
    }
    LaunchedEffect(ctrl.row1Col, vm.todayAiring.size) {
        if (vm.todayAiring.isNotEmpty()) {
            scope.launch { row1ListState.animateScrollToItem(ctrl.row1Col.coerceIn(0, vm.todayAiring.lastIndex)) }
        }
    }

    val scrollY by animateDpAsState(
        targetValue = when {
            isContentFocused && (ctrl.zone == "row1Header" || ctrl.zone == "row1Cards") -> (-520).dp
            else -> 0.dp
        },
        label = "exploreScroll"
    )

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .offset(y = scrollY)
                .padding(start = 40.dp, end = 40.dp, top = 20.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            // 1. Hero Cinema Panel Border (1560 x 304)
            val heroBorderFoc = isContentFocused && ctrl.zone == "hero" && !ctrl.insideBorder
            Box(
                modifier = Modifier
                    .size(1560.dp, 304.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(
                        Brush.linearGradient(
                            listOf(Color(0xFF1E3A8A), CinemaColors.BgContainer, CinemaColors.BgVoid)
                        )
                    )
                    .border(
                        width = if (heroBorderFoc) 3.5.dp else 2.dp,
                        color = if (heroBorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell,
                        shape = RoundedCornerShape(24.dp)
                    )
            ) {
                if (hero?.posterUrl?.isNotBlank() == true) {
                    AsyncImage(
                        model = hero.posterUrl,
                        contentDescription = hero.title,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .align(Alignment.CenterEnd)
                            .width(680.dp)
                            .fillMaxHeight()
                    )
                }
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.horizontalGradient(
                                0.0f to Color(0xF2090B10),
                                0.45f to Color(0xCC090B10),
                                1.0f to Color(0x336C8CFF)
                            )
                        )
                )

                Column(
                    modifier = Modifier
                        .align(Alignment.CenterStart)
                        .widthIn(max = 980.dp)
                        .padding(horizontal = 36.dp, vertical = 20.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color(0xF2151B28))
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .padding(horizontal = 12.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(Icons.Rounded.Star, null, tint = CinemaColors.RatingAmber, modifier = Modifier.size(15.dp))
                            Text(
                                "BGM ${hero?.scoreText?.ifBlank { "9.3" } ?: "9.3"}",
                                style = cinemaTextStyle(13.sp, CinemaColors.TextWhite, bold = true)
                            )
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color(0xF2151B28))
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .padding(horizontal = 12.dp, vertical = 5.dp)
                        ) {
                            Text(
                                "${hero?.year ?: 2024} • ${hero?.totalEpisodes ?: 24} Eps • 1080p",
                                style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200)
                            )
                        }
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.StatusOnlineTint)
                                .border(1.dp, Color(0x4D34D399), RoundedCornerShape(999.dp))
                                .padding(horizontal = 12.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Box(Modifier.size(8.dp).clip(CircleShape).background(CinemaColors.StatusOnline))
                            Text(
                                if (vm.health.pcOnline) "${vm.health.pcName} + HIP Ready" else "5 Standalone Sources Active",
                                style = cinemaTextStyle(12.sp, CinemaColors.StatusOnline)
                            )
                        }
                    }

                    Text(
                        text = hero?.title ?: "HCT TV Cinema",
                        style = cinemaTextStyle(42.sp, CinemaColors.TextWhite, bold = true),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = hero?.originalTitle?.ifBlank { hero.subtitle } ?: "精选热门动画",
                        style = cinemaTextStyle(15.sp, CinemaColors.AccentPrimary),
                        maxLines = 1
                    )
                    Text(
                        text = hero?.synopsis?.ifBlank { "10-foot Android TV anime theater powered by Bangumi + Companion + ExoPlayer." } ?: "",
                        style = cinemaTextStyle(16.sp, CinemaColors.TextSlate200),
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis
                    )

                    Row(horizontalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.padding(top = 4.dp)) {
                        val activeHeroBtn = if (isContentFocused && ctrl.zone == "hero" && ctrl.insideBorder) ctrl.heroBtnIdx else -1
                        val playFoc = activeHeroBtn == 0
                        Row(
                            modifier = Modifier
                                .shadow(if (playFoc) 22.dp else 12.dp, RoundedCornerShape(999.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (playFoc) CinemaColors.AccentFocus else CinemaColors.AccentPrimary)
                                .border(if (playFoc) 2.dp else 1.dp, Color(0xFFB6C4FF), RoundedCornerShape(999.dp))
                                .clickable { hero?.let { vm.launchPlayback(it, 1) } }
                                .padding(horizontal = 24.dp, vertical = 11.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Icon(Icons.Rounded.PlayArrow, null, tint = CinemaColors.TextOnPrimary, modifier = Modifier.size(20.dp))
                            Text(I18n.t(vm.config.lang, "play"), style = cinemaTextStyle(16.sp, CinemaColors.TextOnPrimary, bold = true))
                        }

                        val detFoc = activeHeroBtn == 1
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (detFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (detFoc) 2.dp else 1.dp, if (detFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { hero?.let { vm.openDetails(it) } }
                                .padding(horizontal = 22.dp, vertical = 11.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Icon(Icons.Rounded.MovieFilter, null, tint = if (detFoc) CinemaColors.TextOnPrimary else Color.White, modifier = Modifier.size(18.dp))
                            Text("Details & Sources", style = cinemaTextStyle(15.sp, if (detFoc) CinemaColors.TextOnPrimary else Color.White, bold = detFoc))
                        }

                        val srFoc = activeHeroBtn == 2
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (srFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (srFoc) 2.dp else 1.dp, if (srFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { vm.toggleAnime4k() }
                                .padding(horizontal = 20.dp, vertical = 11.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Box(
                                Modifier
                                    .size(9.dp)
                                    .clip(CircleShape)
                                    .background(if (vm.config.srEnabled) CinemaColors.StatusOnline else CinemaColors.TextSlate500)
                            )
                            Text(
                                I18n.t(vm.config.lang, if (vm.config.srEnabled) "srToggleOn" else "srToggleOff"),
                                style = cinemaTextStyle(15.sp, if (srFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = srFoc)
                            )
                        }

                        val wlFoc = activeHeroBtn == 3
                        val inWl = hero != null && vm.isInWatchlist(hero.id)
                        Box(
                            modifier = Modifier
                                .size(46.dp)
                                .clip(CircleShape)
                                .background(if (wlFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (wlFoc) 2.dp else 1.dp, if (wlFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, CircleShape)
                                .clickable { hero?.let { vm.toggleWatchlist(it) } },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = if (inWl) Icons.Rounded.BookmarkAdded else Icons.Rounded.BookmarkBorder,
                                contentDescription = null,
                                tint = if (wlFoc) CinemaColors.TextOnPrimary else if (inWl) CinemaColors.AccentPrimary else Color.White,
                                modifier = Modifier.size(22.dp)
                            )
                        }
                    }
                }
            }

            // 2. Row 0 Section Header Border: Trending Anime (Clean open header per Stitch 01)
            val r0BorderFoc = isContentFocused && ctrl.zone == "row0Header" && !ctrl.insideBorder
            val r0BtnFoc = isContentFocused && ctrl.zone == "row0Header" && ctrl.insideBorder
            Row(
                modifier = Modifier
                    .size(1560.dp, 54.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (r0BorderFoc) CinemaColors.BgContainerHigh else Color.Transparent)
                    .border(if (r0BorderFoc) 2.5.dp else 1.dp, if (r0BorderFoc) CinemaColors.AccentPrimary else Color.Transparent, RoundedCornerShape(14.dp))
                    .padding(horizontal = if (r0BorderFoc) 16.dp else 4.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box(Modifier.size(8.dp, 28.dp).clip(RoundedCornerShape(4.dp)).background(CinemaColors.AccentPrimary))
                    Text("${I18n.t(vm.config.lang, "trending")} · 本季熱門", style = cinemaTextStyle(28.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 4.dp)
                    ) {
                        Text(
                            if (isContentFocused && ctrl.zone == "row0Cards" && vm.trending.isNotEmpty())
                                "ROW 1 OF 2 · COL ${ctrl.row0Col + 1}/${vm.trending.size}"
                            else "ROW 1 OF 2",
                            style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300, bold = true)
                        )
                    }
                }
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (r0BtnFoc) CinemaColors.AccentPrimary else Color.Transparent)
                        .border(if (r0BtnFoc) 1.5.dp else 0.dp, if (r0BtnFoc) CinemaColors.AccentFocus else Color.Transparent, RoundedCornerShape(999.dp))
                        .clickable { vm.openCategoryGrid(I18n.t(vm.config.lang, "trending"), vm.trending) }
                        .padding(horizontal = 16.dp, vertical = 7.dp)
                ) {
                    Text(
                        "${I18n.t(vm.config.lang, "viewAll")} (${vm.trending.size}) →",
                        style = cinemaTextStyle(15.sp, if (r0BtnFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = true)
                    )
                }
            }

            // 3. Row 0 Poster Cards
            LazyRow(
                state = row0ListState,
                modifier = Modifier
                    .width(1560.dp)
                    .height(528.dp),
                contentPadding = PaddingValues(horizontal = 12.dp, vertical = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(20.dp)
            ) {
                itemsIndexed(vm.trending) { idx, item ->
                    PosterCard(
                        item = item,
                        isFocused = isContentFocused && ctrl.zone == "row0Cards" && idx == ctrl.row0Col,
                        onClick = { ctrl.row0Col = idx; ctrl.zone = "row0Cards"; vm.openDetails(item) }
                    )
                }
            }

            // 4. Row 1 Section Header Border: Airing Today (Clean open header per Stitch 01)
            val r1BorderFoc = isContentFocused && ctrl.zone == "row1Header" && !ctrl.insideBorder
            val r1BtnFoc = isContentFocused && ctrl.zone == "row1Header" && ctrl.insideBorder
            Row(
                modifier = Modifier
                    .size(1560.dp, 54.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (r1BorderFoc) CinemaColors.BgContainerHigh else Color.Transparent)
                    .border(if (r1BorderFoc) 2.5.dp else 1.dp, if (r1BorderFoc) CinemaColors.StatusOnline else Color.Transparent, RoundedCornerShape(14.dp))
                    .padding(horizontal = if (r1BorderFoc) 16.dp else 4.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box(Modifier.size(8.dp, 26.dp).clip(RoundedCornerShape(4.dp)).background(CinemaColors.StatusOnline))
                    Text("${I18n.t(vm.config.lang, "todayAiring")} · 今日更新", style = cinemaTextStyle(25.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 4.dp)
                    ) {
                        Text(
                            if (isContentFocused && ctrl.zone == "row1Cards" && vm.todayAiring.isNotEmpty())
                                "ROW 2 OF 2 · COL ${ctrl.row1Col + 1}/${vm.todayAiring.size}"
                            else "ROW 2 OF 2",
                            style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300, bold = true)
                        )
                    }
                }
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (r1BtnFoc) CinemaColors.AccentPrimary else Color.Transparent)
                        .border(if (r1BtnFoc) 1.5.dp else 0.dp, if (r1BtnFoc) CinemaColors.AccentFocus else Color.Transparent, RoundedCornerShape(999.dp))
                        .clickable { vm.selectNavTab(com.izuko.tv.model.NavTab.Schedule) }
                        .padding(horizontal = 16.dp, vertical = 7.dp)
                ) {
                    Text(
                        "${I18n.t(vm.config.lang, "viewSchedule")} (${vm.todayAiring.size}) →",
                        style = cinemaTextStyle(15.sp, if (r1BtnFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = true)
                    )
                }
            }

            // 5. Row 1 Poster Cards
            LazyRow(
                state = row1ListState,
                modifier = Modifier
                    .width(1560.dp)
                    .height(528.dp),
                contentPadding = PaddingValues(horizontal = 12.dp, vertical = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(20.dp)
            ) {
                itemsIndexed(vm.todayAiring) { idx, item ->
                    PosterCard(
                        item = item,
                        isFocused = isContentFocused && ctrl.zone == "row1Cards" && idx == ctrl.row1Col,
                        onClick = { ctrl.row1Col = idx; ctrl.zone = "row1Cards"; vm.openDetails(item) }
                    )
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Return",
            okText = "Play / Details",
            lrText = "Browse",
            udText = "Sections",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
