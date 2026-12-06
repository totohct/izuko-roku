package com.izuko.tv.ui.screens

import android.net.Uri
import android.view.LayoutInflater
import android.view.ViewGroup
import android.widget.FrameLayout
import com.izuko.tv.R
import androidx.annotation.OptIn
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import coil.compose.AsyncImage
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.AssetDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.okhttp.OkHttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.PlayerView as Media3PlayerView
import com.izuko.tv.core.I18n
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.network.HttpClient
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.DanmakuOverlay
import kotlinx.coroutines.delay

class PlayerController(private val vm: MainViewModel) {
    var osdVisible by mutableStateOf(true)
    var osdBorderEntered by mutableStateOf(false)
    var focusOnTimeline by mutableStateOf(false)
    var osdBtnIdx by mutableStateOf(1) // 0:Prev, 1:Play/Pause, 2:Next, 3:Sources, 4:Danmaku, 5:Settings
    var activeDrawer by mutableStateOf("none") // "none" | "sources" | "settings"
    var drawerIdx by mutableStateOf(0)
    var upNextVisible by mutableStateOf(false)
    var upNextBtnIdx by mutableStateOf(0)
    var upNextDismissedForEp by mutableStateOf(false)
    var scrubPreviewVisible by mutableStateOf(false)
    var scrubTargetSec by mutableStateOf(0L)

    var isPlaying by mutableStateOf(true)
    var currentPosMs by mutableStateOf(0L)
    var durationMs by mutableStateOf(30000L)
    var playerErrorMsg by mutableStateOf("")
    var lastInteractionAtMs by mutableStateOf(System.currentTimeMillis())

    var exoPlayerRef: ExoPlayer? = null

    fun resetForSession() {
        osdVisible = true
        osdBorderEntered = false
        focusOnTimeline = false
        osdBtnIdx = 1
        activeDrawer = "none"
        drawerIdx = 0
        upNextVisible = false
        upNextDismissedForEp = false
        scrubPreviewVisible = false
        playerErrorMsg = ""
        lastInteractionAtMs = System.currentTimeMillis()
    }

    fun touchOsd() {
        osdVisible = true
        lastInteractionAtMs = System.currentTimeMillis()
    }

    fun hasPrevEp(): Boolean {
        val sess = vm.playerSession ?: return false
        return sess.currentEpisodeNumber > 1
    }

    fun hasNextEp(): Boolean {
        val sess = vm.playerSession ?: return false
        val maxEp = if (sess.episodes.isNotEmpty()) sess.episodes.maxOf { it.sort } else sess.anime.totalEpisodes.coerceAtLeast(1)
        return sess.currentEpisodeNumber < maxEp
    }

    fun togglePlayPause() {
        val p = exoPlayerRef ?: return
        if (p.isPlaying) {
            p.pause()
            isPlaying = false
            touchOsd()
        } else {
            p.play()
            isPlaying = true
            touchOsd()
        }
    }

    fun seekBy(deltaMs: Long) {
        val p = exoPlayerRef ?: return
        val dur = p.duration.takeIf { it > 0 } ?: durationMs
        val target = (p.currentPosition + deltaMs).coerceIn(0L, dur)
        p.seekTo(target)
        currentPosMs = target
        scrubTargetSec = target / 1000L
        scrubPreviewVisible = true
        touchOsd()
    }

    fun handleKey(key: RemoteKey): Boolean {
        val sess = vm.playerSession ?: return false

        // 1. Global hardware transport shortcuts
        when (key) {
            RemoteKey.PlayPause -> {
                togglePlayPause()
                return true
            }
            RemoteKey.Rewind -> {
                seekBy(-10_000L)
                return true
            }
            RemoteKey.FastForward -> {
                seekBy(10_000L)
                return true
            }
            RemoteKey.Menu -> {
                touchOsd()
                activeDrawer = if (activeDrawer == "settings") "none" else "settings"
                drawerIdx = 0
                return true
            }
            else -> {}
        }

        // 2. Wake hidden OSD on any D-pad press (except Back exits if user wants)
        if (!osdVisible && activeDrawer == "none" && !upNextVisible) {
            if (key == RemoteKey.Back) {
                vm.exitPlayer(currentPosMs / 1000L, durationMs / 1000L)
                return true
            }
            touchOsd()
            return true
        }

        // 3. Up Next Card active
        if (upNextVisible && activeDrawer == "none" && !osdBorderEntered && !focusOnTimeline) {
            when (key) {
                RemoteKey.Left -> if (upNextBtnIdx > 0) upNextBtnIdx--
                RemoteKey.Right -> if (upNextBtnIdx < 1) upNextBtnIdx++
                RemoteKey.Back -> { upNextVisible = false; upNextDismissedForEp = true }
                RemoteKey.Ok -> {
                    upNextVisible = false
                    if (upNextBtnIdx == 0) vm.switchPlayerEpisode(1)
                    else upNextDismissedForEp = true
                }
                else -> {}
            }
            return true
        }

        // 4. Right Drawer open
        if (activeDrawer != "none") {
            val count = if (activeDrawer == "sources") sess.streams.size.coerceAtLeast(1) else 5
            when (key) {
                RemoteKey.Back, RemoteKey.Left -> { activeDrawer = "none"; touchOsd() }
                RemoteKey.Up -> if (drawerIdx > 0) drawerIdx--
                RemoteKey.Down -> if (drawerIdx + 1 < count) drawerIdx++
                RemoteKey.Ok -> {
                    if (activeDrawer == "sources") {
                        vm.switchPlayerStream(drawerIdx)
                        activeDrawer = "none"
                    } else {
                        applySettingsRow(drawerIdx)
                    }
                    touchOsd()
                }
                else -> {}
            }
            return true
        }

        touchOsd()

        // 5. Timeline focus
        if (focusOnTimeline) {
            when (key) {
                RemoteKey.Back, RemoteKey.Down -> {
                    focusOnTimeline = false
                    scrubPreviewVisible = false
                    osdBorderEntered = false
                }
                RemoteKey.Left -> seekBy(-5_000L)
                RemoteKey.Right -> seekBy(5_000L)
                RemoteKey.Ok -> togglePlayPause()
                else -> {}
            }
            return true
        }

        // 6. Border-first Bottom OSD
        if (!osdBorderEntered) {
            when (key) {
                RemoteKey.Up -> focusOnTimeline = true
                RemoteKey.Down -> osdVisible = false
                RemoteKey.Back -> {
                    if (osdVisible) osdVisible = false
                    else vm.exitPlayer(currentPosMs / 1000L, durationMs / 1000L)
                }
                RemoteKey.Ok -> osdBorderEntered = true
                else -> {}
            }
            return true
        }

        // 7. Inside Bottom OSD buttons (0..5)
        when (key) {
            RemoteKey.Back -> osdBorderEntered = false
            RemoteKey.Up -> { osdBorderEntered = false; focusOnTimeline = true }
            RemoteKey.Down -> { osdBorderEntered = false; osdVisible = false }
            RemoteKey.Left -> if (osdBtnIdx > 0) osdBtnIdx--
            RemoteKey.Right -> if (osdBtnIdx < 5) osdBtnIdx++
            RemoteKey.Ok -> triggerOsdButton(osdBtnIdx)
            else -> {}
        }
        return true
    }

    fun triggerOsdButton(idx: Int) {
        touchOsd()
        when (idx) {
            0 -> if (hasPrevEp()) vm.switchPlayerEpisode(-1) else vm.showToast("Already at first episode")
            1 -> togglePlayPause()
            2 -> if (hasNextEp()) vm.switchPlayerEpisode(1) else vm.showToast("No next episode available")
            3 -> { activeDrawer = "sources"; drawerIdx = vm.playerSession?.activeStreamIndex ?: 0 }
            4 -> vm.updateConfig { it.copy(danmakuEnabled = !it.danmakuEnabled) }
            5 -> { activeDrawer = "settings"; drawerIdx = 0 }
        }
    }

    fun applySettingsRow(idx: Int) {
        val cfg = vm.config
        when (idx) {
            0 -> vm.togglePlayerSr(!cfg.srEnabled)
            1 -> {
                val presets = listOf("fast", "balanced", "heavy", "ultra", "fsrcnnx", "fsr")
                val next = presets[(presets.indexOf(cfg.srPreset) + 1) % presets.size]
                vm.updateConfig { it.copy(srPreset = next) }
            }
            2 -> vm.updateConfig { it.copy(danmakuEnabled = !it.danmakuEnabled) }
            3 -> {
                val ops = listOf(85, 65, 100, 45)
                val next = ops[(ops.indexOf(cfg.danmakuOpacityPct) + 1) % ops.size]
                vm.updateConfig { it.copy(danmakuOpacityPct = next) }
            }
            4 -> {
                val speeds = listOf("1.0x", "1.25x", "1.5x", "2.0x", "0.75x")
                val next = speeds[(speeds.indexOf(cfg.playbackVelocity) + 1) % speeds.size]
                vm.updateConfig { it.copy(playbackVelocity = next) }
                val f = next.removeSuffix("x").toFloatOrNull() ?: 1.0f
                exoPlayerRef?.setPlaybackSpeed(f)
            }
        }
    }
}

@OptIn(UnstableApi::class)
@Composable
fun PlayerScreen(vm: MainViewModel, ctrl: PlayerController) {
    val sess = vm.playerSession ?: return
    val stream = sess.streams.getOrElse(sess.activeStreamIndex) { sess.streams.first() }
    val context = LocalContext.current

    val exoPlayer = remember(sess.anime.id, sess.currentEpisodeNumber, stream.streamUrl) {
        val reqOk = HttpClient.client.newBuilder().build()
        val okFactory = OkHttpDataSource.Factory(reqOk).apply {
            val hdrs = HashMap(stream.headers)
            hdrs.putIfAbsent("User-Agent", HttpClient.USER_AGENT)
            setDefaultRequestProperties(hdrs)
        }
        val dsFactory: DataSource.Factory = DefaultDataSource.Factory(context, okFactory)
        ExoPlayer.Builder(context)
            .setMediaSourceFactory(DefaultMediaSourceFactory(dsFactory))
            .build()
            .apply {
                val mediaUri = Uri.parse(stream.streamUrl)
                setMediaItem(MediaItem.fromUri(mediaUri))
                val spd = vm.config.playbackVelocity.removeSuffix("x").toFloatOrNull() ?: 1.0f
                setPlaybackSpeed(spd)
                if (sess.initialPositionSec > 0L) seekTo(sess.initialPositionSec * 1000L)
                prepare()
                playWhenReady = true
            }
    }

    DisposableEffect(exoPlayer) {
        ctrl.exoPlayerRef = exoPlayer
        val listener = object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                ctrl.durationMs = exoPlayer.duration.takeIf { it > 0 } ?: ctrl.durationMs
                if (playbackState == Player.STATE_ENDED) {
                    if (ctrl.hasNextEp()) vm.switchPlayerEpisode(1)
                    else vm.exitPlayer(ctrl.currentPosMs / 1000L, ctrl.durationMs / 1000L)
                }
            }

            override fun onIsPlayingChanged(playing: Boolean) {
                ctrl.isPlaying = playing
            }

            override fun onPlayerError(error: PlaybackException) {
                ctrl.playerErrorMsg = error.message ?: "Playback error"
                // Auto-fallback to next stream or demo video if live stream failed
                val curIdx = sess.activeStreamIndex
                if (curIdx + 1 < sess.streams.size) {
                    vm.switchPlayerStream(curIdx + 1)
                }
            }
        }
        exoPlayer.addListener(listener)
        onDispose {
            val posSec = exoPlayer.currentPosition / 1000L
            val durSec = exoPlayer.duration.takeIf { it > 0 }?.div(1000L) ?: 0L
            if (durSec > 0L) vm.reportProgress(posSec, durSec)
            exoPlayer.removeListener(listener)
            exoPlayer.release()
            if (ctrl.exoPlayerRef === exoPlayer) ctrl.exoPlayerRef = null
        }
    }

    // Position ticker + 4.5s OSD auto-hide + Up Next cue
    LaunchedEffect(exoPlayer) {
        var reportTick = 0
        while (true) {
            ctrl.currentPosMs = exoPlayer.currentPosition.coerceAtLeast(0L)
            val d = exoPlayer.duration
            if (d > 0L) ctrl.durationMs = d

            val remMs = ctrl.durationMs - ctrl.currentPosMs
            if (ctrl.durationMs > 20_000L && remMs in 1..15_000L && ctrl.hasNextEp() && !ctrl.upNextDismissedForEp) {
                ctrl.upNextVisible = true
            }

            if (ctrl.osdVisible && ctrl.isPlaying && ctrl.activeDrawer == "none" && !ctrl.focusOnTimeline && !ctrl.osdBorderEntered) {
                if (System.currentTimeMillis() - ctrl.lastInteractionAtMs > 4500L) {
                    ctrl.osdVisible = false
                    ctrl.scrubPreviewVisible = false
                }
            }

            reportTick++
            if (reportTick >= 25 && ctrl.durationMs > 0L) {
                reportTick = 0
                vm.reportProgress(ctrl.currentPosMs / 1000L, ctrl.durationMs / 1000L)
            }
            delay(200)
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF05070C))
    ) {
        // 1. Video Surface (Media3 TextureView — prevents green YUV overlay on emulators & enables screencap preview)
        AndroidView(
            factory = { ctx ->
                (LayoutInflater.from(ctx).inflate(R.layout.player_surface_view, null) as Media3PlayerView).apply {
                    useController = false
                    player = exoPlayer
                    layoutParams = FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
                }
            },
            update = { pv -> if (pv.player !== exoPlayer) pv.player = exoPlayer },
            modifier = Modifier.fillMaxSize()
        )

        // Subtle vignette when OSD visible
        if (ctrl.osdVisible) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color(0x3005070C))
            )
        }

        // 2. Live Scrolling CJK Danmaku
        DanmakuOverlay(
            comments = vm.danmakuComments,
            currentPositionSec = ctrl.currentPosMs / 1000f,
            enabled = vm.config.danmakuEnabled,
            opacityPct = vm.config.danmakuOpacityPct,
            modifier = Modifier
                .align(Alignment.TopStart)
                .padding(top = 92.dp)
        )

        // 3. Top Translucent OSD Header (Matches Stitch 08 & 17 Cinema Player)
        if (ctrl.osdVisible) {
            Row(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 24.dp, start = 48.dp, end = 48.dp)
                    .fillMaxWidth()
                    .height(62.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(CinemaColors.BgSurfaceOverlay90)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(16.dp))
                    .padding(horizontal = 20.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(CinemaColors.BgContainerHigh)
                        .border(1.dp, CinemaColors.BorderKeycap, CircleShape)
                        .clickable { vm.exitPlayer(ctrl.currentPosMs / 1000L, ctrl.durationMs / 1000L) },
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, null, tint = Color.White, modifier = Modifier.size(18.dp))
                }
                Row(
                    modifier = Modifier.weight(1f),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Text(
                        "${sess.anime.title} · S1:E${sess.currentEpisodeNumber}",
                        style = cinemaTextStyle(21.sp, Color.White, bold = true),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    if (sess.episodeTitle.isNotBlank()) {
                        Text(
                            sess.episodeTitle,
                            style = cinemaTextStyle(14.sp, CinemaColors.TextSlate300),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    PlayerBadge("EPISODE ${sess.currentEpisodeNumber}", CinemaColors.AccentPrimary, CinemaColors.AccentPrimary.copy(alpha = 0.45f))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.StatusOnlineTint)
                            .border(1.dp, CinemaColors.StatusOnline.copy(alpha = 0.45f), RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 5.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(7.dp)
                    ) {
                        Box(Modifier.size(8.dp).clip(CircleShape).background(CinemaColors.StatusOnline))
                        Text(
                            if (sess.srActive) "PC Anime4K · ${sess.srEncoder}" else "${stream.sourceName} · Media3",
                            style = cinemaTextStyle(12.sp, CinemaColors.StatusOnline, bold = true)
                        )
                    }
                    PlayerBadge("${stream.streamFormat.uppercase()} · ${vm.config.playbackVelocity}", CinemaColors.AccentFocus, CinemaColors.AccentPrimary.copy(alpha = 0.45f))
                }
            }
        }

        // 4. Scrub Preview Card (Stitch 17)
        if (ctrl.scrubPreviewVisible) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomStart)
                    .padding(start = 48.dp, bottom = 204.dp)
                    .size(228.dp, 130.dp)
                    .shadow(18.dp, RoundedCornerShape(12.dp), ambientColor = CinemaColors.RatingAmber, spotColor = CinemaColors.RatingAmber)
                    .clip(RoundedCornerShape(12.dp))
                    .background(Brush.linearGradient(listOf(Color(0xFF1E3A8A), CinemaColors.BgVoid)))
                    .border(2.dp, CinemaColors.RatingAmber, RoundedCornerShape(12.dp))
            ) {
                if (sess.anime.posterUrl.isNotBlank()) {
                    AsyncImage(
                        model = sess.anime.posterUrl,
                        contentDescription = null,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize()
                    )
                }
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Brush.verticalGradient(listOf(Color(0x22090B10), Color(0xD9090B10))))
                )
                Row(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .fillMaxWidth()
                        .padding(10.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Icon(Icons.Rounded.PlayArrow, null, tint = CinemaColors.RatingAmber, modifier = Modifier.size(16.dp))
                        Text(formatTimeMs(ctrl.scrubTargetSec * 1000L), style = cinemaTextStyle(14.sp, CinemaColors.RatingAmber, bold = true))
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(6.dp))
                            .background(Color(0x33FFD166))
                            .border(1.dp, CinemaColors.RatingAmber.copy(alpha = 0.5f), RoundedCornerShape(6.dp))
                            .padding(horizontal = 8.dp, vertical = 2.dp)
                    ) {
                        Text("SCRUB ±5s", style = cinemaTextStyle(10.sp, CinemaColors.RatingAmber, bold = true))
                    }
                }
            }
        }

        // 5. Non-Overlapping Right Slide-Over Drawer (Stitch 08 & 09)
        if (ctrl.activeDrawer != "none") {
            Column(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(top = 100.dp, end = 48.dp)
                    .size(440.dp, 768.dp)
                    .shadow(28.dp, RoundedCornerShape(24.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                    .clip(RoundedCornerShape(24.dp))
                    .background(Color(0xF20E121B))
                    .border(1.5.dp, CinemaColors.AccentPrimary, RoundedCornerShape(24.dp))
                    .padding(22.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    val isSrc = ctrl.activeDrawer == "sources"
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(if (isSrc) "Switch Stream Source · 切換播放片源" else "Playback & GPU SR", style = cinemaTextStyle(19.sp, Color.White, bold = true))
                            Text(if (isSrc) "${sess.streams.size} Sources Matched · Direct Switch" else "Anime4K SR & Danmaku Settings", style = cinemaTextStyle(12.sp, CinemaColors.AccentPrimary))
                        }
                        PlayerBadge(if (isSrc) "${sess.streams.size} FOUND" else "5 OPT", CinemaColors.AccentPrimary, CinemaColors.AccentPrimary.copy(alpha = 0.5f))
                    }

                    if (isSrc) {
                        sess.streams.take(6).forEachIndexed { idx, st ->
                            val foc = idx == ctrl.drawerIdx
                            val active = idx == sess.activeStreamIndex
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (foc) Color(0xFF1A2338) else CinemaColors.BgContainer)
                                    .border(if (foc) 2.dp else 1.dp, if (foc) CinemaColors.AccentPrimary else if (active) CinemaColors.StatusOnline else CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                                    .clickable { vm.switchPlayerStream(idx); ctrl.activeDrawer = "none" }
                                    .padding(horizontal = 14.dp, vertical = 12.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp)
                            ) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                    Text(st.sourceName, style = cinemaTextStyle(15.sp, Color.White, bold = true), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    if (active) {
                                        Text("ACTIVE", style = cinemaTextStyle(11.sp, CinemaColors.StatusOnline, bold = true))
                                    }
                                }
                                Text("${st.streamFormat.uppercase()} · ${st.origin.uppercase()} · ${if (active) "Playing Now" else "OK to Switch"}", style = cinemaTextStyle(12.sp, if (foc) CinemaColors.AccentFocus else CinemaColors.TextSlate300))
                            }
                        }
                    } else {
                        val opts = listOf(
                            "PC Anime4K SR" to if (vm.config.srEnabled) "ON (${vm.config.srPreset})" else "OFF",
                            "SR Preset" to vm.config.srPreset.uppercase(),
                            "Danmaku Overlay" to if (vm.config.danmakuEnabled) "ON" else "OFF",
                            "Danmaku Opacity" to "${vm.config.danmakuOpacityPct}%",
                            "Playback Velocity" to vm.config.playbackVelocity
                        )
                        opts.forEachIndexed { idx, (k, v) ->
                            val foc = idx == ctrl.drawerIdx
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (foc) Color(0xFF1A2338) else CinemaColors.BgContainer)
                                    .border(if (foc) 2.dp else 1.dp, if (foc) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                                    .clickable { ctrl.applySettingsRow(idx) }
                                    .padding(horizontal = 14.dp, vertical = 15.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(k, style = cinemaTextStyle(15.sp, Color.White, bold = true))
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(999.dp))
                                        .background(if (foc) CinemaColors.AccentPrimary else CinemaColors.BgContainerHigh)
                                        .padding(horizontal = 12.dp, vertical = 4.dp)
                                ) {
                                    Text(v, style = cinemaTextStyle(12.sp, if (foc) CinemaColors.TextOnPrimary else CinemaColors.AccentFocus, bold = true))
                                }
                            }
                        }
                    }
                }

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(CinemaColors.BgContainer)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(12.dp))
                        .padding(horizontal = 14.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        if (vm.health.pcOnline) "● LAN PC Connected" else "● Standalone Direct",
                        style = cinemaTextStyle(12.sp, if (vm.health.pcOnline) CinemaColors.StatusOnline else CinemaColors.TextSlate300)
                    )
                    Text("Speed ${vm.config.playbackVelocity} · ◀ Close", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400))
                }
            }
        }

        // 6. Stitch 12 UpNextCard with Artwork Thumbnail
        if (ctrl.upNextVisible) {
            Column(
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .padding(end = 48.dp, bottom = 200.dp)
                    .size(440.dp, 184.dp)
                    .shadow(24.dp, RoundedCornerShape(18.dp), ambientColor = CinemaColors.StatusOnline, spotColor = CinemaColors.StatusOnline)
                    .clip(RoundedCornerShape(18.dp))
                    .background(Color(0xE60E121B))
                    .border(1.5.dp, Color(0xAA34D399), RoundedCornerShape(18.dp))
                    .padding(16.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(98.dp, 64.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(CinemaColors.BgContainerHigh)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(10.dp)),
                        contentAlignment = Alignment.Center
                    ) {
                        if (sess.anime.posterUrl.isNotBlank()) {
                            AsyncImage(model = sess.anime.posterUrl, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
                        }
                        Icon(Icons.Rounded.PlayArrow, null, tint = Color.White, modifier = Modifier.size(22.dp))
                    }
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text("NEXT EPISODE · 下一集", style = cinemaTextStyle(11.sp, CinemaColors.StatusOnline, bold = true))
                        Text("${sess.anime.title} · EP ${sess.currentEpisodeNumber + 1}", style = cinemaTextStyle(16.sp, Color.White, bold = true), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text("Seamless Auto-Play Ready", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    val b0Foc = ctrl.upNextBtnIdx == 0
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(38.dp)
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (b0Foc) CinemaColors.AccentPrimary else Color(0x99151B28))
                            .border(1.dp, if (b0Foc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable { ctrl.upNextVisible = false; vm.switchPlayerEpisode(1) },
                        contentAlignment = Alignment.Center
                    ) {
                        Text("Play Next Now", style = cinemaTextStyle(13.sp, if (b0Foc) CinemaColors.TextOnPrimary else Color.White, bold = true))
                    }
                    val b1Foc = ctrl.upNextBtnIdx == 1
                    Box(
                        modifier = Modifier
                            .width(142.dp)
                            .height(38.dp)
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (b1Foc) CinemaColors.AccentPrimary else Color(0x99151B28))
                            .border(1.dp, if (b1Foc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable { ctrl.upNextVisible = false; ctrl.upNextDismissedForEp = true },
                        contentAlignment = Alignment.Center
                    ) {
                        Text("Watch Credits", style = cinemaTextStyle(13.sp, if (b1Foc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200))
                    }
                }
            }
        }

        // 7. Stitch 08 & 17 Bottom Play Bar OSD — Strictly NO Stop Button
        if (ctrl.osdVisible) {
            val ratio = if (ctrl.durationMs > 0L) (ctrl.currentPosMs.toFloat() / ctrl.durationMs.toFloat()).coerceIn(0f, 1f) else 0f
            val borderFoc = !ctrl.osdBorderEntered && !ctrl.focusOnTimeline && ctrl.activeDrawer == "none"

            Column(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 26.dp, start = 48.dp, end = 48.dp)
                    .fillMaxWidth()
                    .height(152.dp)
                    .then(
                        if (borderFoc) Modifier.shadow(24.dp, RoundedCornerShape(24.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                        else Modifier
                    )
                    .clip(RoundedCornerShape(24.dp))
                    .background(CinemaColors.BgSurfaceOverlay95)
                    .border(if (borderFoc) 2.5.dp else 1.5.dp, if (borderFoc) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(24.dp))
                    .padding(horizontal = 26.dp, vertical = 18.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                // Scrubber Row (Stitch 17)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    Text(formatTimeMs(ctrl.currentPosMs), style = cinemaTextStyle(15.sp, Color.White, bold = true))
                    if (ctrl.focusOnTimeline) {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color(0x33FFD166))
                                .border(1.dp, CinemaColors.RatingAmber, RoundedCornerShape(999.dp))
                                .padding(horizontal = 12.dp, vertical = 4.dp)
                        ) {
                            Text("TIMELINE ACTIVE FOCUS", style = cinemaTextStyle(11.sp, CinemaColors.RatingAmber, bold = true))
                        }
                    }
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(14.dp),
                        contentAlignment = Alignment.CenterStart
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(8.dp)
                                .clip(RoundedCornerShape(4.dp))
                                .background(CinemaColors.BgContainerHigh)
                                .border(1.dp, if (ctrl.focusOnTimeline) CinemaColors.RatingAmber else CinemaColors.BorderCard, RoundedCornerShape(4.dp))
                        )
                        Box(
                            modifier = Modifier
                                .fillMaxWidth(ratio.coerceAtLeast(0.01f))
                                .height(8.dp)
                                .clip(RoundedCornerShape(4.dp))
                                .background(if (ctrl.focusOnTimeline) CinemaColors.RatingAmber else CinemaColors.AccentPrimary)
                        )
                    }
                    Text(formatTimeMs(ctrl.durationMs), style = cinemaTextStyle(15.sp, CinemaColors.TextSlate400))
                }

                // Controls Row: 0:Prev | 1:Play/Pause Circle | 2:Next | | | 3:Sources | 4:Danmaku | 5:Settings (NO STOP BUTTON)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        val f0 = ctrl.osdBorderEntered && !ctrl.focusOnTimeline && ctrl.osdBtnIdx == 0
                        Box(
                            modifier = Modifier
                                .size(40.dp)
                                .clip(CircleShape)
                                .background(if (f0) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (f0) 2.dp else 1.dp, if (f0) CinemaColors.AccentFocus else CinemaColors.BorderCard, CircleShape)
                                .clickable { ctrl.triggerOsdButton(0) },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                Icons.Rounded.SkipPrevious,
                                contentDescription = I18n.t(vm.config.lang, "prevEp"),
                                tint = if (f0) CinemaColors.TextOnPrimary else if (ctrl.hasPrevEp()) Color.White else CinemaColors.TextSlate500,
                                modifier = Modifier.size(22.dp)
                            )
                        }

                        val f1 = ctrl.osdBorderEntered && !ctrl.focusOnTimeline && ctrl.osdBtnIdx == 1
                        Box(
                            modifier = Modifier
                                .size(46.dp)
                                .shadow(if (f1) 18.dp else 8.dp, CircleShape, ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                                .clip(CircleShape)
                                .background(if (f1) CinemaColors.AccentFocus else CinemaColors.AccentPrimary)
                                .border(if (f1) 2.5.dp else 1.dp, Color(0xFFB6C4FF), CircleShape)
                                .clickable { ctrl.triggerOsdButton(1) },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = if (ctrl.isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                contentDescription = if (ctrl.isPlaying) "Pause" else "Play",
                                tint = CinemaColors.TextOnPrimary,
                                modifier = Modifier.size(26.dp)
                            )
                        }

                        val f2 = ctrl.osdBorderEntered && !ctrl.focusOnTimeline && ctrl.osdBtnIdx == 2
                        Box(
                            modifier = Modifier
                                .size(40.dp)
                                .clip(CircleShape)
                                .background(if (f2) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (f2) 2.dp else 1.dp, if (f2) CinemaColors.AccentFocus else CinemaColors.BorderCard, CircleShape)
                                .clickable { ctrl.triggerOsdButton(2) },
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                Icons.Rounded.SkipNext,
                                contentDescription = I18n.t(vm.config.lang, "nextEp"),
                                tint = if (f2) CinemaColors.TextOnPrimary else if (ctrl.hasNextEp()) Color.White else CinemaColors.TextSlate500,
                                modifier = Modifier.size(22.dp)
                            )
                        }

                        Box(Modifier.width(1.dp).height(24.dp).background(CinemaColors.BorderCard))

                        val chipActions = listOf(
                            Triple(3, Icons.Rounded.Dns, I18n.t(vm.config.lang, "switchSource")),
                            Triple(4, Icons.Rounded.Subtitles, I18n.t(vm.config.lang, if (vm.config.danmakuEnabled) "danmakuOn" else "danmakuOff")),
                            Triple(5, Icons.Rounded.Tune, "Settings · SR")
                        )
                        chipActions.forEach { (idx, icon, lbl) ->
                            val foc = ctrl.osdBorderEntered && !ctrl.focusOnTimeline && ctrl.osdBtnIdx == idx
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(if (foc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                    .border(if (foc) 2.dp else 1.dp, if (foc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                    .clickable { ctrl.triggerOsdButton(idx) }
                                    .padding(horizontal = 14.dp, vertical = 9.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(7.dp)
                            ) {
                                Icon(icon, null, tint = if (foc) CinemaColors.TextOnPrimary else CinemaColors.AccentPrimary, modifier = Modifier.size(16.dp))
                                Text(lbl, style = cinemaTextStyle(13.sp, if (foc) CinemaColors.TextOnPrimary else Color.White, bold = foc))
                            }
                        }
                    }

                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.BgContainer)
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .padding(horizontal = 14.dp, vertical = 7.dp)
                        ) {
                            Text(
                                "← Exit · OK Enter Bar · ▲ Timeline",
                                style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300)
                            )
                        }
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.BgContainer)
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .padding(horizontal = 14.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Text(stream.sourceName, style = cinemaTextStyle(12.sp, CinemaColors.TextSlate200, bold = true))
                            Text(stream.origin.uppercase(), style = cinemaTextStyle(11.sp, CinemaColors.StatusOnline, bold = true))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun PlayerBadge(text: String, textColor: Color, borderColor: Color) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(999.dp))
            .background(CinemaColors.BgContainer)
            .border(1.dp, borderColor, RoundedCornerShape(999.dp))
            .padding(horizontal = 14.dp, vertical = 5.dp)
    ) {
        Text(text, style = cinemaTextStyle(12.sp, textColor))
    }
}

private fun formatTimeMs(ms: Long): String {
    val totalSec = (ms / 1000L).coerceAtLeast(0L)
    val mins = totalSec / 60L
    val secs = totalSec % 60L
    return String.format("%02d:%02d", mins, secs)
}
