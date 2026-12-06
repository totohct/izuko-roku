package com.izuko.tv.network

import com.izuko.tv.core.AppStore
import com.izuko.tv.model.*

data class PlayResolveResult(
    val streams: List<ResolvedStream>,
    val phoneOfflineCached: Boolean = false
)

object SourceResolver {
    fun resolvePlayStreams(
        anime: AnimeItem,
        epNum: Int,
        config: AppRuntimeConfig,
        store: AppStore,
        preferredSourceId: String = "",
        preferredRawRef: String = ""
    ): PlayResolveResult {
        val streams = ArrayList<ResolvedStream>()
        val disabled = store.loadDisabledSources()
        val downloads = CompanionClient.listDownloads(config.pcUrl, config.phoneUrl, store)

        // 1. Check PC / Phone LAN cached downloads first
        downloads.firstOrNull { it.isCompleted && it.subjectId == anime.id && it.episodeNumber == epNum && it.mediaUrl.isNotBlank() }?.let { dl ->
            val origin = if (dl.peerRole == "phone") "phone_download" else "pc_download"
            val tag = if (dl.peerRole == "phone") "Phone Cached" else "PC Disk Direct"
            streams.add(
                ResolvedStream(
                    origin = origin,
                    sourceName = "${dl.animeTitle} ($tag)",
                    title = dl.animeTitle,
                    streamUrl = dl.mediaUrl,
                    streamFormat = HttpClient.detectStreamFormat(dl.mediaUrl)
                )
            )
        }

        val phoneOnline = downloads.any { it.peerRole == "phone" }
        val phoneOfflineHit = if (!phoneOnline && streams.isEmpty()) {
            store.loadKnownPhoneDownloads().any {
                it.optInt("subjectId", 0) == anime.id && it.optInt("episodeNumber", 0) == epNum
            }
        } else false

        // 2. Standalone preferred route
        if (preferredSourceId.startsWith("standalone_") && preferredRawRef.isNotBlank()) {
            StandaloneSourcesEngine.resolveEpisode(preferredSourceId, preferredRawRef)?.let {
                streams.add(it.copy(title = anime.title))
            }
        }

        // 3. Companion resolve if online
        if (config.pcUrl.isNotBlank() && streams.size < 2) {
            streams.addAll(
                CompanionClient.resolveViaCompanion(
                    config.pcUrl,
                    anime.id,
                    anime.title,
                    anime.originalTitle,
                    epNum,
                    preferredSourceId,
                    preferredRawRef
                )
            )
        }
        if (config.phoneUrl.isNotBlank() && streams.size < 2) {
            streams.addAll(
                CompanionClient.resolveViaCompanion(
                    config.phoneUrl,
                    anime.id,
                    anime.title,
                    anime.originalTitle,
                    epNum,
                    preferredSourceId,
                    preferredRawRef
                )
            )
        }

        // 4. Standalone public anime sources fallback/direct
        if (streams.isEmpty()) {
            streams.addAll(StandaloneSourcesEngine.resolveForAnime(anime.title, anime.originalTitle, epNum, disabled))
        }

        val dedup = ArrayList<ResolvedStream>()
        val seen = HashSet<String>()
        for (s in streams) {
            if (s.streamUrl.isNotBlank() && seen.add(s.streamUrl)) {
                dedup.add(s)
            }
        }

        // 5. Fallback local cinema demo asset so player always plays cleanly even without internet
        if (dedup.isEmpty()) {
            dedup.add(
                ResolvedStream(
                    origin = "demo",
                    sourceName = "Demo Cinema Stream",
                    title = anime.title,
                    streamUrl = "asset:///demo_cinema.mp4",
                    streamFormat = "mp4"
                )
            )
        }

        return PlayResolveResult(dedup, phoneOfflineHit)
    }
}
