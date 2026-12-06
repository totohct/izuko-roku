package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend

class SettingsController(private val vm: MainViewModel) {
    var cardIdx by mutableStateOf(0) // 0:TL, 1:TR, 2:BL, 3:BR
    var insideCard by mutableStateOf(false)
    var innerRow by mutableStateOf(0) // 0..3

    fun focusDefault() {
        insideCard = false
    }

    fun handleKey(key: RemoteKey): Boolean {
        if (!insideCard) {
            when (key) {
                RemoteKey.Back -> return false
                RemoteKey.Left -> {
                    if (cardIdx % 2 == 0) return false
                    cardIdx--
                }
                RemoteKey.Right -> if (cardIdx % 2 == 0) cardIdx++
                RemoteKey.Up -> if (cardIdx >= 2) cardIdx -= 2
                RemoteKey.Down -> if (cardIdx < 2) cardIdx += 2
                RemoteKey.Ok -> { insideCard = true; innerRow = 0 }
                else -> {}
            }
            return true
        }
        when (key) {
            RemoteKey.Back -> insideCard = false
            RemoteKey.Up -> if (innerRow > 0) innerRow--
            RemoteKey.Down -> if (innerRow < 3) innerRow++
            RemoteKey.Left -> if (cardIdx % 2 == 1) { cardIdx--; innerRow = innerRow.coerceIn(0, 3) }
            RemoteKey.Right -> if (cardIdx % 2 == 0) { cardIdx++; innerRow = innerRow.coerceIn(0, 3) }
            RemoteKey.Ok -> triggerRowAction(cardIdx, innerRow)
            else -> {}
        }
        return true
    }

    fun triggerRowAction(cIdx: Int, rIdx: Int) {
        val cfg = vm.config
        when (cIdx to rIdx) {
            0 to 0 -> vm.updateConfig { it.copy(lang = if (it.lang == "en") "zh-TW" else "en") }
            0 to 1 -> {
                val modes = listOf("auto", "on", "off")
                val nextMode = modes[(modes.indexOf(cfg.srMode) + 1) % modes.size]
                vm.updateConfig { it.copy(srMode = nextMode, srEnabled = nextMode != "off") }
            }
            0 to 2 -> {
                val presets = listOf("fast", "balanced", "heavy", "ultra", "fsrcnnx", "fsr", "soft")
                val nextPreset = presets[(presets.indexOf(cfg.srPreset) + 1) % presets.size]
                vm.updateConfig { it.copy(srPreset = nextPreset) }
            }
            0 to 3 -> vm.modalState.open(
                "Companion Pairing",
                "PC URL: ${cfg.pcUrl.ifBlank { "(Not Paired)" }}\nPhone URL: ${cfg.phoneUrl.ifBlank { "(Not Paired)" }}\nRun HCT TV Companion on PC or Phone and tap Sync to Projector, or press Test RTT.",
                listOf("Auto-Discover LAN", "Test RTT", "Close"),
                0
            ) { pick ->
                if (pick == 0 || pick == 1) vm.testLanPing()
            }
            1 to 0 -> vm.textInputState.open(
                titleText = "Edit PC Companion LAN URL · 設定電腦端 LAN 位址",
                subtitleText = "Field 1 of 3 · PC Companion LAN URL",
                initialText = cfg.pcUrl,
                placeholderText = "http://192.168.1.50:19800",
                chips = listOf("http://192.168.", ":19800", ":8765"),
                inputType = androidx.compose.ui.text.input.KeyboardType.Uri
            ) { text ->
                vm.updateConfig { it.copy(pcUrl = text) }
                vm.testLanPing()
            }
            1 to 1 -> vm.textInputState.open(
                titleText = "Edit Phone Companion LAN URL · 設定手機端 LAN 位址",
                subtitleText = "Field 2 of 3 · Phone Companion LAN URL",
                initialText = cfg.phoneUrl,
                placeholderText = "http://192.168.1.77:19800",
                chips = listOf("http://192.168.", ":19800", ":8765"),
                inputType = androidx.compose.ui.text.input.KeyboardType.Uri
            ) { text ->
                vm.updateConfig { it.copy(phoneUrl = text) }
                vm.testLanPing()
            }
            1 to 2 -> vm.updateConfig { it.copy(autoDiscoverLan = !it.autoDiscoverLan) }
            1 to 3 -> vm.testLanPing()
            2 to 0 -> vm.textInputState.open(
                titleText = "Edit Bangumi Access Token · 設定個人追番憑證",
                subtitleText = "Field 3 of 3 · Optional Personal Access Token",
                initialText = cfg.bgmToken,
                placeholderText = "Paste Bangumi personal access token...",
                inputType = androidx.compose.ui.text.input.KeyboardType.Ascii
            ) { text ->
                vm.updateConfig { it.copy(bgmToken = text) }
            }
            2 to 1 -> vm.updateConfig { it.copy(audioFlac = !it.audioFlac) }
            2 to 2 -> {
                val prios = listOf("Disk First (0ms)", "Companion First", "Standalone First", "Lowest Latency")
                val next = prios[(prios.indexOf(cfg.sourcePriority) + 1) % prios.size]
                vm.updateConfig { it.copy(sourcePriority = next) }
            }
            2 to 3 -> vm.showSourceSync = true
            3 to 0 -> vm.updateConfig { it.copy(danmakuEnabled = !it.danmakuEnabled) }
            3 to 1 -> {
                val ops = listOf(85, 65, 100, 45)
                val nextOp = ops[(ops.indexOf(cfg.danmakuOpacityPct) + 1) % ops.size]
                vm.updateConfig { it.copy(danmakuOpacityPct = nextOp) }
            }
            3 to 2 -> vm.sendWol()
            3 to 3 -> {
                vm.config = vm.store.resetConfig()
                vm.showToast("Defaults restored")
            }
        }
    }
}

private data class SettingRowSpec(val label: String, val sub: String, val value: String)

@Composable
fun SettingsScreen(vm: MainViewModel, ctrl: SettingsController, isContentFocused: Boolean) {
    val cfg = vm.config
    val cardSpecs = listOf(
        "1. Language & Cinema Output" to listOf(
            SettingRowSpec("UI Language", "界面語言", if (cfg.lang == "en") "English (US)" else "繁體中文"),
            SettingRowSpec("Anime4K SuperRes", "超解像模式", cfg.srMode.uppercase()),
            SettingRowSpec("Shader Preset", "畫質預設", cfg.srPreset.replaceFirstChar { it.uppercase() }),
            SettingRowSpec("Companion Pairing", "裝置配對", "Open Pairing")
        ),
        "2. PC Companion & LAN Peers" to listOf(
            SettingRowSpec("PC Companion URL", "電腦端位址", cfg.pcUrl.ifBlank { "(Auto LAN)" }),
            SettingRowSpec("Phone Companion URL", "手機端位址", cfg.phoneUrl.ifBlank { "(Standby)" }),
            SettingRowSpec("Auto-Discover LAN", "自動探索區域網路", if (cfg.autoDiscoverLan) "Enabled" else "Manual"),
            SettingRowSpec("Peer Health Check", "連線延遲測試", if (vm.health.pcLatencyMs > 0) "${vm.health.pcLatencyMs} ms" else "Run RTT Check")
        ),
        "3. Bangumi, Sources & Audio" to listOf(
            SettingRowSpec("Bangumi Token", "個人追番憑證", if (cfg.bgmToken.isBlank()) "Not Set" else "Configured ••••"),
            SettingRowSpec("Audio Preference", "音訊軌道偏好", if (cfg.audioFlac) "FLAC Lossless" else "AAC Stereo"),
            SettingRowSpec("Source Priority", "片源優先序", cfg.sourcePriority),
            SettingRowSpec("Kazumi & Sources", "管理解析規則", "Open SourceSync")
        ),
        "4. Danmaku & System" to listOf(
            SettingRowSpec("Danmaku Overlay", "實時彈幕開關", if (cfg.danmakuEnabled) "ON" else "OFF"),
            SettingRowSpec("Danmaku Opacity", "彈幕透明度", "${cfg.danmakuOpacityPct}%"),
            SettingRowSpec("Wake-on-LAN PC", "遠端喚醒電腦", "Send Magic Pkt"),
            SettingRowSpec("Factory Defaults", "重設安全設定", "Restore Safe")
        )
    )

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 40.dp, end = 40.dp, top = 20.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            // Header
            Row(
                modifier = Modifier.width(1560.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box(Modifier.size(12.dp, 28.dp).clip(RoundedCornerShape(6.dp)).background(CinemaColors.AccentPrimary))
                    Text("System Settings · 系統與效能設定", style = cinemaTextStyle(26.sp, CinemaColors.TextWhite, bold = true))
                }
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.BgSurfaceOverlay90)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .padding(horizontal = 18.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Box(Modifier.size(9.dp).clip(CircleShape).background(CinemaColors.StatusOnline))
                    Text("Android TV · 1920x1080 Cinema Stage", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200))
                }
            }

            // 2x2 Bento Panel Matrix (each card 770 x 438, 4 uniform 72dp rows)
            Column(verticalArrangement = Arrangement.spacedBy(20.dp)) {
                for (rowBlock in 0..1) {
                    Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                        for (colBlock in 0..1) {
                            val cIdx = rowBlock * 2 + colBlock
                            val (cardTitle, rows) = cardSpecs[cIdx]
                            val cardSelected = isContentFocused && ctrl.cardIdx == cIdx
                            val borderFoc = cardSelected && !ctrl.insideCard

                            Column(
                                modifier = Modifier
                                    .size(770.dp, 438.dp)
                                    .clip(RoundedCornerShape(16.dp))
                                    .background(CinemaColors.BgSurface)
                                    .border(
                                        width = if (borderFoc) 3.5.dp else if (cardSelected) 1.5.dp else 1.dp,
                                        color = if (borderFoc) CinemaColors.AccentPrimary else if (cardSelected) CinemaColors.AccentPrimary.copy(alpha = 0.45f) else CinemaColors.BorderCard,
                                        shape = RoundedCornerShape(16.dp)
                                    )
                                    .padding(horizontal = 24.dp, vertical = 18.dp),
                                verticalArrangement = Arrangement.spacedBy(10.dp)
                            ) {
                                // Card Header (h=48dp)
                                Row(
                                    modifier = Modifier.fillMaxWidth().height(42.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Text(cardTitle, style = cinemaTextStyle(18.sp, CinemaColors.TextWhite, bold = true))
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(999.dp))
                                            .background(if (borderFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                            .padding(horizontal = 12.dp, vertical = 4.dp)
                                    ) {
                                        Text(
                                            when {
                                                cardSelected && ctrl.insideCard -> "EDITING · BACK TO EXIT"
                                                borderFoc -> "OK TO ENTER"
                                                else -> "CARD ${cIdx + 1}"
                                            },
                                            style = cinemaTextStyle(11.sp, if (borderFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = borderFoc)
                                        )
                                    }
                                }

                                // 4 Uniform 72dp Rows
                                rows.forEachIndexed { rIdx, spec ->
                                    val rowFoc = cardSelected && ctrl.insideCard && ctrl.innerRow == rIdx
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(72.dp)
                                            .clip(RoundedCornerShape(12.dp))
                                            .background(if (rowFoc) CinemaColors.BgContainerHigh else CinemaColors.BgContainer)
                                            .border(if (rowFoc) 2.5.dp else 1.dp, if (rowFoc) CinemaColors.AccentPrimary else CinemaColors.BorderCard, RoundedCornerShape(12.dp))
                                            .clickable {
                                                ctrl.cardIdx = cIdx
                                                ctrl.insideCard = true
                                                ctrl.innerRow = rIdx
                                                ctrl.triggerRowAction(cIdx, rIdx)
                                            }
                                            .padding(horizontal = 16.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.SpaceBetween
                                    ) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(spec.label, style = cinemaTextStyle(15.sp, CinemaColors.TextWhite, bold = true))
                                            Text(spec.sub, style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400))
                                        }
                                        Box(
                                            modifier = Modifier
                                                .widthIn(max = 260.dp)
                                                .clip(RoundedCornerShape(999.dp))
                                                .background(if (rowFoc) CinemaColors.AccentPrimary else CinemaColors.BgSurface)
                                                .border(1.dp, if (rowFoc) Color.White else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                                .padding(horizontal = 14.dp, vertical = 7.dp)
                                        ) {
                                            Text(
                                                spec.value,
                                                style = cinemaTextStyle(13.sp, if (rowFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200, bold = rowFoc),
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Exit Card / Rail",
            okText = "Enter Card / Toggle",
            lrText = "Switch Card",
            udText = "Row / Card",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
