package com.izuko.tv

import android.os.Bundle
import android.view.KeyEvent
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.core.I18n
import com.izuko.tv.model.NavTab
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.screens.*
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.CinemaStageBox
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.CinemaModalOverlay
import com.izuko.tv.ui.widgets.NativeTextInputModal

class MainActivity : ComponentActivity() {
    private val vm: MainViewModel by viewModels()
    private var keyDispatcher: ((RemoteKey) -> Boolean)? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                keyDispatcher?.invoke(RemoteKey.Back)
            }
        })
        setContent {
            CinemaStageBox {
                val bootCtrl = remember { BootSplashController(vm) }
                val exploreCtrl = remember { ExploreController(vm) }
                val categoryCtrl = remember { CategoryGridController(vm) }
                val scheduleCtrl = remember { ScheduleController(vm) }
                val searchCtrl = remember { SearchController(vm) }
                val watchlistCtrl = remember { WatchlistController(vm) }
                val downloadsCtrl = remember { DownloadsController(vm) }
                val settingsCtrl = remember { SettingsController(vm) }
                val sourceSyncCtrl = remember { SourceSyncController(vm) }
                val detailsCtrl = remember { DetailsController(vm) }
                val playerCtrl = remember { PlayerController(vm) }

                LaunchedEffect(vm.detailsAnime?.id) {
                    if (vm.detailsAnime != null) detailsCtrl.resetOnOpen()
                }
                LaunchedEffect(vm.playerSession?.anime?.id, vm.playerSession?.currentEpisodeNumber) {
                    if (vm.playerSession != null) playerCtrl.resetForSession()
                }
                LaunchedEffect(vm.showCategoryGrid) {
                    if (vm.showCategoryGrid) categoryCtrl.focusDefault()
                }
                LaunchedEffect(vm.showSourceSync) {
                    if (vm.showSourceSync) sourceSyncCtrl.focusDefault()
                }

                fun focusActiveTabContent() {
                    if (vm.showCategoryGrid) {
                        categoryCtrl.focusDefault()
                        return
                    }
                    when (vm.activeTab) {
                        NavTab.Explore -> exploreCtrl.focusDefault()
                        NavTab.Schedule -> scheduleCtrl.focusDefault()
                        NavTab.Search -> searchCtrl.focusDefault()
                        NavTab.Watchlist -> watchlistCtrl.focusDefault()
                        NavTab.Downloads -> downloadsCtrl.focusDefault()
                        NavTab.Settings -> settingsCtrl.focusDefault()
                    }
                }

                keyDispatcher = { key ->
                    when {
                        vm.textInputState.visible -> {
                            if (key == RemoteKey.Back) {
                                vm.textInputState.dismiss()
                                true
                            } else false
                        }
                        vm.modalState.visible -> vm.modalState.handleKey(key)
                        vm.bootActive -> bootCtrl.handleKey(key)
                        vm.playerSession != null -> playerCtrl.handleKey(key)
                        vm.detailsAnime != null -> detailsCtrl.handleKey(key)
                        vm.showSourceSync -> sourceSyncCtrl.handleKey(key)
                        vm.focusOnRail -> {
                            when (key) {
                                RemoteKey.Up -> if (vm.railCursorIdx > 0) vm.railCursorIdx--
                                RemoteKey.Down -> if (vm.railCursorIdx < 5) vm.railCursorIdx++
                                RemoteKey.Right -> {
                                    vm.focusOnRail = false
                                    focusActiveTabContent()
                                }
                                RemoteKey.Ok -> {
                                    val chosen = NavTab.entries[vm.railCursorIdx]
                                    vm.selectNavTab(chosen)
                                    focusActiveTabContent()
                                }
                                RemoteKey.Back -> vm.handleRailBack { finish() }
                                else -> {}
                            }
                            true
                        }
                        else -> {
                            val handled = if (vm.showCategoryGrid) {
                                categoryCtrl.handleKey(key)
                            } else {
                                when (vm.activeTab) {
                                    NavTab.Explore -> exploreCtrl.handleKey(key)
                                    NavTab.Schedule -> scheduleCtrl.handleKey(key)
                                    NavTab.Search -> searchCtrl.handleKey(key)
                                    NavTab.Watchlist -> watchlistCtrl.handleKey(key)
                                    NavTab.Downloads -> downloadsCtrl.handleKey(key)
                                    NavTab.Settings -> settingsCtrl.handleKey(key)
                                }
                            }
                            if (!handled && (key == RemoteKey.Back || key == RemoteKey.Left)) {
                                vm.focusOnRail = true
                                vm.railCursorIdx = vm.activeTab.index
                            }
                            true
                        }
                    }
                }

                Box(modifier = Modifier.fillMaxSize().background(CinemaColors.BgVoid)) {
                    // 1. Left Rail + Main Content Stage
                    Row(modifier = Modifier.fillMaxSize()) {
                        LeftNavigationRail(
                            vm = vm,
                            onPickTab = { tab ->
                                vm.selectNavTab(tab)
                                focusActiveTabContent()
                            }
                        )

                        Box(modifier = Modifier.size(1640.dp, 1080.dp)) {
                            val isContentFocused = !vm.focusOnRail && !vm.bootActive && vm.detailsAnime == null && vm.playerSession == null && !vm.textInputState.visible && !vm.modalState.visible
                            when {
                                vm.showSourceSync -> SourceSyncScreen(vm, sourceSyncCtrl)
                                vm.showCategoryGrid -> CategoryGridScreen(vm, categoryCtrl, isContentFocused)
                                vm.activeTab == NavTab.Explore -> ExploreScreen(vm, exploreCtrl, isContentFocused)
                                vm.activeTab == NavTab.Schedule -> ScheduleScreen(vm, scheduleCtrl, isContentFocused)
                                vm.activeTab == NavTab.Search -> SearchScreen(vm, searchCtrl, isContentFocused)
                                vm.activeTab == NavTab.Watchlist -> WatchlistScreen(vm, watchlistCtrl, isContentFocused)
                                vm.activeTab == NavTab.Downloads -> DownloadsScreen(vm, downloadsCtrl, isContentFocused)
                                vm.activeTab == NavTab.Settings -> SettingsScreen(vm, settingsCtrl, isContentFocused)
                            }
                        }
                    }

                    // 2. Full-Bleed Views
                    if (vm.detailsAnime != null) {
                        DetailsScreen(vm, detailsCtrl)
                    }
                    if (vm.playerSession != null) {
                        PlayerScreen(vm, playerCtrl)
                    }
                    if (vm.bootActive) {
                        BootSplashScreen(vm, bootCtrl)
                    }

                    // 3. Modals
                    NativeTextInputModal(vm.textInputState)
                    CinemaModalOverlay(vm.modalState)

                    // 4. Top Toast & Double-Back Exit Toast
                    if (vm.toastText.isNotBlank()) {
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .padding(top = 28.dp)
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color(0xF2151B28))
                                .border(1.5.dp, CinemaColors.AccentPrimary, RoundedCornerShape(999.dp))
                                .padding(horizontal = 28.dp, vertical = 12.dp)
                        ) {
                            Text(vm.toastText, style = cinemaTextStyle(18.sp, Color.White))
                        }
                    }

                    if (vm.showExitToast) {
                        Row(
                            modifier = Modifier
                                .align(Alignment.BottomEnd)
                                .padding(end = 48.dp, bottom = 92.dp)
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color(0xF21E2536))
                                .border(1.dp, CinemaColors.AccentPrimary, RoundedCornerShape(999.dp))
                                .padding(horizontal = 20.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)
                        ) {
                            Icon(Icons.Rounded.Info, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(18.dp))
                            Text(I18n.t(vm.config.lang, "pressBackToExit"), style = cinemaTextStyle(14.sp, Color.White))
                        }
                    }
                }
            }
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN) {
            if (vm.textInputState.visible || vm.isInlineTextEditing) {
                if (event.keyCode == KeyEvent.KEYCODE_ESCAPE && keyDispatcher?.invoke(RemoteKey.Back) == true) {
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
            val mapped = when (event.keyCode) {
                KeyEvent.KEYCODE_DPAD_UP -> RemoteKey.Up
                KeyEvent.KEYCODE_DPAD_DOWN -> RemoteKey.Down
                KeyEvent.KEYCODE_DPAD_LEFT -> RemoteKey.Left
                KeyEvent.KEYCODE_DPAD_RIGHT -> RemoteKey.Right
                KeyEvent.KEYCODE_DPAD_CENTER, KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> RemoteKey.Ok
                KeyEvent.KEYCODE_ESCAPE -> RemoteKey.Back
                KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE, KeyEvent.KEYCODE_MEDIA_PLAY, KeyEvent.KEYCODE_MEDIA_PAUSE, KeyEvent.KEYCODE_SPACE -> RemoteKey.PlayPause
                KeyEvent.KEYCODE_MEDIA_REWIND -> RemoteKey.Rewind
                KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> RemoteKey.FastForward
                KeyEvent.KEYCODE_MENU -> RemoteKey.Menu
                else -> null
            }
            if (mapped != null && keyDispatcher?.invoke(mapped) == true) {
                return true
            }
        }
        return super.dispatchKeyEvent(event)
    }
}

@Composable
private fun LeftNavigationRail(vm: MainViewModel, onPickTab: (NavTab) -> Unit) {
    val navIcons: List<ImageVector> = listOf(
        Icons.Rounded.Explore,
        Icons.Rounded.CalendarMonth,
        Icons.Rounded.Search,
        Icons.Rounded.Bookmark,
        Icons.Rounded.Download,
        Icons.Rounded.Settings
    )

    Column(
        modifier = Modifier
            .size(280.dp, 1080.dp)
            .background(CinemaColors.BgRail)
            .border(1.dp, CinemaColors.BorderShell)
            .padding(24.dp, 32.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            // Brand Lockup
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                Box(
                    modifier = Modifier
                        .size(56.dp)
                        .shadow(18.dp, RoundedCornerShape(16.dp), ambientColor = CinemaColors.BrandRose, spotColor = CinemaColors.BrandRose)
                        .clip(RoundedCornerShape(16.dp))
                        .background(Brush.linearGradient(listOf(CinemaColors.BrandRose, CinemaColors.BrandRoseTo))),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.Rounded.Tv, null, tint = Color.White, modifier = Modifier.size(32.dp))
                }
                Column {
                    Text(I18n.t(vm.config.lang, "appName"), style = cinemaTextStyle(24.sp, Color.White, bold = true))
                    Text(I18n.t(vm.config.lang, "brandSub"), style = cinemaTextStyle(12.sp, CinemaColors.AccentPrimary, bold = true))
                }
            }

            // Machine Status Card
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(68.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(CinemaColors.BgContainer)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Box(
                    Modifier
                        .size(10.dp)
                        .clip(CircleShape)
                        .background(if (vm.health.pcOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn)
                )
                Column {
                    Text(
                        if (vm.health.pcOnline) "PC Online · ${vm.health.pcName}" else "PC Offline · Standalone",
                        style = cinemaTextStyle(13.sp, Color.White, bold = true),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        if (vm.health.pcOnline) "Anime4K HIP Ready" else "5 Direct Sources Active",
                        style = cinemaTextStyle(11.sp, CinemaColors.TextSlate400),
                        maxLines = 1
                    )
                }
            }

            // Telemetry + Admin Row
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(46.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(CinemaColors.BgContainer)
                    .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                    .padding(horizontal = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(
                        if (vm.health.pcOnline) Icons.Rounded.Memory else Icons.Rounded.Router,
                        null,
                        tint = if (vm.health.pcOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn,
                        modifier = Modifier.size(18.dp)
                    )
                    Text(
                        if (vm.health.pcOnline) "HIP 99.4%" else "Standalone",
                        style = cinemaTextStyle(12.sp, if (vm.health.pcOnline) CinemaColors.StatusOnline else CinemaColors.StatusWarn)
                    )
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(
                        modifier = Modifier.size(26.dp).clip(CircleShape).background(CinemaColors.BrandRose),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.Person, null, tint = Color.White, modifier = Modifier.size(14.dp))
                    }
                    Text("Admin", style = cinemaTextStyle(12.sp, Color.White))
                }
            }

            // 6 Nav Items
            Column(verticalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.padding(top = 8.dp)) {
                NavTab.entries.forEach { tab ->
                    val isActive = tab == vm.activeTab
                    val isCursor = vm.focusOnRail && tab.index == vm.railCursorIdx
                    val bg = when {
                        isCursor -> Color(0xFF1A2338)
                        isActive -> CinemaColors.BgContainer
                        else -> Color.Transparent
                    }
                    val borderCol = when {
                        isCursor -> CinemaColors.AccentPrimary
                        isActive -> CinemaColors.BorderCard
                        else -> Color.Transparent
                    }
                    val fg = when {
                        isCursor || isActive -> Color.White
                        else -> CinemaColors.TextSlate400
                    }
                    val barColor = when {
                        isCursor || isActive -> CinemaColors.AccentPrimary
                        else -> Color.Transparent
                    }
                    val glow = if (isCursor) {
                        Modifier.shadow(16.dp, RoundedCornerShape(14.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                    } else Modifier

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp)
                            .then(glow)
                            .clip(RoundedCornerShape(14.dp))
                            .background(bg)
                            .border(if (isCursor) 1.5.dp else 1.dp, borderCol, RoundedCornerShape(14.dp))
                            .clickable { onPickTab(tab) }
                            .padding(horizontal = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Box(Modifier.size(4.dp, 24.dp).clip(RoundedCornerShape(2.dp)).background(barColor))
                        Icon(
                            navIcons[tab.index],
                            null,
                            tint = if (isCursor || isActive) CinemaColors.AccentPrimary else CinemaColors.TextSlate400,
                            modifier = Modifier.size(22.dp)
                        )
                        Text(I18n.t(vm.config.lang, tab.i18nKey), style = cinemaTextStyle(16.sp, fg, bold = isCursor || isActive))
                    }
                }
            }
        }

        // Footer Network Card
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(52.dp)
                .clip(RoundedCornerShape(14.dp))
                .background(CinemaColors.BgContainer)
                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(14.dp))
                .padding(horizontal = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            Icon(Icons.Rounded.Wifi, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(20.dp))
            Text(if (vm.health.pcOnline) "LAN Connected" else "Wi-Fi Direct", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
        }
    }
}
