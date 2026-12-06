package com.izuko.tv.core

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.ui.graphics.Color
import com.izuko.tv.model.*
import org.json.JSONArray
import org.json.JSONObject

class AppStore(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("izuko_tv_prefs", Context.MODE_PRIVATE)

    fun loadConfig(): AppRuntimeConfig {
        val raw = prefs.getString("configJson", null) ?: return AppRuntimeConfig()
        return runCatching {
            val o = JSONObject(raw)
            AppRuntimeConfig(
                lang = o.optString("lang", "en"),
                pcUrl = o.optString("pcUrl", ""),
                phoneUrl = o.optString("phoneUrl", ""),
                pcHostName = o.optString("pcHostName", "DESKTOP-IZUKO"),
                pcMac = o.optString("pcMac", ""),
                autoDiscoverLan = o.optBoolean("autoDiscoverLan", true),
                srEnabled = o.optBoolean("srEnabled", true),
                srMode = o.optString("srMode", "auto"),
                srPreset = o.optString("srPreset", "balanced"),
                danmakuEnabled = o.optBoolean("danmakuEnabled", true),
                danmakuOpacityPct = o.optInt("danmakuOpacityPct", 85),
                danmakuSpeed = o.optString("danmakuSpeed", "Normal"),
                danmakuFontScale = o.optString("danmakuFontScale", "1.0x"),
                playbackVelocity = o.optString("playbackVelocity", "1.0x"),
                bgmToken = o.optString("bgmToken", ""),
                dandanAppId = o.optString("dandanAppId", ""),
                dandanAppSecret = o.optString("dandanAppSecret", ""),
                audioFlac = o.optBoolean("audioFlac", true),
                kazumiRulesUrl = o.optString("kazumiRulesUrl", "(default)"),
                sourcePriority = o.optString("sourcePriority", "Disk First (0ms)"),
                targetOutput = o.optString("targetOutput", "1080p Cinema")
            )
        }.getOrDefault(AppRuntimeConfig())
    }

    fun saveConfig(cfg: AppRuntimeConfig) {
        val o = JSONObject().apply {
            put("lang", cfg.lang)
            put("pcUrl", cfg.pcUrl)
            put("phoneUrl", cfg.phoneUrl)
            put("pcHostName", cfg.pcHostName)
            put("pcMac", cfg.pcMac)
            put("autoDiscoverLan", cfg.autoDiscoverLan)
            put("srEnabled", cfg.srEnabled)
            put("srMode", cfg.srMode)
            put("srPreset", cfg.srPreset)
            put("danmakuEnabled", cfg.danmakuEnabled)
            put("danmakuOpacityPct", cfg.danmakuOpacityPct)
            put("danmakuSpeed", cfg.danmakuSpeed)
            put("danmakuFontScale", cfg.danmakuFontScale)
            put("playbackVelocity", cfg.playbackVelocity)
            put("bgmToken", cfg.bgmToken)
            put("dandanAppId", cfg.dandanAppId)
            put("dandanAppSecret", cfg.dandanAppSecret)
            put("audioFlac", cfg.audioFlac)
            put("kazumiRulesUrl", cfg.kazumiRulesUrl)
            put("sourcePriority", cfg.sourcePriority)
            put("targetOutput", cfg.targetOutput)
        }
        prefs.edit().putString("configJson", o.toString()).apply()
    }

    fun resetConfig(): AppRuntimeConfig {
        val fresh = AppRuntimeConfig()
        saveConfig(fresh)
        return fresh
    }

    fun loadWatchlist(): List<AnimeItem> {
        val raw = prefs.getString("watchlistJson", null) ?: return emptyList()
        return parseAnimeArray(raw)
    }

    fun saveWatchlist(list: List<AnimeItem>) {
        prefs.edit().putString("watchlistJson", encodeAnimeArray(list)).apply()
    }

    fun loadHistory(): List<ResumeEpisodeItem> {
        val raw = prefs.getString("historyJson", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val anime = decodeAnime(o.optJSONObject("anime") ?: o)
                    add(
                        ResumeEpisodeItem(
                            anime = anime,
                            episodeNumber = o.optInt("episodeNumber", 1),
                            episodeTitle = o.optString("episodeTitle", "Episode ${o.optInt("episodeNumber", 1)}"),
                            positionSec = o.optLong("positionSec", 0L),
                            durationSec = o.optLong("durationSec", 1440L),
                            sourceTag = o.optString("sourceTag", "Online · 1080p"),
                            thumbUrl = o.optString("thumbUrl", anime.posterUrl)
                        )
                    )
                }
            }
        }.getOrDefault(emptyList())
    }

    fun saveHistory(list: List<ResumeEpisodeItem>) {
        val arr = JSONArray()
        list.take(30).forEach { r ->
            arr.put(JSONObject().apply {
                put("anime", encodeAnime(r.anime))
                put("episodeNumber", r.episodeNumber)
                put("episodeTitle", r.episodeTitle)
                put("positionSec", r.positionSec)
                put("durationSec", r.durationSec)
                put("sourceTag", r.sourceTag)
                put("thumbUrl", r.thumbUrl)
            })
        }
        prefs.edit().putString("historyJson", arr.toString()).apply()
    }

    fun loadDisabledSources(): Set<String> {
        val raw = prefs.getString("disabledSourcesJson", null) ?: return emptySet()
        return runCatching {
            val arr = JSONArray(raw)
            buildSet {
                for (i in 0 until arr.length()) {
                    val id = arr.optString(i, "")
                    if (id.isNotBlank()) add(id)
                }
            }
        }.getOrDefault(emptySet())
    }

    fun saveDisabledSources(ids: Set<String>) {
        val arr = JSONArray()
        ids.forEach { arr.put(it) }
        prefs.edit().putString("disabledSourcesJson", arr.toString()).apply()
    }

    fun loadCustomSources(): List<SourceRuleStatus> {
        val raw = prefs.getString("sourcesJson", null) ?: return defaultSources()
        val parsed = runCatching {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    add(
                        SourceRuleStatus(
                            id = o.optString("id", "src_$i"),
                            name = o.optString("name", "Source $i"),
                            category = o.optString("category", o.optString("kind", "STANDALONE")),
                            latencyMs = o.optInt("latencyMs", 68),
                            successRate = o.optDouble("successRate", 98.5),
                            enabled = o.optBoolean("enabled", true),
                            baseUrl = o.optString("baseUrl", ""),
                            kind = o.optString("kind", ""),
                            apiKey = o.optString("apiKey", "")
                        )
                    )
                }
            }
        }.getOrDefault(emptyList())
        return if (parsed.isEmpty()) defaultSources() else parsed
    }

    fun saveCustomSources(list: List<SourceRuleStatus>) {
        val arr = JSONArray()
        list.forEach { s ->
            arr.put(JSONObject().apply {
                put("id", s.id)
                put("name", s.name)
                put("category", s.category)
                put("latencyMs", s.latencyMs)
                put("successRate", s.successRate)
                put("enabled", s.enabled)
                put("baseUrl", s.baseUrl)
                put("kind", s.kind)
                put("apiKey", s.apiKey)
            })
        }
        prefs.edit().putString("sourcesJson", arr.toString()).apply()
    }

    fun loadPendingDownloads(): List<JSONObject> {
        val raw = prefs.getString("pendingDownloadsJson", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let { add(it) }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun savePendingDownloads(list: List<JSONObject>) {
        val arr = JSONArray()
        list.forEach { arr.put(it) }
        prefs.edit().putString("pendingDownloadsJson", arr.toString()).apply()
    }

    fun loadKnownPhoneDownloads(): List<JSONObject> {
        val raw = prefs.getString("knownPhoneDownloadsJson", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let { add(it) }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun saveKnownPhoneDownloads(arr: JSONArray) {
        prefs.edit().putString("knownPhoneDownloadsJson", arr.toString()).apply()
    }

    fun defaultSources(): List<SourceRuleStatus> = listOf(
        SourceRuleStatus("standalone_girigiri", "girigiri愛動漫", "JSON API · 1080P", 42, 99.6, true),
        SourceRuleStatus("standalone_xifan", "稀饭动漫 Next", "RPC STREAM", 58, 99.2, true),
        SourceRuleStatus("standalone_yinghuazz", "樱花动漫", "HLS M3U8", 74, 97.8, true),
        SourceRuleStatus("standalone_7sefun", "七色番", "MP4 DIRECT", 81, 96.4, true),
        SourceRuleStatus("standalone_ani", "ANi (1080P)", "RSS · DIRECT MP4", 65, 99.1, true),
        SourceRuleStatus("kazumi_rules", "Kazumi Ruleset", "ENGINE SCRAPER", 49, 98.9, true)
    )

    private fun parseAnimeArray(raw: String): List<AnimeItem> = runCatching {
        val arr = JSONArray(raw)
        buildList {
            for (i in 0 until arr.length()) {
                arr.optJSONObject(i)?.let { add(decodeAnime(it)) }
            }
        }
    }.getOrDefault(emptyList())

    private fun encodeAnimeArray(list: List<AnimeItem>): String {
        val arr = JSONArray()
        list.forEach { arr.put(encodeAnime(it)) }
        return arr.toString()
    }

    private fun encodeAnime(a: AnimeItem): JSONObject = JSONObject().apply {
        put("id", a.id)
        put("title", a.title)
        put("originalTitle", a.originalTitle)
        put("subtitle", a.subtitle)
        put("posterUrl", a.posterUrl)
        put("synopsis", a.synopsis)
        put("score", a.score)
        put("year", a.year)
        put("date", a.date)
        put("totalEpisodes", a.totalEpisodes)
        put("statusBadge", a.statusBadge)
        put("watchlistBucket", a.watchlistBucket)
        put("weekdayIndex", a.weekdayIndex)
        put("airTime", a.airTime)
        put("isCachedOnDisk", a.isCachedOnDisk)
    }

    private fun decodeAnime(o: JSONObject): AnimeItem {
        val sc = o.optDouble("score", 0.0)
        return AnimeItem(
            id = o.optInt("id", 0),
            title = o.optString("title", "Unknown"),
            originalTitle = o.optString("originalTitle", ""),
            subtitle = o.optString("subtitle", ""),
            posterUrl = o.optString("posterUrl", o.optString("poster", "")),
            synopsis = o.optString("synopsis", ""),
            score = sc,
            scoreText = if (sc > 0.0) String.format("%.1f", sc) else "",
            year = o.optInt("year", 2024),
            date = o.optString("date", ""),
            totalEpisodes = o.optInt("totalEpisodes", o.optInt("eps", 12)),
            statusBadge = o.optString("statusBadge", "1080p HD"),
            watchlistBucket = o.optString("watchlistBucket", "Watching"),
            weekdayIndex = o.optInt("weekdayIndex", 0),
            airTime = o.optString("airTime", "23:00"),
            isCachedOnDisk = o.optBoolean("isCachedOnDisk", false),
            posterAccentTop = accentPalette(o.optInt("id", 0)),
            posterAccentBottom = Color(0xFF090B10)
        )
    }

    companion object {
        fun accentPalette(seed: Int): Color {
            val colors = listOf(
                Color(0xFF1D4ED8),
                Color(0xFF7C3AED),
                Color(0xFF0F766E),
                Color(0xFFBE123C),
                Color(0xFF4338CA),
                Color(0xFF0369A1)
            )
            val idx = kotlin.math.abs(seed) % colors.size
            return colors[idx]
        }
    }
}
