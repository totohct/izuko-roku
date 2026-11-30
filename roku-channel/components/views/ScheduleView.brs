sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.dayTabs = m.top.findNode("dayTabs")
    m.grid = m.top.findNode("grid")
    m.activeDay = 0
    m.focusArea = "tabs"

    m.dayTabs.observeField("rowItemSelected", "onDaySelected")
    m.dayTabs.observeField("rowItemFocused", "onDayFocused")
    m.grid.observeField("itemSelected", "onGridItemSelected")
end sub

sub FocusContent()
    m.focusArea = "grid"
    if m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
        m.grid.setFocus(true)
    else
        m.focusArea = "tabs"
        m.dayTabs.setFocus(true)
    end if
end sub

sub onDataChanged()
    lang = m.top.lang
    m.headerLbl.text = T(lang, "navSchedule")
    dict = GetStrings(lang)
    wds = dict.weekdays
    tabRoot = CreateObject("roSGNode", "ContentNode")
    row = tabRoot.createChild("ContentNode")
    for each wd in wds
        n = row.createChild("ContentNode")
        n.title = wd
    end for
    m.dayTabs.content = tabRoot
    PopulateGridForDay(m.activeDay)
end sub

sub PopulateGridForDay(dayIdx as Integer)
    days = m.top.days
    root = CreateObject("roSGNode", "ContentNode")
    if days <> invalid and dayIdx >= 0 and dayIdx < days.Count() then
        dayObj = days[dayIdx]
        if dayObj <> invalid and dayObj.items <> invalid then
            for each it in dayObj.items
                c = root.createChild("ContentNode")
                c.id = SafeStr(it.id, "0")
                c.title = SafeStr(it.title, "Unknown")
                c.HDPosterUrl = SafeStr(it.poster, "")
                c.addFields({ score: SafeStr(it.score, ""), rawItem: it })
            end for
        end if
    end if
    m.grid.content = root
end sub

sub onDayFocused()
    idx = m.dayTabs.rowItemFocused
    if idx <> invalid and idx.Count() >= 2 then
        m.activeDay = idx[1]
        PopulateGridForDay(m.activeDay)
    end if
end sub

sub onDaySelected()
    idx = m.dayTabs.rowItemSelected
    if idx <> invalid and idx.Count() >= 2 then
        m.activeDay = idx[1]
        PopulateGridForDay(m.activeDay)
        m.focusArea = "grid"
        m.grid.setFocus(true)
    end if
end sub

sub onGridItemSelected()
    node = m.grid.content.getChild(m.grid.itemSelected)
    if node <> invalid and node.hasField("rawItem") then
        m.top.selectedItem = node.rawItem
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.focusArea = "grid" and key = "up" and m.grid.itemFocused < 6 then
        m.focusArea = "tabs"
        m.dayTabs.setFocus(true)
        return true
    else if m.focusArea = "tabs" and key = "down" then
        m.focusArea = "grid"
        m.grid.setFocus(true)
        return true
    end if
    return false
end function
