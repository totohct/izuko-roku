package com.izuko.tv.network

import com.izuko.tv.core.AppStore
import com.izuko.tv.model.*
import org.json.JSONArray
import org.json.JSONObject
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress

data class DiscoveredPeers(
    val pcUrl: String = "",
    val pcSuperRes: Boolean = false,
    val phoneUrl: String = ""
)

data class SrStartResult(
    val ok: Boolean,
    val sessionId: String = "",
    val hlsUrl: String = "",
    val encoder: String = "",
    val error: String = ""
)

object CompanionClient {
    fun discoverLanPeers(timeoutMs: Int = 2200): DiscoveredPeers {
        var foundPc = ""
        var foundSr = false
        var foundPhone = ""
        runCatching {
            DatagramSocket().use { sock ->
                sock.broadcast = true
                sock.soTimeout = 450
                val msg = "IZUKO_DISCOVER_V1".toByteArray(Charsets.UTF_8)
                val pkt = DatagramPacket(msg, msg.size, InetAddress.getByName("255.255.255.255"), 19801)
                sock.send(pkt)

                val buf = ByteArray(2048)
                val endAt = System.currentTimeMillis() + timeoutMs
                while (System.currentTimeMillis() < endAt) {
                    val recv = DatagramPacket(buf, buf.size)
                    try {
                        sock.receive(recv)
                    } catch (_: Exception) {
                        continue
                    }
                    val txt = String(recv.data, 0, recv.length, Charsets.UTF_8)
                    val parsed = runCatching { JSONObject(txt) }.getOrNull() ?: continue
                    if (parsed.optString("magic", "") == "IZUKO_PEER_V1") {
                        val ip = recv.address.hostAddress ?: continue
                        val port = parsed.optInt("httpPort", 19800)
                        val peerBase = "http://$ip:$port"
                        when (parsed.optString("role", "")) {
                            "pc" -> {
                                foundPc = peerBase
                                foundSr = parsed.optBoolean("superRes", false)
                                if (foundPhone.isNotEmpty()) break
                            }
                            "phone" -> foundPhone = peerBase
                        }
                    }
                }
            }
        }
        return DiscoveredPeers(foundPc, foundSr, foundPhone)
    }

    fun checkHealth(pcUrl: String, phoneUrl: String, store: AppStore): PeerHealthState {
        val cleanPc = HttpClient.normalizeBaseUrl(pcUrl)
        val cleanPhone = HttpClient.normalizeBaseUrl(phoneUrl)
        var pcOnline = false
        var pcSr = false
        var pcEncoder = ""
        var pcName = "HCT TV PC"
        var pcLatency = -1
        var phoneOnline = false

        if (cleanPc.isNotBlank()) {
            val t0 = System.currentTimeMillis()
            val r = HttpClient.request("$cleanPc/api/health", "GET", timeoutMs = 1800)
            if (r.ok) {
                pcLatency = (System.currentTimeMillis() - t0).toInt().coerceAtLeast(1)
                pcOnline = true
                val info = runCatching { JSONObject(r.text) }.getOrNull()
                val caps = info?.optJSONObject("capabilities")
                if (caps != null) {
                    pcSr = caps.optBoolean("superRes", false)
                    pcEncoder = caps.optString("gpuEncoder", "")
                }
                pcName = info?.optString("hostName", info.optString("name", "HCT TV PC")).orEmpty().ifBlank { "HCT TV PC" }
                flushPendingDownloads(cleanPc, store)
            }
        }

        if (cleanPhone.isNotBlank()) {
            val r2 = HttpClient.request("$cleanPhone/api/health", "GET", timeoutMs = 1800)
            if (r2.ok) {
                phoneOnline = true
                syncPhoneIndexFromPeer(cleanPhone, store)
                if (!pcOnline) flushPendingDownloads(cleanPhone, store)
            }
        }

        return PeerHealthState(
            pcOnline = pcOnline,
            pcSuperRes = pcSr,
            pcName = pcName,
            pcEncoder = pcEncoder,
            pcLatencyMs = pcLatency,
            phoneOnline = phoneOnline
        )
    }

    fun flushPendingDownloads(targetBaseUrl: String, store: AppStore) {
        val pending = store.loadPendingDownloads()
        if (pending.isEmpty()) return
        val remaining = ArrayList<JSONObject>()
        for (item in pending) {
            val res = HttpClient.request(
                "$targetBaseUrl/api/downloads",
                "POST",
                item.toString(),
                mapOf("Content-Type" to "application/json"),
                3000
            )
            if (!res.ok) remaining.add(item)
        }
        store.savePendingDownloads(remaining)
    }

    private fun syncPhoneIndexFromPeer(baseUrl: String, store: AppStore) {
        val res = HttpClient.request("$baseUrl/api/downloads/index", "GET", timeoutMs = 2000)
        if (res.ok) {
            runCatching {
                val arr = JSONObject(res.text).optJSONArray("items")
                if (arr != null) store.saveKnownPhoneDownloads(arr)
            }
        }
    }

    fun listDownloads(pcUrl: String, phoneUrl: String, store: AppStore): List<DownloadTransferItem> {
        val all = ArrayList<DownloadTransferItem>()
        fun fetchFrom(base: String, role: String) {
            val clean = HttpClient.normalizeBaseUrl(base)
            if (clean.isBlank()) return
            val r = HttpClient.request("$clean/api/downloads", "GET", timeoutMs = 2500)
            if (!r.ok) return
            val arr = runCatching { JSONArray(r.text) }.getOrNull() ?: return
            if (role == "phone") syncPhoneIndexFromPeer(clean, store)
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val epNo = o.optInt("episodeNumber", 1)
                all.add(
                    DownloadTransferItem(
                        id = o.optString("id", "${role}_$i"),
                        subjectId = o.optInt("subjectId", 0),
                        episodeNumber = epNo,
                        animeTitle = o.optString("animeTitle", "Unknown"),
                        episodeTitle = o.optString("episodeTitle", "EP $epNo"),
                        episodeRange = "EP $epNo",
                        status = o.optString("status", "completed"),
                        progress = o.optDouble("progress", 1.0).toFloat(),
                        speedText = o.optString("speedText", if (role == "pc") "LAN Direct" else "Phone Peer"),
                        sizeText = o.optString("sizeText", "Disk"),
                        mediaUrl = o.optString("mediaUrl", ""),
                        peerHost = clean,
                        peerRole = role,
                        posterUrl = o.optString("poster", ""),
                        score = o.optString("score", "")
                    )
                )
            }
        }
        fetchFrom(pcUrl, "pc")
        fetchFrom(phoneUrl, "phone")
        return all
    }

    fun queueDownload(
        pcUrl: String,
        phoneUrl: String,
        anime: AnimeItem,
        epNum: Int,
        store: AppStore
    ): Boolean {
        val payload = JSONObject().apply {
            put("subjectId", anime.id)
            put("animeTitle", anime.title)
            put("originalTitle", anime.originalTitle)
            put("poster", anime.posterUrl)
            put("episodeNumber", epNum)
            put("episodeTitle", "EP $epNum")
        }
        val cleanPc = HttpClient.normalizeBaseUrl(pcUrl)
        val cleanPhone = HttpClient.normalizeBaseUrl(phoneUrl)
        if (cleanPc.isNotBlank()) {
            val r = HttpClient.request("$cleanPc/api/downloads", "POST", payload.toString(), mapOf("Content-Type" to "application/json"), 3500)
            if (r.ok) return true
        }
        if (cleanPhone.isNotBlank()) {
            val r2 = HttpClient.request("$cleanPhone/api/downloads", "POST", payload.toString(), mapOf("Content-Type" to "application/json"), 3500)
            if (r2.ok) return true
        }
        val next = store.loadPendingDownloads() + payload
        store.savePendingDownloads(next)
        return false
    }

    fun startSr(
        pcUrl: String,
        streamUrl: String,
        preset: String,
        headers: Map<String, String> = emptyMap()
    ): SrStartResult {
        val cleanPc = HttpClient.normalizeBaseUrl(pcUrl)
        if (cleanPc.isBlank()) return SrStartResult(false, error = "PC URL missing")
        val hdrObj = JSONObject()
        headers.forEach { (k, v) -> hdrObj.put(k, v) }
        val payload = JSONObject().apply {
            put("inputUrl", streamUrl)
            put("preset", preset)
            put("headers", hdrObj)
        }
        val r = HttpClient.request("$cleanPc/api/sr/start", "POST", payload.toString(), mapOf("Content-Type" to "application/json"), 20000)
        if (r.ok) {
            val parsed = runCatching { JSONObject(r.text) }.getOrNull()
            val hls = parsed?.optString("hlsUrl", "").orEmpty()
            if (hls.isNotBlank()) {
                val resolvedHls = if (hls.startsWith("http")) hls else "$cleanPc$hls"
                return SrStartResult(
                    ok = true,
                    sessionId = parsed?.optString("sessionId", "").orEmpty(),
                    hlsUrl = resolvedHls,
                    encoder = parsed?.optString("encoder", "").orEmpty()
                )
            }
        }
        return SrStartResult(false, error = r.error.ifBlank { "SR start failed" })
    }

    fun heartbeatSr(srHost: String, sessionId: String) {
        val clean = HttpClient.normalizeBaseUrl(srHost)
        if (clean.isBlank() || sessionId.isBlank()) return
        HttpClient.request("$clean/api/sr/heartbeat/$sessionId", "POST", "{}", mapOf("Content-Type" to "application/json"), 2500)
    }

    fun stopSr(srHost: String, sessionId: String) {
        val clean = HttpClient.normalizeBaseUrl(srHost)
        if (clean.isBlank() || sessionId.isBlank()) return
        HttpClient.request("$clean/api/sr/$sessionId", "DELETE", timeoutMs = 2000)
    }

    fun syncSourcesFromPeer(pcUrl: String, phoneUrl: String, store: AppStore): List<SourceRuleStatus>? {
        val syncUrl = when {
            pcUrl.isNotBlank() -> "${HttpClient.normalizeBaseUrl(pcUrl)}/api/sources"
            phoneUrl.isNotBlank() -> "${HttpClient.normalizeBaseUrl(phoneUrl)}/api/sources"
            else -> return null
        }
        val r = HttpClient.request(syncUrl, "GET", headers = mapOf("Accept" to "application/json"), timeoutMs = 8000)
        if (!r.ok) return null
        return runCatching {
            val arr = if (r.text.trimStart().startsWith("[")) JSONArray(r.text)
            else JSONObject(r.text).optJSONArray("sources") ?: return null
            val list = buildList {
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    add(
                        SourceRuleStatus(
                            id = o.optString("id", "src_$i"),
                            name = o.optString("name", "Source $i"),
                            category = o.optString("category", o.optString("kind", "COMPANION")),
                            latencyMs = o.optInt("latencyMs", 60),
                            successRate = o.optDouble("successRate", 99.0),
                            enabled = o.optBoolean("enabled", true),
                            baseUrl = o.optString("baseUrl", ""),
                            kind = o.optString("kind", ""),
                            apiKey = o.optString("apiKey", "")
                        )
                    )
                }
            }
            if (list.isNotEmpty()) store.saveCustomSources(list)
            list
        }.getOrNull()
    }

    fun searchGroupedSources(hostUrl: String, keyword: String, origTitle: String): List<SourceMatch> {
        val host = HttpClient.normalizeBaseUrl(hostUrl)
        if (host.isBlank() || keyword.isBlank()) return emptyList()
        val ping = HttpClient.request("$host/api/health", "GET", timeoutMs = 1200)
        if (!ping.ok) return emptyList()
        var res = HttpClient.request(
            "$host/api/sources/search-grouped",
            "POST",
            JSONObject().put("keyword", keyword).toString(),
            mapOf("Content-Type" to "application/json"),
            10000
        )
        if (!res.ok && origTitle.isNotBlank() && origTitle != keyword) {
            res = HttpClient.request(
                "$host/api/sources/search-grouped",
                "POST",
                JSONObject().put("keyword", origTitle).toString(),
                mapOf("Content-Type" to "application/json"),
                10000
            )
        }
        if (!res.ok) return emptyList()
        return runCatching {
            val groups = JSONArray(res.text)
            buildList {
                for (i in 0 until groups.length()) {
                    val g = groups.optJSONObject(i) ?: continue
                    val srcId = g.optString("sourceId", "")
                    val srcName = g.optString("sourceName", "Companion")
                    val srcKind = g.optString("sourceKind", "companion")
                    val items = g.optJSONArray("items") ?: continue
                    for (j in 0 until items.length()) {
                        val it = items.optJSONObject(j) ?: continue
                        val aTitle = it.optString("animeTitle", keyword)
                        val roads = it.optJSONArray("roads") ?: continue
                        for (k in 0 until roads.length()) {
                            val rd = roads.optJSONObject(k) ?: continue
                            val epsArr = rd.optJSONArray("episodes") ?: JSONArray()
                            val epRefs = buildList {
                                for (m in 0 until epsArr.length()) {
                                    val ep = epsArr.optJSONObject(m) ?: continue
                                    add(
                                        EpisodeRef(
                                            episodeNumber = ep.optInt("episodeNumber", m + 1),
                                            rawRef = ep.optString("rawRef", "")
                                        )
                                    )
                                }
                            }
                            if (epRefs.isNotEmpty()) {
                                add(
                                    SourceMatch(
                                        sourceId = srcId,
                                        sourceName = srcName,
                                        sourceKind = srcKind,
                                        animeTitle = aTitle,
                                        roadName = rd.optString("roadName", "Line"),
                                        epCount = epRefs.size,
                                        episodes = epRefs
                                    )
                                )
                            }
                        }
                    }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun resolveViaCompanion(
        hostUrl: String,
        sid: Int,
        keyword: String,
        origTitle: String,
        epNum: Int,
        prefId: String,
        prefRef: String
    ): List<ResolvedStream> {
        val clean = HttpClient.normalizeBaseUrl(hostUrl)
        if (clean.isBlank()) return emptyList()
        if (prefId.isNotBlank() && prefRef.isNotBlank()) {
            val body = JSONObject().apply {
                put("sourceId", prefId)
                put("rawRef", prefRef)
            }.toString()
            val fast = HttpClient.request("$clean/api/sources/resolve-one", "POST", body, mapOf("Content-Type" to "application/json"), 12000)
            if (fast.ok) {
                val p = runCatching { JSONObject(fast.text) }.getOrNull()
                val sUrl = p?.optString("streamUrl", "").orEmpty()
                if (p?.optBoolean("ok", false) == true && sUrl.isNotBlank()) {
                    return listOf(
                        ResolvedStream(
                            origin = "online",
                            sourceName = prefId,
                            streamUrl = sUrl,
                            streamFormat = p.optString("streamFormat", HttpClient.detectStreamFormat(sUrl)),
                            headers = jsonToMap(p.optJSONObject("headers"))
                        )
                    )
                }
            }
        }
        val body = JSONObject().apply {
            put("subjectId", sid)
            put("keyword", keyword)
            put("originalTitle", origTitle)
            put("episodeNumber", epNum)
            put("preferredSourceId", prefId)
            put("rawRef", prefRef)
        }.toString()
        val res = HttpClient.request("$clean/api/sources/resolve", "POST", body, mapOf("Content-Type" to "application/json"), 15000)
        if (!res.ok) return emptyList()
        return runCatching {
            val arr = JSONObject(res.text).optJSONArray("streams") ?: return emptyList()
            buildList {
                for (i in 0 until arr.length()) {
                    val s = arr.optJSONObject(i) ?: continue
                    val url = s.optString("streamUrl", "")
                    if (url.isNotBlank()) {
                        add(
                            ResolvedStream(
                                origin = s.optString("origin", "online"),
                                sourceName = s.optString("sourceName", "Companion"),
                                streamUrl = url,
                                streamFormat = HttpClient.detectStreamFormat(url),
                                headers = jsonToMap(s.optJSONObject("headers"))
                            )
                        )
                    }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun sendWakeOnLan(macAddress: String): Boolean {
        val clean = macAddress.replace(":", "").replace("-", "").trim()
        if (clean.length != 12) return false
        return runCatching {
            val macBytes = ByteArray(6) { i -> clean.substring(i * 2, i * 2 + 2).toInt(16).toByte() }
            val packetBytes = ByteArray(6 + 16 * 6)
            for (i in 0 until 6) packetBytes[i] = 0xFF.toByte()
            for (i in 6 until packetBytes.size step 6) {
                System.arraycopy(macBytes, 0, packetBytes, i, 6)
            }
            DatagramSocket().use { sock ->
                sock.broadcast = true
                sock.send(DatagramPacket(packetBytes, packetBytes.size, InetAddress.getByName("255.255.255.255"), 9))
            }
            true
        }.getOrDefault(false)
    }

    private fun jsonToMap(obj: JSONObject?): Map<String, String> {
        if (obj == null) return emptyMap()
        return buildMap {
            val keys = obj.keys()
            while (keys.hasNext()) {
                val k = keys.next()
                put(k, obj.optString(k, ""))
            }
        }
    }
}
