package com.izuko.tv.network

import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.net.URLEncoder
import java.util.concurrent.TimeUnit

data class HttpResult(
    val ok: Boolean,
    val status: Int,
    val text: String,
    val error: String = ""
)

object HttpClient {
    const val USER_AGENT =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(6, TimeUnit.SECONDS)
        .readTimeout(15, TimeUnit.SECONDS)
        .writeTimeout(10, TimeUnit.SECONDS)
        .followRedirects(true)
        .build()

    fun request(
        url: String,
        method: String = "GET",
        body: String = "",
        headers: Map<String, String> = emptyMap(),
        timeoutMs: Int = 8000
    ): HttpResult {
        return runCatching {
            val callClient = if (timeoutMs == 8000) client else client.newBuilder()
                .connectTimeout(timeoutMs.toLong(), TimeUnit.MILLISECONDS)
                .readTimeout(timeoutMs.toLong(), TimeUnit.MILLISECONDS)
                .build()

            val builder = Request.Builder().url(url)
            headers.forEach { (k, v) -> builder.header(k, v) }
            if (!headers.keys.any { it.equals("User-Agent", ignoreCase = true) }) {
                builder.header("User-Agent", USER_AGENT)
            }

            when (method.uppercase()) {
                "POST" -> {
                    val ct = headers["Content-Type"] ?: "application/json; charset=utf-8"
                    builder.post(body.toRequestBody(ct.toMediaType()))
                }
                "DELETE" -> builder.delete()
                else -> builder.get()
            }

            callClient.newCall(builder.build()).execute().use { resp ->
                val text = resp.body?.string().orEmpty()
                HttpResult(
                    ok = resp.isSuccessful,
                    status = resp.code,
                    text = text,
                    error = if (resp.isSuccessful) "" else "HTTP ${resp.code}"
                )
            }
        }.getOrElse { ex ->
            HttpResult(ok = false, status = 0, text = "", error = ex.message ?: "Network error")
        }
    }

    fun urlEncode(raw: String): String =
        runCatching { URLEncoder.encode(raw, "UTF-8").replace("+", "%20") }.getOrDefault(raw)

    fun normalizeBaseUrl(rawUrl: String): String = rawUrl.trim().trimEnd('/')

    fun detectStreamFormat(url: String): String {
        val lower = url.lowercase()
        return when {
            lower.contains(".m3u8") || lower.contains("/sr/") || lower.contains("/index.m3u8") -> "hls"
            lower.contains(".mpd") -> "dash"
            lower.contains(".mkv") -> "mkv"
            lower.contains(".mp4") || lower.contains("d=mp4") -> "mp4"
            else -> "hls"
        }
    }
}
