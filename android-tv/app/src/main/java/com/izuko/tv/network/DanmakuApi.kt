package com.izuko.tv.network

import android.util.Base64
import com.izuko.tv.model.DanmakuComment
import org.json.JSONObject
import java.security.MessageDigest

object DanmakuApi {
    private fun dandanAuthHeaders(path: String, appId: String, appSecret: String): Map<String, String> {
        val h = HashMap<String, String>()
        h["Accept"] = "application/json"
        if (appId.isNotBlank() && appSecret.isNotBlank()) {
            val ts = (System.currentTimeMillis() / 1000L).toString()
            val raw = "$appId$ts$path$appSecret"
            val digest = MessageDigest.getInstance("SHA-256").digest(raw.toByteArray(Charsets.UTF_8))
            h["X-AppId"] = appId
            h["X-Timestamp"] = ts
            h["X-Signature"] = Base64.encodeToString(digest, Base64.NO_WRAP)
        }
        return h
    }

    fun fetchComments(subjectId: Int, episodeNumber: Int, appId: String = "", appSecret: String = ""): List<DanmakuComment> {
        if (subjectId <= 0) return emptyList()
        val bgmPath = "/api/v2/bangumi/bgmtv/$subjectId"
        val res = HttpClient.request("https://api.dandanplay.net$bgmPath", "GET", headers = dandanAuthHeaders(bgmPath, appId, appSecret), timeoutMs = 8000)
        if (!res.ok) return emptyList()
        val eps = runCatching { JSONObject(res.text).optJSONObject("bangumi")?.optJSONArray("episodes") }.getOrNull() ?: return emptyList()
        var targetEpId = 0
        for (i in 0 until eps.length()) {
            val ep = eps.optJSONObject(i) ?: continue
            if (ep.optInt("episodeNumber", 0) == episodeNumber) {
                targetEpId = ep.optInt("episodeId", 0)
                break
            }
        }
        if (targetEpId <= 0 && episodeNumber in 1..eps.length()) {
            targetEpId = eps.optJSONObject(episodeNumber - 1)?.optInt("episodeId", 0) ?: 0
        }
        if (targetEpId <= 0) return emptyList()

        val cmtPath = "/api/v2/comment/$targetEpId"
        val cRes = HttpClient.request("https://api.dandanplay.net$cmtPath?withRelated=true", "GET", headers = dandanAuthHeaders(cmtPath, appId, appSecret), timeoutMs = 10000)
        if (!cRes.ok) return emptyList()
        return runCatching {
            val arr = JSONObject(cRes.text).optJSONArray("comments") ?: return emptyList()
            buildList {
                for (i in 0 until minOf(arr.length(), 2500)) {
                    val o = arr.optJSONObject(i) ?: continue
                    val pParts = o.optString("p", "").split(',')
                    val msg = o.optString("m", "")
                    if (pParts.size >= 3 && msg.isNotBlank()) {
                        val timeSec = pParts[0].toFloatOrNull() ?: continue
                        val rgb = pParts[2].toIntOrNull() ?: 0xFFFFFF
                        add(DanmakuComment(timeSec, (0xFF000000.toInt()) or (rgb and 0xFFFFFF), msg))
                    }
                }
            }
        }.getOrDefault(emptyList())
    }
}
