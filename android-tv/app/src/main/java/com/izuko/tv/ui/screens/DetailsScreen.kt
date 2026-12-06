package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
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
import com.izuko.tv.model.*
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend

class DetailsController(private val vm: MainViewModel) {
    var focusZone by mutableStateOf("episodes") // "backBtn" | "actions" | "sourcesHeader" | "sourcesList" | "subList" | "episodesHeader" | "episodes"
    var insideBorder by mutableStateOf(false)
    var actionIdx by mutableStateOf(0) // 0:Play, 1:Anime4K, 2:Watchlist, 3:Download
    var sourceGroupIdx by mutableStateOf(0)
    var selectedMatchIdx by mutableStateOf(0)
    var subMirrorIdx by mutableStateOf(0)
    var epHeaderIdx by mutableStateOf(0) // 0:All, 1:SP, 2:Page
    var showSpecials by mutableStateOf(false)
    var epPage by mutableStateOf(0)
    var epSlotIdx by mutableStateOf(0) // 0..15 within 8x2 page
    var sourcesExpanded by mutableStateOf(true)

    fun groupedSources(): List<SourceGroupItem> {
        val raw = vm.detailsSources
        if (raw.isEmpty()) {
            return listOf(
                SourceGroupItem("standalone_girigiri", "girigiri愛動漫", "JSON", 42, "1080P", vm.detailsLoadingSources.not(), emptyList()),
                SourceGroupItem("standalone_xifan", "稀饭动漫 Next", "RPC", 58, "1080P", true, emptyList()),
                SourceGroupItem("standalone_yinghuazz", "樱花动漫", "HLS", 74, "1080P", true, emptyList()),
                SourceGroupItem("standalone_ani", "ANi (1080P)", "RSS", 65, "1080P MP4", true, emptyList())
            )
        }
        return raw.groupBy { it.sourceId to it.sourceName }.entries.take(4).map { (pair, matches) ->
            SourceGroupItem(
                sourceId = pair.first,
                sourceName = pair.second,
                engineType = matches.firstOrNull()?.sourceKind ?: "Standalone",
                latencyMs = matches.firstOrNull()?.latencyMs ?: 60,
                quality = if (pair.first == "standalone_ani") "1080P MP4" else "1080P HLS",
                isOnline = true,
                matches = matches
            )
        }
    }

    fun filteredEpisodes(): List<EpisodeItem> {
        val eps = vm.detailsEpisodes
        return if (showSpecials) eps.filter { it.isSpecial } else eps.filter { !it.isSpecial }.ifEmpty { eps }
    }

    fun totalEpPages(): Int = ((filteredEpisodes().size + 15) / 16).coerceAtLeast(1)

    fun pageEpisodes(): List<EpisodeItem> {
        val all = filteredEpisodes()
        val safePage = epPage.coerceIn(0, totalEpPages() - 1)
        return all.drop(safePage * 16).take(16)
    }

    fun resetOnOpen() {
        insideBorder = false
        actionIdx = 0
        sourceGroupIdx = 0
        selectedMatchIdx = 0
        subMirrorIdx = 0
        epHeaderIdx = 0
        showSpecials = false
        epPage = 0
        epSlotIdx = 0
        sourcesExpanded = true
        focusZone = if (vm.detailsEpisodes.isNotEmpty()) "episodes" else "actions"
    }

    fun handleKey(key: RemoteKey): Boolean {
        val anime = vm.detailsAnime ?: return false
        val groups = groupedSources()
        val eps = pageEpisodes()
        when (focusZone) {
            "backBtn" -> {
                when (key) {
                    RemoteKey.Back, RemoteKey.Ok -> vm.closeDetails()
                    RemoteKey.Down -> { insideBorder = false; focusZone = "actions" }
                    else -> {}
                }
                return true
            }
            "actions" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Back -> vm.closeDetails()
                        RemoteKey.Up -> focusZone = "backBtn"
                        RemoteKey.Down -> focusZone = "sourcesHeader"
                        RemoteKey.Ok -> { insideBorder = true; actionIdx = 0 }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> if (actionIdx > 0) actionIdx--
                    RemoteKey.Right -> if (actionIdx < 3) actionIdx++
                    RemoteKey.Up -> { insideBorder = false; focusZone = "backBtn" }
                    RemoteKey.Down -> { insideBorder = false; focusZone = "sourcesHeader" }
                    RemoteKey.Ok -> {
                        when (actionIdx) {
                            0 -> playWithSelectedSource(anime, 1)
                            1 -> vm.toggleAnime4k()
                            2 -> vm.toggleWatchlist(anime)
                            3 -> vm.queueDownload(anime, 1)
                        }
                    }
                    else -> {}
                }
                return true
            }
            "sourcesHeader" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Back -> vm.closeDetails()
                        RemoteKey.Up -> focusZone = "actions"
                        RemoteKey.Down -> focusZone = if (sourcesExpanded) "sourcesList" else "episodesHeader"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; focusZone = "actions" }
                    RemoteKey.Down -> { insideBorder = false; focusZone = if (sourcesExpanded) "sourcesList" else "episodesHeader" }
                    RemoteKey.Ok -> { sourcesExpanded = !sourcesExpanded }
                    else -> {}
                }
                return true
            }
            "sourcesList" -> {
                when (key) {
                    RemoteKey.Back -> focusZone = "sourcesHeader"
                    RemoteKey.Left -> if (sourceGroupIdx > 0) {
                        sourceGroupIdx--
                        subMirrorIdx = 0
                    }
                    RemoteKey.Right -> if (sourceGroupIdx + 1 < groups.size) {
                        sourceGroupIdx++
                        subMirrorIdx = 0
                    }
                    RemoteKey.Up -> focusZone = "sourcesHeader"
                    RemoteKey.Down -> {
                        val subCnt = groups.getOrNull(sourceGroupIdx)?.matches?.size ?: 0
                        focusZone = if (subCnt > 0) "subList" else "episodesHeader"
                    }
                    RemoteKey.Ok -> {
                        selectedMatchIdx = sourceGroupIdx
                        vm.showToast("Source Group: ${groups.getOrNull(sourceGroupIdx)?.sourceName ?: "Auto"}")
                    }
                    else -> {}
                }
                return true
            }
            "subList" -> {
                val mirrors = groups.getOrNull(sourceGroupIdx)?.matches.orEmpty()
                when (key) {
                    RemoteKey.Back -> focusZone = "sourcesList"
                    RemoteKey.Left -> if (subMirrorIdx > 0) subMirrorIdx--
                    RemoteKey.Right -> if (subMirrorIdx + 1 < mirrors.size) subMirrorIdx++
                    RemoteKey.Up -> focusZone = "sourcesList"
                    RemoteKey.Down -> focusZone = "episodesHeader"
                    RemoteKey.Ok -> {
                        mirrors.getOrNull(subMirrorIdx)?.let { m ->
                            selectedMatchIdx = sourceGroupIdx
                            vm.showToast("Mirror selected: ${m.sourceName} · ${m.roadName}")
                        }
                    }
                    else -> {}
                }
                return true
            }
            "episodesHeader" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Back -> vm.closeDetails()
                        RemoteKey.Up -> focusZone = if (sourcesExpanded) {
                            val subCnt = groups.getOrNull(sourceGroupIdx)?.matches?.size ?: 0
                            if (subCnt > 0) "subList" else "sourcesList"
                        } else "sourcesHeader"
                        RemoteKey.Down -> if (eps.isNotEmpty()) focusZone = "episodes"
                        RemoteKey.Ok -> { insideBorder = true; epHeaderIdx = 0 }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> if (epHeaderIdx > 0) epHeaderIdx--
                    RemoteKey.Right -> if (epHeaderIdx < 2) epHeaderIdx++
                    RemoteKey.Up -> { insideBorder = false; focusZone = if (sourcesExpanded) "sourcesList" else "sourcesHeader" }
                    RemoteKey.Down -> { insideBorder = false; if (eps.isNotEmpty()) focusZone = "episodes" }
                    RemoteKey.Ok -> {
                        when (epHeaderIdx) {
                            0 -> { showSpecials = false; epPage = 0; epSlotIdx = 0 }
                            1 -> { showSpecials = true; epPage = 0; epSlotIdx = 0 }
                            2 -> { epPage = (epPage + 1) % totalEpPages(); epSlotIdx = 0 }
                        }
                    }
                    else -> {}
                }
                return true
            }
            "episodes" -> {
                when (key) {
                    RemoteKey.Back -> vm.closeDetails()
                    RemoteKey.Left -> if (epSlotIdx % 8 > 0) epSlotIdx--
                    RemoteKey.Right -> if (epSlotIdx + 1 < eps.size && epSlotIdx % 8 < 7) epSlotIdx++
                    RemoteKey.Up -> {
                        if (epSlotIdx < 8) focusZone = "episodesHeader" else epSlotIdx -= 8
                    }
                    RemoteKey.Down -> if (epSlotIdx + 8 < eps.size) epSlotIdx += 8
                    RemoteKey.Ok -> {
                        val ep = eps.getOrNull(epSlotIdx) ?: return true
                        playWithSelectedSource(anime, ep.sort)
                    }
                    else -> {}
                }
                return true
            }
        }
        return true
    }

    fun playWithSelectedSource(anime: AnimeItem, epNum: Int) {
        val groups = groupedSources()
        val chosenGroup = groups.getOrNull(selectedMatchIdx) ?: groups.getOrNull(sourceGroupIdx)
        val mirror = chosenGroup?.matches?.getOrNull(subMirrorIdx) ?: chosenGroup?.matches?.firstOrNull()
        val rawRef = mirror?.episodes?.firstOrNull { it.episodeNumber == epNum }?.rawRef
            ?: mirror?.episodes?.getOrNull(epNum - 1)?.rawRef
            ?: ""
        vm.launchPlayback(
            anime = anime,
            epNum = epNum,
            episodesList = vm.detailsEpisodes,
            preferredSourceId = mirror?.sourceId ?: chosenGroup?.sourceId.orEmpty(),
            preferredRawRef = rawRef
        )
    }
}

@Composable
fun DetailsScreen(vm: MainViewModel, ctrl: DetailsController) {
    val anime = vm.detailsAnime ?: return
    val groups = ctrl.groupedSources()
    val focusedGroup = groups.getOrNull(ctrl.sourceGroupIdx)
    val mirrors = focusedGroup?.matches.orEmpty()
    val eps = ctrl.pageEpisodes()

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(CinemaColors.BgVoid)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Brush.linearGradient(listOf(anime.posterAccentTop.copy(alpha = 0.22f), CinemaColors.BgVoid)))
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 48.dp, end = 48.dp, top = 22.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            // 1. Top Nav & Telemetry Pills
            Row(
                modifier = Modifier.fillMaxWidth().height(40.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                val backFoc = ctrl.focusZone == "backBtn"
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (backFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (backFoc) 2.dp else 1.dp, if (backFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable { vm.closeDetails() }
                        .padding(horizontal = 18.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, null, tint = if (backFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate100, modifier = Modifier.size(18.dp))
                    Text("Back · 返回", style = cinemaTextStyle(14.sp, if (backFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate100, bold = backFoc))
                }

                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 16.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Box(Modifier.size(10.dp).clip(CircleShape).background(if (vm.health.pcOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn))
                        Text(
                            if (vm.health.pcOnline) "PC Online · ${vm.health.pcName}" else "Standalone · 5 Sources",
                            style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200)
                        )
                    }
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 16.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Icon(Icons.Rounded.Wifi, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(16.dp))
                        Text(if (vm.health.pcOnline) "LAN Connected" else "Wi-Fi Direct", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate300))
                    }
                }
            }

            // 2. Hero Panel Border (1824 x 232)
            val heroBorderFoc = ctrl.focusZone == "actions" && !ctrl.insideBorder
            Row(
                modifier = Modifier
                    .size(1824.dp, 232.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(CinemaColors.BgSurface)
                    .border(if (heroBorderFoc) 3.dp else 1.5.dp, if (heroBorderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(18.dp))
                    .padding(18.dp),
                horizontalArrangement = Arrangement.spacedBy(24.dp)
            ) {
                // 2:3 Poster
                Box(
                    modifier = Modifier
                        .size(134.dp, 196.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(Brush.verticalGradient(listOf(anime.posterAccentTop, CinemaColors.BgVoid)))
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(12.dp))
                ) {
                    Text(anime.kanjiBadge, style = cinemaTextStyle(26.sp, Color(0x80FFFFFF), bold = true), modifier = Modifier.align(Alignment.Center))
                    if (anime.posterUrl.isNotBlank()) {
                        AsyncImage(model = anime.posterUrl, contentDescription = anime.title, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                    }
                    if (anime.score > 0.0) {
                        Row(
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .padding(6.dp)
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.BgSurfaceOverlay90)
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            Icon(Icons.Rounded.Star, null, tint = CinemaColors.RatingAmber, modifier = Modifier.size(12.dp))
                            Text(anime.scoreText.ifBlank { String.format("%.1f", anime.score) }, style = cinemaTextStyle(12.sp, Color.White, bold = true))
                        }
                    }
                }

                // Metadata + Actions
                Column(
                    modifier = Modifier.weight(1f).fillMaxHeight(),
                    verticalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        PillChip("${anime.year} · ${vm.detailsEpisodes.size} Eps", CinemaColors.TextSlate300)
                        PillChip(if (anime.isCachedOnDisk) "Disk Direct" else "1080P Stream", CinemaColors.StatusOnline)
                        PillChip(if (vm.config.audioFlac) "FLAC Audio" else "AAC Stereo", CinemaColors.TextSlate200)
                        PillChip("Bangumi + 5 Standalone", CinemaColors.AccentPrimary)
                    }

                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text(anime.title, style = cinemaTextStyle(30.sp, CinemaColors.TextWhite, bold = true), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        if (anime.originalTitle.isNotBlank() && anime.originalTitle != anime.title) {
                            Text(anime.originalTitle, style = cinemaTextStyle(15.sp, CinemaColors.AccentPrimary), maxLines = 1)
                        }
                    }

                    Text(
                        anime.synopsis.ifBlank { "Click Play or pick any episode below to stream immediately." },
                        style = cinemaTextStyle(15.sp, CinemaColors.TextSlate300),
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis
                    )

                    // 4 Action Buttons
                    val actFoc = if (ctrl.focusZone == "actions" && ctrl.insideBorder) ctrl.actionIdx else -1
                    val inWl = vm.isInWatchlist(anime.id)
                    Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        DetailActionBtn(
                            label = if (vm.config.srEnabled && vm.health.pcOnline) I18n.t(vm.config.lang, "playSr") else I18n.t(vm.config.lang, "play"),
                            focused = actFoc == 0,
                            primary = true,
                            onClick = { ctrl.playWithSelectedSource(anime, 1) }
                        )
                        DetailActionBtn(
                            label = I18n.t(vm.config.lang, if (vm.config.srEnabled) "srToggleOn" else "srToggleOff"),
                            focused = actFoc == 1,
                            primary = false,
                            onClick = { vm.toggleAnime4k() }
                        )
                        DetailActionBtn(
                            label = I18n.t(vm.config.lang, if (inWl) "removeWatchlist" else "addWatchlist"),
                            focused = actFoc == 2,
                            primary = false,
                            onClick = { vm.toggleWatchlist(anime) }
                        )
                        DetailActionBtn(
                            label = I18n.t(vm.config.lang, "downloadToPeer"),
                            focused = actFoc == 3,
                            primary = false,
                            onClick = { vm.queueDownload(anime, 1) }
                        )
                    }
                }
            }

            // 3. Sources Header Border
            val srcHdrFoc = ctrl.focusZone == "sourcesHeader" && !ctrl.insideBorder
            val srcToggleFoc = ctrl.focusZone == "sourcesHeader" && ctrl.insideBorder
            Row(
                modifier = Modifier
                    .size(1824.dp, 48.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (srcHdrFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (srcHdrFoc) 3.dp else 1.5.dp, if (srcHdrFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                    .padding(horizontal = 18.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Icon(Icons.Rounded.Dns, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(18.dp))
                    Text(
                        if (vm.detailsLoadingSources) "Matched Sources (Searching...) · 搜尋片源中" else "Matched Sources (${vm.detailsSources.size}) · 已配對片源",
                        style = cinemaTextStyle(16.sp, CinemaColors.TextSlate100, bold = true)
                    )
                    PillChip("Active: ${groups.getOrNull(ctrl.selectedMatchIdx)?.sourceName ?: "Auto"}", CinemaColors.StatusOnline)
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Text("◀ ▶ Group cards auto-update mirrors below · ▼ Sublist · ▼ Episodes", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (srcToggleFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                            .border(if (srcToggleFoc) 2.dp else 1.dp, if (srcToggleFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable { ctrl.sourcesExpanded = !ctrl.sourcesExpanded }
                            .padding(horizontal = 14.dp, vertical = 5.dp)
                    ) {
                        Text(if (ctrl.sourcesExpanded) "Expanded ▾" else "Collapsed ▸", style = cinemaTextStyle(12.sp, if (srcToggleFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = srcToggleFoc))
                    }
                }
            }

            // 4. 4-Column Source Group Cards + Auto-Synced SubList
            if (ctrl.sourcesExpanded) {
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp), modifier = Modifier.height(108.dp)) {
                    for (idx in 0 until 4) {
                        val grp = groups.getOrNull(idx)
                        if (grp != null) {
                            val focused = ctrl.focusZone == "sourcesList" && ctrl.sourceGroupIdx == idx
                            val chosen = ctrl.selectedMatchIdx == idx
                            Column(
                                modifier = Modifier
                                    .size(444.dp, 108.dp)
                                    .then(
                                        if (focused) Modifier.shadow(18.dp, RoundedCornerShape(14.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                                        else Modifier
                                    )
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (focused) CinemaColors.BgContainerHigh else CinemaColors.BgSurface)
                                    .border(if (focused) 2.5.dp else 1.dp, if (focused) CinemaColors.AccentPrimary else if (chosen) CinemaColors.StatusOnline else CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                                    .clickable { ctrl.sourceGroupIdx = idx; ctrl.selectedMatchIdx = idx; ctrl.subMirrorIdx = 0 }
                                    .padding(horizontal = 16.dp, vertical = 12.dp),
                                verticalArrangement = Arrangement.SpaceBetween
                            ) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text(grp.sourceName, style = cinemaTextStyle(16.sp, CinemaColors.TextWhite, bold = true), maxLines = 1)
                                    Text("${grp.matches.size} lines · ${grp.latencyMs}ms", style = cinemaTextStyle(12.sp, CinemaColors.StatusOnline))
                                }
                                Text("${grp.engineType.uppercase()} · ${grp.quality}", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate300))
                            }
                        } else {
                            Spacer(Modifier.size(444.dp, 108.dp))
                        }
                    }
                }

                // Auto-syncing Group Mirrors SubList
                Row(
                    modifier = Modifier
                        .size(1824.dp, 46.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(CinemaColors.BgSurface)
                        .border(if (ctrl.focusZone == "subList") 2.dp else 1.dp, if (ctrl.focusZone == "subList") CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                        .padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text("GROUP MIRRORS:", style = cinemaTextStyle(12.sp, CinemaColors.AccentPrimary, bold = true))
                    if (mirrors.isEmpty()) {
                        Text(if (vm.detailsLoadingSources) "Querying mirror lines..." else "Auto-resolve ready on Play", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400))
                    } else {
                        mirrors.take(6).forEachIndexed { idx, m ->
                            val subFoc = ctrl.focusZone == "subList" && ctrl.subMirrorIdx == idx
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(if (subFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                    .border(if (subFoc) 2.dp else 1.dp, if (subFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                    .clickable { ctrl.subMirrorIdx = idx; ctrl.selectedMatchIdx = ctrl.sourceGroupIdx }
                                    .padding(horizontal = 12.dp, vertical = 4.dp)
                            ) {
                                Text("${m.roadName} (${m.epCount} eps)", style = cinemaTextStyle(12.sp, if (subFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = subFoc))
                            }
                        }
                    }
                }
            }

            // 5. Episodes Header Border
            val epHdrFoc = ctrl.focusZone == "episodesHeader" && !ctrl.insideBorder
            val epBtnIdx = if (ctrl.focusZone == "episodesHeader" && ctrl.insideBorder) ctrl.epHeaderIdx else -1
            Row(
                modifier = Modifier
                    .size(1824.dp, 44.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (epHdrFoc) CinemaColors.BgContainerHigh else CinemaColors.BgHeaderBar)
                    .border(if (epHdrFoc) 3.dp else 1.5.dp, if (epHdrFoc) CinemaColors.AccentPrimary else CinemaColors.BorderShell, RoundedCornerShape(12.dp))
                    .padding(horizontal = 18.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(10.dp, 24.dp).clip(RoundedCornerShape(5.dp)).background(CinemaColors.AccentPrimary))
                    Text("Episodes · 分集選單", style = cinemaTextStyle(18.sp, CinemaColors.TextWhite, bold = true))
                    PillChip("${ctrl.filteredEpisodes().size} EPISODES", CinemaColors.TextSlate300)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    HeaderMiniBtn("All Episodes", focused = epBtnIdx == 0, active = !ctrl.showSpecials) { ctrl.showSpecials = false; ctrl.epPage = 0 }
                    HeaderMiniBtn("Extras / SP", focused = epBtnIdx == 1, active = ctrl.showSpecials) { ctrl.showSpecials = true; ctrl.epPage = 0 }
                    HeaderMiniBtn("Page ${ctrl.epPage + 1}/${ctrl.totalEpPages()} ▸", focused = epBtnIdx == 2, active = false) {
                        ctrl.epPage = (ctrl.epPage + 1) % ctrl.totalEpPages()
                        ctrl.epSlotIdx = 0
                    }
                }
            }

            // 6. 8x2 Paged Episode Grid (16 per page)
            if (eps.isNotEmpty()) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    for (r in 0..1) {
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            for (c in 0..7) {
                                val slot = r * 8 + c
                                val ep = eps.getOrNull(slot)
                                if (ep != null) {
                                    val foc = ctrl.focusZone == "episodes" && ctrl.epSlotIdx == slot
                                    Column(
                                        modifier = Modifier
                                            .size(217.dp, 74.dp)
                                            .then(
                                                if (foc) Modifier.shadow(16.dp, RoundedCornerShape(12.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                                                else Modifier
                                            )
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(if (foc) Color(0xFF1A2338) else CinemaColors.BgContainer)
                                            .border(if (foc) 2.dp else 1.dp, if (foc) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(12.dp))
                                            .clickable { ctrl.epSlotIdx = slot; ctrl.playWithSelectedSource(anime, ep.sort) }
                                            .padding(horizontal = 14.dp, vertical = 10.dp),
                                        verticalArrangement = Arrangement.SpaceBetween
                                    ) {
                                        Text("EP ${ep.sort}", style = cinemaTextStyle(15.sp, if (foc) CinemaColors.AccentFocus else CinemaColors.TextWhite, bold = true))
                                        Text(ep.title, style = cinemaTextStyle(12.sp, if (foc) Color.White else CinemaColors.TextSlate300), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    }
                                } else {
                                    Spacer(Modifier.size(217.dp, 74.dp))
                                }
                            }
                        }
                    }
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Back to Browse",
            okText = "Play / Enter Border",
            lrText = "Sources / Episodes",
            udText = "Sections",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .padding(bottom = 16.dp)
        )
    }
}

@Composable
private fun PillChip(text: String, color: Color) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(CinemaColors.BgContainer)
            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
            .padding(horizontal = 12.dp, vertical = 4.dp)
    ) {
        Text(text, style = cinemaTextStyle(12.sp, color))
    }
}

@Composable
private fun DetailActionBtn(label: String, focused: Boolean, primary: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .then(
                if (focused || primary) Modifier.shadow(if (focused) 20.dp else 10.dp, RoundedCornerShape(999.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                else Modifier
            )
            .clip(RoundedCornerShape(999.dp))
            .background(if (focused || primary) (if (focused) CinemaColors.AccentFocus else CinemaColors.AccentPrimary) else CinemaColors.BgContainer)
            .border(if (focused) 2.dp else 1.dp, if (focused) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 20.dp, vertical = 10.dp)
    ) {
        Text(label, style = cinemaTextStyle(14.sp, if (focused || primary) CinemaColors.TextOnPrimary else Color.White, bold = focused || primary))
    }
}

@Composable
private fun HeaderMiniBtn(label: String, focused: Boolean, active: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(if (focused || active) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
            .border(if (focused) 2.dp else 1.dp, if (focused) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 5.dp)
    ) {
        Text(label, style = cinemaTextStyle(12.sp, if (focused || active) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = focused || active))
    }
}
