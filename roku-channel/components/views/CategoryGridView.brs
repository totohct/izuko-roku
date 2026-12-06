sub init()
    m.backBtn = m.top.findNode("backBtn")
    m.backBtnBg = m.top.findNode("backBtnBg")
    m.backBtnIcon = m.top.findNode("backBtnIcon")
    m.backBtnLbl = m.top.findNode("backBtnLbl")
    m.titleLbl = m.top.findNode("titleLbl")
    m.pageLbl = m.top.findNode("pageLbl")
    m.filterRow = m.top.findNode("filterRow")
    m.grid = m.top.findNode("grid")
    m.emptyGroup = m.top.findNode("emptyGroup")
    m.emptyLbl = m.top.findNode("emptyLbl")
    m.resetFilterBtn = m.top.findNode("resetFilterBtn")
    m.legendWrap = m.top.findNode("legendWrap")

    m.focusZone = "grid"
    m.activeFilterIdx = 0
    m.rebuildingFilters = false
    m.filters = [
        { id: "popular", label: "Popular", dot: "" },
        { id: "top_rated", label: "Top Rated ★", dot: "" },
        { id: "recent", label: "Recently Added", dot: "" },
        { id: "cached", label: "4K Disk Cached", dot: "0x34D399FF" },
        { id: "long_run", label: "Episodes 24+", dot: "" },
        { id: "all", label: "All", dot: "" }
    ]

    ApplyRowListCjkFont(m.filterRow, 18)
    m.filterRow.observeField("rowItemSelected", "onFilterSelected")
    m.grid.observeField("itemSelected", "onGridItemSelected")
    m.grid.observeField("itemFocused", "onGridItemFocused")

    onLayoutPropsChanged()
    RebuildFilterPills()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
end sub

sub onFilterPropChanged()
    targetId = LCase(SafeStr(m.top.activeFilter, "popular"))
    for i = 0 to m.filters.Count() - 1
        if m.filters[i].id = targetId then
            m.activeFilterIdx = i
            exit for
        end if
    end for
    RebuildFilterPills()
    ApplyFilterAndRebuild()
end sub

sub onPagePropsChanged()
    UpdatePageLabel()
end sub

sub onDataChanged()
    RebuildFilterPills()
    ApplyFilterAndRebuild()
end sub

sub FocusContent()
    if m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
        m.focusZone = "grid"
        UpdateZoneVisuals()
        m.grid.setFocus(true)
    else
        m.focusZone = "filters"
        UpdateZoneVisuals()
        m.filterRow.setFocus(true)
    end if
end sub

sub RebuildFilterPills()
    if m.activeFilterIdx < 0 or m.activeFilterIdx >= m.filters.Count() then m.activeFilterIdx = 0
    m.rebuildingFilters = true
    root = CreateObject("roSGNode", "ContentNode")
    row = root.createChild("ContentNode")
    for i = 0 to m.filters.Count() - 1
        f = m.filters[i]
        n = row.createChild("ContentNode")
        n.title = f.label
        n.addFields({ active: (i = m.activeFilterIdx), dotColor: f.dot })
    end for
    m.filterRow.content = root
    m.filterRow.jumpToRowItem = [0, m.activeFilterIdx]
    m.rebuildingFilters = false
end sub

function IsInLanDownloads(sidStr as string) as boolean
    if sidStr = "" or sidStr = "0" then return false
    dls = m.top.lanDownloads
    if dls = invalid or Type(dls) <> "roArray" then return false
    for each dl in dls
        if dl <> invalid and SafeStr(dl.subjectId, "") = sidStr then
            return true
        end if
    end for
    return false
end function

sub ApplyFilterAndRebuild()
    raw = m.top.items
    if raw = invalid or Type(raw) <> "roArray" then raw = []

    fId = m.filters[m.activeFilterIdx].id
    filtered = []
    for each it in raw
        if it <> invalid then
            include = true
            sidStr = SafeStr(it.id, SafeStr(it.subjectId, "0"))
            scNum = Val(SafeStr(it.score, "0"))
            yrNum = SafeInt(Left(SafeStr(it.date, "0"), 4), 0)
            epNum = SafeInt(it.eps, 0)

            if fId = "top_rated" then
                if scNum < 7.5 then include = false
            else if fId = "recent" then
                if yrNum > 0 and yrNum < 2024 then include = false
            else if fId = "cached" then
                if not IsInLanDownloads(sidStr) then include = false
            else if fId = "long_run" then
                if epNum < 24 then include = false
            end if

            if include then filtered.Push(it)
        end if
    end for

    if fId = "top_rated" and filtered.Count() > 1 then
        ' Insertion sort descending by score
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

    totalDisp = m.top.totalCount
    if totalDisp < filtered.Count() then totalDisp = filtered.Count()
    baseTitle = SafeStr(m.top.categoryTitle, "")
    if baseTitle = "" then baseTitle = T(m.top.lang, "trending")
    m.titleLbl.text = baseTitle + " (" + totalDisp.ToStr() + " titles)"

    root = CreateObject("roSGNode", "ContentNode")
    for each it in filtered
        c = root.createChild("ContentNode")
        sidStr = SafeStr(it.id, SafeStr(it.subjectId, "0"))
        c.id = sidStr
        c.title = SafeStr(it.title, SafeStr(it.animeTitle, "Unknown"))
        c.HDPosterUrl = SafeStr(it.poster, "")
        dt = SafeStr(it.date, "")
        epNum = SafeInt(it.eps, 0)
        subStr = SafeStr(it.originalTitle, "")
        if subStr = "" or subStr = c.title then
            if dt <> "" and epNum > 0 then
                subStr = Left(dt, 4) + " · " + epNum.ToStr() + " Ep"
            else if dt <> "" then
                subStr = dt
            end if
        end if
        bTxt = ""
        bTone = "glass"
        if IsInLanDownloads(sidStr) then
            bTxt = "Disk Direct"
            bTone = "emerald"
        end if
        c.addFields({
            score: SafeStr(it.score, "")
            subtitle: subStr
            badgeText: bTxt
            badgeTone: bTone
            rawItem: it
        })
    end for
    m.grid.content = root

    isEmpty = (root.getChildCount() = 0)
    m.grid.visible = not isEmpty
    m.emptyGroup.visible = isEmpty
    if isEmpty and m.focusZone = "grid" then
        m.focusZone = "empty"
        UpdateZoneVisuals()
        m.top.setFocus(true)
    end if
    UpdatePageLabel()
end sub

sub UpdatePageLabel()
    curP = m.top.page
    totP = m.top.totalPages
    if totP <= 1 and m.grid.content <> invalid then
        cnt = m.grid.content.getChildCount()
        calcPages = Int((cnt + 9) / 10)
        if calcPages < 1 then calcPages = 1
        totP = calcPages
        foc = m.grid.itemFocused
        if foc >= 0 then
            curP = Int(foc / 10) + 1
        end if
    end if
    if curP < 1 then curP = 1
    if totP < 1 then totP = 1
    m.pageLbl.text = "PAGE " + curP.ToStr() + " OF " + totP.ToStr()
end sub

sub UpdateZoneVisuals()
    if m.focusZone = "backBtn" then
        m.backBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.backBtnIcon.blendColor = "0x090B10FF"
        m.backBtnLbl.color = "0x090B10FF"
        m.backBtn.scale = [1.04, 1.04]
    else
        m.backBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.backBtnIcon.blendColor = "0xCBD5E1FF"
        m.backBtnLbl.color = "0xCBD5E1FF"
        m.backBtn.scale = [1.0, 1.0]
    end if
end sub

sub onFilterSelected()
    if m.rebuildingFilters then return
    idx = m.filterRow.rowItemSelected
    if idx <> invalid and idx.Count() >= 2 then
        m.activeFilterIdx = idx[1]
        RebuildFilterPills()
        ApplyFilterAndRebuild()
        m.top.filterChanged = {
            categoryId: m.top.categoryId
            filterId: m.filters[m.activeFilterIdx].id
        }
        if m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
            m.focusZone = "grid"
            UpdateZoneVisuals()
            m.grid.setFocus(true)
        else
            m.focusZone = "empty"
            UpdateZoneVisuals()
            m.top.setFocus(true)
        end if
    end if
end sub

sub onGridItemFocused()
    UpdatePageLabel()
    if m.grid.content <> invalid then
        cnt = m.grid.content.getChildCount()
        if cnt > 0 and m.grid.itemFocused >= cnt - 5 and m.top.page < m.top.totalPages then
            m.top.pageRequested = m.top.page + 1
        end if
    end if
end sub

sub onGridItemSelected()
    node = m.grid.content.getChild(m.grid.itemSelected)
    if node <> invalid and node.hasField("rawItem") and node.rawItem <> invalid then
        m.top.selectedItem = node.rawItem
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.focusZone = "grid" then
        if key = "up" and m.grid.itemFocused < 5 then
            m.focusZone = "filters"
            UpdateZoneVisuals()
            m.filterRow.setFocus(true)
            return true
        else if key = "left" and (m.grid.itemFocused <= 0 or (m.grid.itemFocused mod 5) = 0) then
            return false
        else if key = "back" then
            m.focusZone = "filters"
            UpdateZoneVisuals()
            m.filterRow.setFocus(true)
            return true
        end if
    else if m.focusZone = "filters" then
        if key = "down" then
            if m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
                m.focusZone = "grid"
                UpdateZoneVisuals()
                m.grid.setFocus(true)
                return true
            else if m.emptyGroup.visible then
                m.focusZone = "empty"
                UpdateZoneVisuals()
                m.top.setFocus(true)
                return true
            end if
        else if key = "up" then
            m.focusZone = "backBtn"
            UpdateZoneVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            idx = m.filterRow.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then return false
        else if key = "back" then
            m.focusZone = "backBtn"
            UpdateZoneVisuals()
            m.top.setFocus(true)
            return true
        end if
    else if m.focusZone = "empty" then
        if key = "up" or key = "back" then
            m.focusZone = "filters"
            UpdateZoneVisuals()
            m.filterRow.setFocus(true)
            return true
        else if key = "left" then
            return false
        else if key = "OK" then
            m.activeFilterIdx = 0
            RebuildFilterPills()
            ApplyFilterAndRebuild()
            FocusContent()
            return true
        end if
    else if m.focusZone = "backBtn" then
        if key = "down" then
            m.focusZone = "filters"
            UpdateZoneVisuals()
            m.filterRow.setFocus(true)
            return true
        else if key = "left" then
            return false
        else if key = "OK" or key = "back" then
            m.top.backRequested = true
            return true
        end if
    end if
    return false
end function
