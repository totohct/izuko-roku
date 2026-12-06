package com.izuko.tv.network

import com.izuko.tv.core.AppStore
import com.izuko.tv.model.AnimeItem
import com.izuko.tv.model.EpisodeItem
import org.json.JSONArray
import org.json.JSONObject

object BangumiApi {
    private fun headers(token: String): Map<String, String> = buildMap {
        put("User-Agent", "IzukoAndroidTV/1.0 (https://github.com/GrahamZen/izuko-tv)")
        put("Accept", "application/json")
        put("Content-Type", "application/json")
        if (token.isNotBlank()) {
            put("Authorization", "Bearer $token")
        }
    }

    private fun normalizeSubject(raw: JSONObject, weekdayIndex: Int = 0): AnimeItem {
        val id = raw.optInt("id", 0)
        val cn = raw.optString("name_cn", "")
        val orig = raw.optString("name", "")
        val title = cn.ifBlank { orig.ifBlank { "Unknown" } }
        val imgs = raw.optJSONObject("images")
        val poster = listOfNotNull(
            imgs?.optString("large", ""),
            imgs?.optString("common", ""),
            imgs?.optString("medium", "")
        ).firstOrNull { it.isNotBlank() }.orEmpty()

        val ratingObj = raw.optJSONObject("rating")
        val scoreNum = when {
            ratingObj != null && ratingObj.has("score") -> ratingObj.optDouble("score", 0.0)
            raw.has("score") -> raw.optDouble("score", 0.0)
            else -> 0.0
        }
        val scoreTxt = if (scoreNum > 0.0) String.format("%.1f", scoreNum) else ""
        val dateStr = raw.optString("date", "").ifBlank { raw.optString("air_date", "") }
        val year = dateStr.take(4).toIntOrNull() ?: 2024
        val eps = raw.optInt("eps", raw.optInt("total_episodes", 12)).let { if (it > 0) it else 12 }
        val tagsArr = raw.optJSONArray("tags")
        val tags = buildList {
            if (tagsArr != null) {
                for (i in 0 until minOf(tagsArr.length(), 5)) {
                    val tName = tagsArr.optJSONObject(i)?.optString("name", "").orEmpty()
                    if (tName.isNotBlank()) add(tName)
                }
            }
        }
        val sub = buildString {
            if (orig.isNotBlank() && orig != title) append(orig) else append("$year · $eps Eps")
        }
        return AnimeItem(
            id = id,
            title = title,
            originalTitle = orig.ifBlank { title },
            subtitle = sub,
            posterUrl = poster,
            synopsis = raw.optString("summary", ""),
            score = scoreNum,
            scoreText = scoreTxt,
            year = year,
            date = dateStr,
            totalEpisodes = eps,
            statusBadge = "1080p HD",
            weekdayIndex = weekdayIndex,
            tags = tags,
            posterAccentTop = AppStore.accentPalette(id)
        )
    }

    fun fetchTrending(token: String = ""): List<AnimeItem> {
        val body = JSONObject().apply {
            put("keyword", "")
            put("sort", "heat")
            put("filter", JSONObject().put("type", JSONArray().put(2)))
        }.toString()
        val res = HttpClient.request(
            url = "https://api.bgm.tv/v0/search/subjects?limit=24&offset=0",
            method = "POST",
            body = body,
            headers = headers(token),
            timeoutMs = 10000
        )
        if (!res.ok) return emptyList()
        return runCatching {
            val data = JSONObject(res.text).optJSONArray("data") ?: return emptyList()
            buildList {
                for (i in 0 until data.length()) {
                    data.optJSONObject(i)?.let { add(normalizeSubject(it)) }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun fetchCalendar(token: String = ""): Map<Int, List<AnimeItem>> {
        val res = HttpClient.request(
            url = "https://api.bgm.tv/calendar",
            method = "GET",
            headers = headers(token),
            timeoutMs = 10000
        )
        if (!res.ok) return emptyMap()
        return runCatching {
            val arr = JSONArray(res.text)
            val map = LinkedHashMap<Int, List<AnimeItem>>()
            for (i in 0 until arr.length()) {
                val dayObj = arr.optJSONObject(i) ?: continue
                val wdId = (dayObj.optJSONObject("weekday")?.optInt("id", i + 1) ?: (i + 1)) - 1
                val safeWd = wdId.coerceIn(0, 6)
                val itemsArr = dayObj.optJSONArray("items") ?: continue
                val items = buildList {
                    for (j in 0 until itemsArr.length()) {
                        itemsArr.optJSONObject(j)?.let { add(normalizeSubject(it, safeWd)) }
                    }
                }
                map[safeWd] = items
            }
            map
        }.getOrDefault(emptyMap())
    }

    fun searchSubjects(query: String, token: String = ""): List<AnimeItem> {
        val body = JSONObject().apply {
            put("keyword", query)
            put("sort", "match")
            put("filter", JSONObject().put("type", JSONArray().put(2)))
        }.toString()
        val res = HttpClient.request(
            url = "https://api.bgm.tv/v0/search/subjects?limit=25&offset=0",
            method = "POST",
            body = body,
            headers = headers(token),
            timeoutMs = 10000
        )
        if (!res.ok) return emptyList()
        return runCatching {
            val data = JSONObject(res.text).optJSONArray("data") ?: return emptyList()
            buildList {
                for (i in 0 until data.length()) {
                    data.optJSONObject(i)?.let { add(normalizeSubject(it)) }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun fetchSubjectDetails(subjectId: Int, token: String = ""): Pair<AnimeItem?, List<EpisodeItem>> {
        if (subjectId <= 0) return null to emptyList()
        val subRes = HttpClient.request(
            url = "https://api.bgm.tv/v0/subjects/$subjectId",
            method = "GET",
            headers = headers(token),
            timeoutMs = 10000
        )
        val epRes = HttpClient.request(
            url = "https://api.bgm.tv/v0/episodes?subject_id=$subjectId&type=0&limit=100&offset=0",
            method = "GET",
            headers = headers(token),
            timeoutMs = 10000
        )
        val subject = if (subRes.ok) runCatching { normalizeSubject(JSONObject(subRes.text)) }.getOrNull() else null
        val episodes = if (epRes.ok) {
            runCatching {
                val arr = JSONObject(epRes.text).optJSONArray("data") ?: JSONArray()
                buildList {
                    for (i in 0 until arr.length()) {
                        val ep = arr.optJSONObject(i) ?: continue
                        val sortNum = ep.optInt("sort", i + 1).let { if (it > 0) it else i + 1 }
                        val epTitle = ep.optString("name_cn", "").ifBlank { ep.optString("name", "EP $sortNum") }
                        add(
                            EpisodeItem(
                                id = ep.optInt("id", 0),
                                sort = sortNum,
                                title = epTitle,
                                airdate = ep.optString("airdate", ""),
                                duration = ep.optString("duration", ""),
                                desc = ep.optString("desc", ""),
                                isSpecial = ep.optInt("type", 0) != 0
                            )
                        )
                    }
                }
            }.getOrDefault(emptyList())
        } else emptyList()
        return subject to episodes
    }

    fun fetchUserCollections(token: String): List<AnimeItem> {
        if (token.isBlank()) return emptyList()
        val hdrs = headers(token)
        val meRes = HttpClient.request("https://api.bgm.tv/v0/me", "GET", headers = hdrs, timeoutMs = 7000)
        if (!meRes.ok) return emptyList()
        val username = runCatching { JSONObject(meRes.text).optString("username", "") }.getOrDefault("")
        if (username.isBlank()) return emptyList()
        val colRes = HttpClient.request(
            url = "https://api.bgm.tv/v0/users/${HttpClient.urlEncode(username)}/collections?subject_type=2&type=3&limit=30",
            method = "GET",
            headers = hdrs,
            timeoutMs = 10000
        )
        if (!colRes.ok) return emptyList()
        return runCatching {
            val data = JSONObject(colRes.text).optJSONArray("data") ?: return emptyList()
            buildList {
                for (i in 0 until data.length()) {
                    val sub = data.optJSONObject(i)?.optJSONObject("subject") ?: continue
                    add(normalizeSubject(sub).copy(watchlistBucket = "Watching"))
                }
            }
        }.getOrDefault(emptyList())
    }

    fun updateCollection(subjectId: Int, token: String, type: Int = 3): Boolean {
        if (token.isBlank() || subjectId <= 0) return false
        val res = HttpClient.request(
            url = "https://api.bgm.tv/v0/users/-/collections/$subjectId",
            method = "POST",
            body = JSONObject().put("type", type).toString(),
            headers = headers(token),
            timeoutMs = 8000
        )
        return res.ok
    }

    fun fallbackCatalog(): List<AnimeItem> = listOf(
        AnimeItem(
            id = 400602,
            title = "葬送的芙莉蓮",
            originalTitle = "葬送のフリーレン",
            subtitle = "Madhouse · 28 Episodes",
            synopsis = "After a ten-year quest alongside the hero Himmel, the elven mage Frieren embarks on a quiet journey to understand humanity.",
            score = 9.3,
            scoreText = "9.3",
            year = 2023,
            date = "2023-09-29",
            totalEpisodes = 28,
            statusBadge = "4K Anime4K",
            weekdayIndex = 4,
            tags = listOf("Adventure", "Fantasy", "Drama"),
            posterAccentTop = ColorHex.AccentBlue
        ),
        AnimeItem(
            id = 425909,
            title = "藥屋少女的呢喃",
            originalTitle = "薬屋のひとりごと",
            subtitle = "OLM · 24 Episodes",
            synopsis = "Maomao, an apothecary raised in the pleasure district, solves medical mysteries inside the imperial rear palace.",
            score = 8.9,
            scoreText = "8.9",
            year = 2023,
            date = "2023-10-22",
            totalEpisodes = 24,
            statusBadge = "1080p HDR",
            weekdayIndex = 5,
            tags = listOf("Mystery", "Historical"),
            posterAccentTop = ColorHex.AccentEmerald
        ),
        AnimeItem(
            id = 328609,
            title = "孤獨搖滾！",
            originalTitle = "ぼっち・ざ・ろっく！",
            subtitle = "CloverWorks · 12 Episodes",
            synopsis = "Socially anxious guitarist Hitori Gotoh joins Kessoku Band and discovers life on stage in Shimokitazawa.",
            score = 8.8,
            scoreText = "8.8",
            year = 2022,
            date = "2022-10-09",
            totalEpisodes = 12,
            statusBadge = "FLAC 1080p",
            weekdayIndex = 5,
            tags = listOf("Music", "Comedy"),
            posterAccentTop = ColorHex.AccentRose
        ),
        AnimeItem(
            id = 3154,
            title = "命運石之門",
            originalTitle = "STEINS;GATE",
            subtitle = "White Fox · 24 Episodes",
            synopsis = "Self-proclaimed mad scientist Rintaro Okabe accidentally discovers time-texting through a modified microwave.",
            score = 9.1,
            scoreText = "9.1",
            year = 2011,
            date = "2011-04-06",
            totalEpisodes = 24,
            statusBadge = "1080p BluRay",
            weekdayIndex = 1,
            tags = listOf("Sci-Fi", "Thriller"),
            posterAccentTop = ColorHex.AccentIndigo
        ),
        AnimeItem(
            id = 407573,
            title = "迷宮飯",
            originalTitle = "ダンジョン飯",
            subtitle = "Trigger · 24 Episodes",
            synopsis = "Laios and his party cook monsters inside an ancient dungeon to rescue his sister Falin before she is digested.",
            score = 8.6,
            scoreText = "8.6",
            year = 2024,
            date = "2024-01-04",
            totalEpisodes = 24,
            statusBadge = "1080p HD",
            weekdayIndex = 3,
            tags = listOf("Fantasy", "Gourmet"),
            posterAccentTop = ColorHex.AccentTeal
        )
    )

    private object ColorHex {
        val AccentBlue = androidx.compose.ui.graphics.Color(0xFF1E3A8A)
        val AccentEmerald = androidx.compose.ui.graphics.Color(0xFF0F766E)
        val AccentRose = androidx.compose.ui.graphics.Color(0xFFBE123C)
        val AccentIndigo = androidx.compose.ui.graphics.Color(0xFF4338CA)
        val AccentTeal = androidx.compose.ui.graphics.Color(0xFF0369A1)
    }
}
