package com.izuko.tv.ui.widgets

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle

class CinemaModalState {
    var visible by mutableStateOf(false)
    var title by mutableStateOf("")
    var body by mutableStateOf("")
    var buttons by mutableStateOf<List<String>>(emptyList())
    var btnIdx by mutableStateOf(0)
    private var onPick: ((Int) -> Unit)? = null

    fun open(title: String, body: String, buttons: List<String>, defaultIdx: Int = 0, callback: (Int) -> Unit) {
        this.title = title
        this.body = body
        this.buttons = buttons
        this.btnIdx = defaultIdx.coerceIn(0, (buttons.size - 1).coerceAtLeast(0))
        this.onPick = callback
        this.visible = true
    }

    fun dismiss() {
        visible = false
    }

    fun handleKey(key: RemoteKey): Boolean {
        if (!visible) return false
        when (key) {
            RemoteKey.Back -> dismiss()
            RemoteKey.Left -> if (btnIdx > 0) btnIdx--
            RemoteKey.Right -> if (btnIdx + 1 < buttons.size) btnIdx++
            RemoteKey.Ok -> {
                val idx = btnIdx
                visible = false
                onPick?.invoke(idx)
            }
            else -> {}
        }
        return true
    }

    fun selectButton(idx: Int) {
        btnIdx = idx
        visible = false
        onPick?.invoke(idx)
    }
}

@Composable
fun CinemaModalOverlay(state: CinemaModalState) {
    if (!state.visible) return
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(CinemaColors.BgModalScrim),
        contentAlignment = Alignment.Center
    ) {
        Column(
            modifier = Modifier
                .width(860.dp)
                .shadow(28.dp, RoundedCornerShape(24.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                .clip(RoundedCornerShape(24.dp))
                .background(CinemaColors.BgSurface)
                .border(1.5.dp, CinemaColors.BorderCard, RoundedCornerShape(24.dp))
                .padding(horizontal = 36.dp, vertical = 30.dp),
            verticalArrangement = Arrangement.spacedBy(22.dp)
        ) {
            Text(state.title, style = cinemaTextStyle(26.sp, CinemaColors.TextWhite, bold = true))
            Text(
                state.body,
                style = cinemaTextStyle(17.sp, CinemaColors.TextSlate300).copy(lineHeight = 24.sp)
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(16.dp, Alignment.End)
            ) {
                state.buttons.forEachIndexed { idx, label ->
                    val focused = idx == state.btnIdx
                    Box(
                        modifier = Modifier
                            .then(
                                if (focused) Modifier.shadow(16.dp, RoundedCornerShape(999.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                                else Modifier
                            )
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (focused) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                            .border(if (focused) 2.dp else 1.dp, if (focused) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable { state.selectButton(idx) }
                            .padding(horizontal = 22.dp, vertical = 11.dp)
                    ) {
                        Text(
                            label,
                            style = cinemaTextStyle(15.sp, if (focused) CinemaColors.TextOnPrimary else CinemaColors.TextWhite, bold = focused)
                        )
                    }
                }
            }
        }
    }
}
