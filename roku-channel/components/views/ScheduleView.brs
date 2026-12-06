sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.airingCountLbl = m.top.findNode("airingCountLbl")
    m.queueDot = m.top.findNode("queueDot")
    m.queueLbl = m.top.findNode("queueLbl")
    m.dayTabs = m.top.findNode("dayTabs")
    m.filterBtn = m.top.findNode("filterBtn")
    m.filterBtnBg = m.top.findNode("filterBtnBg")
    m.filterBtnIcon = m.top.findNode("filterBtnIcon")
    m.filterBtnLbl = m.top.findNode("filterBtnLbl")
    m.rowOverlay = m.top.findNode("rowOverlay")
    m.rowAccentBar = m.top.findNode("rowAccentBar")
    m.viewAllBtn = m.top.findNode("viewAllBtn")
    m.viewAllBg = m.top.findNode("viewAllBg")
    m.viewAllLbl = m.top.findNode("viewAllLbl")
    m.rows = m.top.findNode("rows")
    m.emptyDayCard = m.top.findNode("emptyDayCard")
    m.emptyDayLbl = m.top.findNode("emptyDayLbl")
    m.legendWrap = m.top.findNode("legendWrap")

    ApplyRowListCjkFont(m.dayTabs, 18)
    ApplyRowListCjkFont(m.rows, 22)

    m.activeDay = 0
    m.activeRowIdx = 0
    m.focusArea = "tabs"
    m.highRatedOnly = false
    m.dayFilteredItems = []
    m.rebuildingTabs = false

    m.dayTabs.observeField("rowItemSelected", "onDaySelected")
    m.dayTabs.observeField("rowItemFocused", "onDayFocused")
    m.rows.observeField("rowItemSelected", "onRowItemSelected")
    m.rows.observeField("rowItemFocused", "onRowItemFocused")
    onLayoutPropsChanged()
    RebuildDayTabs()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
end sub

sub FocusContent()
    if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
        m.focusArea = "rows"
        UpdateControlsVisual()
        m.rows.setFocus(true)
    else
        m.focusArea = "tabs"
        UpdateControlsVisual()
        m.dayTabs.setFocus(true)
    end if
end sub

sub onDataChanged()
    lang = m.top.lang
    if lang = "zh-TW" or lang = "zh-CN" then
        m.headerLbl.text = "新番放送表 · Weekly Simulcast"
        m.emptyDayLbl.text = "此條件下目前沒有排程動畫"
    else
        m.headerLbl.text = "Weekly Simulcast Schedule · 新番放送表"
        m.emptyDayLbl.text = "No simulcasts scheduled for this filter."
    end if

    if m.top.pcOnline then
        m.queueDot.blendColor = "0x34D399FF"
        m.queueLbl.color = "0x34D399FF"
        qTxt = "Auto-Download Queue"
        if m.top.autoQueueCount > 0 then qTxt = qTxt + " (" + m.top.autoQueueCount.ToStr() + ")"
        if m.top.transferSpeedText <> "" then qTxt = qTxt + " · " + m.top.transferSpeedText
        m.queueLbl.text = qTxt
    else
        m.queueDot.blendColor = "0xFBBF24FF"
        m.queueLbl.color = "0xCBD5E1FF"
        m.queueLbl.text = "Standalone Schedule (5 Sources)"
    end if

    RebuildDayTabs()
    PopulateRowsForDay(m.activeDay)
    UpdateControlsVisual()
end sub

sub RebuildDayTabs()
    lang = m.top.lang
    dict = GetStrings(lang)
    wds = dict.weekdays
    days = m.top.days

    if m.activeDay < 0 or m.activeDay >= wds.Count() then m.activeDay = 0
    m.rebuildingTabs = true
    tabRoot = CreateObject("roSGNode", "ContentNode")
    row = tabRoot.createChild("ContentNode")
    for i = 0 to wds.Count() - 1
        cntStr = ""
        if days <> invalid and i < days.Count() and days[i] <> invalid and days[i].items <> invalid then
            cntStr = " · " + days[i].items.Count().ToStr()
        end if
        n = row.createChild("ContentNode")
        n.title = wds[i] + cntStr
        n.addFields({ active: (i = m.activeDay) })
    end for
    m.dayTabs.content = tabRoot
    m.dayTabs.jumpToRowItem = [0, m.activeDay]
    m.rebuildingTabs = false
end sub

sub UpdateDayTabActiveStates()
    if m.dayTabs.content = invalid or m.dayTabs.content.getChildCount() = 0 then return
    row = m.dayTabs.content.getChild(0)
    if row = invalid then return
    for i = 0 to row.getChildCount() - 1
        n = row.getChild(i)
        if n <> invalid then
            n.active = (i = m.activeDay)
        end if
    end for
end sub

function BuildScheduleCardNode(parentRow as Object, it as Object, idxInDay as Integer) as Object
    c = parentRow.createChild("ContentNode")
    c.id = SafeStr(it.id, "0")
    c.title = SafeStr(it.title, "Unknown")
    c.HDPosterUrl = SafeStr(it.poster, "")
    subTxt = SafeStr(it.originalTitle, "")
    if subTxt = "" or subTxt = c.title then
        subTxt = SafeStr(it.date, "Simulcast")
    end if
    bText = "EP " + SafeStr(it.eps, "")
    if SafeInt(it.eps, 0) <= 0 then bText = ""
    bTone = "glass"
    if idxInDay < 5 then
        bTone = "accent"
    end if
    c.addFields({
        score: SafeStr(it.score, "")
        subtitle: subTxt
        badgeText: bText
        badgeTone: bTone
        rawItem: it
    })
    return c
end function

sub PopulateRowsForDay(dayIdx as Integer)
    days = m.top.days
    lang = m.top.lang
    rawItems = []
    if days <> invalid and dayIdx >= 0 and dayIdx < days.Count() then
        dayObj = days[dayIdx]
        if dayObj <> invalid and dayObj.items <> invalid then
            rawItems = dayObj.items
        end if
    end if

    filtered = []
    for each it in rawItems
        if it <> invalid then
            if m.highRatedOnly then
                if Val(SafeStr(it.score, "0")) >= 7.5 then filtered.Push(it)
            else
                filtered.Push(it)
            end if
        end if
    end for
    m.dayFilteredItems = filtered
    m.airingCountLbl.text = filtered.Count().ToStr() + " AIRING TODAY"

    root = CreateObject("roSGNode", "ContentNode")
    if filtered.Count() > 0 then
        primeTitle = "Prime Evening · 今晚首播"
        if lang = "zh-TW" or lang = "zh-CN" then primeTitle = "今晚首播 · Prime Evening"
        row0 = root.createChild("ContentNode")
        row0.title = primeTitle
        upper0 = filtered.Count() - 1
        if upper0 > 4 then upper0 = 4
        for i = 0 to upper0
            BuildScheduleCardNode(row0, filtered[i], i)
        end for

        if filtered.Count() > 5 then
            lateTitle = "Late Night & Simulcast · 深夜檔"
            if lang = "zh-TW" or lang = "zh-CN" then lateTitle = "深夜檔 · Late Night"
            row1 = root.createChild("ContentNode")
            row1.title = lateTitle
            for i = 5 to filtered.Count() - 1
                BuildScheduleCardNode(row1, filtered[i], i)
            end for
        end if
    end if

    m.rows.content = root
    hasRows = (root.getChildCount() > 0)
    m.rows.visible = hasRows
    m.rowOverlay.visible = hasRows
    m.emptyDayCard.visible = not hasRows
    if m.activeRowIdx >= root.getChildCount() then m.activeRowIdx = 0
    UpdateControlsVisual()
end sub

sub UpdateControlsVisual()
    if m.highRatedOnly then
        m.filterBtnLbl.text = "High Rated ★"
    else
        m.filterBtnLbl.text = "All Sources"
    end if

    if m.focusArea = "filterBtn" then
        m.filterBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.filterBtnIcon.blendColor = "0x090B10FF"
        m.filterBtnLbl.color = "0x090B10FF"
        m.filterBtn.scale = [1.04, 1.04]
    else
        m.filterBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.filterBtnIcon.blendColor = "0x6C8CFFFF"
        m.filterBtnLbl.color = "0xFFFFFFFF"
        m.filterBtn.scale = [1.0, 1.0]
    end if

    if m.activeRowIdx = 0 then
        m.rowAccentBar.blendColor = "0x6C8CFFFF"
    else
        m.rowAccentBar.blendColor = "0x34D399FF"
    end if
    m.viewAllLbl.text = "View All (" + m.dayFilteredItems.Count().ToStr() + ") →"

    if m.focusArea = "rowAction" then
        m.viewAllBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.viewAllLbl.color = "0x090B10FF"
        m.viewAllBtn.scale = [1.04, 1.04]
    else
        m.viewAllBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.viewAllLbl.color = "0xE2E8F0FF"
        m.viewAllBtn.scale = [1.0, 1.0]
    end if
end sub

sub onDayFocused()
    if m.rebuildingTabs then return
    idx = m.dayTabs.rowItemFocused
    if idx <> invalid and idx.Count() >= 2 then
        if idx[1] <> m.activeDay then
            m.activeDay = idx[1]
            if m.dayTabs.content <> invalid and m.dayTabs.content.getChildCount() > 0 then
                row = m.dayTabs.content.getChild(0)
                if row <> invalid and row.getChildCount() = 7 then
                    UpdateDayTabActiveStates()
                else
                    RebuildDayTabs()
                end if
            end if
            PopulateRowsForDay(m.activeDay)
        end if
    end if
end sub

sub onDaySelected()
    idx = m.dayTabs.rowItemSelected
    if idx <> invalid and idx.Count() >= 2 then
        m.activeDay = idx[1]
        RebuildDayTabs()
        PopulateRowsForDay(m.activeDay)
        if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
            m.focusArea = "rows"
            UpdateControlsVisual()
            m.rows.setFocus(true)
        end if
    end if
end sub

sub onRowItemFocused()
    idx = m.rows.rowItemFocused
    if idx <> invalid and idx.Count() >= 1 then
        m.activeRowIdx = idx[0]
        UpdateControlsVisual()
    end if
end sub

sub onRowItemSelected()
    idx = m.rows.rowItemSelected
    if idx = invalid or idx.Count() < 2 then return
    row = m.rows.content.getChild(idx[0])
    if row = invalid then return
    node = row.getChild(idx[1])
    if node <> invalid and node.hasField("rawItem") and node.rawItem <> invalid then
        m.top.selectedItem = node.rawItem
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.focusArea = "rows" then
        if key = "up" then
            idx = m.rows.rowItemFocused
            if idx <> invalid and idx.Count() >= 1 and idx[0] = 0 then
                m.focusArea = "rowAction"
                UpdateControlsVisual()
                m.top.setFocus(true)
                return true
            end if
        else if key = "left" then
            idx = m.rows.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then return false
        else if key = "back" then
            m.focusArea = "tabs"
            UpdateControlsVisual()
            m.dayTabs.setFocus(true)
            return true
        end if
    else if m.focusArea = "rowAction" then
        if key = "down" and m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
            m.focusArea = "rows"
            UpdateControlsVisual()
            m.rows.setFocus(true)
            return true
        else if key = "up" or key = "back" then
            m.focusArea = "tabs"
            UpdateControlsVisual()
            m.dayTabs.setFocus(true)
            return true
        else if key = "left" then
            return false
        else if key = "OK" then
            dict = GetStrings(m.top.lang)
            wds = dict.weekdays
            dayName = "Schedule"
            if m.activeDay >= 0 and m.activeDay < wds.Count() then dayName = wds[m.activeDay]
            m.top.viewAllRequested = {
                categoryId: "schedule"
                title: dayName + " · " + m.headerLbl.text
                items: m.dayFilteredItems
            }
            return true
        end if
    else if m.focusArea = "filterBtn" then
        if key = "left" then
            m.focusArea = "tabs"
            UpdateControlsVisual()
            m.dayTabs.setFocus(true)
            return true
        else if key = "down" then
            if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
                m.focusArea = "rowAction"
                UpdateControlsVisual()
                m.top.setFocus(true)
                return true
            end if
        else if key = "back" then
            m.focusArea = "tabs"
            UpdateControlsVisual()
            m.dayTabs.setFocus(true)
            return true
        else if key = "OK" then
            m.highRatedOnly = not m.highRatedOnly
            PopulateRowsForDay(m.activeDay)
            return true
        end if
    else if m.focusArea = "tabs" then
        if key = "down" then
            if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
                m.focusArea = "rows"
                UpdateControlsVisual()
                m.rows.setFocus(true)
                return true
            end if
        else if key = "right" then
            idx = m.dayTabs.rowItemFocused
            if idx <> invalid and idx.Count() >= 2 and idx[1] >= 6 then
                m.focusArea = "filterBtn"
                UpdateControlsVisual()
                m.top.setFocus(true)
                return true
            end if
        else if key = "left" then
            idx = m.dayTabs.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then return false
        else if key = "back" then
            return false
        end if
    end if
    return false
end function
