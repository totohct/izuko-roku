package com.izuko.tv.ui.widgets

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Keyboard
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle

class NativeTextInputState {
    var visible by mutableStateOf(false)
    var title by mutableStateOf("")
    var subtitle by mutableStateOf("")
    var placeholder by mutableStateOf("")
    var textValue by mutableStateOf(TextFieldValue(""))
    var quickChips by mutableStateOf<List<String>>(emptyList())
    var keyboardType by mutableStateOf(KeyboardType.Text)
    private var onSubmit: ((String) -> Unit)? = null

    fun open(
        titleText: String,
        subtitleText: String,
        initialText: String = "",
        placeholderText: String = "Use Android TV keyboard to type...",
        chips: List<String> = emptyList(),
        inputType: KeyboardType = KeyboardType.Text,
        callback: (String) -> Unit
    ) {
        title = titleText
        subtitle = subtitleText
        placeholder = placeholderText
        textValue = TextFieldValue(initialText, TextRange(initialText.length))
        quickChips = chips
        keyboardType = inputType
        onSubmit = callback
        visible = true
    }

    fun dismiss() {
        visible = false
    }

    fun insertChip(chip: String) {
        val next = textValue.text + chip
        textValue = TextFieldValue(next, TextRange(next.length))
    }

    fun clear() {
        textValue = TextFieldValue("")
    }

    fun confirm() {
        val result = textValue.text.trim()
        visible = false
        onSubmit?.invoke(result)
    }
}

@Composable
fun NativeTextInputModal(state: NativeTextInputState) {
    if (!state.visible) return

    val focusRequester = remember { FocusRequester() }
    val keyboardController = LocalSoftwareKeyboardController.current

    LaunchedEffect(state.visible) {
        if (state.visible) {
            focusRequester.requestFocus()
            keyboardController?.show()
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(CinemaColors.BgModalScrim)
            .clickable(enabled = false) {}
            .padding(top = 96.dp),
        contentAlignment = Alignment.TopCenter
    ) {
        Column(
            modifier = Modifier
                .width(1020.dp)
                .shadow(28.dp, RoundedCornerShape(24.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                .clip(RoundedCornerShape(24.dp))
                .background(CinemaColors.BgSurface)
                .border(1.5.dp, CinemaColors.BorderCard, RoundedCornerShape(24.dp))
                .padding(horizontal = 34.dp, vertical = 28.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp)
        ) {
            // Stitch Modal Header
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box(
                        modifier = Modifier
                            .size(44.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color(0x1F6C8CFF))
                            .border(1.dp, CinemaColors.AccentPrimary.copy(alpha = 0.45f), RoundedCornerShape(12.dp)),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(Icons.Rounded.Link, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(22.dp))
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(state.title, style = cinemaTextStyle(23.sp, CinemaColors.TextWhite, bold = true))
                        Text(state.subtitle, style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400))
                    }
                }

                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.StatusOnlineTint)
                        .border(1.dp, CinemaColors.StatusOnline.copy(alpha = 0.45f), RoundedCornerShape(999.dp))
                        .padding(horizontal = 14.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    Icon(Icons.Rounded.Keyboard, null, tint = CinemaColors.StatusOnline, modifier = Modifier.size(16.dp))
                    Text("Android TV System Keyboard · Multi-Language", style = cinemaTextStyle(12.sp, CinemaColors.StatusOnline, bold = true))
                }
            }

            // Glowing System Input Field
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(68.dp)
                    .shadow(16.dp, RoundedCornerShape(14.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                    .clip(RoundedCornerShape(14.dp))
                    .background(CinemaColors.BgContainer)
                    .border(2.dp, CinemaColors.AccentPrimary, RoundedCornerShape(14.dp))
                    .clickable {
                        focusRequester.requestFocus()
                        keyboardController?.show()
                    }
                    .padding(horizontal = 20.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
                    if (state.textValue.text.isEmpty()) {
                        Text(
                            state.placeholder,
                            style = cinemaTextStyle(20.sp, CinemaColors.TextSlate500),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                    BasicTextField(
                        value = state.textValue,
                        onValueChange = { state.textValue = it },
                        singleLine = true,
                        textStyle = cinemaTextStyle(22.sp, CinemaColors.TextWhite, bold = true),
                        cursorBrush = SolidColor(CinemaColors.AccentPrimary),
                        keyboardOptions = KeyboardOptions(
                            keyboardType = state.keyboardType,
                            imeAction = ImeAction.Done
                        ),
                        keyboardActions = KeyboardActions(
                            onDone = {
                                keyboardController?.hide()
                                state.confirm()
                            }
                        ),
                        modifier = Modifier
                            .fillMaxWidth()
                            .focusRequester(focusRequester)
                    )
                }

                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(CinemaColors.BgContainerHigh)
                        .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable {
                            state.clear()
                            focusRequester.requestFocus()
                            keyboardController?.show()
                        }
                        .padding(horizontal = 14.dp, vertical = 8.dp)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Icon(Icons.AutoMirrored.Rounded.Backspace, null, tint = CinemaColors.TextSlate300, modifier = Modifier.size(15.dp))
                        Text("Clear", style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200, bold = true))
                    }
                }
            }

            // Optional Quick Insert Row
            if (state.quickChips.isNotEmpty()) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Text("QUICK INSERT:", style = cinemaTextStyle(11.sp, CinemaColors.AccentPrimary, bold = true))
                    state.quickChips.forEach { chip ->
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.BgContainer)
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable {
                                    state.insertChip(chip)
                                    focusRequester.requestFocus()
                                }
                                .padding(horizontal = 14.dp, vertical = 7.dp)
                        ) {
                            Text(chip, style = cinemaTextStyle(13.sp, CinemaColors.TextSlate200))
                        }
                    }
                }
            }

            // Footer Actions
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(
                    "Type with Gboard / system IME (EN / 中文 / 日本語) · Press Done or Save",
                    style = cinemaTextStyle(12.sp, CinemaColors.TextSlate400)
                )
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .clickable {
                                keyboardController?.hide()
                                state.dismiss()
                            }
                            .padding(horizontal = 20.dp, vertical = 11.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Icon(Icons.Rounded.Close, null, tint = CinemaColors.TextSlate300, modifier = Modifier.size(16.dp))
                        Text("Cancel · 取消", style = cinemaTextStyle(14.sp, CinemaColors.TextSlate200, bold = true))
                    }

                    Row(
                        modifier = Modifier
                            .shadow(16.dp, RoundedCornerShape(999.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.AccentPrimary)
                            .border(1.dp, CinemaColors.AccentFocus, RoundedCornerShape(999.dp))
                            .clickable {
                                keyboardController?.hide()
                                state.confirm()
                            }
                            .padding(horizontal = 24.dp, vertical = 11.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Icon(Icons.Rounded.Check, null, tint = CinemaColors.TextOnPrimary, modifier = Modifier.size(18.dp))
                        Text("Save Settings · 儲存設定", style = cinemaTextStyle(14.sp, CinemaColors.TextOnPrimary, bold = true))
                    }
                }
            }
        }
    }
}
