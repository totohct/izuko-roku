package com.izuko.tv.network

import android.util.Base64
import com.izuko.tv.model.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.runBlocking
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLDecoder
import java.util.Calendar
import java.util.regex.Pattern

object StandaloneSourcesEngine {
    private const val XIFAN_KEY = "sb_publishable_OBIVAWACIX6lPXrO98_z24_HcsmalkA"

    private fun xifanHeaders(): Map<String, String> = mapOf(
        "User-Agent" to HttpClient.USER_AGENT,
        "apikey" to XIFAN_KEY,
        "Authorization" to "Bearer $XIFAN_KEY",
        "Origin" to "https://next.xifanacg.com",
        "Content-Type" to "application/json",
        "Accept" to "application/json"
    )

    fun cleanKeyword(kw: String): String = kw
        .trim()
        .replace(Regex("[！!？?：:·~～「」『』\\[\\]()（）]+"), " ")
        .replace(Regex("\\s+"), " ")
        .trim()

    private fun stripHtml(raw: String): String = raw
        .replace(Regex("<[^>]+>"), "")
        .replace("&nbsp;", " ")
        .replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace(Regex("\\s+"), " ")
        .trim()

    private fun encodeNonAsciiUrl(rawUrl: String): String {
        val sb = StringBuilder(rawUrl.length)
        for (b in rawUrl.toByteArray(Charsets.UTF_8)) {
            val v = b.toInt() and 0xFF
            if (v in 33..126) sb.append(v.toChar())
            else sb.append(String.format("%%%02X", v))
        }
        return sb.toString()
    }

    private fun isDirectMediaUrl(rawUrl: String): Boolean {
        val lower = rawUrl.lowercase()
        if (!lower.startsWith("http://") && !lower.startsWith("https://")) return false
        return lower.contains(".mp4") || lower.contains(".m3u8") || lower.contains(".mpd") || lower.contains("d=mp4")
    }

    private fun extractEpisodeNumber(label: String, fallbackNum: Int): Int {
        val m = Pattern.compile("(\\d+)").matcher(label)
        return if (m.find()) m.group(1)?.toIntOrNull()?.takeIf { it > 0 } ?: fallbackNum else fallbackNum
    }

    fun sourceNameFromId(srcId: String): String = when (srcId) {
        "standalone_girigiri" -> "girigiri愛動漫"
        "standalone_xifan" -> "稀饭动漫 Next"
        "standalone_yinghuazz" -> "樱花动漫"
        "standalone_7sefun" -> "七色番"
        "standalone_ani" -> "ANi (1080P)"
        else -> "Online"
    }

    fun findEpisodeRef(episodes: List<EpisodeRef>, epNum: Int): String {
        episodes.firstOrNull { it.episodeNumber == epNum }?.let { return it.rawRef }
        if (epNum in 1..episodes.size) return episodes[epNum - 1].rawRef
        return ""
    }

    fun searchGirigiri(keyword: String): List<SourceMatch> {
        if (keyword.isBlank()) return emptyList()
        val matches = ArrayList<SourceMatch>()
        val hdrs = mapOf("User-Agent" to HttpClient.USER_AGENT, "Accept" to "application/json")
        var rows: JSONArray? = fetchGirigiriRows(keyword, hdrs)
        if (rows == null || rows.length() == 0) {
            val cleanKw = cleanKeyword(keyword)
            if (cleanKw.isNotBlank() && cleanKw != keyword) rows = fetchGirigiriRows(cleanKw, hdrs)
        }
        if (rows == null) return matches
        val limit = minOf(rows.length(), 2)
        for (i in 0 until limit) {
            val row = rows.optJSONObject(i) ?: continue
            val vid = row.optInt("vod_id", 0)
            if (vid <= 0) continue
            val dRes = HttpClient.request("https://m3u8.girigirilove.com/api.php/Vod/get_detail?vod_id=$vid", "GET", headers = hdrs, timeoutMs = 5500)
            if (!dRes.ok) continue
            val dJson = runCatching { JSONObject(dRes.text) }.getOrNull() ?: continue
            val info = dJson.optJSONObject("info") ?: dJson.optJSONArray("list")?.optJSONObject(0) ?: continue
            val animeName = info.optString("vod_name", row.optString("vod_name", keyword))
            val playFrom = info.optString("vod_play_from", "Line").split("$$$")
            val playUrls = info.optString("vod_play_url", "").split("$$$")
            playUrls.forEachIndexed { lineIdx, rawLine ->
                if (rawLine.isBlank()) return@forEachIndexed
                var rName = playFrom.getOrNull(lineIdx)?.trim()?.ifBlank { "Line ${lineIdx + 1}" } ?: "Line ${lineIdx + 1}"
                if (rName.equals("chs", true)) rName = "简中"
                if (rName.equals("cht", true)) rName = "繁中"
                val epRefs = ArrayList<EpisodeRef>()
                rawLine.split("#").forEachIndexed { epIdx, epRaw ->
                    val epItem = epRaw.trim()
                    if (epItem.isNotEmpty()) {
                        val dollar = epItem.indexOf('$')
                        val epLabel = if (dollar >= 0) epItem.substring(0, dollar).trim() else ""
                        val epMedia = if (dollar >= 0) epItem.substring(dollar + 1).trim() else epItem
                        if (epMedia.lowercase().startsWith("http")) {
                            epRefs.add(EpisodeRef(extractEpisodeNumber(epLabel, epIdx + 1), encodeNonAsciiUrl(epMedia)))
                        }
                    }
                }
                if (epRefs.isNotEmpty()) {
                    matches.add(SourceMatch("standalone_girigiri", "girigiri愛動漫", "standalone", animeName, rName, epRefs.size, epRefs, 42))
                }
            }
        }
        return matches
    }

    private fun fetchGirigiriRows(kw: String, hdrs: Map<String, String>): JSONArray? {
        val url = "https://m3u8.girigirilove.com/api.php/Vod/get_list?vod_name=${HttpClient.urlEncode(kw)}&limit=4&offset=0"
        val res = HttpClient.request(url, "GET", headers = hdrs, timeoutMs = 5500)
        if (!res.ok) return null
        return runCatching { JSONObject(res.text).optJSONObject("info")?.optJSONArray("rows") }.getOrNull()
    }

    fun searchXifan(keyword: String): List<SourceMatch> {
        if (keyword.isBlank()) return emptyList()
        val hdrs = xifanHeaders()
        fun runSearch(kw: String): JSONArray? {
            val body = JSONObject().apply {
                put("search_term", kw)
                put("page_number", 1)
                put("items_per_page", 5)
                put("sort_by", "bangumi_score")
                put("sort_order", "desc")
                put("filter_only_published", true)
            }.toString()
            val res = HttpClient.request("https://api.xifanacg.com/rest/v1/rpc/search_animes", "POST", body, hdrs, 5500)
            return if (res.ok) runCatching { JSONArray(res.text) }.getOrNull() else null
        }
        var arr = runSearch(keyword)
        if (arr == null || arr.length() == 0) {
            val clean = cleanKeyword(keyword)
            if (clean.isNotBlank() && clean != keyword) arr = runSearch(clean)
        }
        if (arr == null || arr.length() == 0) return emptyList()

        val matches = ArrayList<SourceMatch>()
        for (i in 0 until minOf(arr.length(), 2)) {
            val item = arr.optJSONObject(i) ?: continue
            val aid = item.optInt("id", 0)
            if (aid <= 0) continue
            val animeName = item.optString("title", keyword)
            val dRes = HttpClient.request(
                "https://api.xifanacg.com/rest/v1/rpc/get_anime_detail",
                "POST",
                JSONObject().put("p_id", aid).toString(),
                hdrs,
                5500
            )
            if (!dRes.ok) continue
            val det = runCatching { JSONObject(dRes.text) }.getOrNull() ?: continue
            val sources = det.optJSONArray("sources")
            var grouped = false
            if (sources != null && sources.length() > 0) {
                for (gIdx in 0 until sources.length()) {
                    val grp = sources.optJSONObject(gIdx) ?: continue
                    val eps = grp.optJSONArray("episodes") ?: continue
                    val rName = grp.optString("name", "主线")
                    val epRefs = parseXifanEpisodes(eps, rName)
                    if (epRefs.isNotEmpty()) {
                        grouped = true
                        matches.add(SourceMatch("standalone_xifan", "稀饭动漫 Next", "standalone", animeName, rName, epRefs.size, epRefs, 58))
                    }
                }
            }
            if (!grouped) {
                val eps = det.optJSONArray("episodes")
                if (eps != null) {
                    val epRefs = parseXifanEpisodes(eps, "Default")
                    if (epRefs.isNotEmpty()) {
                        matches.add(SourceMatch("standalone_xifan", "稀饭动漫 Next", "standalone", animeName, "主线", epRefs.size, epRefs, 58))
                    }
                }
            }
        }
        return matches
    }

    private fun parseXifanEpisodes(eps: JSONArray, lineName: String): List<EpisodeRef> = buildList {
        for (i in 0 until eps.length()) {
            val ep = eps.optJSONObject(i) ?: continue
            val eid = ep.optString("id", "")
            if (eid.isNotBlank()) {
                val epNum = ep.optInt("episode_number", i + 1).let { if (it > 0) it else i + 1 }
                add(EpisodeRef(epNum, "xifan://$eid|$lineName"))
            }
        }
    }

    private fun resolveXifan(rawRef: String): ResolvedStream? {
        val rest = rawRef.removePrefix("xifan://")
        val parts = rest.split('|', limit = 2)
        val epId = parts[0].toIntOrNull() ?: return null
        val chName = parts.getOrElse(1) { "" }
        val res = HttpClient.request(
            "https://api.xifanacg.com/functions/v1/issue-web-playback",
            "POST",
            JSONObject().put("action", "fallback").put("episode_id", epId).toString(),
            xifanHeaders(),
            6000
        )
        if (!res.ok) return null
        val cands = runCatching { JSONObject(res.text).optJSONArray("candidates") }.getOrNull() ?: return null
        val ordered = ArrayList<Pair<String, String>>()
        for (i in 0 until cands.length()) {
            val c = cands.optJSONObject(i) ?: continue
            val url = c.optString("url", "").trim()
            val src = c.optString("source_name", "稀饭动漫 Next")
            if (url.lowercase().startsWith("http") && chName.isNotBlank() && src.contains(chName, true)) {
                ordered.add(encodeNonAsciiUrl(url) to src)
            }
        }
        for (i in 0 until cands.length()) {
            val c = cands.optJSONObject(i) ?: continue
            val url = c.optString("url", "").trim()
            val src = c.optString("source_name", "稀饭动漫 Next")
            if (url.lowercase().startsWith("http")) {
                val enc = encodeNonAsciiUrl(url)
                if (ordered.none { it.first == enc }) ordered.add(enc to src)
            }
        }
        val picked = ordered.firstOrNull { probeMediaPlayable(it.first) } ?: ordered.firstOrNull() ?: return null
        return ResolvedStream(
            origin = "online",
            sourceName = "稀饭动漫 Next · ${picked.second}",
            streamUrl = picked.first,
            streamFormat = HttpClient.detectStreamFormat(picked.first)
        )
    }

    fun searchYinghuazz(keyword: String): List<SourceMatch> {
        val kw = cleanKeyword(keyword)
        if (kw.isBlank()) return emptyList()
        val baseOrigin = "https://www.yinghuazz.com"
        val hdrs = mapOf("User-Agent" to HttpClient.USER_AGENT, "Referer" to "$baseOrigin/")
        val res = HttpClient.request("$baseOrigin/index.php/vod/search.html?wd=${HttpClient.urlEncode(kw)}", "GET", headers = hdrs, timeoutMs = 5500)
        if (!res.ok || res.text.isBlank()) return emptyList()

        val reHit = Pattern.compile("""class="title"[^>]*>\s*<a[^>]+href="(/index\.php/vod/detail/id/\d+\.html)"[^>]*>([\s\S]*?)</a>""", Pattern.CASE_INSENSITIVE)
        val mHit = reHit.matcher(res.text)
        val seenHref = HashSet<String>()
        val matches = ArrayList<SourceMatch>()
        var count = 0
        while (mHit.find() && count < 2) {
            val dHref = mHit.group(1) ?: continue
            if (!seenHref.add(dHref)) continue
            count++
            val animeName = stripHtml(mHit.group(2).orEmpty()).ifBlank { kw }
            val dRes = HttpClient.request("$baseOrigin$dHref", "GET", headers = hdrs, timeoutMs = 5500)
            if (!dRes.ok || dRes.text.isBlank()) continue
            val dHtml = dRes.text
            val reRoad = Pattern.compile("""<h3[^>]*class="title"[^>]*>([\s\S]*?)</h3>""", Pattern.CASE_INSENSITIVE)
            val roadNames = ArrayList<String>()
            val rm = reRoad.matcher(dHtml)
            while (rm.find()) {
                val rn = stripHtml(rm.group(1).orEmpty())
                if (rn.isNotBlank() && rn != "剧情简介" && rn != "猜你喜欢" && !rn.contains("榜单")) roadNames.add(rn)
            }
            val reLink = Pattern.compile("""<a[^>]+href="(/index\.php/vod/play/[^"]+)"[^>]*>([\s\S]*?)</a>""", Pattern.CASE_INSENSITIVE)
            var scanPos = 0
            var blockIdx = 0
            while (blockIdx < 4) {
                val ulStart = dHtml.indexOf("stui-content__playlist", scanPos)
                if (ulStart < 0) break
                val tagEnd = dHtml.indexOf('>', ulStart)
                val ulClose = dHtml.indexOf("</ul>", ulStart)
                if (tagEnd < 0 || ulClose <= tagEnd) break
                val inner = dHtml.substring(tagEnd + 1, ulClose)
                scanPos = ulClose + 5
                val lm = reLink.matcher(inner)
                val epRefs = ArrayList<EpisodeRef>()
                var epIdx = 0
                while (lm.find()) {
                    val epHref = lm.group(1)?.trim().orEmpty()
                    val epLbl = stripHtml(lm.group(2).orEmpty())
                    if (epHref.isNotBlank() && epLbl.isNotBlank() && !epLbl.contains("立即播放")) {
                        epIdx++
                        epRefs.add(EpisodeRef(extractEpisodeNumber(epLbl, epIdx), "$baseOrigin$epHref"))
                    }
                }
                if (epRefs.isNotEmpty()) {
                    val rName = roadNames.getOrElse(blockIdx) { "线路 ${blockIdx + 1}" }
                    matches.add(SourceMatch("standalone_yinghuazz", "樱花动漫", "standalone", animeName, rName, epRefs.size, epRefs, 74))
                }
                blockIdx++
            }
        }
        return matches
    }

    fun search7sefun(keyword: String): List<SourceMatch> {
        val kw = cleanKeyword(keyword)
        if (kw.isBlank()) return emptyList()
        val baseOrigin = "https://www.7sefun.top"
        val hdrs = mapOf("User-Agent" to HttpClient.USER_AGENT, "Referer" to "$baseOrigin/")
        val res = HttpClient.request("$baseOrigin/vodsearch/-------------.html?wd=${HttpClient.urlEncode(kw)}", "GET", headers = hdrs, timeoutMs = 6000)
        if (!res.ok || res.text.isBlank()) return emptyList()

        val reHref = Pattern.compile("""<a[^>]+class="video-wrapper"[^>]+href="(/voddetail/\d+\.html)"""", Pattern.CASE_INSENSITIVE)
        val reName = Pattern.compile("""class="video-by"[^>]*>([\s\S]*?)<""", Pattern.CASE_INSENSITIVE)
        val mHref = reHref.matcher(res.text)
        val mName = reName.matcher(res.text)
        val names = ArrayList<String>()
        while (mName.find()) names.add(stripHtml(mName.group(1).orEmpty()))

        val matches = ArrayList<SourceMatch>()
        var idx = 0
        while (mHref.find() && idx < 2) {
            val dHref = mHref.group(1) ?: continue
            val animeName = names.getOrNull(idx)?.ifBlank { kw } ?: kw
            idx++
            val dRes = HttpClient.request("$baseOrigin$dHref", "GET", headers = hdrs, timeoutMs = 6000)
            if (!dRes.ok || dRes.text.isBlank()) continue
            val dHtml = dRes.text
            val reCh = Pattern.compile("""class="chat-stream-bfq[^"]*"[^>]*>([\s\S]*?)</li>""", Pattern.CASE_INSENSITIVE)
            val chNames = ArrayList<String>()
            val cm = reCh.matcher(dHtml)
            while (cm.find()) {
                var cn = stripHtml(cm.group(1).orEmpty())
                val half = cn.length / 2
                if (half > 1 && cn.take(half) == cn.takeLast(half)) cn = cn.take(half)
                if (cn.isNotBlank()) chNames.add(cn)
            }
            val rePlay = Pattern.compile("""href="(/vodplay/\d+-(\d+)-(\d+)\.html)"[^>]*>([\s\S]*?)</a>""", Pattern.CASE_INSENSITIVE)
            val pm = rePlay.matcher(dHtml)
            val sidMap = LinkedHashMap<String, ArrayList<EpisodeRef>>()
            while (pm.find()) {
                val pHref = pm.group(1) ?: continue
                val sidKey = pm.group(2) ?: "1"
                val nidVal = pm.group(3)?.toIntOrNull() ?: 1
                val epLbl = stripHtml(pm.group(4).orEmpty())
                val list = sidMap.getOrPut(sidKey) { ArrayList() }
                list.add(EpisodeRef(extractEpisodeNumber(epLbl, nidVal), "$baseOrigin$pHref"))
            }
            sidMap.entries.forEachIndexed { sIdx, (sKey, epRefs) ->
                if (epRefs.isNotEmpty()) {
                    val rName = chNames.getOrElse(sIdx) { "七色Line $sKey" }
                    matches.add(SourceMatch("standalone_7sefun", "七色番", "standalone", animeName, rName, epRefs.size, epRefs, 81))
                }
            }
        }
        return matches
    }

    fun searchAni(keyword: String): List<SourceMatch> {
        val kw = cleanKeyword(keyword)
        if (kw.isBlank()) return emptyList()
        val res = HttpClient.request(
            "https://share.dmhy.org/topics/rss/rss.xml?keyword=${HttpClient.urlEncode("ANi $kw")}",
            "GET",
            headers = mapOf("User-Agent" to HttpClient.USER_AGENT),
            timeoutMs = 5000
        )
        if (!res.ok || res.text.isBlank()) return emptyList()

        val currYear = Calendar.getInstance().get(Calendar.YEAR)
        val reItem = Pattern.compile("""<item>[\s\S]*?<title>([\s\S]*?)</title>[\s\S]*?<pubDate>([\s\S]*?)</pubDate>[\s\S]*?</item>""", Pattern.CASE_INSENSITIVE)
        val reTitle = Pattern.compile("""^\[ANi\]\s+(?:.+?\s[/-]\s\s)?((.+?)\s-\s(\d+(?:\.\d+)?)[^\[]*\[.+\])\s*\[MP4\]$""")
        val im = reItem.matcher(res.text)
        val groups = LinkedHashMap<String, ArrayList<EpisodeRef>>()
        while (im.find()) {
            val rawTitle = im.group(1).orEmpty().replace("<![CDATA[", "").replace("]]>", "").trim()
            val pubDate = im.group(2).orEmpty().trim()
            val tm = reTitle.matcher(rawTitle)
            if (tm.find()) {
                val filePart = tm.group(1) ?: continue
                val seriesName = tm.group(2)?.trim().orEmpty()
                val epNum = tm.group(3)?.toFloatOrNull()?.toInt()?.coerceAtLeast(1) ?: 1
                val folder = aniSeasonFolder(pubDate)
                if (currYear - folder.third <= 1) {
                    val mp4Url = "https://resources.ani.rip/${folder.first}-${folder.second}/%5BANi%5D%20${HttpClient.urlEncode(filePart)}?d=mp4"
                    groups.getOrPut(seriesName) { ArrayList() }.add(EpisodeRef(epNum, mp4Url))
                }
            }
        }
        return groups.entries.mapNotNull { (seriesName, eps) ->
            val dedup = eps.sortedBy { it.episodeNumber }.distinctBy { it.episodeNumber }
            if (dedup.isEmpty()) null
            else SourceMatch("standalone_ani", "ANi (1080P)", "standalone", seriesName, "1080P MP4", dedup.size, dedup, 65)
        }
    }

    private fun aniSeasonFolder(pubDate: String): Triple<Int, String, Int> {
        val monthMap = mapOf("jan" to 1, "feb" to 2, "mar" to 3, "apr" to 4, "may" to 5, "jun" to 6, "jul" to 7, "aug" to 8, "sep" to 9, "oct" to 10, "nov" to 11, "dec" to 12)
        val daysInMonth = intArrayOf(31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
        val m = Pattern.compile("(\\d{1,2})\\s+([A-Za-z]{3})\\s+(\\d{4})").matcher(pubDate)
        if (m.find()) {
            var day = (m.group(1)?.toIntOrNull() ?: 1) + 14
            var mon = monthMap[m.group(2)?.lowercase()] ?: 10
            var yr = m.group(3)?.toIntOrNull() ?: 2026
            val rawYear = yr
            var maxD = daysInMonth[mon - 1]
            if (mon == 2 && ((yr % 4 == 0 && yr % 100 != 0) || yr % 400 == 0)) maxD = 29
            if (day > maxD) {
                mon++
                if (mon > 12) { mon = 1; yr++ }
            }
            val sMon = when { mon <= 3 -> "01"; mon <= 6 -> "04"; mon <= 9 -> "07"; else -> "10" }
            return Triple(yr, sMon, rawYear)
        }
        val cal = Calendar.getInstance()
        val yr = cal.get(Calendar.YEAR)
        val mon = cal.get(Calendar.MONTH) + 1
        val sMon = when { mon <= 3 -> "01"; mon <= 6 -> "04"; mon <= 9 -> "07"; else -> "10" }
        return Triple(yr, sMon, yr)
    }

    private fun extractPlayerAaaaUrl(html: String): String {
        val m = Pattern.compile("""player_aaaa\s*=\s*(\{[\s\S]*?\})\s*[;<]""").matcher(html)
        if (!m.find()) return ""
        val obj = runCatching { JSONObject(m.group(1).orEmpty()) }.getOrNull() ?: return ""
        val rawUrl = obj.optString("url", "").trim()
        if (rawUrl.isBlank()) return ""
        val enc = obj.optInt("encrypt", 0)
        var decoded = when (enc) {
            1 -> runCatching { URLDecoder.decode(rawUrl, "UTF-8") }.getOrDefault(rawUrl)
            2 -> runCatching {
                val bytes = Base64.decode(rawUrl, Base64.DEFAULT)
                URLDecoder.decode(String(bytes, Charsets.UTF_8), "UTF-8")
            }.getOrDefault(rawUrl)
            else -> rawUrl
        }
        decoded = decoded.replace("\\/", "/").trim()
        return if (decoded.lowercase().startsWith("http")) encodeNonAsciiUrl(decoded) else ""
    }

    private fun sniffMediaUrl(htmlOrJson: String): String {
        val fromPlayer = extractPlayerAaaaUrl(htmlOrJson)
        if (fromPlayer.isNotBlank() && isDirectMediaUrl(fromPlayer)) return fromPlayer
        val norm = htmlOrJson.replace("\\/", "/")
        val m = Pattern.compile("""https?://[^\s"'<>\\]+\.(?:m3u8|mp4|mpd)(?:\?[^\s"'<>\\]*)?""", Pattern.CASE_INSENSITIVE).matcher(norm)
        return if (m.find()) encodeNonAsciiUrl(m.group(0).orEmpty()) else ""
    }

    fun probeMediaPlayable(mediaUrl: String, headers: Map<String, String> = emptyMap()): Boolean {
        if (mediaUrl.isBlank()) return false
        val safeUrl = encodeNonAsciiUrl(mediaUrl)
        val reqHdrs = HashMap<String, String>(headers)
        reqHdrs.putIfAbsent("User-Agent", HttpClient.USER_AGENT)
        if (!safeUrl.lowercase().contains(".m3u8")) {
            reqHdrs["Range"] = "bytes=0-1023"
        }
        val res = HttpClient.request(safeUrl, "GET", headers = reqHdrs, timeoutMs = 4000)
        if (!res.ok && res.status != 206) return false
        val lower = res.text.lowercase()
        if (lower.contains("<html") || lower.contains("<!doctype")) return false
        if (safeUrl.lowercase().contains(".m3u8")) return res.text.contains("#EXTM3U")
        return true
    }

    fun searchAllSources(keyword: String, origTitle: String, disabledIds: Set<String> = emptySet()): List<SourceMatch> {
        val kw = keyword.trim().ifBlank { origTitle.trim() }
        if (kw.isBlank()) return emptyList()
        return runBlocking(Dispatchers.IO) {
            val tasks = listOfNotNull(
                if ("standalone_girigiri" !in disabledIds) async { searchGirigiri(kw) } else null,
                if ("standalone_xifan" !in disabledIds) async { searchXifan(kw) } else null,
                if ("standalone_yinghuazz" !in disabledIds) async { searchYinghuazz(kw) } else null,
                if ("standalone_7sefun" !in disabledIds) async { search7sefun(kw) } else null,
                if ("standalone_ani" !in disabledIds) async { searchAni(kw) } else null
            )
            tasks.awaitAll().flatten()
        }
    }

    fun resolveEpisode(sourceId: String, rawRef: String): ResolvedStream? {
        val srcName = sourceNameFromId(sourceId)
        val ref = rawRef.trim()
        if (ref.isBlank()) return null
        if (sourceId == "standalone_xifan" || ref.startsWith("xifan://")) return resolveXifan(ref)
        if (isDirectMediaUrl(ref)) {
            val safe = encodeNonAsciiUrl(ref)
            if (sourceId == "standalone_ani" && !probeMediaPlayable(safe)) return null
            return ResolvedStream("online", srcName, streamUrl = safe, streamFormat = HttpClient.detectStreamFormat(safe))
        }
        if (ref.lowercase().startsWith("http")) {
            val hdrs = mapOf("User-Agent" to HttpClient.USER_AGENT, "Referer" to ref)
            val res = HttpClient.request(ref, "GET", headers = hdrs, timeoutMs = 6000)
            if (!res.ok || res.text.isBlank()) return null
            val sniffed = sniffMediaUrl(res.text)
            if (sniffed.isNotBlank()) {
                return ResolvedStream("online", srcName, streamUrl = sniffed, streamFormat = HttpClient.detectStreamFormat(sniffed))
            }
            val embed = extractPlayerAaaaUrl(res.text)
            if (embed.isNotBlank() && embed != ref) {
                val res2 = HttpClient.request(embed, "GET", headers = mapOf("User-Agent" to HttpClient.USER_AGENT, "Referer" to ref), timeoutMs = 5500)
                if (res2.ok && res2.text.isNotBlank()) {
                    val sniff2 = sniffMediaUrl(res2.text)
                    if (sniff2.isNotBlank()) {
                        return ResolvedStream("online", srcName, streamUrl = sniff2, streamFormat = HttpClient.detectStreamFormat(sniff2))
                    }
                }
            }
        }
        return null
    }

    fun resolveForAnime(title: String, origTitle: String, epNum: Int, disabledIds: Set<String> = emptySet()): List<ResolvedStream> {
        val kw = title.trim().ifBlank { origTitle.trim() }
        if (kw.isBlank()) return emptyList()
        val streams = ArrayList<ResolvedStream>()
        val seen = HashSet<String>()

        fun tryList(list: List<SourceMatch>) {
            for (m in list) {
                val ref = findEpisodeRef(m.episodes, epNum)
                if (ref.isNotBlank()) {
                    val r = resolveEpisode(m.sourceId, ref)
                    if (r != null && r.streamUrl.isNotBlank() && seen.add(r.streamUrl)) {
                        streams.add(r.copy(sourceName = "${m.sourceName} · ${m.roadName}", title = m.animeTitle))
                    }
                }
                if (streams.size >= 4) break
            }
        }

        // Fast parallel search on primary JSON APIs first
        val primaryMatches = runBlocking(Dispatchers.IO) {
            listOfNotNull(
                if ("standalone_girigiri" !in disabledIds) async { searchGirigiri(kw) } else null,
                if ("standalone_xifan" !in disabledIds) async { searchXifan(kw) } else null
            ).awaitAll().flatten()
        }
        tryList(primaryMatches)

        if (streams.size < 2) {
            val secondaryMatches = runBlocking(Dispatchers.IO) {
                listOfNotNull(
                    if ("standalone_yinghuazz" !in disabledIds) async { searchYinghuazz(kw) } else null,
                    if ("standalone_7sefun" !in disabledIds) async { search7sefun(kw) } else null,
                    if ("standalone_ani" !in disabledIds) async { searchAni(kw) } else null
                ).awaitAll().flatten()
            }
            tryList(secondaryMatches)
        }
        return streams
    }
}
