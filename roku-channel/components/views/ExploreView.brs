sub init()
    m.heroBackdrop = m.top.findNode("heroBackdrop")
    m.heroTitle = m.top.findNode("heroTitle")
    m.heroMeta = m.top.findNode("heroMeta")
    m.heroSummary = m.top.findNode("heroSummary")
    m.heroBtnBg = m.top.findNode("heroBtnBg")
    m.heroBtnLbl = m.top.findNode("heroBtnLbl")
    m.statusLbl = m.top.findNode("statusLbl")
    m.rows = m.top.findNode("rows")
    m.heroItem = invalid
    m.focusTarget = "rows"

    m.rows.observeField("rowItemSelected", "onRowItemSelected")
    m.rows.observeField("rowItemFocused", "onRowItemFocused")
end sub

sub onLangChanged()
    m.heroBtnLbl.text = T(m.top.lang, "details")
    rebuildRows()
end sub

sub FocusContent()
    if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
        m.focusTarget = "rows"
        m.heroBtnBg.color = "0x2B374FFF"
        m.rows.setFocus(true)
    else
        m.focusTarget = "hero"
        m.heroBtnBg.color = "0x5B8CFFFF"
        m.top.setFocus(true)
    end if
end sub

sub AddRow(root as Object, label as String, items as Dynamic)
    if items = invalid or Type(items) <> "roArray" or items.Count() = 0 then return
    row = root.createChild("ContentNode")
    row.title = label
    for each it in items
        if it <> invalid then
            c = row.createChild("ContentNode")
            c.id = SafeStr(it.id, SafeStr(it.subjectId, "0"))
            c.title = SafeStr(it.title, SafeStr(it.animeTitle, "Unknown"))
            c.HDPosterUrl = SafeStr(it.poster, "")
            c.addFields({
                score: SafeStr(it.score, "")
                summary: SafeStr(it.summary, "")
                originalTitle: SafeStr(it.originalTitle, c.title)
                rawItem: it
            })
        end if
    end for
end sub

sub rebuildRows()
    lang = m.top.lang
    root = CreateObject("roSGNode", "ContentNode")
    AddRow(root, T(lang, "continueWatching"), m.top.history)
    AddRow(root, T(lang, "trending"), m.top.trending)
    AddRow(root, T(lang, "todayAiring"), m.top.todayAiring)
    AddRow(root, T(lang, "lanDownloadsRow"), m.top.lanDownloads)

    if root.getChildCount() = 0 then
        m.statusLbl.text = T(lang, "loading")
    else
        m.statusLbl.text = ""
    end if

    m.rows.content = root

    if m.top.trending <> invalid and m.top.trending.Count() > 0 then
        SetHero(m.top.trending[0])
    else if m.top.todayAiring <> invalid and m.top.todayAiring.Count() > 0 then
        SetHero(m.top.todayAiring[0])
    end if
end sub

sub SetHero(item as Object)
    if item = invalid then return
    m.heroItem = item
    m.heroTitle.text = SafeStr(item.title, SafeStr(item.animeTitle, "Izuko Roku"))
    if SafeStr(item.poster, "") <> "" then
        m.heroBackdrop.uri = item.poster
    end if
    sc = SafeStr(item.score, "")
    dt = SafeStr(item.date, "")
    meta = ""
    if sc <> "" and sc <> "0" then meta = "★ " + sc
    if dt <> "" then
        if meta <> "" then meta = meta + "  ·  "
        meta = meta + dt
    end if
    m.heroMeta.text = meta
    m.heroSummary.text = SafeStr(item.summary, "")
end sub

sub onRowItemFocused()
    idx = m.rows.rowItemFocused
    if idx = invalid or idx.Count() < 2 then return
    row = m.rows.content.getChild(idx[0])
    if row = invalid then return
    node = row.getChild(idx[1])
    if node <> invalid and node.hasField("rawItem") and node.rawItem <> invalid then
        SetHero(node.rawItem)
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
    if m.focusTarget = "rows" and key = "up" then
        idx = m.rows.rowItemFocused
        if idx <> invalid and idx[0] = 0 then
            m.focusTarget = "hero"
            m.heroBtnBg.color = "0x5B8CFFFF"
            m.top.setFocus(true)
            return true
        end if
    else if m.focusTarget = "hero" then
        if key = "down" and m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
            m.focusTarget = "rows"
            m.heroBtnBg.color = "0x2B374FFF"
            m.rows.setFocus(true)
            return true
        else if key = "OK" and m.heroItem <> invalid then
            m.top.selectedItem = m.heroItem
            return true
        end if
    end if
    return false
end function
