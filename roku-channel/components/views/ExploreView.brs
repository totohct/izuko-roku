sub init()
    m.heroBackdrop = m.top.findNode("heroBackdrop")
    m.heroScoreBg = m.top.findNode("heroScoreBg")
    m.heroScoreLbl = m.top.findNode("heroScoreLbl")
    m.heroSpecsBg = m.top.findNode("heroSpecsBg")
    m.heroSpecsLbl = m.top.findNode("heroSpecsLbl")
    m.heroTitle = m.top.findNode("heroTitle")
    m.heroOrigLbl = m.top.findNode("heroOrigLbl")
    m.heroCacheDot = m.top.findNode("heroCacheDot")
    m.heroCacheLbl = m.top.findNode("heroCacheLbl")
    m.heroSummary = m.top.findNode("heroSummary")

    m.heroPlayBtn = m.top.findNode("heroPlayBtn")
    m.heroPlayBg = m.top.findNode("heroPlayBg")
    m.heroPlayIcon = m.top.findNode("heroPlayIcon")
    m.heroPlayLbl = m.top.findNode("heroPlayLbl")
    m.heroDetailsBtn = m.top.findNode("heroDetailsBtn")
    m.heroDetailsBg = m.top.findNode("heroDetailsBg")
    m.heroDetailsIcon = m.top.findNode("heroDetailsIcon")
    m.heroDetailsLbl = m.top.findNode("heroDetailsLbl")
    m.heroSrBtn = m.top.findNode("heroSrBtn")
    m.heroSrBg = m.top.findNode("heroSrBg")
    m.heroSrDot = m.top.findNode("heroSrDot")
    m.heroSrLbl = m.top.findNode("heroSrLbl")
    m.heroWlBtn = m.top.findNode("heroWlBtn")
    m.heroWlBg = m.top.findNode("heroWlBg")
    m.heroWlIcon = m.top.findNode("heroWlIcon")

    m.rowHeaderOverlay = m.top.findNode("rowHeaderOverlay")
    m.rowAccentBar = m.top.findNode("rowAccentBar")
    m.rowCountLbl = m.top.findNode("rowCountLbl")
    m.viewAllBtn = m.top.findNode("viewAllBtn")
    m.viewAllBg = m.top.findNode("viewAllBg")
    m.viewAllLbl = m.top.findNode("viewAllLbl")

    m.statusLbl = m.top.findNode("statusLbl")
    m.rows = m.top.findNode("rows")
    m.legendWrap = m.top.findNode("legendWrap")
    m.legend = m.top.findNode("legend")

    m.heroItem = invalid
    m.focusTarget = "rows"
    m.heroBtnIdx = 0
    m.activeRowIdx = 0
    m.rowMeta = []
    m.localSrEnabled = true
    m.localInWatchlist = false
    m.pendingInitialRowFocus = false

    ApplyRowListCjkFont(m.rows, 24)
    m.rows.observeField("rowItemSelected", "onRowItemSelected")
    m.rows.observeField("rowItemFocused", "onRowItemFocused")
    onLayoutPropsChanged()
    UpdateHeroButtons()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
end sub

sub onLangChanged()
    UpdateHeroButtons()
    UpdateLegend()
    rebuildRows()
end sub

sub onHeroPropsChanged()
    m.localSrEnabled = (m.top.srEnabled = true)
    m.localInWatchlist = (m.top.heroInWatchlist = true)
    if m.heroItem <> invalid then
        sid = SafeInt(m.heroItem.id, SafeInt(m.heroItem.subjectId, 0))
        if sid > 0 then
            m.localInWatchlist = IsInWatchlist(sid)
        end if
    end if
    UpdateHeroButtons()
end sub

sub FocusContent()
    if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
        m.pendingInitialRowFocus = false
        m.focusTarget = "rows"
        m.top.focusedControl = "rows"
        UpdateHeroButtons()
        UpdateRowHeaderOverlay()
        UpdateLegend()
        m.rows.setFocus(true)
    else
        m.pendingInitialRowFocus = true
        m.focusTarget = "hero"
        m.top.focusedControl = "hero"
        UpdateHeroButtons()
        UpdateRowHeaderOverlay()
        UpdateLegend()
        m.top.setFocus(true)
    end if
end sub

function IsSubjectInDownloads(subjectId as String) as Boolean
    if subjectId = "" or subjectId = "0" then return false
    dls = m.top.lanDownloads
    if dls = invalid or Type(dls) <> "roArray" then return false
    for each dl in dls
        if dl <> invalid and SafeStr(dl.subjectId, "") = subjectId then
            return true
        end if
    end for
    return false
end function

sub AddRow(root as Object, key as String, label as String, items as Dynamic, defaultTone as String)
    if items = invalid or Type(items) <> "roArray" or items.Count() = 0 then return
    row = root.createChild("ContentNode")
    row.title = label
    for each it in items
        if it <> invalid then
            c = row.createChild("ContentNode")
            sidStr = SafeStr(it.id, SafeStr(it.subjectId, "0"))
            c.id = sidStr
            c.title = SafeStr(it.title, SafeStr(it.animeTitle, "Unknown"))
            c.HDPosterUrl = SafeStr(it.poster, "")
            epStr = ""
            epNum = SafeInt(it.eps, SafeInt(it.episodeNumber, 0))
            if epNum > 0 then epStr = epNum.ToStr() + " Ep"
            subText = SafeStr(it.originalTitle, "")
            if subText = "" or subText = c.title then
                dt = SafeStr(it.date, "")
                if dt <> "" and epStr <> "" then
                    subText = dt + " · " + epStr
                else if dt <> "" then
                    subText = dt
                else
                    subText = epStr
                end if
            end if

            bText = ""
            bTone = defaultTone
            if IsSubjectInDownloads(sidStr) or key = "lanDownloads" then
                bText = "Disk Direct"
                bTone = "emerald"
            else if key = "history" then
                if SafeInt(it.episodeNumber, 0) > 0 then
                    bText = "EP " + SafeStr(it.episodeNumber, "1")
                else
                    bText = "Continue"
                end if
                bTone = "accent"
            end if

            c.addFields({
                score: SafeStr(it.score, "")
                summary: SafeStr(it.summary, "")
                originalTitle: SafeStr(it.originalTitle, c.title)
                subtitle: subText
                badgeText: bText
                badgeTone: bTone
                rawItem: it
            })
        end if
    end for
    m.rowMeta.Push({ key: key, label: label, count: items.Count(), items: items })
end sub

sub rebuildRows()
    lang = m.top.lang
    root = CreateObject("roSGNode", "ContentNode")
    m.rowMeta = []

    AddRow(root, "history", T(lang, "continueWatching"), m.top.history, "accent")
    AddRow(root, "trending", T(lang, "trending"), m.top.trending, "glass")
    AddRow(root, "todayAiring", T(lang, "todayAiring"), m.top.todayAiring, "glass")
    AddRow(root, "lanDownloads", T(lang, "lanDownloadsRow"), m.top.lanDownloads, "emerald")

    if root.getChildCount() = 0 then
        m.statusLbl.text = T(lang, "loading")
        m.rowHeaderOverlay.visible = false
    else
        m.statusLbl.text = ""
        m.rowHeaderOverlay.visible = true
    end if

    m.rows.content = root
    if m.activeRowIdx >= m.rowMeta.Count() then m.activeRowIdx = 0
    UpdateRowHeaderOverlay()

    if m.pendingInitialRowFocus and m.top.hasFocus() and root.getChildCount() > 0 then
        FocusContent()
    end if

    if m.heroItem = invalid then
        if m.top.trending <> invalid and m.top.trending.Count() > 0 then
            SetHero(m.top.trending[0])
        else if m.top.todayAiring <> invalid and m.top.todayAiring.Count() > 0 then
            SetHero(m.top.todayAiring[0])
        else if m.top.history <> invalid and m.top.history.Count() > 0 then
            SetHero(m.top.history[0])
        end if
    end if
end sub

sub SetHero(item as Object)
    if item = invalid then return
    m.heroItem = item
    lang = m.top.lang

    titleStr = SafeStr(item.title, SafeStr(item.animeTitle, "HCT TV"))
    m.heroTitle.text = titleStr

    posterUri = SafeStr(item.poster, "")
    if posterUri <> "" then
        m.heroBackdrop.uri = posterUri
    end if

    sc = SafeStr(item.score, "")
    if sc <> "" and sc <> "0" and sc <> "0.0" then
        m.heroScoreLbl.text = sc
        m.heroScoreBg.visible = true
    else
        m.heroScoreBg.visible = false
    end if

    specsParts = []
    dt = SafeStr(item.date, "")
    if dt <> "" then specsParts.Push(Left(dt, 4))
    specsParts.Push("TV Series")
    eps = SafeInt(item.eps, 0)
    if eps > 0 then specsParts.Push(eps.ToStr() + " Episodes")
    if m.top.pcOnline and m.top.pcSuperRes then
        specsParts.Push("Anime4K 1080p")
    else
        specsParts.Push("5 Standalone")
    end if
    specsTxt = ""
    for i = 0 to specsParts.Count() - 1
        if i > 0 then specsTxt = specsTxt + " · "
        specsTxt = specsTxt + specsParts[i]
    end for
    m.heroSpecsLbl.text = specsTxt
    m.heroSpecsBg.visible = (specsTxt <> "")
    if m.heroScoreBg.visible then
        m.heroSpecsBg.translation = [160, 20]
    else
        m.heroSpecsBg.translation = [36, 20]
    end if

    orig = SafeStr(item.originalTitle, "")
    if orig = "" then orig = "CINEMA OS"
    m.heroOrigLbl.text = orig

    sidStr = SafeStr(item.id, SafeStr(item.subjectId, "0"))
    if IsSubjectInDownloads(sidStr) then
        m.heroCacheDot.visible = true
        m.heroCacheLbl.visible = true
        m.heroCacheLbl.text = "Cached on Companion Disk"
    else
        m.heroCacheDot.visible = false
        m.heroCacheLbl.visible = false
    end if

    sumText = SafeStr(item.summary, "")
    if sumText = "" then
        if lang = "zh-TW" or lang = "zh-CN" then
            sumText = "按 OK 立即播放或查看集數詳情與片源。"
        else
            sumText = "Press OK to play or inspect episodes and matched sources."
        end if
    end if
    m.heroSummary.text = sumText

    sidInt = SafeInt(item.id, SafeInt(item.subjectId, 0))
    if sidInt > 0 then
        m.localInWatchlist = IsInWatchlist(sidInt)
    else
        m.localInWatchlist = (m.top.heroInWatchlist = true)
    end if
    UpdateHeroButtons()
end sub

sub UpdateHeroButtons()
    lang = m.top.lang
    if lang = "zh-TW" or lang = "zh-CN" then
        m.heroPlayLbl.text = T(lang, "play")
        m.heroDetailsLbl.text = "詳情與集數"
        if m.localSrEnabled then
            m.heroSrLbl.text = "Anime4K: 開"
        else
            m.heroSrLbl.text = "Anime4K: 關"
        end if
    else
        m.heroPlayLbl.text = T(lang, "play")
        m.heroDetailsLbl.text = "Details & Episodes"
        if m.localSrEnabled then
            m.heroSrLbl.text = "Anime4K: ON"
        else
            m.heroSrLbl.text = "Anime4K: OFF"
        end if
    end if

    if m.localSrEnabled then
        m.heroSrDot.blendColor = "0x6C8CFFFF"
    else
        m.heroSrDot.blendColor = "0x94A3B8FF"
    end if

    if m.localInWatchlist then
        m.heroWlIcon.uri = "pkg:/images/icons/bookmark_added.png"
        m.heroWlIcon.blendColor = "0x34D399FF"
    else
        m.heroWlIcon.uri = "pkg:/images/icons/bookmark_add.png"
        m.heroWlIcon.blendColor = "0xFFFFFFFF"
    end if

    heroFoc = (m.focusTarget = "hero")

    ' 0: Play
    if heroFoc and m.heroBtnIdx = 0 then
        m.heroPlayBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.heroPlayBtn.scale = [1.04, 1.04]
    else
        m.heroPlayBg.uri = "pkg:/images/ui/pill_accent.9.png"
        m.heroPlayBtn.scale = [1.0, 1.0]
    end if

    ' 1: Details
    if heroFoc and m.heroBtnIdx = 1 then
        m.heroDetailsBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.heroDetailsIcon.blendColor = "0x090B10FF"
        m.heroDetailsLbl.color = "0x090B10FF"
        m.heroDetailsBtn.scale = [1.03, 1.03]
    else
        m.heroDetailsBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.heroDetailsIcon.blendColor = "0x94A3B8FF"
        m.heroDetailsLbl.color = "0xFFFFFFFF"
        m.heroDetailsBtn.scale = [1.0, 1.0]
    end if

    ' 2: Anime4K
    if heroFoc and m.heroBtnIdx = 2 then
        m.heroSrBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.heroSrLbl.color = "0x090B10FF"
        m.heroSrBtn.scale = [1.03, 1.03]
    else
        m.heroSrBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.heroSrLbl.color = "0xE2E8F0FF"
        m.heroSrBtn.scale = [1.0, 1.0]
    end if

    ' 3: Watchlist circle
    if heroFoc and m.heroBtnIdx = 3 then
        m.heroWlBg.blendColor = "0x6C8CFFFF"
        m.heroWlIcon.blendColor = "0x090B10FF"
        m.heroWlBtn.scale = [1.08, 1.08]
    else
        m.heroWlBg.blendColor = "0x1E2536FF"
        m.heroWlBtn.scale = [1.0, 1.0]
    end if
end sub

sub UpdateRowHeaderOverlay()
    total = m.rowMeta.Count()
    if total <= 0 then
        m.rowHeaderOverlay.visible = false
        return
    end if
    m.rowHeaderOverlay.visible = true
    rIdx = m.activeRowIdx
    if rIdx < 0 then rIdx = 0
    if rIdx >= total then rIdx = total - 1

    if rIdx = 0 then
        m.rowAccentBar.blendColor = "0x6C8CFFFF"
    else
        m.rowAccentBar.blendColor = "0x34D399FF"
    end if

    m.rowCountLbl.text = "ROW " + (rIdx + 1).ToStr() + " OF " + total.ToStr()

    rm = m.rowMeta[rIdx]
    if rm.key = "todayAiring" then
        m.viewAllLbl.text = "View schedule (" + rm.count.ToStr() + ") →"
    else
        m.viewAllLbl.text = "View All (" + rm.count.ToStr() + ") →"
    end if

    if m.focusTarget = "rowAction" then
        m.viewAllBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.viewAllLbl.color = "0x090B10FF"
        m.viewAllBtn.scale = [1.04, 1.04]
    else
        m.viewAllBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.viewAllLbl.color = "0xE2E8F0FF"
        m.viewAllBtn.scale = [1.0, 1.0]
    end if
end sub

sub UpdateLegend()
    if m.focusTarget = "hero" then
        m.legend.okText = "Activate"
        m.legend.lrText = "Hero Actions"
        m.legend.udText = "Rows"
    else if m.focusTarget = "rowAction" then
        m.legend.okText = "View All"
        m.legend.lrText = "Back to Rail"
        m.legend.udText = "Hero / Rows"
    else
        m.legend.okText = "Play / Details"
        m.legend.lrText = "Browse"
        m.legend.udText = "Rows"
    end if
end sub

sub onRowItemFocused()
    idx = m.rows.rowItemFocused
    if idx = invalid or idx.Count() < 2 then return
    if idx[0] >= 0 and idx[0] < m.rowMeta.Count() then
        m.activeRowIdx = idx[0]
        UpdateRowHeaderOverlay()
    end if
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

sub ActivateHeroButton()
    if m.heroBtnIdx = 0 then
        if m.heroItem <> invalid then
            if m.top.directHeroPlay then
                m.top.playHeroRequested = m.heroItem
            else
                m.top.selectedItem = m.heroItem
            end if
        end if
    else if m.heroBtnIdx = 1 then
        if m.heroItem <> invalid then
            m.top.selectedItem = m.heroItem
        end if
    else if m.heroBtnIdx = 2 then
        m.localSrEnabled = not m.localSrEnabled
        m.top.srEnabled = m.localSrEnabled
        m.top.heroAnime4kToggled = m.localSrEnabled
        UpdateHeroButtons()
    else if m.heroBtnIdx = 3 then
        m.localInWatchlist = not m.localInWatchlist
        if m.heroItem <> invalid then
            sid = SafeInt(m.heroItem.id, SafeInt(m.heroItem.subjectId, 0))
            if sid > 0 then
                if m.localInWatchlist then
                    AddWatchlistItem(m.heroItem)
                else
                    RemoveWatchlistItem(sid)
                end if
            end if
            m.top.heroWatchlistToggled = m.heroItem
        end if
        UpdateHeroButtons()
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.focusTarget = "rows" then
        if key = "up" then
            idx = m.rows.rowItemFocused
            if idx <> invalid and idx.Count() >= 1 and idx[0] = 0 then
                if m.rowMeta.Count() > 0 then
                    m.focusTarget = "rowAction"
                else
                    m.focusTarget = "hero"
                end if
                m.top.focusedControl = m.focusTarget
                UpdateHeroButtons()
                UpdateRowHeaderOverlay()
                UpdateLegend()
                m.top.setFocus(true)
                return true
            end if
        else if key = "left" then
            idx = m.rows.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then
                return false
            end if
        else if key = "back" then
            return false
        end if
    else if m.focusTarget = "rowAction" then
        if key = "down" and m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
            m.pendingInitialRowFocus = false
            m.focusTarget = "rows"
            m.top.focusedControl = "rows"
            UpdateRowHeaderOverlay()
            UpdateLegend()
            m.rows.setFocus(true)
            return true
        else if key = "up" then
            m.pendingInitialRowFocus = false
            m.focusTarget = "hero"
            m.top.focusedControl = "hero"
            UpdateRowHeaderOverlay()
            UpdateHeroButtons()
            UpdateLegend()
            m.top.setFocus(true)
            return true
        else if key = "back" then
            m.pendingInitialRowFocus = false
            m.focusTarget = "hero"
            m.top.focusedControl = "hero"
            UpdateRowHeaderOverlay()
            UpdateHeroButtons()
            UpdateLegend()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            m.pendingInitialRowFocus = false
            return false
        else if key = "OK" then
            m.pendingInitialRowFocus = false
            if m.activeRowIdx >= 0 and m.activeRowIdx < m.rowMeta.Count() then
                rm = m.rowMeta[m.activeRowIdx]
                if rm.key = "todayAiring" then
                    m.top.scheduleRequested = true
                else
                    m.top.viewAllRequested = {
                        categoryId: rm.key
                        title: rm.label
                        items: rm.items
                    }
                end if
            end if
            return true
        end if
    else if m.focusTarget = "hero" then
        if key = "down" then
            m.pendingInitialRowFocus = false
            if m.rowMeta.Count() > 0 then
                m.focusTarget = "rowAction"
                m.top.focusedControl = "rowAction"
                UpdateHeroButtons()
                UpdateRowHeaderOverlay()
                UpdateLegend()
                m.top.setFocus(true)
                return true
            else if m.rows.content <> invalid and m.rows.content.getChildCount() > 0 then
                m.focusTarget = "rows"
                m.top.focusedControl = "rows"
                UpdateHeroButtons()
                UpdateLegend()
                m.rows.setFocus(true)
                return true
            end if
        else if key = "right" then
            m.pendingInitialRowFocus = false
            if m.heroBtnIdx < 3 then
                m.heroBtnIdx = m.heroBtnIdx + 1
                UpdateHeroButtons()
            end if
            return true
        else if key = "left" then
            m.pendingInitialRowFocus = false
            if m.heroBtnIdx > 0 then
                m.heroBtnIdx = m.heroBtnIdx - 1
                UpdateHeroButtons()
                return true
            end if
            return false
        else if key = "OK" then
            m.pendingInitialRowFocus = false
            ActivateHeroButton()
            return true
        else if key = "back" then
            return false
        end if
    end if
    return false
end function
