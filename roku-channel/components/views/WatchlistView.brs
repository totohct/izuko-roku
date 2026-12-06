sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.countLbl = m.top.findNode("countLbl")
    m.tabs = m.top.findNode("tabs")
    m.row1Lbl = m.top.findNode("row1Lbl")
    m.clearBtn = m.top.findNode("clearBtn")
    m.clearBtnBg = m.top.findNode("clearBtnBg")
    m.clearBtnLbl = m.top.findNode("clearBtnLbl")
    m.resumeRow = m.top.findNode("resumeRow")
    m.resumeEmptyCard = m.top.findNode("resumeEmptyCard")
    m.resumeEmptyLbl = m.top.findNode("resumeEmptyLbl")

    m.row2Lbl = m.top.findNode("row2Lbl")
    m.seasonBtn = m.top.findNode("seasonBtn")
    m.seasonBtnBg = m.top.findNode("seasonBtnBg")
    m.seasonBtnIcon = m.top.findNode("seasonBtnIcon")
    m.seasonBtnLbl = m.top.findNode("seasonBtnLbl")
    m.grid = m.top.findNode("grid")
    m.pinnedEmptyCard = m.top.findNode("pinnedEmptyCard")
    m.pinnedEmptyLbl = m.top.findNode("pinnedEmptyLbl")

    m.legendWrap = m.top.findNode("legendWrap")
    m.dlgHost = m.top.findNode("dlgHost")
    m.clearDlg = m.top.findNode("clearDlg")

    ApplyRowListCjkFont(m.tabs, 18)
    ApplyRowListCjkFont(m.resumeRow, 20)

    m.activeTab = 0
    m.focusArea = "grid"
    m.filterRecentOnly = false
    m.rebuildingTabs = false

    m.tabs.observeField("rowItemFocused", "onTabFocused")
    m.tabs.observeField("rowItemSelected", "onTabSelected")
    m.resumeRow.observeField("rowItemSelected", "onResumeSelected")
    m.grid.observeField("itemSelected", "onGridItemSelected")
    m.clearDlg.observeField("selectedIndex", "onClearDlgSelected")
    m.clearDlg.observeField("dismissed", "onClearDlgDismissed")

    onLayoutPropsChanged()
    onDataChanged()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
    m.dlgHost.translation = [-off, 0]
end sub

sub FocusContent()
    if m.grid.visible then
        m.focusArea = "grid"
        UpdateHeaderButtonStyles()
        m.grid.setFocus(true)
    else if m.resumeRow.visible then
        m.focusArea = "resumeRow"
        UpdateHeaderButtonStyles()
        m.resumeRow.setFocus(true)
    else
        m.focusArea = "tabs"
        UpdateHeaderButtonStyles()
        m.tabs.setFocus(true)
    end if
end sub

function CollectBuckets() as Object
    loc = m.top.localList
    if loc = invalid or Type(loc) <> "roArray" then loc = []
    bgm = m.top.bgmList
    if bgm = invalid or Type(bgm) <> "roArray" then bgm = []
    planArr = m.top.planList
    if planArr = invalid or Type(planArr) <> "roArray" then planArr = []
    compArr = m.top.completedList
    if compArr = invalid or Type(compArr) <> "roArray" then compArr = []
    hist = m.top.historyList
    if hist = invalid or Type(hist) <> "roArray" then hist = []

    watching = []
    seenWatch = {}
    plan = []
    completed = []

    for each it in loc
        if it <> invalid then
            sid = SafeStr(it.id, SafeStr(it.subjectId, "0"))
            st = LCase(SafeStr(it.status, ""))
            ctype = SafeInt(it.collectionType, 0)
            if st = "plan" or ctype = 1 then
                plan.Push(it)
            else if st = "completed" or ctype = 2 then
                completed.Push(it)
            else
                watching.Push(it)
                if sid <> "0" then seenWatch[sid] = true
            end if
        end if
    end for

    for each it in bgm
        if it <> invalid then
            sid = SafeStr(it.id, SafeStr(it.subjectId, "0"))
            if sid = "0" or not seenWatch.DoesExist(sid) then
                watching.Push(it)
                if sid <> "0" then seenWatch[sid] = true
            end if
        end if
    end for

    for each it in planArr
        if it <> invalid then plan.Push(it)
    end for
    for each it in compArr
        if it <> invalid then completed.Push(it)
    end for

    return {
        watching: watching
        plan: plan
        completed: completed
        history: hist
    }
end function

sub onDataChanged()
    lang = m.top.lang
    if lang = "zh-TW" or lang = "zh-CN" then
        m.headerLbl.text = "收藏與觀看紀錄 · Watchlist"
        m.row1Lbl.text = "繼續觀看 · Continue Watching"
        m.row2Lbl.text = "我的追番清單 · Pinned Series"
        m.resumeEmptyLbl.text = "尚無最近觀看紀錄 · 請從探索頁面開始播放"
        m.pinnedEmptyLbl.text = "此分類目前沒有動畫"
    else
        m.headerLbl.text = "My Watchlist & History · 收藏與紀錄"
        m.row1Lbl.text = "Continue Watching · 繼續觀看"
        m.row2Lbl.text = "Pinned Series · 我的追番清單"
        m.resumeEmptyLbl.text = "No recent watch history · Start watching from Explore"
        m.pinnedEmptyLbl.text = "No anime in this bucket yet"
    end if

    buckets = CollectBuckets()
    totalUnique = buckets.watching.Count() + buckets.plan.Count() + buckets.completed.Count()
    m.countLbl.text = totalUnique.ToStr() + " TITLES · SYNCED"

    RebuildTabs(buckets)
    PopulateResumeRow(buckets.history)
    PopulatePinnedGrid(buckets)
    UpdateHeaderButtonStyles()
end sub

sub RebuildTabs(buckets as Object)
    tabDefs = [
        { title: "Watching (" + buckets.watching.Count().ToStr() + ")", icon: "pkg:/images/icons/play_circle.png" },
        { title: "Plan (" + buckets.plan.Count().ToStr() + ")", icon: "pkg:/images/icons/bookmark.png" },
        { title: "Completed (" + buckets.completed.Count().ToStr() + ")", icon: "pkg:/images/icons/check_circle.png" },
        { title: "History (" + buckets.history.Count().ToStr() + ")", icon: "pkg:/images/icons/history.png" }
    ]
    if m.activeTab < 0 or m.activeTab >= tabDefs.Count() then m.activeTab = 0
    m.rebuildingTabs = true
    tabRoot = CreateObject("roSGNode", "ContentNode")
    row = tabRoot.createChild("ContentNode")
    for i = 0 to tabDefs.Count() - 1
        n = row.createChild("ContentNode")
        n.title = tabDefs[i].title
        n.addFields({ active: (i = m.activeTab), iconUri: tabDefs[i].icon })
    end for
    m.tabs.content = tabRoot
    m.tabs.jumpToRowItem = [0, m.activeTab]
    m.rebuildingTabs = false
end sub

sub UpdateTabActiveStates()
    if m.tabs.content = invalid or m.tabs.content.getChildCount() = 0 then return
    row = m.tabs.content.getChild(0)
    if row = invalid then return
    for i = 0 to row.getChildCount() - 1
        n = row.getChild(i)
        if n <> invalid then
            n.active = (i = m.activeTab)
        end if
    end for
end sub

sub PopulateResumeRow(hist as Object)
    root = CreateObject("roSGNode", "ContentNode")
    row = root.createChild("ContentNode")
    if hist <> invalid then
        for each it in hist
            if it <> invalid then
                c = row.createChild("ContentNode")
                c.title = SafeStr(it.title, SafeStr(it.animeTitle, "Unknown"))
                c.HDPosterUrl = SafeStr(it.poster, SafeStr(it.thumbUrl, ""))
                epStr = SafeStr(it.episodeNumber, "1")
                epTitle = SafeStr(it.episodeTitle, "")
                posSec = SafeInt(it.positionSec, 0)
                durSec = SafeInt(it.durationSec, 0)
                metaStr = "EP " + epStr
                if durSec > 0 and posSec >= 0 then
                    remSec = durSec - posSec
                    if remSec < 0 then remSec = 0
                    metaStr = metaStr + " · " + FormatSecondsMMSS(remSec) + " left"
                else if epTitle <> "" then
                    metaStr = metaStr + " · " + epTitle
                end if
                c.addFields({
                    score: SafeStr(it.score, "")
                    metaText: metaStr
                    qualityText: SafeStr(it.qualityText, "")
                    positionSec: posSec
                    durationSec: durSec
                    showResume: true
                    rawItem: it
                })
            end if
        end for
    end if
    m.resumeRow.content = root
    hasResume = (row.getChildCount() > 0)
    m.resumeRow.visible = hasResume
    m.resumeEmptyCard.visible = not hasResume
end sub

sub PopulatePinnedGrid(buckets as Object)
    src = buckets.watching
    bTone = "accent"
    if m.activeTab = 1 then
        src = buckets.plan
        bTone = "glass"
    else if m.activeTab = 2 then
        src = buckets.completed
        bTone = "emerald"
    else if m.activeTab = 3 then
        src = buckets.history
        bTone = "accent"
    end if

    filtered = []
    if src <> invalid then
        for each it in src
            if it <> invalid then
                if m.filterRecentOnly then
                    yr = SafeInt(Left(SafeStr(it.date, "0"), 4), 0)
                    if yr = 0 or yr >= 2023 then filtered.Push(it)
                else
                    filtered.Push(it)
                end if
            end if
        end for
    end if

    root = CreateObject("roSGNode", "ContentNode")
    for each it in filtered
        c = root.createChild("ContentNode")
        c.id = SafeStr(it.id, SafeStr(it.subjectId, "0"))
        c.title = SafeStr(it.title, SafeStr(it.animeTitle, "Unknown"))
        c.HDPosterUrl = SafeStr(it.poster, "")
        epCnt = SafeInt(it.eps, SafeInt(it.episodeNumber, 0))
        bTxt = ""
        if epCnt > 0 then bTxt = epCnt.ToStr() + " Ep"
        subStr = SafeStr(it.date, "")
        if subStr = "" then subStr = SafeStr(it.originalTitle, "")
        c.addFields({
            score: SafeStr(it.score, "")
            badgeText: bTxt
            badgeTone: bTone
            subtitle: subStr
            rawItem: it
        })
    end for
    m.grid.content = root
    hasGrid = (root.getChildCount() > 0)
    m.grid.visible = hasGrid
    m.pinnedEmptyCard.visible = not hasGrid
end sub

sub UpdateHeaderButtonStyles()
    if m.filterRecentOnly then
        m.seasonBtnLbl.text = "Filter: 2023+ Only"
    else
        m.seasonBtnLbl.text = "Filter: All Seasons"
    end if

    if m.focusArea = "row1Header" then
        m.clearBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.clearBtnLbl.color = "0x090B10FF"
        m.clearBtn.scale = [1.04, 1.04]
    else
        m.clearBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.clearBtnLbl.color = "0xCBD5E1FF"
        m.clearBtn.scale = [1.0, 1.0]
    end if

    if m.focusArea = "row2Header" then
        m.seasonBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.seasonBtnIcon.blendColor = "0x090B10FF"
        m.seasonBtnLbl.color = "0x090B10FF"
        m.seasonBtn.scale = [1.04, 1.04]
    else
        m.seasonBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.seasonBtnIcon.blendColor = "0x6C8CFFFF"
        m.seasonBtnLbl.color = "0xCBD5E1FF"
        m.seasonBtn.scale = [1.0, 1.0]
    end if
end sub

sub onTabFocused()
    if m.rebuildingTabs then return
    idx = m.tabs.rowItemFocused
    if idx <> invalid and idx.Count() >= 2 and idx[1] <> m.activeTab then
        m.activeTab = idx[1]
        m.top.tabChanged = m.activeTab
        UpdateTabActiveStates()
        PopulatePinnedGrid(CollectBuckets())
    end if
end sub

sub onTabSelected()
    idx = m.tabs.rowItemSelected
    if idx <> invalid and idx.Count() >= 2 then
        m.activeTab = idx[1]
        m.top.tabChanged = m.activeTab
        buckets = CollectBuckets()
        RebuildTabs(buckets)
        PopulatePinnedGrid(buckets)
        if m.grid.visible then
            m.focusArea = "grid"
            UpdateHeaderButtonStyles()
            m.grid.setFocus(true)
        else if m.resumeRow.visible then
            m.focusArea = "resumeRow"
            UpdateHeaderButtonStyles()
            m.resumeRow.setFocus(true)
        end if
    end if
end sub

sub onResumeSelected()
    idx = m.resumeRow.rowItemSelected
    if idx = invalid or idx.Count() < 2 then return
    row = m.resumeRow.content.getChild(idx[0])
    if row = invalid then return
    node = row.getChild(idx[1])
    if node <> invalid and node.hasField("rawItem") and node.rawItem <> invalid then
        raw = node.rawItem
        if m.top.directResume then
            m.top.resumeItem = raw
        else
            m.top.selectedItem = raw
        end if
    end if
end sub

sub onGridItemSelected()
    node = m.grid.content.getChild(m.grid.itemSelected)
    if node <> invalid and node.hasField("rawItem") and node.rawItem <> invalid then
        m.top.selectedItem = node.rawItem
    end if
end sub

sub OpenClearHistoryDialog()
    m.clearDlg.tone = "danger"
    m.clearDlg.badgeText = "CONFIRM"
    m.clearDlg.title = "Clear Watch History"
    m.clearDlg.subtitle = "清除所有觀看紀錄"
    m.clearDlg.targetLabel = "WATCH HISTORY"
    m.clearDlg.targetTitle = "Continue Watching Row"
    m.clearDlg.targetSubtitle = "Removes local resume progress entries from this projector"
    m.clearDlg.message = "Clear all local watch history entries? Your pinned Watchlist series will be kept."
    m.clearDlg.buttons = ["Clear History", "Cancel"]
    m.clearDlg.defaultIndex = 1
    m.clearDlg.visible = true
end sub

sub onClearDlgSelected()
    idx = m.clearDlg.selectedIndex
    m.clearDlg.visible = false
    if idx = 0 then
        RegWriteJson("historyJson", [])
        m.top.historyList = []
        m.top.clearHistoryRequested = true
        onDataChanged()
    end if
    m.focusArea = "row1Header"
    UpdateHeaderButtonStyles()
    m.top.setFocus(true)
end sub

sub onClearDlgDismissed()
    m.clearDlg.visible = false
    m.focusArea = "row1Header"
    UpdateHeaderButtonStyles()
    m.top.setFocus(true)
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.clearDlg.visible then return true

    if m.focusArea = "grid" then
        if key = "up" and m.grid.itemFocused < 5 then
            m.focusArea = "row2Header"
            UpdateHeaderButtonStyles()
            m.top.setFocus(true)
            return true
        else if key = "left" and (m.grid.itemFocused <= 0 or (m.grid.itemFocused mod 5) = 0) then
            return false
        else if key = "back" then
            m.focusArea = "tabs"
            UpdateHeaderButtonStyles()
            m.tabs.setFocus(true)
            return true
        end if
    else if m.focusArea = "row2Header" then
        if key = "down" and m.grid.visible then
            m.focusArea = "grid"
            UpdateHeaderButtonStyles()
            m.grid.setFocus(true)
            return true
        else if key = "up" then
            if m.resumeRow.visible then
                m.focusArea = "resumeRow"
                UpdateHeaderButtonStyles()
                m.resumeRow.setFocus(true)
            else
                m.focusArea = "row1Header"
                UpdateHeaderButtonStyles()
                m.top.setFocus(true)
            end if
            return true
        else if key = "left" then
            return false
        else if key = "back" then
            m.focusArea = "tabs"
            UpdateHeaderButtonStyles()
            m.tabs.setFocus(true)
            return true
        else if key = "OK" then
            m.filterRecentOnly = not m.filterRecentOnly
            onDataChanged()
            return true
        end if
    else if m.focusArea = "resumeRow" then
        if key = "down" then
            m.focusArea = "row2Header"
            UpdateHeaderButtonStyles()
            m.top.setFocus(true)
            return true
        else if key = "up" then
            m.focusArea = "row1Header"
            UpdateHeaderButtonStyles()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            idx = m.resumeRow.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then return false
        else if key = "back" then
            m.focusArea = "tabs"
            UpdateHeaderButtonStyles()
            m.tabs.setFocus(true)
            return true
        end if
    else if m.focusArea = "row1Header" then
        if key = "down" then
            if m.resumeRow.visible then
                m.focusArea = "resumeRow"
                UpdateHeaderButtonStyles()
                m.resumeRow.setFocus(true)
            else
                m.focusArea = "row2Header"
                UpdateHeaderButtonStyles()
                m.top.setFocus(true)
            end if
            return true
        else if key = "up" or key = "back" then
            m.focusArea = "tabs"
            UpdateHeaderButtonStyles()
            m.tabs.setFocus(true)
            return true
        else if key = "left" then
            return false
        else if key = "OK" then
            OpenClearHistoryDialog()
            return true
        end if
    else if m.focusArea = "tabs" then
        if key = "down" then
            if m.resumeRow.visible then
                m.focusArea = "resumeRow"
                UpdateHeaderButtonStyles()
                m.resumeRow.setFocus(true)
            else
                m.focusArea = "row1Header"
                UpdateHeaderButtonStyles()
                m.top.setFocus(true)
            end if
            return true
        else if key = "left" then
            idx = m.tabs.rowItemFocused
            if idx = invalid or idx.Count() < 2 or idx[1] <= 0 then return false
        else if key = "back" then
            return false
        end if
    end if
    return false
end function
