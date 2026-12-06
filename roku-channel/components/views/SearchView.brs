sub init()
    m.queryBoxBg = m.top.findNode("queryBoxBg")
    m.queryLbl = m.top.findNode("queryLbl")
    m.queryTagBg = m.top.findNode("queryTagBg")
    m.queryTagLbl = m.top.findNode("queryTagLbl")
    m.openKbBg = m.top.findNode("openKbBg")
    m.openKbIcon = m.top.findNode("openKbIcon")
    m.openKbLbl = m.top.findNode("openKbLbl")

    m.filterRow = m.top.findNode("filterRow")
    m.resultsHdrLbl = m.top.findNode("resultsHdrLbl")
    m.resultsCountLbl = m.top.findNode("resultsCountLbl")
    m.sortBtn = m.top.findNode("sortBtn")
    m.sortBtnBg = m.top.findNode("sortBtnBg")
    m.sortBtnIcon = m.top.findNode("sortBtnIcon")
    m.sortBtnLbl = m.top.findNode("sortBtnLbl")

    m.grid = m.top.findNode("grid")
    m.emptyCard = m.top.findNode("emptyCard")
    m.emptyTitleLbl = m.top.findNode("emptyTitleLbl")
    m.emptySubLbl = m.top.findNode("emptySubLbl")
    m.emptyKbBtn = m.top.findNode("emptyKbBtn")
    m.emptyKbBg = m.top.findNode("emptyKbBg")
    m.emptyKbIcon = m.top.findNode("emptyKbIcon")
    m.emptyKbLbl = m.top.findNode("emptyKbLbl")

    m.legendWrap = m.top.findNode("legendWrap")
    m.legend = m.top.findNode("legend")
    m.kbDlg = m.top.findNode("kbDlg")

    m.focusTarget = "box"
    m.currentQuery = ""
    m.activeFilterIdx = 0
    m.sortByRating = false
    m.rawResults = []
    m.rebuildingFilters = false

    ApplyRowListCjkFont(m.filterRow, 18)
    m.filterRow.observeField("rowItemSelected", "onFilterSelected")
    m.grid.observeField("itemSelected", "onGridItemSelected")
    m.kbDlg.observeField("buttonSelected", "onKeyboardButton")

    onLayoutPropsChanged()
    RebuildFilters()
    UpdateFocusVisual()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
    m.kbDlg.railOffset = off
end sub

sub onLangChanged()
    lang = m.top.lang
    if lang = "zh-TW" or lang = "zh-CN" then
        m.resultsHdrLbl.text = "搜尋結果 · Search Results"
        m.openKbLbl.text = "開啟拼音鍵盤 [OK]"
        m.emptyTitleLbl.text = "使用簡體拼音輸入法或英文搜尋動漫"
        m.emptyKbLbl.text = "開啟拼音輸入鍵盤"
        if m.currentQuery = "" then
            m.queryLbl.text = "按 OK 開啟簡體拼音鍵盤..."
        end if
    else
        m.resultsHdrLbl.text = "Search Results · 搜尋結果"
        m.openKbLbl.text = "Open CJK Keyboard [OK]"
        m.emptyTitleLbl.text = "Search Anime with Simplified Chinese Pinyin IME or English"
        m.emptyKbLbl.text = "Open CJK Keyboard"
        if m.currentQuery = "" then
            m.queryLbl.text = "Press OK to open CJK Pinyin Keyboard..."
        end if
    end if

    if m.top.pcOnline then
        m.emptySubLbl.text = "PC LAN Cluster + 5 Standalone Sources Ready"
    else
        m.emptySubLbl.text = "5 Standalone Sources Ready Offline + Companion LAN Cluster"
    end if
    RebuildFilters()
    UpdateFocusVisual()
end sub

sub FocusContent()
    m.focusTarget = "box"
    UpdateFocusVisual()
    m.top.setFocus(true)
end sub

sub UpdateFocusVisual()
    if m.focusTarget = "box" then
        m.queryBoxBg.uri = "pkg:/images/ui/section_focus.9.png"
        m.openKbBg.uri = "pkg:/images/ui/pill_accent.9.png"
        m.openKbIcon.blendColor = "0x090B10FF"
        m.openKbLbl.color = "0x090B10FF"
    else
        m.queryBoxBg.uri = "pkg:/images/ui/section_bg.9.png"
        m.openKbBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.openKbIcon.blendColor = "0x6C8CFFFF"
        m.openKbLbl.color = "0xE2E8F0FF"
    end if

    if m.focusTarget = "sort" then
        m.sortBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.sortBtnIcon.blendColor = "0x090B10FF"
        m.sortBtnLbl.color = "0x090B10FF"
        m.sortBtn.scale = [1.04, 1.04]
    else
        m.sortBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.sortBtnIcon.blendColor = "0x6C8CFFFF"
        m.sortBtnLbl.color = "0xCBD5E1FF"
        m.sortBtn.scale = [1.0, 1.0]
    end if

    if m.sortByRating then
        m.sortBtnLbl.text = "Sort: Rating ★"
    else
        m.sortBtnLbl.text = "Sort: Best Match"
    end if

    if m.focusTarget = "emptyBtn" then
        m.emptyKbBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.emptyKbIcon.blendColor = "0x090B10FF"
        m.emptyKbLbl.color = "0x090B10FF"
        m.emptyKbBtn.scale = [1.04, 1.04]
    else
        m.emptyKbBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.emptyKbIcon.blendColor = "0xE2E8F0FF"
        m.emptyKbLbl.color = "0xFFFFFFFF"
        m.emptyKbBtn.scale = [1.0, 1.0]
    end if

    if m.focusTarget = "grid" then
        m.legend.backText = "Return to Search Bar"
        m.legend.okText = "Select Anime"
        m.legend.lrText = "Browse Grid"
        m.legend.udText = "Rows / Filters"
    else
        m.legend.backText = "Return"
        m.legend.okText = "Open Keyboard"
        m.legend.lrText = "Nav Rail"
        m.legend.udText = "Filters / Grid"
    end if
end sub

sub OpenKeyboardDialog()
    lang = m.top.lang
    m.top.openKeyboardRequested = true
    m.kbDlg.mode = "cjk"
    m.kbDlg.railOffset = m.top.railOffset
    m.kbDlg.title = "搜尋動畫 · Search Anime"
    m.kbDlg.text = m.currentQuery
    m.kbDlg.placeholder = T(lang, "searchHint")
    m.kbDlg.confirmText = T(lang, "searchButton")
    m.kbDlg.cancelText = T(lang, "btnCancel")
    if m.top.pcOnline then
        m.kbDlg.statusText = "PC LAN Cluster + 5 Standalone Online"
    else
        m.kbDlg.statusText = "pkg:/fonts/cjk.ttf · 5 Standalone Ready"
    end if
    m.kbDlg.visible = true
end sub

sub onKeyboardButton()
    idx = m.kbDlg.buttonSelected
    txt = m.kbDlg.text
    if idx = 0 then
        m.currentQuery = txt
        if txt <> "" then
            m.queryLbl.text = txt
            m.queryLbl.color = "0xFFFFFFFF"
            m.queryTagLbl.text = "Query: " + txt
            m.queryTagBg.visible = true
        else
            onLangChanged()
            m.queryLbl.color = "0x94A3B8FF"
            m.queryTagBg.visible = false
        end if
        if txt.Trim() <> "" then
            m.top.searchQuery = txt.Trim()
        end if
    end if
    m.focusTarget = "box"
    UpdateFocusVisual()
    m.top.setFocus(true)
end sub

sub RebuildFilters()
    m.rebuildingFilters = true
    totalCnt = m.rawResults.Count()
    chips = [
        { id: "all", label: "All (" + totalCnt.ToStr() + ")", dot: "" },
        { id: "rated", label: "Rating > 8.0", dot: "" },
        { id: "recent", label: "2024+", dot: "" },
        { id: "high_ep", label: "12+ Episodes", dot: "" },
        { id: "standalone", label: "Standalone Ready", dot: "0x34D399FF" }
    ]
    if m.activeFilterIdx < 0 or m.activeFilterIdx >= chips.Count() then m.activeFilterIdx = 0
    root = CreateObject("roSGNode", "ContentNode")
    row = root.createChild("ContentNode")
    for i = 0 to chips.Count() - 1
        ch = chips[i]
        n = row.createChild("ContentNode")
        n.title = ch.label
        n.addFields({ active: (i = m.activeFilterIdx), dotColor: ch.dot })
    end for
    m.filterRow.content = root
    m.filterRow.jumpToRowItem = [0, m.activeFilterIdx]
    m.rebuildingFilters = false
end sub

sub ApplyFiltersAndSort()
    filtered = []
    for each it in m.rawResults
        if it <> invalid then
            keep = true
            scNum = Val(SafeStr(it.score, "0"))
            yrNum = SafeInt(Left(SafeStr(it.date, "0"), 4), 0)
            epNum = SafeInt(it.eps, 0)

            if m.activeFilterIdx = 1 and scNum < 8.0 then keep = false
            if m.activeFilterIdx = 2 and yrNum > 0 and yrNum < 2024 then keep = false
            if m.activeFilterIdx = 3 and epNum < 12 then keep = false
            if keep then filtered.Push(it)
        end if
    end for

    if m.sortByRating and filtered.Count() > 1 then
        for i = 1 to filtered.Count() - 1
            cur = filtered[i]
            curSc = Val(SafeStr(cur.score, "0"))
            j = i - 1
            while j >= 0 and Val(SafeStr(filtered[j].score, "0")) < curSc
                filtered[j + 1] = filtered[j]
                j = j - 1
            end while
            filtered[j + 1] = cur
        end for
    end if

    root = CreateObject("roSGNode", "ContentNode")
    for each it in filtered
        c = root.createChild("ContentNode")
        c.id = SafeStr(it.id, "0")
        c.title = SafeStr(it.title, "Unknown")
        c.HDPosterUrl = SafeStr(it.poster, "")
        subStr = SafeStr(it.originalTitle, "")
        if subStr = "" or subStr = c.title then
            subStr = SafeStr(it.date, "")
        end if
        bText = "5 Standalone"
        bTone = "glass"
        if m.top.pcOnline then
            bText = "PC + Standalone"
            bTone = "emerald"
        end if
        c.addFields({
            score: SafeStr(it.score, "")
            subtitle: subStr
            badgeText: bText
            badgeTone: bTone
            rawItem: it
        })
    end for
    m.grid.content = root

    cnt = root.getChildCount()
    if m.top.pcOnline then
        m.resultsCountLbl.text = cnt.ToStr() + " MATCHED · PC + 5 STANDALONE"
    else
        m.resultsCountLbl.text = cnt.ToStr() + " MATCHED · 5 STANDALONE"
    end if

    m.grid.visible = (cnt > 0)
    m.emptyCard.visible = (cnt = 0)
end sub

sub onResultsChanged()
    res = m.top.results
    if res = invalid or Type(res) <> "roArray" then
        m.rawResults = []
    else
        m.rawResults = res
    end if
    RebuildFilters()
    ApplyFiltersAndSort()

    if m.grid.visible and m.top.hasFocus() and not m.kbDlg.visible then
        m.focusTarget = "grid"
        UpdateFocusVisual()
        m.grid.setFocus(true)
    end if
end sub

sub onFilterSelected()
    if m.rebuildingFilters then return
    idx = m.filterRow.rowItemSelected
    if idx <> invalid and idx.Count() >= 2 then
        m.activeFilterIdx = idx[1]
        if m.activeFilterIdx = 4 then
            m.top.sourceFilter = "standalone"
        else
            m.top.sourceFilter = "all"
        end if
        RebuildFilters()
        ApplyFiltersAndSort()
        if m.grid.visible then
            m.focusTarget = "grid"
            UpdateFocusVisual()
            m.grid.setFocus(true)
        end if
    end if
end sub

sub onGridItemSelected()
    node = m.grid.content.getChild(m.grid.itemSelected)
    if node <> invalid and node.hasField("rawItem") and node.rawItem <> invalid then
        m.top.selectedItem = node.rawItem
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.kbDlg.visible then return true

    if m.focusTarget = "box" then
        if key = "OK" then
            OpenKeyboardDialog()
            return true
        else if key = "left" then
            return false
        else if key = "down" then
            m.focusTarget = "filters"
            UpdateFocusVisual()
            m.filterRow.setFocus(true)
            return true
        else if key = "back" then
            return false
        end if
    else if m.focusTarget = "filters" then
        if key = "up" or key = "back" then
            m.focusTarget = "box"
            UpdateFocusVisual()
            m.top.setFocus(true)
            return true
        else if key = "down" then
            m.focusTarget = "sort"
            UpdateFocusVisual()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            idx = m.filterRow.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then return false
        end if
    else if m.focusTarget = "sort" then
        if key = "up" or key = "back" then
            m.focusTarget = "filters"
            UpdateFocusVisual()
            m.filterRow.setFocus(true)
            return true
        else if key = "down" then
            if m.grid.visible then
                m.focusTarget = "grid"
                UpdateFocusVisual()
                m.grid.setFocus(true)
            else
                m.focusTarget = "emptyBtn"
                UpdateFocusVisual()
                m.top.setFocus(true)
            end if
            return true
        else if key = "left" then
            return false
        else if key = "OK" then
            m.sortByRating = not m.sortByRating
            if m.sortByRating then
                m.top.sortOrder = "rating"
            else
                m.top.sortOrder = "match"
            end if
            ApplyFiltersAndSort()
            UpdateFocusVisual()
            return true
        end if
    else if m.focusTarget = "emptyBtn" then
        if key = "up" or key = "back" then
            m.focusTarget = "sort"
            UpdateFocusVisual()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            return false
        else if key = "OK" then
            OpenKeyboardDialog()
            return true
        end if
    else if m.focusTarget = "grid" then
        if key = "up" and m.grid.itemFocused < 5 then
            m.focusTarget = "sort"
            UpdateFocusVisual()
            m.top.setFocus(true)
            return true
        else if key = "left" and (m.grid.itemFocused <= 0 or (m.grid.itemFocused mod 5) = 0) then
            return false
        else if key = "back" then
            m.focusTarget = "box"
            UpdateFocusVisual()
            m.top.setFocus(true)
            return true
        end if
    end if
    return false
end function
