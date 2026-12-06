package com.izuko.tv.ui

import android.app.Application
import android.widget.Toast
import androidx.compose.runtime.*
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.izuko.tv.core.AppStore
import com.izuko.tv.core.I18n
import com.izuko.tv.model.*
import com.izuko.tv.network.*
import com.izuko.tv.ui.widgets.CinemaModalState
import com.izuko.tv.ui.widgets.NativeTextInputState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.Calendar

class MainViewModel(application: Application) : AndroidViewModel(application) {
    val store = AppStore(application)
    val textInputState = NativeTextInputState()
    val modalState = CinemaModalState()
    var isInlineTextEditing by mutableStateOf(false)

    var config by mutableStateOf(store.loadConfig())
    var health by mutableStateOf(PeerHealthState(pcName = config.pcHostName))

    var bootActive by mutableStateOf(true)
    var bootProgress by mutableStateOf(0.25f)
    var bootPcStatus by mutableStateOf("probing")
    var bootPhoneStatus by mutableStateOf("probing")
    var bootCatalogDetail by mutableStateOf("Syncing Bangumi + Standalone")

    var activeTab by mutableStateOf(NavTab.Explore)
    var focusOnRail by mutableStateOf(false)
    var railCursorIdx by mutableStateOf(0)

    var showCategoryGrid by mutableStateOf(false)
    var categoryTitle by mutableStateOf("Trending Anime")
    var categoryItems by mutableStateOf<List<AnimeItem>>(emptyList())

    var showSourceSync by mutableStateOf(false)
    var detailsAnime by mutableStateOf<AnimeItem?>(null)
    var detailsEpisodes by mutableStateOf<List<EpisodeItem>>(emptyList())
    var detailsSources by mutableStateOf<List<SourceMatch>>(emptyList())
    var detailsLoadingSources by mutableStateOf(false)

    var playerSession by mutableStateOf<ActivePlayerSession?>(null)
    var danmakuComments by mutableStateOf<List<DanmakuComment>>(emptyList())

    var trending by mutableStateOf<List<AnimeItem>>(emptyList())
    var todayAiring by mutableStateOf<List<AnimeItem>>(emptyList())
    var scheduleDays by mutableStateOf<Map<Int, List<AnimeItem>>>(emptyMap())
    var searchResults by mutableStateOf<List<AnimeItem>>(emptyList())
    var searchQuery by mutableStateOf("")

    var watchlist by mutableStateOf(store.loadWatchlist())
    var watchHistory by mutableStateOf(store.loadHistory())
    var bgmCollections by mutableStateOf<List<AnimeItem>>(emptyList())
    var downloads by mutableStateOf<List<DownloadTransferItem>>(emptyList())
    var sourceRules by mutableStateOf(store.loadCustomSources().let { applyDisabled(it) })

    var toastText by mutableStateOf("")
    var showExitToast by mutableStateOf(false)
    private var lastBackAtMs = 0L
    private var toastJob: Job? = null
    private var srHeartbeatJob: Job? = null

    init {
        loadInitialData()
        startHealthLoop()
    }

    private fun applyDisabled(rules: List<SourceRuleStatus>): List<SourceRuleStatus> {
        val disabled = store.loadDisabledSources()
        return rules.map { it.copy(enabled = it.id !in disabled) }
    }

    fun showToast(msg: String) {
        if (msg.isBlank()) return
        toastText = msg
        toastJob?.cancel()
        toastJob = viewModelScope.launch {
            delay(3200)
            toastText = ""
        }
    }

    private fun loadInitialData() {
        viewModelScope.launch {
            bootProgress = 0.45f
            val trend = withContext(Dispatchers.IO) {
                BangumiApi.fetchTrending(config.bgmToken).ifEmpty { BangumiApi.fallbackCatalog() }
            }
            trending = trend
            if (searchResults.isEmpty()) searchResults = trend
            bootProgress = 0.72f

            val cal = withContext(Dispatchers.IO) { BangumiApi.fetchCalendar(config.bgmToken) }
            val todayDow = currentMondayZeroWeekday()
            if (cal.isNotEmpty()) {
                scheduleDays = cal
                todayAiring = cal[todayDow].orEmpty().ifEmpty { trend.take(8) }
            } else {
                val grouped = trend.groupBy { it.weekdayIndex }
                scheduleDays = grouped
                todayAiring = grouped[todayDow].orEmpty().ifEmpty { trend.take(6) }
            }
            bootProgress = 0.92f
            bootCatalogDetail = "${trend.size} Bangumi + 5 Standalone"

            if (config.bgmToken.isNotBlank()) {
                val col = withContext(Dispatchers.IO) { BangumiApi.fetchUserCollections(config.bgmToken) }
                if (col.isNotEmpty()) bgmCollections = col
            }
            delay(250)
            bootProgress = 1.0f
        }
    }

    private fun currentMondayZeroWeekday(): Int {
        val dow = Calendar.getInstance().get(Calendar.DAY_OF_WEEK)
        return when (dow) {
            Calendar.MONDAY -> 0
            Calendar.TUESDAY -> 1
            Calendar.WEDNESDAY -> 2
            Calendar.THURSDAY -> 3
            Calendar.FRIDAY -> 4
            Calendar.SATURDAY -> 5
            else -> 6
        }
    }

    private fun startHealthLoop() {
        viewModelScope.launch {
            if (config.autoDiscoverLan && config.pcUrl.isBlank()) {
                val peers = withContext(Dispatchers.IO) { CompanionClient.discoverLanPeers() }
                if (peers.pcUrl.isNotBlank() || peers.phoneUrl.isNotBlank()) {
                    config = config.copy(
                        pcUrl = peers.pcUrl.ifBlank { config.pcUrl },
                        phoneUrl = peers.phoneUrl.ifBlank { config.phoneUrl }
                    )
                    store.saveConfig(config)
                }
            }
            while (true) {
                val h = withContext(Dispatchers.IO) { CompanionClient.checkHealth(config.pcUrl, config.phoneUrl, store) }
                health = h
                bootPcStatus = if (h.pcOnline) "online" else if (config.pcUrl.isBlank()) "standalone" else "offline"
                bootPhoneStatus = if (h.phoneOnline) "online" else "standby"

                if (h.pcOnline || h.phoneOnline) {
                    val dls = withContext(Dispatchers.IO) { CompanionClient.listDownloads(config.pcUrl, config.phoneUrl, store) }
                    downloads = dls
                    val dlIds = dls.filter { it.isCompleted }.map { it.subjectId }.toSet()
                    if (dlIds.isNotEmpty()) {
                        trending = trending.map { it.copy(isCachedOnDisk = it.id in dlIds) }
                    }
                }
                delay(15000)
            }
        }
    }

    fun dismissBootSplash() {
        bootActive = false
        focusOnRail = false
    }

    fun selectNavTab(tab: NavTab) {
        activeTab = tab
        railCursorIdx = tab.index
        showCategoryGrid = false
        showSourceSync = false
        focusOnRail = false
    }

    fun openCategoryGrid(title: String, items: List<AnimeItem>) {
        categoryTitle = title
        categoryItems = items
        showCategoryGrid = true
        focusOnRail = false
    }

    fun submitSearch(query: String) {
        val clean = query.trim()
        searchQuery = clean
        if (clean.isBlank()) {
            searchResults = trending
            return
        }
        showToast(I18n.t(config.lang, "loading"))
        viewModelScope.launch {
            val hits = withContext(Dispatchers.IO) { BangumiApi.searchSubjects(clean, config.bgmToken) }
            searchResults = hits
        }
    }

    fun openDetails(anime: AnimeItem) {
        detailsAnime = anime
        detailsEpisodes = List(anime.totalEpisodes.coerceIn(1, 24)) { idx ->
            EpisodeItem(sort = idx + 1, title = "Episode ${idx + 1}")
        }
        detailsSources = emptyList()
        detailsLoadingSources = true
        focusOnRail = false

        viewModelScope.launch {
            val (fullSub, eps) = withContext(Dispatchers.IO) {
                BangumiApi.fetchSubjectDetails(anime.id, config.bgmToken)
            }
            if (detailsAnime?.id == anime.id) {
                if (fullSub != null) detailsAnime = fullSub.copy(isCachedOnDisk = anime.isCachedOnDisk)
                if (eps.isNotEmpty()) detailsEpisodes = eps
            }

            val host = config.pcUrl.ifBlank { config.phoneUrl }
            val disabled = store.loadDisabledSources()
            val matches = withContext(Dispatchers.IO) {
                val peerMatches = if (host.isNotBlank()) CompanionClient.searchGroupedSources(host, anime.title, anime.originalTitle) else emptyList()
                val standalone = StandaloneSourcesEngine.searchAllSources(anime.title, anime.originalTitle, disabled)
                peerMatches + standalone
            }
            if (detailsAnime?.id == anime.id) {
                detailsSources = matches
                detailsLoadingSources = false
            }
        }
    }

    fun closeDetails() {
        detailsAnime = null
    }

    fun isInWatchlist(subjectId: Int): Boolean = watchlist.any { it.id == subjectId }

    fun toggleWatchlist(anime: AnimeItem) {
        val current = watchlist.toMutableList()
        val existingIdx = current.indexOfFirst { it.id == anime.id }
        if (existingIdx >= 0) {
            current.removeAt(existingIdx)
            showToast("Removed from Watchlist")
        } else {
            current.add(0, anime.copy(watchlistBucket = "Watching"))
            showToast(I18n.t(config.lang, "removeWatchlist"))
            if (config.bgmToken.isNotBlank()) {
                viewModelScope.launch(Dispatchers.IO) {
                    BangumiApi.updateCollection(anime.id, config.bgmToken, 3)
                }
            }
        }
        watchlist = current
        store.saveWatchlist(current)
    }

    fun clearWatchHistory() {
        watchHistory = emptyList()
        store.saveHistory(emptyList())
        showToast("Watch history cleared")
    }

    fun toggleAnime4k() {
        val next = !config.srEnabled
        config = config.copy(srEnabled = next, srMode = if (next) "on" else "off")
        store.saveConfig(config)
        showToast(I18n.t(config.lang, if (next) "srToggleOn" else "srToggleOff"))
    }

    fun updateConfig(transform: (AppRuntimeConfig) -> AppRuntimeConfig) {
        config = transform(config)
        store.saveConfig(config)
    }

    fun toggleSourceRule(ruleId: String) {
        val disabled = store.loadDisabledSources().toMutableSet()
        if (ruleId in disabled) disabled.remove(ruleId) else disabled.add(ruleId)
        store.saveDisabledSources(disabled)
        sourceRules = applyDisabled(sourceRules)
    }

    fun refreshSourcesFromPeer() {
        showToast("Syncing sources from Companion...")
        viewModelScope.launch {
            val synced = withContext(Dispatchers.IO) { CompanionClient.syncSourcesFromPeer(config.pcUrl, config.phoneUrl, store) }
            if (synced != null) {
                sourceRules = applyDisabled(synced)
                showToast("Synced ${synced.size} sources")
            } else {
                sourceRules = applyDisabled(store.defaultSources())
                showToast("Standalone 5 sources active")
            }
        }
    }

    fun refreshDownloads() {
        viewModelScope.launch {
            val list = withContext(Dispatchers.IO) { CompanionClient.listDownloads(config.pcUrl, config.phoneUrl, store) }
            downloads = list
            showToast(if (list.isEmpty()) "No LAN downloads found" else "Loaded ${list.size} LAN items")
        }
    }

    fun queueDownload(anime: AnimeItem, epNum: Int = 1) {
        viewModelScope.launch {
            val sent = withContext(Dispatchers.IO) { CompanionClient.queueDownload(config.pcUrl, config.phoneUrl, anime, epNum, store) }
            showToast(I18n.t(config.lang, if (sent) "downloadQueued" else "downloadQueuedOffline"))
            if (sent) refreshDownloads()
        }
    }

    fun launchPlayback(
        anime: AnimeItem,
        epNum: Int = 1,
        episodesList: List<EpisodeItem> = detailsEpisodes,
        preferredSourceId: String = "",
        preferredRawRef: String = "",
        initialPosSec: Long = 0L
    ) {
        showToast(I18n.t(config.lang, "loading"))
        viewModelScope.launch {
            val resolved = withContext(Dispatchers.IO) {
                SourceResolver.resolvePlayStreams(
                    anime = anime,
                    epNum = epNum,
                    config = config,
                    store = store,
                    preferredSourceId = preferredSourceId,
                    preferredRawRef = preferredRawRef
                )
            }
            if (resolved.phoneOfflineCached && resolved.streams.firstOrNull()?.origin == "demo") {
                modalState.open(
                    I18n.t(config.lang, "appName"),
                    "This episode is cached on your Phone Companion, which is currently offline. Retry Phone or stream online direct.",
                    listOf("Retry Phone", "Stream Direct", "Cancel"),
                    defaultIdx = 1
                ) { pick ->
                    if (pick == 1) {
                        startPlayerWithStreams(anime, epNum, episodesList, resolved.streams, initialPosSec)
                    }
                }
                return@launch
            }
            startPlayerWithStreams(anime, epNum, episodesList, resolved.streams, initialPosSec)
        }
    }

    fun launchDownloadedItem(dl: DownloadTransferItem) {
        val anime = AnimeItem(id = dl.subjectId, title = dl.animeTitle, posterUrl = dl.posterUrl, score = dl.score.toDoubleOrNull() ?: 0.0)
        val streams = if (dl.mediaUrl.isNotBlank()) {
            listOf(ResolvedStream(origin = if (dl.peerRole == "phone") "phone_download" else "pc_download", sourceName = "${dl.peerRole.uppercase()} Disk", title = dl.animeTitle, streamUrl = dl.mediaUrl, streamFormat = HttpClient.detectStreamFormat(dl.mediaUrl)))
        } else {
            listOf(ResolvedStream(origin = "demo", sourceName = "Demo Cinema", title = dl.animeTitle, streamUrl = "asset:///demo_cinema.mp4", streamFormat = "mp4"))
        }
        startPlayerWithStreams(anime, dl.episodeNumber, emptyList(), streams, 0L)
    }

    private fun startPlayerWithStreams(
        anime: AnimeItem,
        epNum: Int,
        episodesList: List<EpisodeItem>,
        streams: List<ResolvedStream>,
        initialPosSec: Long
    ) {
        toastText = ""
        val firstStream = streams.first()
        val epTitle = episodesList.firstOrNull { it.sort == epNum }?.title ?: "Episode $epNum"
        val useSr = config.srEnabled && health.pcOnline && health.pcSuperRes && firstStream.origin != "demo"

        playerSession = ActivePlayerSession(
            anime = anime,
            episodes = episodesList,
            currentEpisodeNumber = epNum,
            episodeTitle = epTitle,
            streams = streams,
            activeStreamIndex = 0,
            initialPositionSec = initialPosSec,
            srActive = false
        )

        // Fetch danmaku in background
        danmakuComments = emptyList()
        viewModelScope.launch {
            danmakuComments = withContext(Dispatchers.IO) {
                DanmakuApi.fetchComments(anime.id, epNum, config.dandanAppId, config.dandanAppSecret)
            }
        }

        // Start PC Anime4K SR transcode if enabled and PC online
        if (useSr && config.pcUrl.isNotBlank()) {
            viewModelScope.launch {
                val sr = withContext(Dispatchers.IO) {
                    CompanionClient.startSr(config.pcUrl, firstStream.streamUrl, config.srPreset, firstStream.headers)
                }
                val cur = playerSession ?: return@launch
                if (sr.ok && cur.anime.id == anime.id && cur.currentEpisodeNumber == epNum) {
                    val srStream = ResolvedStream("online", "PC Anime4K (${config.srPreset})", anime.title, sr.hlsUrl, "hls")
                    val updatedList = listOf(srStream) + cur.streams
                    playerSession = cur.copy(
                        streams = updatedList,
                        activeStreamIndex = 0,
                        srActive = true,
                        srSessionId = sr.sessionId,
                        srHost = config.pcUrl,
                        srEncoder = sr.encoder
                    )
                    startSrHeartbeat(config.pcUrl, sr.sessionId)
                }
            }
        }
    }

    private fun startSrHeartbeat(srHost: String, sessionId: String) {
        srHeartbeatJob?.cancel()
        srHeartbeatJob = viewModelScope.launch(Dispatchers.IO) {
            while (playerSession?.srSessionId == sessionId) {
                delay(10000)
                CompanionClient.heartbeatSr(srHost, sessionId)
            }
        }
    }

    fun switchPlayerStream(index: Int) {
        val cur = playerSession ?: return
        if (index !in cur.streams.indices) return
        playerSession = cur.copy(activeStreamIndex = index)
    }

    fun switchPlayerEpisode(delta: Int) {
        val cur = playerSession ?: return
        val nextEp = cur.currentEpisodeNumber + delta
        val maxEp = if (cur.episodes.isNotEmpty()) cur.episodes.maxOf { it.sort } else cur.anime.totalEpisodes.coerceAtLeast(1)
        if (nextEp !in 1..maxEp) {
            showToast(I18n.t(config.lang, "noResults"))
            return
        }
        stopActiveSrSession()
        launchPlayback(cur.anime, nextEp, cur.episodes)
    }

    fun togglePlayerSr(enable: Boolean) {
        val cur = playerSession ?: return
        updateConfig { it.copy(srEnabled = enable, srMode = if (enable) "on" else "off") }
        if (!enable && cur.srActive) {
            stopActiveSrSession()
            val nonSrIdx = cur.streams.indexOfFirst { !it.sourceName.startsWith("PC Anime4K") }.coerceAtLeast(0)
            playerSession = cur.copy(srActive = false, srSessionId = "", activeStreamIndex = nonSrIdx)
        } else if (enable && health.pcOnline && health.pcSuperRes && config.pcUrl.isNotBlank()) {
            val baseStream = cur.streams.firstOrNull { !it.sourceName.startsWith("PC Anime4K") } ?: cur.streams.getOrNull(cur.activeStreamIndex) ?: return
            if (baseStream.origin == "demo") return
            viewModelScope.launch {
                val sr = withContext(Dispatchers.IO) {
                    CompanionClient.startSr(config.pcUrl, baseStream.streamUrl, config.srPreset, baseStream.headers)
                }
                val latest = playerSession ?: return@launch
                if (sr.ok) {
                    val srStream = ResolvedStream("online", "PC Anime4K (${config.srPreset})", latest.anime.title, sr.hlsUrl, "hls")
                    playerSession = latest.copy(streams = listOf(srStream) + latest.streams, activeStreamIndex = 0, srActive = true, srSessionId = sr.sessionId, srHost = config.pcUrl, srEncoder = sr.encoder)
                    startSrHeartbeat(config.pcUrl, sr.sessionId)
                }
            }
        }
    }

    fun reportProgress(posSec: Long, durSec: Long) {
        val cur = playerSession ?: return
        if (durSec <= 0L) return
        val nextHist = watchHistory.toMutableList()
        nextHist.removeAll { it.anime.id == cur.anime.id }
        nextHist.add(
            0,
            ResumeEpisodeItem(
                anime = cur.anime,
                episodeNumber = cur.currentEpisodeNumber,
                episodeTitle = cur.episodeTitle,
                positionSec = posSec,
                durationSec = durSec,
                sourceTag = cur.streams.getOrNull(cur.activeStreamIndex)?.sourceName ?: "Online",
                thumbUrl = cur.anime.posterUrl
            )
        )
        watchHistory = nextHist.take(25)
        store.saveHistory(watchHistory)
    }

    fun exitPlayer(lastPosSec: Long, lastDurSec: Long) {
        if (lastDurSec > 0L) reportProgress(lastPosSec, lastDurSec)
        stopActiveSrSession()
        playerSession = null
    }

    private fun stopActiveSrSession() {
        srHeartbeatJob?.cancel()
        val cur = playerSession ?: return
        if (cur.srSessionId.isNotBlank() && cur.srHost.isNotBlank()) {
            val host = cur.srHost
            val sid = cur.srSessionId
            viewModelScope.launch(Dispatchers.IO) { CompanionClient.stopSr(host, sid) }
        }
    }

    fun testLanPing() {
        showToast("Checking LAN Companion RTT...")
        viewModelScope.launch {
            val h = withContext(Dispatchers.IO) { CompanionClient.checkHealth(config.pcUrl, config.phoneUrl, store) }
            health = h
            showToast(if (h.pcOnline) "PC Connected · ${h.pcLatencyMs} ms" else "PC Offline · Standalone Active")
        }
    }

    fun sendWol() {
        if (config.pcMac.isBlank()) {
            showToast("Set PC MAC in config or auto-pair first")
            return
        }
        viewModelScope.launch {
            val ok = withContext(Dispatchers.IO) { CompanionClient.sendWakeOnLan(config.pcMac) }
            showToast(if (ok) "Wake-on-LAN packet sent" else "Invalid MAC address")
        }
    }

    fun handleRailBack(onExitApp: () -> Unit): Boolean {
        val now = System.currentTimeMillis()
        if (now - lastBackAtMs < 2500L) {
            showExitToast = false
            onExitApp()
            return true
        }
        lastBackAtMs = now
        showExitToast = true
        viewModelScope.launch {
            delay(2500)
            showExitToast = false
        }
        return true
    }

    fun toastNative(msg: String) {
        Toast.makeText(getApplication(), msg, Toast.LENGTH_SHORT).show()
    }
}
