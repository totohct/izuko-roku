package com.izuko.tv.model

import androidx.compose.ui.graphics.Color

data class AnimeItem(
    val id: Int = 0,
    val title: String = "",
    val originalTitle: String = "",
    val subtitle: String = "",
    val posterUrl: String = "",
    val synopsis: String = "",
    val score: Double = 0.0,
    val scoreText: String = "",
    val year: Int = 2024,
    val date: String = "",
    val totalEpisodes: Int = 12,
    val statusBadge: String = "1080p HD",
    val watchlistBucket: String = "Watching",
    val weekdayIndex: Int = 0, // 0=Mon .. 6=Sun
    val airTime: String = "23:00",
    val isCachedOnDisk: Boolean = false,
    val tags: List<String> = emptyList(),
    val posterAccentTop: Color = Color(0xFF1E3A8A),
    val posterAccentBottom: Color = Color(0xFF0F172A),
    val rawTitleKanji: String = ""
) {
    val kanjiBadge: String
        get() = rawTitleKanji.ifBlank {
            val s = originalTitle.ifBlank { title }
            if (s.length >= 2) s.take(2) else s.ifBlank { "HCT" }
        }
}

data class EpisodeItem(
    val id: Int = 0,
    val sort: Int = 1,
    val title: String = "",
    val airdate: String = "",
    val duration: String = "",
    val desc: String = "",
    val isSpecial: Boolean = false
)

data class ResumeEpisodeItem(
    val anime: AnimeItem,
    val episodeNumber: Int,
    val episodeTitle: String,
    val positionSec: Long,
    val durationSec: Long,
    val sourceTag: String = "Online · 1080p",
    val thumbUrl: String = ""
) {
    val progressRatio: Float
        get() = if (durationSec > 0L) (positionSec.toFloat() / durationSec.toFloat()).coerceIn(0.02f, 1f) else 0.35f

    val remainingText: String
        get() {
            val remSec = (durationSec - positionSec).coerceAtLeast(0L)
            val mins = (remSec / 60L).coerceAtLeast(1L)
            return if (durationSec <= 0L) "Resume" else "${mins}m left"
        }
}

data class EpisodeRef(
    val episodeNumber: Int,
    val rawRef: String
)

data class SourceMatch(
    val sourceId: String,
    val sourceName: String,
    val sourceKind: String = "standalone",
    val animeTitle: String = "",
    val roadName: String = "Line 1",
    val epCount: Int = 0,
    val episodes: List<EpisodeRef> = emptyList(),
    val latencyMs: Int = 65
)

data class SourceGroupItem(
    val sourceId: String,
    val sourceName: String,
    val engineType: String,
    val latencyMs: Int,
    val quality: String,
    val isOnline: Boolean,
    val matches: List<SourceMatch>
)

data class SourceRuleStatus(
    val id: String,
    val name: String,
    val category: String,
    val latencyMs: Int,
    val successRate: Double,
    val enabled: Boolean = true,
    val baseUrl: String = "",
    val kind: String = "",
    val apiKey: String = ""
)

data class ResolvedStream(
    val origin: String = "online", // pc_download | phone_download | online | demo
    val sourceName: String = "Online",
    val title: String = "",
    val streamUrl: String = "",
    val streamFormat: String = "hls",
    val headers: Map<String, String> = emptyMap()
)

data class DownloadTransferItem(
    val id: String,
    val subjectId: Int = 0,
    val episodeNumber: Int = 1,
    val animeTitle: String,
    val episodeTitle: String = "",
    val episodeRange: String = "EP 1",
    val status: String = "downloading", // queued | downloading | paused | completed | failed
    val progress: Float = 0f,
    val speedText: String = "—",
    val sizeText: String = "—",
    val mediaUrl: String = "",
    val peerHost: String = "",
    val peerRole: String = "pc",
    val posterUrl: String = "",
    val score: String = ""
) {
    val isPaused: Boolean get() = status == "paused"
    val isCompleted: Boolean get() = status == "completed"
}

data class DanmakuComment(
    val timeSec: Float,
    val colorInt: Int,
    val text: String
)

data class AppRuntimeConfig(
    val lang: String = "en",
    val pcUrl: String = "",
    val phoneUrl: String = "",
    val pcHostName: String = "DESKTOP-IZUKO",
    val pcMac: String = "",
    val autoDiscoverLan: Boolean = true,
    val srEnabled: Boolean = true,
    val srMode: String = "auto", // auto | on | off
    val srPreset: String = "balanced", // fast | balanced | heavy | ultra | fsrcnnx | fsr | soft
    val danmakuEnabled: Boolean = true,
    val danmakuOpacityPct: Int = 85,
    val danmakuSpeed: String = "Normal",
    val danmakuFontScale: String = "1.0x",
    val playbackVelocity: String = "1.0x",
    val bgmToken: String = "",
    val dandanAppId: String = "",
    val dandanAppSecret: String = "",
    val audioFlac: Boolean = true,
    val kazumiRulesUrl: String = "(default)",
    val sourcePriority: String = "Disk First (0ms)",
    val targetOutput: String = "1080p Cinema"
)

data class PeerHealthState(
    val pcOnline: Boolean = false,
    val pcSuperRes: Boolean = false,
    val pcName: String = "HCT TV PC",
    val pcEncoder: String = "",
    val pcLatencyMs: Int = -1,
    val phoneOnline: Boolean = false
)

data class ActivePlayerSession(
    val anime: AnimeItem,
    val episodes: List<EpisodeItem>,
    val currentEpisodeNumber: Int,
    val episodeTitle: String,
    val streams: List<ResolvedStream>,
    val activeStreamIndex: Int = 0,
    val initialPositionSec: Long = 0L,
    val srActive: Boolean = false,
    val srSessionId: String = "",
    val srHost: String = "",
    val srEncoder: String = ""
)

enum class NavTab(val index: Int, val i18nKey: String) {
    Explore(0, "navExplore"),
    Schedule(1, "navSchedule"),
    Search(2, "navSearch"),
    Watchlist(3, "navWatchlist"),
    Downloads(4, "navDownloads"),
    Settings(5, "navSettings")
}

enum class RemoteKey {
    Up, Down, Left, Right, Ok, Back, PlayPause, Rewind, FastForward, Menu
}
