sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.hintLbl = m.top.findNode("hintLbl")
    m.queryBoxBg = m.top.findNode("queryBoxBg")
    m.queryLbl = m.top.findNode("queryLbl")
    m.searchBtnBg = m.top.findNode("searchBtnBg")
    m.searchBtnLbl = m.top.findNode("searchBtnLbl")
    m.grid = m.top.findNode("grid")
    m.focusTarget = "box"
    m.currentQuery = ""

    m.grid.observeField("itemSelected", "onGridItemSelected")
end sub

sub onLangChanged()
    m.headerLbl.text = T(m.top.lang, "navSearch")
    m.hintLbl.text = T(m.top.lang, "searchHint")
    m.searchBtnLbl.text = T(m.top.lang, "searchButton")
end sub

sub FocusContent()
    m.focusTarget = "box"
    UpdateFocusVisual()
    m.top.setFocus(true)
end sub

sub UpdateFocusVisual()
    if m.focusTarget = "box" then
        m.queryBoxBg.color = "0x2E3B56FF"
        m.searchBtnBg.color = "0x364461FF"
    else if m.focusTarget = "btn" then
        m.queryBoxBg.color = "0x1F2737FF"
        m.searchBtnBg.color = "0x5B8CFFFF"
    else
        m.queryBoxBg.color = "0x1F2737FF"
        m.searchBtnBg.color = "0x364461FF"
    end if
end sub

sub OpenKeyboardDialog()
    dlg = CreateObject("roSGNode", "StandardKeyboardDialog")
    dlg.title = T(m.top.lang, "navSearch")
    dlg.text = m.currentQuery
    dlg.buttons = [T(m.top.lang, "searchButton"), T(m.top.lang, "btnCancel")]
    dlg.observeField("buttonSelected", "onKeyboardButton")
    m.activeDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onKeyboardButton()
    if m.activeDlg = invalid then return
    idx = m.activeDlg.buttonSelected
    txt = m.activeDlg.text
    m.top.getScene().dialog = invalid
    if idx = 0 then
        m.currentQuery = txt
        m.queryLbl.text = txt
        if txt.Trim() <> "" then
            m.top.searchQuery = txt.Trim()
        end if
    end if
    m.top.setFocus(true)
end sub

sub onResultsChanged()
    root = CreateObject("roSGNode", "ContentNode")
    res = m.top.results
    if res <> invalid then
        for each it in res
            c = root.createChild("ContentNode")
            c.id = SafeStr(it.id, "0")
            c.title = SafeStr(it.title, "Unknown")
            c.HDPosterUrl = SafeStr(it.poster, "")
            c.addFields({ score: SafeStr(it.score, ""), rawItem: it })
        end for
    end if
    m.grid.content = root
end sub

sub onGridItemSelected()
    node = m.grid.content.getChild(m.grid.itemSelected)
    if node <> invalid and node.hasField("rawItem") then
        m.top.selectedItem = node.rawItem
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.focusTarget = "box" then
        if key = "OK" then
            OpenKeyboardDialog()
            return true
        else if key = "right" then
            m.focusTarget = "btn"
            UpdateFocusVisual()
            return true
        else if key = "down" and m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
            m.focusTarget = "grid"
            UpdateFocusVisual()
            m.grid.setFocus(true)
            return true
        end if
    else if m.focusTarget = "btn" then
        if key = "OK" and m.currentQuery.Trim() <> "" then
            m.top.searchQuery = m.currentQuery.Trim()
            return true
        else if key = "left" then
            m.focusTarget = "box"
            UpdateFocusVisual()
            return true
        else if key = "down" and m.grid.content <> invalid and m.grid.content.getChildCount() > 0 then
            m.focusTarget = "grid"
            UpdateFocusVisual()
            m.grid.setFocus(true)
            return true
        end if
    else if m.focusTarget = "grid" and key = "up" and m.grid.itemFocused < 6 then
        m.focusTarget = "box"
        UpdateFocusVisual()
        m.top.setFocus(true)
        return true
    end if
    return false
end function
