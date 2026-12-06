package com.izuko.tv.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.rounded.Keyboard
import androidx.compose.material.icons.rounded.Search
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
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.izuko.tv.model.AnimeItem
import com.izuko.tv.model.RemoteKey
import com.izuko.tv.ui.MainViewModel
import com.izuko.tv.ui.theme.CinemaColors
import com.izuko.tv.ui.theme.cinemaTextStyle
import com.izuko.tv.ui.widgets.FloatingRemoteLegend
import com.izuko.tv.ui.widgets.PosterCard
import kotlinx.coroutines.launch

class SearchController(private val vm: MainViewModel) {
    val filters = listOf("All", "NVMe Cached", "2025+", "8.8+ Rated")
    val sorts = listOf("Sort: Best Match ▾", "Sort: Score High ▾", "Sort: Newest Year ▾")
    var target by mutableStateOf("grid") // "searchPanel" | "resultsHeader" | "grid" | "emptyKb"
    var insideBorder by mutableStateOf(false)
    var panelCtrlIdx by mutableStateOf(0) // 0:SearchBox, 1..4:FilterPills
    var filterIdx by mutableStateOf(0)
    var sortIdx by mutableStateOf(0)
    var gridIdx by mutableStateOf(0)
    var draftValue by mutableStateOf(TextFieldValue(vm.searchQuery, TextRange(vm.searchQuery.length)))

    fun filteredResults(): List<AnimeItem> {
        val base = vm.searchResults
        val filt = when (filterIdx) {
            1 -> base.filter { it.isCachedOnDisk }
            2 -> base.filter { it.year >= 2025 }
            3 -> base.filter { it.score >= 8.8 }
            else -> base
        }
        return when (sortIdx) {
            1 -> filt.sortedByDescending { it.score }
            2 -> filt.sortedByDescending { it.year }
            else -> filt
        }
    }

    fun focusDefault() {
        insideBorder = false
        vm.isInlineTextEditing = false
        gridIdx = 0
        target = if (filteredResults().isNotEmpty()) "grid" else "emptyKb"
    }

    fun startNativeKeyboardInput() {
        target = "searchPanel"
        insideBorder = true
        panelCtrlIdx = 0
        draftValue = TextFieldValue(draftValue.text.ifBlank { vm.searchQuery }, TextRange(draftValue.text.ifBlank { vm.searchQuery }.length))
        vm.isInlineTextEditing = true
    }

    fun stopNativeKeyboardInput() {
        vm.isInlineTextEditing = false
    }

    fun commitSearch(queryText: String = draftValue.text) {
        vm.isInlineTextEditing = false
        vm.submitSearch(queryText)
        gridIdx = 0
        insideBorder = false
        target = if (vm.searchResults.isNotEmpty() || queryText.isBlank()) "grid" else "searchPanel"
    }

    fun handleKey(key: RemoteKey): Boolean {
        if (vm.isInlineTextEditing) {
            if (key == RemoteKey.Back) {
                vm.isInlineTextEditing = false
                return true
            }
            return false
        }

        val items = filteredResults()
        when (target) {
            "searchPanel" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Down -> target = "resultsHeader"
                        RemoteKey.Ok -> { insideBorder = true; panelCtrlIdx = 0 }
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Left -> {
                        if (panelCtrlIdx == 0) return false
                        if (panelCtrlIdx > 1) panelCtrlIdx--
                    }
                    RemoteKey.Right -> if (panelCtrlIdx in 1..3) panelCtrlIdx++
                    RemoteKey.Up -> if (panelCtrlIdx > 0) panelCtrlIdx = 0
                    RemoteKey.Down -> {
                        if (panelCtrlIdx == 0) panelCtrlIdx = 1 + filterIdx
                        else { insideBorder = false; target = "resultsHeader" }
                    }
                    RemoteKey.Ok -> {
                        if (panelCtrlIdx == 0) {
                            startNativeKeyboardInput()
                        } else {
                            filterIdx = panelCtrlIdx - 1
                            gridIdx = 0
                        }
                    }
                    else -> {}
                }
                return true
            }
            "resultsHeader" -> {
                if (!insideBorder) {
                    when (key) {
                        RemoteKey.Left, RemoteKey.Back -> return false
                        RemoteKey.Up -> target = "searchPanel"
                        RemoteKey.Down -> target = if (items.isNotEmpty()) "grid" else "emptyKb"
                        RemoteKey.Ok -> insideBorder = true
                        else -> {}
                    }
                    return true
                }
                when (key) {
                    RemoteKey.Back -> insideBorder = false
                    RemoteKey.Up -> { insideBorder = false; target = "searchPanel" }
                    RemoteKey.Down -> { insideBorder = false; target = if (items.isNotEmpty()) "grid" else "emptyKb" }
                    RemoteKey.Ok -> { sortIdx = (sortIdx + 1) % sorts.size; gridIdx = 0 }
                    else -> {}
                }
                return true
            }
            "emptyKb" -> {
                when (key) {
                    RemoteKey.Back, RemoteKey.Left -> return false
                    RemoteKey.Up -> target = "resultsHeader"
                    RemoteKey.Ok -> startNativeKeyboardInput()
                    else -> {}
                }
                return true
            }
            "grid" -> {
                when (key) {
                    RemoteKey.Back -> return false
                    RemoteKey.Left -> {
                        if (gridIdx % 5 == 0) return false
                        gridIdx--
                    }
                    RemoteKey.Right -> if (gridIdx + 1 < items.size) gridIdx++
                    RemoteKey.Up -> {
                        if (gridIdx < 5) target = "resultsHeader" else gridIdx -= 5
                    }
                    RemoteKey.Down -> if (gridIdx + 5 < items.size) gridIdx += 5
                    RemoteKey.Ok -> items.getOrNull(gridIdx)?.let { vm.openDetails(it) }
                    else -> {}
                }
                return true
            }
        }
        return true
    }
}

@Composable
fun SearchScreen(vm: MainViewModel, ctrl: SearchController, isContentFocused: Boolean) {
    val items = ctrl.filteredResults()
    val gridState = rememberLazyGridState()
    val scope = rememberCoroutineScope()
    val focusRequester = remember { FocusRequester() }
    val keyboardController = LocalSoftwareKeyboardController.current

    LaunchedEffect(ctrl.gridIdx, items.size) {
        if (items.isNotEmpty()) {
            scope.launch { gridState.animateScrollToItem(ctrl.gridIdx.coerceIn(0, items.lastIndex)) }
        }
    }

    LaunchedEffect(vm.isInlineTextEditing) {
        if (vm.isInlineTextEditing) {
            focusRequester.requestFocus()
            keyboardController?.show()
        } else {
            keyboardController?.hide()
        }
    }

    DisposableEffect(Unit) {
        onDispose { vm.isInlineTextEditing = false }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(start = 40.dp, end = 40.dp, top = 20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // 1. SearchPanelBorder (Matches Stitch 04B Search Header)
            val spBorderFoc = isContentFocused && ctrl.target == "searchPanel" && !ctrl.insideBorder
            val boxFoc = isContentFocused && ctrl.target == "searchPanel" && ctrl.insideBorder && ctrl.panelCtrlIdx == 0
            val activeGlow = if (spBorderFoc || vm.isInlineTextEditing) {
                Modifier.shadow(20.dp, RoundedCornerShape(18.dp), ambientColor = CinemaColors.AccentPrimary, spotColor = CinemaColors.AccentPrimary)
            } else Modifier

            Column(
                modifier = Modifier
                    .width(1560.dp)
                    .then(activeGlow)
                    .clip(RoundedCornerShape(18.dp))
                    .background(CinemaColors.BgSurface)
                    .border(
                        if (spBorderFoc || vm.isInlineTextEditing) 2.5.dp else 1.5.dp,
                        if (spBorderFoc || vm.isInlineTextEditing) CinemaColors.AccentPrimary else CinemaColors.BorderShell,
                        RoundedCornerShape(18.dp)
                    )
                    .padding(horizontal = 20.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(60.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(if (boxFoc || vm.isInlineTextEditing) CinemaColors.BgContainerHigh else CinemaColors.BgContainer)
                        .border(
                            if (boxFoc || vm.isInlineTextEditing) 2.dp else 1.dp,
                            if (boxFoc || vm.isInlineTextEditing) CinemaColors.AccentFocus else CinemaColors.BorderCard,
                            RoundedCornerShape(14.dp)
                        )
                        .clickable { ctrl.startNativeKeyboardInput() }
                        .padding(horizontal = 18.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Icon(Icons.Rounded.Search, null, tint = CinemaColors.AccentPrimary, modifier = Modifier.size(22.dp))

                    Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
                        if (ctrl.draftValue.text.isEmpty()) {
                            Text(
                                text = "Press OK to open Google Android TV Keyboard (EN / 中文 / 日本語)...",
                                style = cinemaTextStyle(19.sp, CinemaColors.TextSlate400),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                        BasicTextField(
                            value = ctrl.draftValue,
                            onValueChange = { ctrl.draftValue = it },
                            enabled = vm.isInlineTextEditing,
                            singleLine = true,
                            textStyle = cinemaTextStyle(20.sp, CinemaColors.TextWhite, bold = true),
                            cursorBrush = SolidColor(CinemaColors.AccentPrimary),
                            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                            keyboardActions = KeyboardActions(
                                onSearch = { ctrl.commitSearch(ctrl.draftValue.text) },
                                onDone = { ctrl.commitSearch(ctrl.draftValue.text) }
                            ),
                            modifier = Modifier
                                .fillMaxWidth()
                                .focusRequester(focusRequester)
                        )
                    }

                    if (ctrl.draftValue.text.isNotBlank() || vm.searchQuery.isNotBlank()) {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(CinemaColors.BgContainerHigh)
                                .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable {
                                    ctrl.draftValue = TextFieldValue("")
                                    ctrl.commitSearch("")
                                }
                                .padding(horizontal = 12.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Icon(Icons.AutoMirrored.Rounded.Backspace, null, tint = CinemaColors.TextSlate300, modifier = Modifier.size(14.dp))
                            Text("Clear", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate200))
                        }
                    }

                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(if (vm.isInlineTextEditing) CinemaColors.AccentPrimary else CinemaColors.BgContainerHigh)
                            .border(
                                1.dp,
                                if (vm.isInlineTextEditing) CinemaColors.AccentFocus else CinemaColors.BorderKeycap,
                                RoundedCornerShape(999.dp)
                            )
                            .clickable {
                                if (vm.isInlineTextEditing) ctrl.commitSearch(ctrl.draftValue.text)
                                else ctrl.startNativeKeyboardInput()
                            }
                            .padding(horizontal = 16.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Icon(
                            if (vm.isInlineTextEditing) Icons.Rounded.Search else Icons.Rounded.Keyboard,
                            null,
                            tint = if (vm.isInlineTextEditing) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200,
                            modifier = Modifier.size(16.dp)
                        )
                        Text(
                            if (vm.isInlineTextEditing) "Search Now" else "System Keyboard [OK]",
                            style = cinemaTextStyle(
                                13.sp,
                                if (vm.isInlineTextEditing) CinemaColors.TextOnPrimary else CinemaColors.TextSlate200,
                                bold = vm.isInlineTextEditing
                            )
                        )
                    }
                }

                // 4 Filter Pills inside SearchPanelBorder
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    ctrl.filters.forEachIndexed { idx, lbl ->
                        val isInnerFoc = isContentFocused && ctrl.target == "searchPanel" && ctrl.insideBorder && ctrl.panelCtrlIdx == 1 + idx
                        val isActive = ctrl.filterIdx == idx
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(
                                    when {
                                        isInnerFoc -> CinemaColors.AccentPrimary
                                        isActive -> CinemaColors.BgContainerHigh
                                        else -> CinemaColors.BgContainer
                                    }
                                )
                                .border(
                                    if (isInnerFoc) 2.dp else 1.dp,
                                    if (isInnerFoc) CinemaColors.AccentFocus else if (isActive) CinemaColors.AccentPrimary else CinemaColors.BorderCard,
                                    RoundedCornerShape(999.dp)
                                )
                                .clickable { ctrl.filterIdx = idx; ctrl.gridIdx = 0 }
                                .padding(horizontal = 18.dp, vertical = 8.dp)
                        ) {
                            Text(lbl, style = cinemaTextStyle(14.sp, if (isInnerFoc) CinemaColors.TextOnPrimary else Color.White, bold = isInnerFoc || isActive))
                        }
                    }
                }
            }

            // 2. ResultsHeaderBorder + SortBtn
            val rhBorderFoc = isContentFocused && ctrl.target == "resultsHeader" && !ctrl.insideBorder
            val sortFoc = isContentFocused && ctrl.target == "resultsHeader" && ctrl.insideBorder
            Row(
                modifier = Modifier
                    .width(1560.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(if (rhBorderFoc) CinemaColors.BgContainerHigh else Color.Transparent)
                    .border(
                        if (rhBorderFoc) 2.5.dp else 1.dp,
                        if (rhBorderFoc) CinemaColors.AccentPrimary else Color.Transparent,
                        RoundedCornerShape(14.dp)
                    )
                    .padding(horizontal = if (rhBorderFoc) 16.dp else 4.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    Box(Modifier.size(8.dp, 26.dp).clip(RoundedCornerShape(4.dp)).background(CinemaColors.AccentPrimary))
                    Text("Search Results · 搜尋結果", style = cinemaTextStyle(24.sp, CinemaColors.TextWhite, bold = true))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(CinemaColors.BgContainer)
                            .border(1.dp, CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                            .padding(horizontal = 14.dp, vertical = 5.dp)
                    ) {
                        Text("${items.size} MATCHED · 5 STANDALONE", style = cinemaTextStyle(12.sp, CinemaColors.TextSlate300))
                    }
                }
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (sortFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                        .border(if (sortFoc) 2.dp else 1.dp, if (sortFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                        .clickable { ctrl.sortIdx = (ctrl.sortIdx + 1) % ctrl.sorts.size; ctrl.gridIdx = 0 }
                        .padding(horizontal = 18.dp, vertical = 8.dp)
                ) {
                    Text(ctrl.sorts[ctrl.sortIdx], style = cinemaTextStyle(13.sp, if (sortFoc) CinemaColors.TextOnPrimary else CinemaColors.TextSlate300, bold = sortFoc))
                }
            }

            // 3. 5-Column Grid or EmptyCard
            if (items.isNotEmpty()) {
                LazyVerticalGrid(
                    columns = GridCells.Fixed(5),
                    state = gridState,
                    modifier = Modifier
                        .width(1560.dp)
                        .height(740.dp),
                    contentPadding = PaddingValues(top = 12.dp, bottom = 76.dp, start = 8.dp, end = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(20.dp),
                    verticalArrangement = Arrangement.spacedBy(20.dp)
                ) {
                    itemsIndexed(items) { idx, item ->
                        PosterCard(
                            item = item,
                            isFocused = isContentFocused && ctrl.target == "grid" && idx == ctrl.gridIdx,
                            onClick = { ctrl.gridIdx = idx; ctrl.target = "grid"; vm.openDetails(item) }
                        )
                    }
                }
            } else {
                val emptyFoc = isContentFocused && ctrl.target == "emptyKb"
                Box(
                    modifier = Modifier
                        .width(1120.dp)
                        .height(280.dp)
                        .align(Alignment.CenterHorizontally)
                        .clip(RoundedCornerShape(18.dp))
                        .background(CinemaColors.BgSurface)
                        .border(1.5.dp, CinemaColors.BorderCard, RoundedCornerShape(18.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text("No anime matched your query — open System Keyboard to refine.", style = cinemaTextStyle(20.sp, CinemaColors.TextWhite))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(if (emptyFoc) CinemaColors.AccentPrimary else CinemaColors.BgContainer)
                                .border(if (emptyFoc) 2.dp else 1.dp, if (emptyFoc) CinemaColors.AccentFocus else CinemaColors.BorderCard, RoundedCornerShape(999.dp))
                                .clickable { ctrl.startNativeKeyboardInput() }
                                .padding(horizontal = 24.dp, vertical = 11.dp)
                        ) {
                            Text("Open System Keyboard", style = cinemaTextStyle(15.sp, if (emptyFoc) CinemaColors.TextOnPrimary else Color.White, bold = true))
                        }
                    }
                }
            }
        }

        FloatingRemoteLegend(
            backText = "Return to Rail",
            okText = "Type / Open Details",
            lrText = "Nav / Filter",
            udText = "Zones",
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .offset(x = (-140).dp)
                .padding(bottom = 16.dp)
        )
    }
}
