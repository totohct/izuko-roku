sub init()
    m.backdropImg = m.top.findNode("backdropImg")
    m.posterImg = m.top.findNode("posterImg")
    m.titleLbl = m.top.findNode("titleLbl")
    m.metaLbl = m.top.findNode("metaLbl")
    m.summaryLbl = m.top.findNode("summaryLbl")
    m.btnPlayBg = m.top.findNode("btnPlayBg")
    m.btnPlayLbl = m.top.findNode("btnPlayLbl")
    m.btnSrBg = m.top.findNode("btnSrBg")
    m.btnSrLbl = m.top.findNode("btnSrLbl")
    m.btnDlBg = m.top.findNode("btnDlBg")
    m.btnDlLbl = m.top.findNode("btnDlLbl")
    m.btnWlBg = m.top.findNode("btnWlBg")
    m.btnWlLbl = m.top.findNode("btnWlLbl")
    m.epsHeader = m.top.findNode("epsHeader")
    m.epGrid = m.top.findNode("epGrid")

    m.focusZone = "actions"
    m.actionIdx = 0
    m.selectedEpIndex = 0
    m.epGrid.observeField("itemSelected", "onEpSelected")
end sub

sub FocusContent()
    m.focusZone = "actions"
    UpdateActionButtons()
    m.top.setFocus(true)
end sub

sub onDataChanged()
    lang = m.top.lang
    m.btnPlayLbl.text = T(lang, "play")
    m.btnSrLbl.text = T(lang, "playSr")
    m.btnDlLbl.text = T(lang, "downloadToPeer")
    if m.top.inWatchlist then
        m.btnWlLbl.text = T(lang, "removeWatchlist")
    else
        m.btnWlLbl.text = T(lang, "addWatchlist")
    end if
    m.epsHeader.text = T(lang, "episodes")

    subObj = m.top.subject
    if subObj <> invalid then
        m.titleLbl.text = SafeStr(subObj.title, "")
        poster = SafeStr(subObj.poster, "")
        if poster <> "" then
            m.posterImg.uri = poster
            m.backdropImg.uri = poster
        end if
        sc = SafeStr(subObj.score, "")
        dt = SafeStr(subObj.date, "")
        meta = ""
        if sc <> "" and sc <> "0" then meta = "★ " + sc
        if dt <> "" then
            if meta <> "" then meta = meta + "  ·  "
            meta = meta + dt
        end if
        if subObj.tags <> invalid and Type(subObj.tags) = "roArray" and subObj.tags.Count() > 0 then
            meta = meta + "  ·  " + subObj.tags.Join(" / ")
        end if
        m.metaLbl.text = meta
        m.summaryLbl.text = SafeStr(subObj.summary, "")
    end if

    eps = m.top.episodes
    root = CreateObject("roSGNode", "ContentNode")
    if eps <> invalid and Type(eps) = "roArray" and eps.Count() > 0 then
        for each ep in eps
            c = root.createChild("ContentNode")
            c.id = SafeStr(ep.id, "0")
            c.title = SafeStr(ep.title, "")
            c.addFields({ epSort: SafeInt(ep.sort, 1), rawEp: ep })
        end for
    else if subObj <> invalid then
        cnt = SafeInt(subObj.eps, 12)
        if cnt <= 0 then cnt = 12
        for i = 1 to cnt
            c = root.createChild("ContentNode")
            c.id = i.ToStr()
            c.title = "Episode " + i.ToStr()
            c.addFields({ epSort: i, rawEp: { id: 0, sort: i, title: "Episode " + i.ToStr() } })
        end for
    end if
    m.epGrid.content = root
    UpdateActionButtons()
end sub

sub UpdateActionButtons()
    bgs = [m.btnPlayBg, m.btnSrBg, m.btnDlBg, m.btnWlBg]
    for i = 0 to 3
        if m.focusZone = "actions" and i = m.actionIdx then
            bgs[i].color = "0x5B8CFFFF"
        else if i = 1 and not m.top.pcOnline then
            bgs[i].color = "0x181E2BFF"
        else
            bgs[i].color = "0x242E42FF"
        end if
    end for
end sub

function CurrentEpisodeSort() as Integer
    if m.epGrid.content <> invalid and m.selectedEpIndex < m.epGrid.content.getChildCount() then
        n = m.epGrid.content.getChild(m.selectedEpIndex)
        if n <> invalid and n.hasField("epSort") then return n.epSort
    end if
    return 1
end function

function CurrentEpisodeTitle() as String
    if m.epGrid.content <> invalid and m.selectedEpIndex < m.epGrid.content.getChildCount() then
        n = m.epGrid.content.getChild(m.selectedEpIndex)
        if n <> invalid then return n.title
    end if
    return "Episode 1"
end function

sub TriggerPlay(useSr as Boolean)
    if m.top.subject = invalid then return
    m.top.playRequested = {
        subject: m.top.subject
        episodeNumber: CurrentEpisodeSort()
        episodeTitle: CurrentEpisodeTitle()
        episodes: m.top.episodes
        useSr: useSr
    }
end sub

sub onEpSelected()
    m.selectedEpIndex = m.epGrid.itemSelected
    TriggerPlay(false)
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.focusZone = "actions" then
        if key = "right" then
            if m.actionIdx < 3 then
                m.actionIdx = m.actionIdx + 1
                UpdateActionButtons()
                return true
            end if
        else if key = "left" then
            if m.actionIdx > 0 then
                m.actionIdx = m.actionIdx - 1
                UpdateActionButtons()
                return true
            end if
            return false ' let MainScene return focus to rail
        else if key = "down" then
            m.focusZone = "episodes"
            UpdateActionButtons()
            m.epGrid.setFocus(true)
            return true
        else if key = "OK" then
            if m.actionIdx = 0 then
                TriggerPlay(false)
            else if m.actionIdx = 1 then
                TriggerPlay(true)
            else if m.actionIdx = 2 then
                if m.top.subject <> invalid then
                    m.top.downloadRequested = {
                        subject: m.top.subject
                        episodeNumber: CurrentEpisodeSort()
                        episodeTitle: CurrentEpisodeTitle()
                    }
                end if
            else if m.actionIdx = 3 then
                if m.top.subject <> invalid then
                    m.top.watchlistToggled = m.top.subject
                end if
            end if
            return true
        end if
    else if m.focusZone = "episodes" then
        if key = "up" and m.epGrid.itemFocused < 8 then
            m.focusZone = "actions"
            UpdateActionButtons()
            m.top.setFocus(true)
            return true
        end if
    end if
    return false
end function
