sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.tabs = m.top.findNode("tabs")
    m.grid = m.top.findNode("grid")
    m.activeTab = 0
    m.focusArea = "grid"

    m.tabs.observeField("rowItemFocused", "onTabFocused")
    m.tabs.observeField("rowItemSelected", "onTabSelected")
    m.grid.observeField("itemSelected", "onGridItemSelected")
end sub

sub FocusContent()
    if m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
        m.focusArea = "grid"
        m.grid.setFocus(true)
    else
        m.focusArea = "tabs"
        m.tabs.setFocus(true)
    end if
end sub

sub onDataChanged()
    lang = m.top.lang
    m.headerLbl.text = T(lang, "navWatchlist")
    tabRoot = CreateObject("roSGNode", "ContentNode")
    row = tabRoot.createChild("ContentNode")
    for each k in ["watchlistLocal", "watchlistBangumi", "historyTab"]
        n = row.createChild("ContentNode")
        n.title = T(lang, k)
    end for
    m.tabs.content = tabRoot
    PopulateTab(m.activeTab)
end sub

sub PopulateTab(tabIdx as Integer)
    src = m.top.localList
    if tabIdx = 1 then
        src = m.top.bgmList
    else if tabIdx = 2 then
        src = m.top.historyList
    end if
    root = CreateObject("roSGNode", "ContentNode")
    if src <> invalid then
        for each it in src
            c = root.createChild("ContentNode")
            c.id = SafeStr(it.id, SafeStr(it.subjectId, "0"))
            c.title = SafeStr(it.title, SafeStr(it.animeTitle, "Unknown"))
            c.HDPosterUrl = SafeStr(it.poster, "")
            c.addFields({ score: SafeStr(it.score, ""), rawItem: it })
        end for
    end if
    m.grid.content = root
end sub

sub onTabFocused()
    idx = m.tabs.rowItemFocused
    if idx <> invalid and idx.Count() >= 2 then
        m.activeTab = idx[1]
        PopulateTab(m.activeTab)
    end if
end sub

sub onTabSelected()
    idx = m.tabs.rowItemSelected
    if idx <> invalid and idx.Count() >= 2 then
        m.activeTab = idx[1]
        PopulateTab(m.activeTab)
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
        m.tabs.setFocus(true)
        return true
    else if m.focusArea = "tabs" and key = "down" then
        m.focusArea = "grid"
        m.grid.setFocus(true)
        return true
    end if
    return false
end function
