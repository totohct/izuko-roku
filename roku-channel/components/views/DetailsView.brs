sub init()
    m.backdropImg = m.top.findNode("backdropImg")
    m.posterImg = m.top.findNode("posterImg")
    m.scorePillBg = m.top.findNode("scorePillBg")
    m.scoreLbl = m.top.findNode("scoreLbl")
    m.metaDateLbl = m.top.findNode("metaDateLbl")
    m.metaQualityLbl = m.top.findNode("metaQualityLbl")
    m.metaAudioLbl = m.top.findNode("metaAudioLbl")
    m.metaCacheLbl = m.top.findNode("metaCacheLbl")
    m.metaTagsLbl = m.top.findNode("metaTagsLbl")
    m.titleLbl = m.top.findNode("titleLbl")
    m.summaryLbl = m.top.findNode("summaryLbl")

    m.topBackBtn = m.top.findNode("topBackBtn")
    m.topBackBg = m.top.findNode("topBackBg")
    m.topBackIcon = m.top.findNode("topBackIcon")
    m.topBackLbl = m.top.findNode("topBackLbl")
    m.dlToastBg = m.top.findNode("dlToastBg")
    m.dlToastLbl = m.top.findNode("dlToastLbl")
    m.dlToastTimer = m.top.findNode("dlToastTimer")
    m.pcPillDot = m.top.findNode("pcPillDot")
    m.pcPillLbl = m.top.findNode("pcPillLbl")
    m.netPillLbl = m.top.findNode("netPillLbl")

    m.btns = []
    for i = 0 to 3
        s = i.ToStr()
        m.btns.Push({
            grp: m.top.findNode("btn" + s)
            bg: m.top.findNode("btn" + s + "Bg")
            icon: m.top.findNode("btn" + s + "Icon")
            lbl: m.top.findNode("btn" + s + "Lbl")
        })
    end for
    m.btn2QueuedBadge = m.top.findNode("btn2QueuedBadge")

    m.sourcesCollapsedGroup = m.top.findNode("sourcesCollapsedGroup")
    m.sourcesHeaderBg = m.top.findNode("sourcesHeaderBg")
    m.sourcesCollapsedLbl = m.top.findNode("sourcesCollapsedLbl")
    m.sourcesExpandChip = m.top.findNode("sourcesExpandChip")
    m.sourcesExpandIcon = m.top.findNode("sourcesExpandIcon")
    m.sourcesExpandChipLbl = m.top.findNode("sourcesExpandChipLbl")
    m.sumPills = []
    for i = 0 to 3
        s = i.ToStr()
        m.sumPills.Push({
            bg: m.top.findNode("srcSumPill" + s)
            dot: m.top.findNode("srcSumDot" + s)
            lbl: m.top.findNode("srcSumLbl" + s)
        })
    end for

    m.sourcesExpandedGroup = m.top.findNode("sourcesExpandedGroup")
    m.sourcesExpandedLbl = m.top.findNode("sourcesExpandedLbl")
    m.primarySrcLbl = m.top.findNode("primarySrcLbl")
    m.sourcesPageHintLbl = m.top.findNode("sourcesPageHintLbl")
    m.sourcesCollapseBtn = m.top.findNode("sourcesCollapseBtn")
    m.sourcesCollapseIcon = m.top.findNode("sourcesCollapseIcon")
    m.sourcesCollapseLbl = m.top.findNode("sourcesCollapseLbl")
    m.sourcesEmptyLbl = m.top.findNode("sourcesEmptyLbl")

    m.srcCards = []
    for col = 0 to 3
        cs = col.ToStr()
        subRows = []
        for row = 0 to 3
            rs = row.ToStr()
            subRows.Push({
                grp: m.top.findNode("srcCard" + cs + "SubRow" + rs)
                bg: m.top.findNode("srcCard" + cs + "SubRow" + rs + "Bg")
                lbl: m.top.findNode("srcCard" + cs + "SubRow" + rs + "Lbl")
            })
        end for
        m.srcCards.Push({
            grp: m.top.findNode("srcCard" + cs)
            bg: m.top.findNode("srcCard" + cs + "Bg")
            dot: m.top.findNode("srcCard" + cs + "Dot")
            title: m.top.findNode("srcCard" + cs + "Title")
            badge: m.top.findNode("srcCard" + cs + "Badge")
            badgeLbl: m.top.findNode("srcCard" + cs + "BadgeLbl")
            meta: m.top.findNode("srcCard" + cs + "Meta")
            road: m.top.findNode("srcCard" + cs + "Road")
            hint: m.top.findNode("srcCard" + cs + "Hint")
            subGrp: m.top.findNode("srcCard" + cs + "Sub")
            subRows: subRows
            subCollapseBg: m.top.findNode("srcCard" + cs + "SubCollapseBg")
            subCollapseLbl: m.top.findNode("srcCard" + cs + "SubCollapseLbl")
        })
    end for

    m.episodesGroup = m.top.findNode("episodesGroup")
    m.epsExpandedHeader = m.top.findNode("epsExpandedHeader")
    m.epsTitleLbl = m.top.findNode("epsTitleLbl")
    m.epsCountLbl = m.top.findNode("epsCountLbl")
    m.filterAllBtn = m.top.findNode("filterAllBtn")
    m.filterAllLbl = m.top.findNode("filterAllLbl")
    m.filterExtrasBtn = m.top.findNode("filterExtrasBtn")
    m.filterExtrasLbl = m.top.findNode("filterExtrasLbl")
    m.epsCollapseBtn = m.top.findNode("epsCollapseBtn")
    m.epsCollapseLbl = m.top.findNode("epsCollapseLbl")

    m.epsCollapsedBar = m.top.findNode("epsCollapsedBar")
    m.epsCollapsedBg = m.top.findNode("epsCollapsedBg")
    m.epsCollapsedTitleLbl = m.top.findNode("epsCollapsedTitleLbl")
    m.epsCollapsedCountLbl = m.top.findNode("epsCollapsedCountLbl")
    m.epsCollapsedCurLbl = m.top.findNode("epsCollapsedCurLbl")
    m.epsCollapsedSyncLbl = m.top.findNode("epsCollapsedSyncLbl")
    m.epsExpandChip = m.top.findNode("epsExpandChip")
    m.epsExpandChipLbl = m.top.findNode("epsExpandChipLbl")

    m.epGrid = m.top.findNode("epGrid")
    m.epEmptyLbl = m.top.findNode("epEmptyLbl")
    m.legend = m.top.findNode("legend")

    m.focusZone = "actions"
    m.actionIdx = 0
    m.epHeaderBtnIdx = 0 ' 0: All, 1: Extras, 2: Collapse
    m.currentSubjectId = -1
    m.selectedEpIndex = 0
    m.lastEpGridSig = ""
    m.epFilter = "all"
    m.sourcesExpanded = false
    m.episodesExpanded = true
    m.downloadQueuedHere = false

    m.sourceGroups = []
    m.sourceWindowStart = 0
    m.focusedGroupIdx = 0
    m.selectedGroupIdx = 0
    m.selectedMatchIdx = 0
    m.expandedSubGroupIdx = -1
    m.subRowCursor = 0

    m.epGrid.observeField("itemSelected", "onEpSelected")
    m.epGrid.observeField("itemFocused", "onEpFocused")
    m.dlToastTimer.observeField("fire", "onHideDlToast")
end sub

sub FocusContent()
    m.focusZone = "actions"
    m.actionIdx = 0
    UpdateFocusVisuals()
    m.top.setFocus(true)
end sub

function LocStr(lang as String, enText as String, zhText as String) as String
    if lang = "zh-TW" or lang = "zh-CN" or lang = "ja" then return zhText
    return enText
end function

sub onDownloadToastChanged()
    msg = SafeStr(m.top.downloadStatusText, "")
    if msg = "" then return
    ShowDlToast(msg)
end sub

sub ShowDlToast(msg as String)
    m.dlToastLbl.text = msg
    m.dlToastBg.visible = true
    m.dlToastTimer.control = "stop"
    m.dlToastTimer.control = "start"
end sub

sub onHideDlToast()
    m.dlToastBg.visible = false
end sub

sub onDataChanged()
    lang = SafeStr(m.top.lang, "en")
    subObj = m.top.subject

    sid = -1
    if subObj <> invalid then sid = SafeInt(subObj.id, SafeInt(subObj.subjectId, -1))
    isNewSubject = (sid > 0 and sid <> m.currentSubjectId)
    if isNewSubject then
        m.currentSubjectId = sid
        m.selectedEpIndex = 0
        m.lastEpGridSig = ""
        m.epFilter = "all"
        m.sourcesExpanded = false
        m.episodesExpanded = true
        m.downloadQueuedHere = false
        m.btn2QueuedBadge.visible = false
        m.dlToastBg.visible = false
        m.sourceWindowStart = 0
        m.focusedGroupIdx = 0
        m.selectedGroupIdx = 0
        m.selectedMatchIdx = 0
        m.expandedSubGroupIdx = -1
        m.subRowCursor = 0
    end if

    m.topBackLbl.text = LocStr(lang, "Back to Explore · 返回首頁", "返回探索 · Back to Explore")
    pcLabel = SafeStr(m.top.pcName, "HCT TV PC")
    if pcLabel = "" then pcLabel = "HCT TV PC"
    if m.top.pcOnline then
        m.pcPillDot.blendColor = "0x34D399FF"
        m.pcPillLbl.text = "PC Online · " + pcLabel
        m.netPillLbl.text = "10GbE Connected"
        m.metaQualityLbl.text = "4K HDR · SR"
    else
        m.pcPillDot.blendColor = "0xFBBF24FF"
        m.pcPillLbl.text = LocStr(lang, "Standalone · 5 Sources", "離線直連 · 5 條片源")
        m.netPillLbl.text = "Wi-Fi LAN"
        m.metaQualityLbl.text = "1080p HD"
    end if

    if subObj <> invalid then
        m.titleLbl.text = SafeStr(subObj.title, "")
        poster = SafeStr(subObj.poster, "")
        if poster <> "" then
            m.posterImg.uri = poster
            m.backdropImg.uri = poster
        else
            m.posterImg.uri = "pkg:/images/poster_placeholder.png"
            m.backdropImg.uri = "pkg:/images/splash_fhd.png"
        end if
        sc = SafeStr(subObj.score, "")
        if sc <> "" and sc <> "0" and sc <> "0.0" then
            m.scoreLbl.text = sc
            m.scorePillBg.visible = true
        else
            m.scorePillBg.visible = false
        end if

        dt = SafeStr(subObj.date, "")
        if dt <> "" then
            m.metaDateLbl.text = dt
        else
            m.metaDateLbl.text = LocStr(lang, "Anime Series", "動畫番劇")
        end if

        if subObj.tags <> invalid and Type(subObj.tags) = "roArray" and subObj.tags.Count() > 0 then
            m.metaTagsLbl.text = subObj.tags.Join(" · ")
        else
            m.metaTagsLbl.text = ""
        end if
        m.summaryLbl.text = SafeStr(subObj.summary, "")
    end if

    BuildEpisodeGrid()

    hasCached = HasAnyCachedEpisode(sid)
    if hasCached then
        m.metaCacheLbl.text = LocStr(lang, "Cached on Disk", "本地磁碟快取")
        m.metaAudioLbl.text = "FLAC / AAC"
    else
        m.metaCacheLbl.text = LocStr(lang, "Online + 5 Standalone", "線上 + 5 條直連源")
        m.metaAudioLbl.text = "AAC / Stereo"
    end if

    srOn = m.top.srEnabled
    m.btns[0].lbl.text = LocStr(lang, "Play EP ", "播放第 ") + CurrentEpisodeSort().ToStr() + LocStr(lang, "", " 集")
    if srOn then
        m.btns[1].lbl.text = LocStr(lang, "Anime4K: ON", "Anime4K: 開啟")
    else
        m.btns[1].lbl.text = LocStr(lang, "Anime4K: OFF", "Anime4K: 關閉")
    end if
    m.btns[2].lbl.text = LocStr(lang, "Download · 下載至裝置", "下載至電腦 / 手機")
    m.btn2QueuedBadge.visible = m.downloadQueuedHere

    if m.top.inWatchlist then
        m.btns[3].icon.uri = "pkg:/images/icons/bookmark_added.png"
        m.btns[3].lbl.text = T(lang, "removeWatchlist")
    else
        m.btns[3].icon.uri = "pkg:/images/icons/bookmark_add.png"
        m.btns[3].lbl.text = T(lang, "addWatchlist")
    end if

    if isNewSubject then
        onSourcesUpdated()
    end if
    UpdateSectionLayout()
end sub

function HasAnyCachedEpisode(sid as Integer) as Boolean
    dls = m.top.lanDownloads
    if dls = invalid or Type(dls) <> "roArray" or sid <= 0 then return false
    for each dl in dls
        if dl <> invalid and SafeInt(dl.subjectId, -1) = sid then return true
    end for
    return false
end function

function IsEpisodeCached(sid as Integer, epNum as Integer) as Boolean
    dls = m.top.lanDownloads
    if dls = invalid or Type(dls) <> "roArray" or sid <= 0 then return false
    for each dl in dls
        if dl <> invalid and SafeInt(dl.subjectId, -1) = sid and SafeInt(dl.episodeNumber, -1) = epNum then
            return true
        end if
    end for
    return false
end function

function IsEpisodeWatched(epIdStr as String, epNum as Integer) as Boolean
    wList = m.top.watchedEpisodeIds
    if wList = invalid or Type(wList) <> "roArray" then return false
    for each wItem in wList
        ws = SafeStr(wItem, "")
        if ws <> "" and (ws = epIdStr or SafeInt(wItem, -1) = epNum) then return true
    end for
    return false
end function

sub BuildEpisodeGrid()
    subObj = m.top.subject
    sid = -1
    totalMainHint = 0
    if subObj <> invalid then
        sid = SafeInt(subObj.id, SafeInt(subObj.subjectId, -1))
        totalMainHint = SafeInt(subObj.eps, 0)
    end if

    eps = m.top.episodes
    rawList = []
    if eps <> invalid and Type(eps) = "roArray" and eps.Count() > 0 then
        for each ep in eps
            if ep <> invalid then
                epType = SafeInt(ep.type, 0)
                if m.epFilter = "extras" then
                    if epType <> 0 then rawList.Push(ep)
                else
                    rawList.Push(ep)
                end if
            end if
        end for
    else if subObj <> invalid and m.epFilter <> "extras" then
        cnt = SafeInt(subObj.eps, 12)
        if cnt <= 0 then cnt = 12
        for i = 1 to cnt
            rawList.Push({ id: i, sort: i, type: 0, title: "Episode " + i.ToStr() })
        end for
    end if

    mainCount = 0
    for each epItem in rawList
        if SafeInt(epItem.type, 0) = 0 then mainCount = mainCount + 1
    end for
    if totalMainHint <= 0 then totalMainHint = mainCount

    savedIdx = m.selectedEpIndex
    if m.focusZone = "episodes" and m.epGrid.itemFocused >= 0 then
        savedIdx = m.epGrid.itemFocused
    end if

    sigParts = [sid.ToStr(), m.epFilter, totalMainHint.ToStr(), rawList.Count().ToStr()]
    root = CreateObject("roSGNode", "ContentNode")
    for i = 0 to rawList.Count() - 1
        ep = rawList[i]
        epSortVal = SafeInt(ep.sort, i + 1)
        epType = SafeInt(ep.type, 0)
        epIdStr = SafeStr(ep.id, "0")
        isSpec = (epType <> 0)
        prefixStr = "EP"
        if isSpec then prefixStr = "SP"
        isFin = (not isSpec and totalMainHint >= 12 and epSortVal = totalMainHint)
        isDisk = (not isSpec and IsEpisodeCached(sid, epSortVal))
        isWatch = IsEpisodeWatched(epIdStr, epSortVal)
        epTitleStr = SafeStr(ep.title, prefixStr + " " + epSortVal.ToStr())

        diskFlag = "0"
        if isDisk then diskFlag = "1"
        watchFlag = "0"
        if isWatch then watchFlag = "1"
        sigParts.Push(epIdStr + ":" + epSortVal.ToStr() + ":" + epTitleStr + ":" + diskFlag + ":" + watchFlag)

        c = root.createChild("ContentNode")
        c.id = epIdStr
        c.title = epTitleStr
        c.addFields({
            epSort: epSortVal
            prefix: prefixStr
            isCached: isDisk
            isWatched: isWatch
            isFinale: isFin
            isSpecial: isSpec
            rawEp: ep
        })
    end for

    gridSig = sigParts.Join("|")
    if m.epGrid.content <> invalid and gridSig = m.lastEpGridSig then
        m.epEmptyLbl.visible = (m.epGrid.content.getChildCount() = 0)
        return
    end if
    m.lastEpGridSig = gridSig

    m.epGrid.content = root
    cnt = root.getChildCount()
    if cnt = 0 then
        m.selectedEpIndex = 0
        m.epEmptyLbl.visible = true
    else
        m.epEmptyLbl.visible = false
        if savedIdx >= cnt then savedIdx = cnt - 1
        if savedIdx < 0 then savedIdx = 0
        m.selectedEpIndex = savedIdx
        m.epGrid.jumpToItem = savedIdx
    end if
end sub

sub onSourcesUpdated()
    srcs = m.top.sources
    m.sourceGroups = []

    if srcs <> invalid and Type(srcs) = "roArray" and srcs.Count() > 0 then
        groupByKey = {}
        groupOrder = []
        for each s in srcs
            if s <> invalid then
                gKey = SafeStr(s.sourceId, SafeStr(s.sourceName, "source"))
                if gKey = "" then gKey = SafeStr(s.sourceName, "source")
                if not groupByKey.DoesExist(gKey) then
                    grp = {
                        sourceId: SafeStr(s.sourceId, gKey)
                        sourceName: SafeStr(s.sourceName, "Source")
                        sourceKind: SafeStr(s.sourceKind, "")
                        matches: []
                    }
                    groupByKey[gKey] = grp
                    groupOrder.Push(gKey)
                end if
                groupByKey[gKey].matches.Push(s)
            end if
        end for
        for each gk in groupOrder
            m.sourceGroups.Push(groupByKey[gk])
        end for
    end if

    grpCnt = m.sourceGroups.Count()
    if grpCnt = 0 then
        m.sourceWindowStart = 0
        m.focusedGroupIdx = 0
        m.selectedGroupIdx = 0
        m.selectedMatchIdx = 0
        m.expandedSubGroupIdx = -1
    else
        if m.selectedGroupIdx >= grpCnt then m.selectedGroupIdx = 0
        if m.focusedGroupIdx >= grpCnt then m.focusedGroupIdx = 0
        selMatches = m.sourceGroups[m.selectedGroupIdx].matches
        if m.selectedMatchIdx >= selMatches.Count() then m.selectedMatchIdx = 0
        if m.expandedSubGroupIdx >= grpCnt then m.expandedSubGroupIdx = -1
    end if

    RefreshCollapsedSourcePills()
    RefreshSourceCards()
    UpdateSectionLayout()
end sub

sub RefreshCollapsedSourcePills()
    lang = SafeStr(m.top.lang, "en")
    grpCnt = m.sourceGroups.Count()
    totalMatches = 0
    if m.top.sources <> invalid and Type(m.top.sources) = "roArray" then totalMatches = m.top.sources.Count()

    if m.top.sourcesSearching and totalMatches = 0 then
        m.sourcesCollapsedLbl.text = LocStr(lang, "Matched Sources · Searching...", "已配對片源 · 搜尋中...")
    else
        m.sourcesCollapsedLbl.text = LocStr(lang, "Matched Sources (", "已配對片源 (") + grpCnt.ToStr() + LocStr(lang, ") · ", ") · ") + totalMatches.ToStr() + LocStr(lang, " Lines", " 條路線")
    end if

    for i = 0 to 3
        pill = m.sumPills[i]
        if i < grpCnt then
            grp = m.sourceGroups[i]
            m0 = grp.matches[0]
            epTxt = ""
            if SafeInt(m0.epCount, 0) > 0 then epTxt = " · " + SafeStr(m0.epCount, "0") + " ep"
            if grp.matches.Count() > 1 then epTxt = " · " + grp.matches.Count().ToStr() + " results"
            pill.lbl.text = grp.sourceName + epTxt
            if i = m.selectedGroupIdx then
                pill.dot.blendColor = "0x34D399FF"
            else
                pill.dot.blendColor = "0x6C8CFFFF"
            end if
            pill.bg.visible = true
        else
            pill.bg.visible = false
        end if
    end for
end sub

sub RefreshSourceCards()
    lang = SafeStr(m.top.lang, "en")
    grpCnt = m.sourceGroups.Count()
    if grpCnt = 0 then
        m.sourcesEmptyLbl.visible = true
        if m.top.sourcesSearching then
            m.sourcesEmptyLbl.text = LocStr(lang, "Searching standalone & companion anime sources...", "正在搜尋獨立直連與電腦/手機端番劇片源...")
        else if m.top.pcOnline then
            m.sourcesEmptyLbl.text = LocStr(lang, "No exact alias hit yet — Play will auto-resolve top sources", "尚未精確命中別名 — 按播放將自動解析最佳片源")
        else
            m.sourcesEmptyLbl.text = LocStr(lang, "No direct match yet — Play will auto-resolve 5 standalone sources", "尚未找到完全相符條目 — 按播放將自動搜尋 5 條獨立片源")
        end if
        for col = 0 to 3
            m.srcCards[col].grp.visible = false
        end for
        m.sourcesPageHintLbl.text = ""
        m.primarySrcLbl.text = LocStr(lang, "Active: Auto Resolve", "預設：自動解析")
        return
    end if

    m.sourcesEmptyLbl.visible = false
    if m.focusedGroupIdx < m.sourceWindowStart then m.sourceWindowStart = m.focusedGroupIdx
    if m.focusedGroupIdx >= m.sourceWindowStart + 4 then m.sourceWindowStart = m.focusedGroupIdx - 3
    if m.sourceWindowStart < 0 then m.sourceWindowStart = 0

    if grpCnt > 4 then
        endIdx = m.sourceWindowStart + 4
        if endIdx > grpCnt then endIdx = grpCnt
        m.sourcesPageHintLbl.text = "◀ ▶ Sources " + (m.sourceWindowStart + 1).ToStr() + "–" + endIdx.ToStr() + " / " + grpCnt.ToStr()
    else
        m.sourcesPageHintLbl.text = grpCnt.ToStr() + LocStr(lang, " Sources Matched", " 個片源已配對")
    end if

    selSrc = SelectedSourceObj()
    if selSrc <> invalid then
        m.primarySrcLbl.text = LocStr(lang, "Active: ", "已選片源: ") + SafeStr(selSrc.sourceName, "Source") + " · " + SafeStr(selSrc.roadName, "Line")
    else
        m.primarySrcLbl.text = LocStr(lang, "Active: Auto Resolve", "預設：自動解析")
    end if

    for col = 0 to 3
        card = m.srcCards[col]
        gIdx = m.sourceWindowStart + col
        if gIdx >= grpCnt then
            card.grp.visible = false
        else
            grp = m.sourceGroups[gIdx]
            mCnt = grp.matches.Count()
            pickIdx = 0
            if gIdx = m.selectedGroupIdx and m.selectedMatchIdx < mCnt then pickIdx = m.selectedMatchIdx
            primaryMatch = grp.matches[pickIdx]

            isSelectedGrp = (gIdx = m.selectedGroupIdx)
            isFocusedCard = (m.focusZone = "sourcesCards" and gIdx = m.focusedGroupIdx)
            isSubOpen = (m.expandedSubGroupIdx = gIdx and mCnt > 1)

            card.grp.visible = true
            card.title.text = grp.sourceName
            if isSelectedGrp then
                card.dot.blendColor = "0x34D399FF"
                card.badge.uri = "pkg:/images/ui/pill_emerald.9.png"
                card.badgeLbl.color = "0x34D399FF"
                card.badgeLbl.text = "ACTIVE"
            else if mCnt > 1 then
                card.dot.blendColor = "0x6C8CFFFF"
                card.badge.uri = "pkg:/images/ui/pill_glass.9.png"
                card.badgeLbl.color = "0x6C8CFFFF"
                card.badgeLbl.text = mCnt.ToStr() + LocStr(lang, " MATCHES", " 個結果")
            else
                card.dot.blendColor = "0x94A3B8FF"
                card.badge.uri = "pkg:/images/ui/pill_glass.9.png"
                card.badgeLbl.color = "0xCBD5E1FF"
                card.badgeLbl.text = "STANDBY"
            end if

            kindTxt = SafeStr(grp.sourceKind, "Standalone")
            if kindTxt = "" then kindTxt = "Direct"
            epCntVal = SafeInt(primaryMatch.epCount, 0)
            card.meta.text = epCntVal.ToStr() + " eps · " + kindTxt
            card.road.text = SafeStr(primaryMatch.animeTitle, "") + " · " + SafeStr(primaryMatch.roadName, "Line")

            if isSubOpen then
                card.bg.height = 414
                card.hint.text = LocStr(lang, "Select specific title / line below:", "請選擇下方匹配條目：")
                card.subGrp.visible = true
                for rIdx = 0 to 3
                    srNode = card.subRows[rIdx]
                    if rIdx < mCnt then
                        mItem = grp.matches[rIdx]
                        srNode.grp.visible = true
                        rEp = SafeInt(mItem.epCount, 0)
                        srNode.lbl.text = SafeStr(mItem.animeTitle, grp.sourceName) + " · " + SafeStr(mItem.roadName, "Line") + " (" + rEp.ToStr() + ")"
                        if m.focusZone = "sourceSubList" and m.subRowCursor = rIdx then
                            srNode.bg.uri = "pkg:/images/ui/section_focus.9.png"
                            srNode.lbl.color = "0xFFFFFFFF"
                        else if isSelectedGrp and m.selectedMatchIdx = rIdx then
                            srNode.bg.uri = "pkg:/images/ui/pill_emerald.9.png"
                            srNode.lbl.color = "0x34D399FF"
                        else
                            srNode.bg.uri = "pkg:/images/ui/section_bg.9.png"
                            srNode.lbl.color = "0xCBD5E1FF"
                        end if
                    else
                        srNode.grp.visible = false
                    end if
                end for
                if m.focusZone = "sourceSubList" and m.subRowCursor = VisibleSubRowCount(gIdx) then
                    card.subCollapseBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
                    card.subCollapseLbl.color = "0x090B10FF"
                else
                    card.subCollapseBg.uri = "pkg:/images/ui/pill_surface.9.png"
                    card.subCollapseLbl.color = "0xCBD5E1FF"
                end if
            else
                card.bg.height = 148
                card.subGrp.visible = false
                if mCnt > 1 then
                    card.hint.text = LocStr(lang, "OK: Expand ", "OK: 展開 ") + mCnt.ToStr() + LocStr(lang, " matches", " 個條目")
                else
                    card.hint.text = LocStr(lang, "OK: Bind this source", "OK: 切換至此片源")
                end if
            end if

            if isFocusedCard then
                card.bg.uri = "pkg:/images/ui/section_focus.9.png"
            else
                card.bg.uri = "pkg:/images/ui/section_bg.9.png"
            end if
        end if
    end for
end sub

function VisibleSubRowCount(gIdx as Integer) as Integer
    if gIdx < 0 or gIdx >= m.sourceGroups.Count() then return 0
    cnt = m.sourceGroups[gIdx].matches.Count()
    if cnt > 4 then cnt = 4
    return cnt
end function

sub UpdateSectionLayout()
    lang = SafeStr(m.top.lang, "en")
    m.sourcesCollapsedGroup.visible = (not m.sourcesExpanded)
    m.sourcesExpandedGroup.visible = m.sourcesExpanded

    if m.sourcesExpanded then
        m.episodesExpanded = false
        m.episodesGroup.translation = [48, 895]
    else
        m.episodesExpanded = true
        m.episodesGroup.translation = [48, 393]
    end if

    m.epsExpandedHeader.visible = m.episodesExpanded
    m.epGrid.visible = m.episodesExpanded
    if not m.episodesExpanded then m.epEmptyLbl.visible = false
    m.epsCollapsedBar.visible = (not m.episodesExpanded)

    epCnt = 0
    if m.epGrid.content <> invalid then epCnt = m.epGrid.content.getChildCount()
    curEp = CurrentEpisodeSort()
    m.epsCountLbl.text = epCnt.ToStr() + " EPISODES · " + LocStr(lang, "EP ", "第 ") + curEp.ToStr()
    m.epsCollapsedCountLbl.text = epCnt.ToStr() + " EPISODES"
    m.epsCollapsedCurLbl.text = LocStr(lang, "Currently on EP ", "目前選中 EP ") + curEp.ToStr()
    if m.top.pcOnline then
        m.epsCollapsedSyncLbl.text = "PC LAN Ready"
    else
        m.epsCollapsedSyncLbl.text = "Standalone Ready"
    end if

    RefreshCollapsedSourcePills()
    RefreshSourceCards()
    UpdateFocusVisuals()
end sub

sub UpdateFocusVisuals()
    lang = SafeStr(m.top.lang, "en")
    ' Top Back button
    if m.focusZone = "topBack" then
        m.topBackBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.topBackIcon.blendColor = "0x090B10FF"
        m.topBackLbl.color = "0x090B10FF"
        m.topBackBtn.scale = [1.03, 1.03]
    else
        m.topBackBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.topBackIcon.blendColor = "0x6C8CFFFF"
        m.topBackLbl.color = "0xF8FAFCFF"
        m.topBackBtn.scale = [1.0, 1.0]
    end if

    ' 4 Action CTAs
    for i = 0 to 3
        b = m.btns[i]
        isFoc = (m.focusZone = "actions" and m.actionIdx = i)
        if isFoc then
            b.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            b.icon.blendColor = "0x090B10FF"
            b.lbl.color = "0x090B10FF"
            b.grp.scale = [1.03, 1.03]
            b.grp.opacity = 1.0
        else
            b.grp.scale = [1.0, 1.0]
            if i = 2 and m.downloadQueuedHere then
                b.bg.uri = "pkg:/images/ui/pill_emerald.9.png"
                b.icon.blendColor = "0x34D399FF"
                b.lbl.color = "0x34D399FF"
                b.grp.opacity = 1.0
            else if i = 1 and not m.top.pcOnline then
                b.bg.uri = "pkg:/images/ui/pill_surface.9.png"
                b.icon.blendColor = "0x6C8CFFFF"
                b.lbl.color = "0xCBD5E1FF"
                b.grp.opacity = 0.52
            else
                b.bg.uri = "pkg:/images/ui/pill_surface.9.png"
                if i = 0 or i = 1 then
                    b.icon.blendColor = "0x6C8CFFFF"
                else
                    b.icon.blendColor = "0xCBD5E1FF"
                end if
                b.lbl.color = "0xFFFFFFFF"
                b.grp.opacity = 1.0
            end if
        end if
    end for

    ' Sources headers
    if m.focusZone = "sourcesHeader" and not m.sourcesExpanded then
        m.sourcesHeaderBg.uri = "pkg:/images/ui/section_focus.9.png"
        m.sourcesExpandChip.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.sourcesExpandIcon.blendColor = "0x090B10FF"
        m.sourcesExpandChipLbl.color = "0x090B10FF"
    else
        m.sourcesHeaderBg.uri = "pkg:/images/ui/section_bg.9.png"
        m.sourcesExpandChip.uri = "pkg:/images/ui/pill_glass.9.png"
        m.sourcesExpandIcon.blendColor = "0x6C8CFFFF"
        m.sourcesExpandChipLbl.color = "0xCBD5E1FF"
    end if

    if m.focusZone = "sourcesHeader" and m.sourcesExpanded then
        m.sourcesCollapseBtn.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.sourcesCollapseIcon.blendColor = "0x090B10FF"
        m.sourcesCollapseLbl.color = "0x090B10FF"
    else
        m.sourcesCollapseBtn.uri = "pkg:/images/ui/pill_surface.9.png"
        m.sourcesCollapseIcon.blendColor = "0x6C8CFFFF"
        m.sourcesCollapseLbl.color = "0xE2E8F0FF"
    end if

    ' Episodes header buttons (20A) and collapsed bar (20B)
    if m.epFilter = "all" then
        m.filterAllBtn.uri = "pkg:/images/ui/pill_accent.9.png"
        m.filterAllLbl.color = "0xFFFFFFFF"
        m.filterExtrasBtn.uri = "pkg:/images/ui/pill_surface.9.png"
        m.filterExtrasLbl.color = "0xCBD5E1FF"
    else
        m.filterAllBtn.uri = "pkg:/images/ui/pill_surface.9.png"
        m.filterAllLbl.color = "0xCBD5E1FF"
        m.filterExtrasBtn.uri = "pkg:/images/ui/pill_accent.9.png"
        m.filterExtrasLbl.color = "0xFFFFFFFF"
    end if
    m.epsCollapseBtn.uri = "pkg:/images/ui/pill_surface.9.png"
    m.epsCollapseLbl.color = "0xE2E8F0FF"

    if m.focusZone = "episodesHeader" and m.episodesExpanded then
        if m.epHeaderBtnIdx = 0 then
            m.filterAllBtn.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.filterAllLbl.color = "0x090B10FF"
        else if m.epHeaderBtnIdx = 1 then
            m.filterExtrasBtn.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.filterExtrasLbl.color = "0x090B10FF"
        else
            m.epsCollapseBtn.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.epsCollapseLbl.color = "0x090B10FF"
        end if
    end if

    if m.focusZone = "episodesHeader" and not m.episodesExpanded then
        m.epsCollapsedBg.uri = "pkg:/images/ui/section_focus.9.png"
        m.epsExpandChip.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.epsExpandChipLbl.color = "0x090B10FF"
    else
        m.epsCollapsedBg.uri = "pkg:/images/ui/section_bg.9.png"
        m.epsExpandChip.uri = "pkg:/images/ui/pill_surface.9.png"
        m.epsExpandChipLbl.color = "0xE2E8F0FF"
    end if

    RefreshSourceCards()
    UpdateLegend(lang)
end sub

sub UpdateLegend(lang as String)
    if m.focusZone = "topBack" then
        m.legend.backText = LocStr(lang, "Return to Actions", "返回操作")
        m.legend.okText = LocStr(lang, "Back to Explore", "返回探索")
        m.legend.lrText = LocStr(lang, "Top Bar", "頂部欄")
        m.legend.udText = LocStr(lang, "Actions", "操作按鈕")
    else if m.focusZone = "actions" then
        m.legend.backText = LocStr(lang, "Back to Explore", "返回探索")
        m.legend.okText = LocStr(lang, "Select Action", "執行操作")
        m.legend.lrText = LocStr(lang, "Actions", "切換按鈕")
        m.legend.udText = LocStr(lang, "Sections", "切換區塊")
    else if m.focusZone = "sourcesHeader" or m.focusZone = "sourcesCards" then
        m.legend.backText = LocStr(lang, "Return to Actions", "返回操作")
        m.legend.okText = LocStr(lang, "Expand / Bind Source", "展開 / 切換片源")
        m.legend.lrText = LocStr(lang, "Sources", "切換片源")
        m.legend.udText = LocStr(lang, "Sections", "切換區塊")
    else if m.focusZone = "sourceSubList" then
        m.legend.backText = LocStr(lang, "Collapse Sub-list", "收起子列表")
        m.legend.okText = LocStr(lang, "Bind Source", "綁定此路線")
        m.legend.lrText = LocStr(lang, "Switch Source", "切換片源")
        m.legend.udText = LocStr(lang, "Matches", "選擇結果")
    else
        m.legend.backText = LocStr(lang, "Return to Actions", "返回操作")
        m.legend.okText = LocStr(lang, "Play Episode", "播放分集")
        m.legend.lrText = LocStr(lang, "Browse Episodes", "瀏覽分集")
        m.legend.udText = LocStr(lang, "Rows", "上下行")
    end if
end sub

function CurrentEpisodeSort() as Integer
    if m.epGrid.content <> invalid and m.selectedEpIndex >= 0 and m.selectedEpIndex < m.epGrid.content.getChildCount() then
        node = m.epGrid.content.getChild(m.selectedEpIndex)
        if node <> invalid and node.hasField("epSort") then return node.epSort
    end if
    return 1
end function

function CurrentEpisodeTitle() as String
    if m.epGrid.content <> invalid and m.selectedEpIndex >= 0 and m.selectedEpIndex < m.epGrid.content.getChildCount() then
        node = m.epGrid.content.getChild(m.selectedEpIndex)
        if node <> invalid then return node.title
    end if
    return "Episode 1"
end function

function SelectedSourceObj() as Dynamic
    if m.sourceGroups.Count() = 0 then return invalid
    gIdx = m.selectedGroupIdx
    if gIdx < 0 or gIdx >= m.sourceGroups.Count() then gIdx = 0
    grp = m.sourceGroups[gIdx]
    if grp = invalid or grp.matches.Count() = 0 then return invalid
    mIdx = m.selectedMatchIdx
    if mIdx < 0 or mIdx >= grp.matches.Count() then mIdx = 0
    return grp.matches[mIdx]
end function

function FindRawRefForEpisode(epSort as Integer) as String
    src = SelectedSourceObj()
    if src = invalid or src.episodes = invalid or Type(src.episodes) <> "roArray" then return ""
    for each ep in src.episodes
        if ep <> invalid and SafeInt(ep.episodeNumber, -1) = epSort then
            return SafeStr(ep.rawRef, "")
        end if
    end for
    if epSort >= 1 and epSort <= src.episodes.Count() then
        return SafeStr(src.episodes[epSort - 1].rawRef, "")
    end if
    return ""
end function

sub TriggerPlay(useSr as Boolean)
    if m.top.subject = invalid then return
    epNum = CurrentEpisodeSort()
    src = SelectedSourceObj()
    prefId = ""
    prefName = ""
    if src <> invalid then
        prefId = SafeStr(src.sourceId, "")
        prefName = SafeStr(src.sourceName, "")
    end if
    m.top.playRequested = {
        subject: m.top.subject
        episodeNumber: epNum
        episodeTitle: CurrentEpisodeTitle()
        episodes: m.top.episodes
        preferredSourceId: prefId
        preferredSourceName: prefName
        preferredRawRef: FindRawRefForEpisode(epNum)
        useSr: useSr
    }
end sub

sub onEpFocused()
    if m.epGrid.itemFocused >= 0 then
        m.selectedEpIndex = m.epGrid.itemFocused
        lang = SafeStr(m.top.lang, "en")
        curEp = CurrentEpisodeSort()
        m.btns[0].lbl.text = LocStr(lang, "Play EP ", "播放第 ") + curEp.ToStr() + LocStr(lang, "", " 集")
        epCnt = 0
        if m.epGrid.content <> invalid then epCnt = m.epGrid.content.getChildCount()
        m.epsCountLbl.text = epCnt.ToStr() + " EPISODES · " + LocStr(lang, "EP ", "第 ") + curEp.ToStr()
    end if
end sub

sub onEpSelected()
    m.selectedEpIndex = m.epGrid.itemSelected
    UpdateSectionLayout()
    TriggerPlay(false)
end sub

sub ToggleSourcesAccordion()
    m.sourcesExpanded = not m.sourcesExpanded
    if not m.sourcesExpanded then m.expandedSubGroupIdx = -1
    UpdateSectionLayout()
end sub

sub FocusEpGridOrHeader()
    if m.episodesExpanded and m.epGrid.content <> invalid and m.epGrid.content.getChildCount() > 0 then
        m.focusZone = "episodes"
        UpdateFocusVisuals()
        m.epGrid.setFocus(true)
    else
        m.focusZone = "episodesHeader"
        UpdateFocusVisuals()
        m.top.setFocus(true)
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.focusZone = "topBack" then
        if key = "down" then
            m.focusZone = "actions"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "OK" then
            m.top.backRequested = true
            return true
        else if key = "back" then
            m.focusZone = "actions"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" or key = "right" or key = "up" then
            return true
        end if

    else if m.focusZone = "actions" then
        if key = "up" then
            m.focusZone = "topBack"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "right" then
            if m.actionIdx < 3 then
                m.actionIdx = m.actionIdx + 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "left" then
            if m.actionIdx > 0 then
                m.actionIdx = m.actionIdx - 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "down" then
            m.focusZone = "sourcesHeader"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "OK" then
            if m.actionIdx = 0 then
                TriggerPlay(false)
            else if m.actionIdx = 1 then
                TriggerPlay(true)
            else if m.actionIdx = 2 then
                if m.top.subject <> invalid then
                    epNum = CurrentEpisodeSort()
                    m.downloadQueuedHere = true
                    m.btn2QueuedBadge.visible = true
                    m.top.downloadRequested = {
                        subject: m.top.subject
                        episodeNumber: epNum
                        episodeTitle: CurrentEpisodeTitle()
                    }
                    ShowDlToast(LocStr(SafeStr(m.top.lang, "en"), "Download task sent · EP ", "已傳送下載任務 · EP ") + epNum.ToStr())
                    UpdateFocusVisuals()
                end if
            else if m.actionIdx = 3 then
                if m.top.subject <> invalid then
                    m.top.watchlistToggled = m.top.subject
                end if
            end if
            return true
        else if key = "back" then
            m.top.backRequested = true
            return true
        end if

    else if m.focusZone = "sourcesHeader" then
        if key = "up" then
            m.focusZone = "actions"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "OK" then
            ToggleSourcesAccordion()
            return true
        else if key = "down" then
            if m.sourcesExpanded and m.sourceGroups.Count() > 0 then
                m.focusZone = "sourcesCards"
                UpdateFocusVisuals()
                m.top.setFocus(true)
            else
                m.focusZone = "episodesHeader"
                UpdateFocusVisuals()
                m.top.setFocus(true)
            end if
            return true
        else if key = "left" or key = "right" then
            return true
        else if key = "back" then
            m.focusZone = "actions"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        end if

    else if m.focusZone = "sourcesCards" then
        grpCnt = m.sourceGroups.Count()
        if key = "left" then
            if m.focusedGroupIdx > 0 then
                m.focusedGroupIdx = m.focusedGroupIdx - 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "right" then
            if m.focusedGroupIdx < grpCnt - 1 then
                m.focusedGroupIdx = m.focusedGroupIdx + 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "up" then
            m.focusZone = "sourcesHeader"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "down" then
            if m.expandedSubGroupIdx = m.focusedGroupIdx and VisibleSubRowCount(m.focusedGroupIdx) > 0 then
                m.focusZone = "sourceSubList"
                m.subRowCursor = 0
                UpdateFocusVisuals()
            else
                m.focusZone = "episodesHeader"
                UpdateFocusVisuals()
            end if
            return true
        else if key = "OK" then
            if m.focusedGroupIdx >= 0 and m.focusedGroupIdx < grpCnt then
                grp = m.sourceGroups[m.focusedGroupIdx]
                if grp.matches.Count() > 1 then
                    if m.expandedSubGroupIdx = m.focusedGroupIdx then
                        m.expandedSubGroupIdx = -1
                    else
                        m.expandedSubGroupIdx = m.focusedGroupIdx
                        m.focusZone = "sourceSubList"
                        m.subRowCursor = 0
                    end if
                else
                    m.selectedGroupIdx = m.focusedGroupIdx
                    m.selectedMatchIdx = 0
                    m.expandedSubGroupIdx = -1
                    ShowDlToast(LocStr(SafeStr(m.top.lang, "en"), "Bound source: ", "已綁定片源: ") + grp.sourceName)
                end if
                UpdateSectionLayout()
            end if
            return true
        else if key = "back" then
            if m.expandedSubGroupIdx >= 0 then
                m.expandedSubGroupIdx = -1
                UpdateFocusVisuals()
            else
                m.focusZone = "sourcesHeader"
                UpdateFocusVisuals()
            end if
            return true
        end if

    else if m.focusZone = "sourceSubList" then
        visRows = VisibleSubRowCount(m.expandedSubGroupIdx)
        if key = "up" then
            if m.subRowCursor > 0 then
                m.subRowCursor = m.subRowCursor - 1
                UpdateFocusVisuals()
            else
                m.focusZone = "sourcesCards"
                UpdateFocusVisuals()
            end if
            return true
        else if key = "down" then
            if m.subRowCursor < visRows then
                m.subRowCursor = m.subRowCursor + 1
                UpdateFocusVisuals()
            else
                m.focusZone = "episodesHeader"
                UpdateFocusVisuals()
            end if
            return true
        else if key = "left" then
            if m.focusedGroupIdx > 0 then
                m.focusedGroupIdx = m.focusedGroupIdx - 1
                m.expandedSubGroupIdx = -1
                m.focusZone = "sourcesCards"
                UpdateFocusVisuals()
            end if
            return true
        else if key = "right" then
            if m.focusedGroupIdx < m.sourceGroups.Count() - 1 then
                m.focusedGroupIdx = m.focusedGroupIdx + 1
                m.expandedSubGroupIdx = -1
                m.focusZone = "sourcesCards"
                UpdateFocusVisuals()
            end if
            return true
        else if key = "OK" then
            if m.subRowCursor >= visRows then
                m.expandedSubGroupIdx = -1
                m.focusZone = "sourcesCards"
                UpdateFocusVisuals()
            else if m.expandedSubGroupIdx >= 0 and m.expandedSubGroupIdx < m.sourceGroups.Count() then
                m.selectedGroupIdx = m.expandedSubGroupIdx
                m.selectedMatchIdx = m.subRowCursor
                m.expandedSubGroupIdx = -1
                m.focusZone = "sourcesCards"
                selS = SelectedSourceObj()
                if selS <> invalid then
                    ShowDlToast(LocStr(SafeStr(m.top.lang, "en"), "Bound: ", "已選擇: ") + SafeStr(selS.sourceName, "") + " · " + SafeStr(selS.roadName, ""))
                end if
                UpdateSectionLayout()
            end if
            return true
        else if key = "back" then
            m.expandedSubGroupIdx = -1
            m.focusZone = "sourcesCards"
            UpdateFocusVisuals()
            return true
        end if

    else if m.focusZone = "episodesHeader" then
        if key = "up" then
            if m.sourcesExpanded and m.sourceGroups.Count() > 0 then
                m.focusZone = "sourcesCards"
            else
                m.focusZone = "sourcesHeader"
            end if
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            if m.episodesExpanded and m.epHeaderBtnIdx > 0 then
                m.epHeaderBtnIdx = m.epHeaderBtnIdx - 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "right" then
            if m.episodesExpanded and m.epHeaderBtnIdx < 2 then
                m.epHeaderBtnIdx = m.epHeaderBtnIdx + 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "OK" then
            if not m.episodesExpanded then
                m.sourcesExpanded = false
                m.expandedSubGroupIdx = -1
                UpdateSectionLayout()
            else if m.epHeaderBtnIdx = 0 then
                m.epFilter = "all"
                BuildEpisodeGrid()
                UpdateSectionLayout()
            else if m.epHeaderBtnIdx = 1 then
                m.epFilter = "extras"
                BuildEpisodeGrid()
                UpdateSectionLayout()
            else
                m.sourcesExpanded = true
                UpdateSectionLayout()
            end if
            return true
        else if key = "down" then
            if m.episodesExpanded and m.epGrid.content <> invalid and m.epGrid.content.getChildCount() > 0 then
                m.focusZone = "episodes"
                UpdateFocusVisuals()
                m.epGrid.setFocus(true)
            end if
            return true
        else if key = "back" then
            m.focusZone = "actions"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        end if

    else if m.focusZone = "episodes" then
        if key = "up" and m.epGrid.itemFocused < 8 then
            m.focusZone = "episodesHeader"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" and (m.epGrid.itemFocused <= 0 or (m.epGrid.itemFocused mod 8) = 0) then
            return true
        else if key = "back" then
            m.focusZone = "actions"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        end if
    end if

    return false
end function
