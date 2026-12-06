sub init()
    m.cfg = LoadConfig()
    m.pcOnline = false
    m.pcSuperRes = false
    m.phoneOnline = false
    m.pcName = "HCT TV PC"
    m.pcEncoder = ""
    m.pcLatencyMs = -1

    m.bootActive = true
    m.inCategoryGrid = false
    m.inSourceSync = false
    m.inDetails = false
    m.inPlayer = false
    m.activeTabIdx = 0
    m.railCursorIdx = 0
    m.focusOnRail = false
    m.lastRailBackSec = 0
    m.pendingPlayCtx = invalid
    m.pendingSrBaseStream = invalid
    m.activeSession = invalid
    m.lastPlayerPosSec = 0
    m.healthSpan = CreateObject("roTimespan")

    m.railGroup = m.top.findNode("railGroup")
    m.contentArea = m.top.findNode("contentArea")
    m.pcDot = m.top.findNode("pcDot")
    m.pcStatusTitleLbl = m.top.findNode("pcStatusTitleLbl")
    m.pcStatusSubLbl = m.top.findNode("pcStatusSubLbl")
    m.telemIcon = m.top.findNode("telemIcon")
    m.telemLbl = m.top.findNode("telemLbl")
    m.netLbl = m.top.findNode("netLbl")

    m.navItems = []
    for i = 0 to 5
        s = i.ToStr()
        m.navItems.Push({
            grp: m.top.findNode("navItem" + s)
            bg: m.top.findNode("navBg" + s)
            icon: m.top.findNode("navIcon" + s)
            lbl: m.top.findNode("navLbl" + s)
        })
    end for

    m.toastBg = m.top.findNode("toastBg")
    m.toastLbl = m.top.findNode("toastLbl")
    m.toastTimer = m.top.findNode("toastTimer")
    m.exitToastBg = m.top.findNode("exitToastBg")
    m.exitToastLbl = m.top.findNode("exitToastLbl")
    m.exitToastTimer = m.top.findNode("exitToastTimer")
    m.healthTimer = m.top.findNode("healthTimer")

    m.bootSplashView = m.top.findNode("bootSplashView")
    m.exploreView = m.top.findNode("exploreView")
    m.categoryGridView = m.top.findNode("categoryGridView")
    m.scheduleView = m.top.findNode("scheduleView")
    m.searchView = m.top.findNode("searchView")
    m.watchlistView = m.top.findNode("watchlistView")
    m.downloadsView = m.top.findNode("downloadsView")
    m.settingsView = m.top.findNode("settingsView")
    m.sourceSyncView = m.top.findNode("sourceSyncView")
    m.detailsView = m.top.findNode("detailsView")
    m.playerView = m.top.findNode("playerView")

    m.pairingModal = m.top.findNode("pairingModal")
    m.pairingIpKb = m.top.findNode("pairingIpKb")
    m.phoneOfflineDlg = m.top.findNode("phoneOfflineDlg")
    m.modalLegend = m.top.findNode("modalLegend")

    m.views = [m.exploreView, m.scheduleView, m.searchView, m.watchlistView, m.downloadsView, m.settingsView]

    ' Boot Splash
    m.bootSplashView.observeField("dismissed", "onBootDismissed")
    m.bootSplashView.observeField("pairingRequested", "onBootPairingRequested")

    ' Explore
    m.exploreView.observeField("selectedItem", "onAnimeSelected")
    m.exploreView.observeField("playHeroRequested", "onPlayHeroRequested")
    m.exploreView.observeField("viewAllRequested", "onViewAllRequested")
    m.exploreView.observeField("scheduleRequested", "onScheduleRequested")
    m.exploreView.observeField("heroAnime4kToggled", "onHeroAnime4kToggled")
    m.exploreView.observeField("heroWatchlistToggled", "onHeroWatchlistToggled")

    ' Category Grid & Schedule & Search & Watchlist & Downloads
    m.categoryGridView.observeField("selectedItem", "onAnimeSelected")
    m.categoryGridView.observeField("backRequested", "onCategoryBack")
    m.scheduleView.observeField("selectedItem", "onAnimeSelected")
    m.scheduleView.observeField("viewAllRequested", "onViewAllRequested")
    m.searchView.observeField("selectedItem", "onAnimeSelected")
    m.searchView.observeField("searchQuery", "onSearchSubmitted")
    m.watchlistView.observeField("selectedItem", "onAnimeSelected")
    m.watchlistView.observeField("resumeItem", "onResumeRequested")
    m.watchlistView.observeField("clearHistoryRequested", "onClearHistoryRequested")
    m.downloadsView.observeField("playDownload", "onDownloadSelected")
    m.downloadsView.observeField("exploreRequested", "onDownloadsExploreRequested")
    m.downloadsView.observeField("rescanRequested", "onDownloadsRescanRequested")
    m.downloadsView.observeField("pauseRequested", "onDownloadControlToast")
    m.downloadsView.observeField("cancelRequested", "onDownloadControlToast")

    ' Settings & Source Sync (note: SettingsView opens its own pairingDlg)
    m.settingsView.observeField("configUpdated", "onConfigUpdated")
    m.settingsView.observeField("refreshSourcesRequested", "onRefreshSources")
    m.settingsView.observeField("openSourceSyncRequested", "onOpenSourceSync")
    m.settingsView.observeField("wolRequested", "onWolRequested")
    m.settingsView.observeField("resetDefaultsRequested", "onResetDefaultsRequested")
    m.sourceSyncView.observeField("syncRequested", "onRefreshSources")
    m.sourceSyncView.observeField("backRequested", "onSourceSyncBack")

    ' Details & Player
    m.detailsView.observeField("playRequested", "onPlayRequested")
    m.detailsView.observeField("downloadRequested", "onDownloadRequested")
    m.detailsView.observeField("watchlistToggled", "onWatchlistToggled")
    m.detailsView.observeField("backRequested", "ExitDetailsView")

    m.playerView.observeField("exitRequested", "onPlayerExit")
    m.playerView.observeField("switchEpisode", "onPlayerSwitchEpisode")
    m.playerView.observeField("toggleSrRequested", "onPlayerToggleSr")
    m.playerView.observeField("progressReport", "onPlayerProgressReport")
    m.playerView.observeField("srSettingsChanged", "onPlayerSrSettingsChanged")

    ' Root Modals & Timers
    m.pairingModal.observeField("actionSelected", "onPairingModalAction")
    m.pairingModal.observeField("dismissed", "onPairingModalDismissed")
    m.pairingIpKb.observeField("submitted", "onPairingIpSubmitted")
    m.pairingIpKb.observeField("cancelled", "onPairingIpCancelled")
    m.phoneOfflineDlg.observeField("selectedIndex", "onPhoneOfflineChoice")
    m.phoneOfflineDlg.observeField("dismissed", "onPhoneOfflineDismissed")
    m.toastTimer.observeField("fire", "onHideToast")
    m.exitToastTimer.observeField("fire", "onHideExitToast")
    m.healthTimer.observeField("fire", "CheckCompanionHealth")

    m.exploreView.srEnabled = (m.cfg.srMode <> "off")
    m.downloadsView.pendingQueue = RegReadJson("pendingDownloadsJson", [])

    ApplyLanguage(m.cfg.lang)
    UpdateRailVisuals()
    LoadInitialData()

    ' Start BootSplashView (15) and probe LAN peers
    m.bootSplashView.lang = m.cfg.lang
    m.bootSplashView.cjkFontReady = true
    m.bootSplashView.pcStatus = "probing"
    m.bootSplashView.phoneStatus = "probing"
    m.bootSplashView.catalogProgress = 20
    m.bootSplashView.progress = 25
    m.bootSplashView.callFunc("FocusContent")

    if m.cfg.pcUrl = "" then
        DiscoverPcCompanion()
    else
        CheckCompanionHealth()
    end if
    m.healthTimer.control = "start"
end sub

function GetExitToastText(lang as String) as String
    if lang = "zh-TW" or lang = "zh-CN" then
        return "再按一次返回鍵離開 HCT TV"
    else if lang = "ja" then
        return "もう一度戻るを押すと HCT TV を終了します"
    end if
    return "Press Back again to exit HCT TV"
end function

sub DiscoverPcCompanion()
    m.healthSpan.Mark()
    m.discTask = CreateObject("roSGNode", "CompanionTask")
    m.discTask.action = "discoverPc"
    m.discTask.observeField("result", "onPcDiscovered")
    m.discTask.control = "run"
end sub

sub onPcDiscovered()
    if m.discTask = invalid or m.discTask.result = invalid then return
    r = m.discTask.result
    rtt = m.healthSpan.TotalMilliseconds()
    if rtt > 0 then m.pcLatencyMs = rtt

    changed = false
    if SafeStr(r.pcUrl, "") <> "" and m.cfg.pcUrl <> r.pcUrl then
        m.cfg.pcUrl = r.pcUrl
        changed = true
    end if
    if SafeStr(r.phoneUrl, "") <> "" and m.cfg.phoneUrl <> r.phoneUrl then
        m.cfg.phoneUrl = r.phoneUrl
        changed = true
    end if

    if changed then
        SaveConfig(m.cfg)
        m.settingsView.callFunc("refreshItems")
        CheckCompanionHealth()
        if not m.bootActive then
            ShowToast("Connected PC Companion (" + m.cfg.pcUrl + ")")
        end if
    else if m.bootActive and m.cfg.pcUrl = "" and m.cfg.phoneUrl = "" then
        m.bootSplashView.pcStatus = "standalone"
        m.bootSplashView.phoneStatus = "standby"
        m.bootSplashView.progress = 85
    end if
end sub

sub ApplyLanguage(lang as String)
    m.cfg.lang = lang
    navKeys = ["navExplore", "navSchedule", "navSearch", "navWatchlist", "navDownloads", "navSettings"]
    for i = 0 to 5
        m.navItems[i].lbl.text = T(lang, navKeys[i])
    end for

    for each v in m.views
        v.lang = lang
    end for
    m.categoryGridView.lang = lang
    m.sourceSyncView.lang = lang
    m.detailsView.lang = lang
    m.playerView.lang = lang
    m.bootSplashView.lang = lang
    m.pairingModal.lang = lang
    m.exitToastLbl.text = GetExitToastText(lang)
    UpdatePeerStatusLabel()
end sub

sub UpdateRailVisuals()
    for i = 0 to 5
        nav = m.navItems[i]
        isActive = (i = m.activeTabIdx and not m.inDetails and not m.inPlayer)
        isCursor = (m.focusOnRail and i = m.railCursorIdx)
        if isActive or isCursor then
            nav.bg.visible = true
            nav.icon.blendColor = "0x6C8CFFFF"
            nav.lbl.color = "0xFFFFFFFF"
        else
            nav.bg.visible = false
            nav.icon.blendColor = "0x94A3B8FF"
            nav.lbl.color = "0x94A3B8FF"
        end if
        if isCursor then
            nav.grp.scale = [1.02, 1.02]
        else
            nav.grp.scale = [1.0, 1.0]
        end if
    end for
end sub

sub UpdatePeerStatusLabel()
    if m.pcOnline then
        m.pcDot.blendColor = "0x34D399FF"
        m.pcStatusTitleLbl.text = "PC Online · " + m.pcName
        if m.pcSuperRes then
            m.pcStatusSubLbl.text = "Anime4K HIP Ready"
        else
            m.pcStatusSubLbl.text = "PC LAN Connected"
        end if
        m.telemIcon.uri = "pkg:/images/icons/memory.png"
        m.telemIcon.blendColor = "0x34D399FF"
        m.telemLbl.color = "0xE2E8F0FF"
        m.telemLbl.text = "HIP Ready"
        m.netLbl.text = "10GBE CONNECTED"
    else
        m.pcDot.blendColor = "0xFBBF24FF"
        m.pcStatusTitleLbl.text = "PC Offline · Standalone"
        if m.phoneOnline then
            m.pcStatusSubLbl.text = "Phone Ready · 5 Sources"
        else
            m.pcStatusSubLbl.text = "5 Direct Sources Active"
        end if
        m.telemIcon.uri = "pkg:/images/icons/router.png"
        m.telemIcon.blendColor = "0xFBBF24FF"
        m.telemLbl.color = "0xFBBF24FF"
        m.telemLbl.text = "Standalone"
        m.netLbl.text = "WI-FI LAN"
    end if

    m.exploreView.pcOnline = m.pcOnline
    m.exploreView.pcSuperRes = m.pcSuperRes
    m.scheduleView.pcOnline = m.pcOnline
    m.scheduleView.pcSuperRes = m.pcSuperRes
    m.searchView.pcOnline = m.pcOnline
    m.searchView.phoneOnline = m.phoneOnline
    m.downloadsView.pcOnline = m.pcOnline
    m.downloadsView.phoneOnline = m.phoneOnline
    m.settingsView.pcOnline = m.pcOnline
    m.settingsView.phoneOnline = m.phoneOnline
    m.settingsView.pcName = m.pcName
    m.settingsView.pcLatencyMs = m.pcLatencyMs
    m.sourceSyncView.pcOnline = m.pcOnline
    m.sourceSyncView.phoneOnline = m.phoneOnline
    m.sourceSyncView.pcName = m.pcName
    m.detailsView.pcOnline = m.pcOnline
    m.detailsView.pcName = m.pcName
    m.detailsView.pcSuperRes = m.pcSuperRes
    m.playerView.pcOnline = m.pcOnline
    m.playerView.pcName = m.pcName
    m.playerView.pcSuperRes = m.pcSuperRes
    m.playerView.pcEncoder = m.pcEncoder
end sub

sub ShowToast(msg as String)
    m.toastLbl.text = msg
    m.toastBg.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub onHideToast()
    m.toastBg.visible = false
end sub

sub ShowExitToast()
    m.exitToastLbl.text = GetExitToastText(m.cfg.lang)
    m.exitToastBg.visible = true
    m.exitToastTimer.control = "stop"
    m.exitToastTimer.control = "start"
end sub

sub onHideExitToast()
    m.exitToastBg.visible = false
end sub

sub LoadInitialData()
    hist = RegReadJson("historyJson", [])
    wl = RegReadJson("watchlistJson", [])
    m.exploreView.history = hist
    m.watchlistView.localList = wl
    m.watchlistView.historyList = hist
    if wl <> invalid and Type(wl) = "roArray" then
        m.watchlistView.planList = wl
    end if

    m.trendTask = CreateObject("roSGNode", "BangumiTask")
    m.trendTask.action = "trending"
    m.trendTask.bgmToken = m.cfg.bgmToken
    m.trendTask.observeField("result", "onBangumiResult")
    m.trendTask.control = "run"

    m.calTask = CreateObject("roSGNode", "BangumiTask")
    m.calTask.action = "calendar"
    m.calTask.bgmToken = m.cfg.bgmToken
    m.calTask.observeField("result", "onBangumiResult")
    m.calTask.control = "run"

    if m.cfg.bgmToken <> "" then
        m.colTask = CreateObject("roSGNode", "BangumiTask")
        m.colTask.action = "collections"
        m.colTask.bgmToken = m.cfg.bgmToken
        m.colTask.observeField("result", "onBangumiResult")
        m.colTask.control = "run"
    end if
end sub

sub CheckCompanionHealth()
    if m.cfg.pcUrl = "" and m.cfg.phoneUrl = "" then
        DiscoverPcCompanion()
        return
    end if
    m.healthSpan.Mark()
    m.healthTask = CreateObject("roSGNode", "CompanionTask")
    m.healthTask.action = "health"
    m.healthTask.pcUrl = m.cfg.pcUrl
    m.healthTask.phoneUrl = m.cfg.phoneUrl
    m.healthTask.observeField("result", "onCompanionHealthResult")
    m.healthTask.control = "run"
end sub

sub onCompanionHealthResult()
    if m.healthTask = invalid or m.healthTask.result = invalid then return
    r = m.healthTask.result
    rtt = m.healthSpan.TotalMilliseconds()
    if rtt > 0 then m.pcLatencyMs = rtt

    m.pcOnline = (r.pcOnline = true)
    m.pcSuperRes = (r.pcSuperRes = true)
    m.phoneOnline = (r.phoneOnline = true)
    m.pcEncoder = SafeStr(r.pcEncoder, "")
    UpdatePeerStatusLabel()

    if m.bootActive then
        if m.pcOnline then
            m.bootSplashView.pcStatus = "online"
            m.bootSplashView.pcHostName = m.pcName
            m.bootSplashView.pcLatencyMs = m.pcLatencyMs
            if m.pcEncoder <> "" then
                m.bootSplashView.pcGpuText = m.pcEncoder
            else if m.pcSuperRes then
                m.bootSplashView.pcGpuText = "Anime4K HIP Ready"
            end if
        else
            m.bootSplashView.pcStatus = "standalone"
        end if
        if m.phoneOnline then
            m.bootSplashView.phoneStatus = "online"
        else
            m.bootSplashView.phoneStatus = "standby"
        end if
        m.bootSplashView.progress = 100
    end if

    if not m.pcOnline then
        DiscoverPcCompanion()
    end if
    if m.pcOnline or m.phoneOnline then
        RefreshLanDownloads()
    end if
end sub

sub RefreshLanDownloads()
    m.dlListTask = CreateObject("roSGNode", "CompanionTask")
    m.dlListTask.action = "listDownloads"
    m.dlListTask.pcUrl = m.cfg.pcUrl
    m.dlListTask.phoneUrl = m.cfg.phoneUrl
    m.dlListTask.observeField("result", "onLanDownloadsResult")
    m.dlListTask.control = "run"
end sub

sub onLanDownloadsResult()
    if m.dlListTask = invalid or m.dlListTask.result = invalid then return
    items = m.dlListTask.result.items
    if items <> invalid then
        m.downloadsView.items = items
        m.exploreView.lanDownloads = items
        if m.detailsView.hasField("lanDownloads") then
            m.detailsView.lanDownloads = items
        end if
        if m.categoryGridView.hasField("lanDownloads") then
            m.categoryGridView.lanDownloads = items
        end if
    end if
end sub

sub onBangumiResult()
    tasks = [m.trendTask, m.calTask, m.colTask, m.searchTask, m.detailTask]
    for each tsk in tasks
        if tsk <> invalid and tsk.result <> invalid and tsk.result.action <> invalid then
            r = tsk.result
            act = r.action
            if act = "trending" and r.ok then
                m.exploreView.trending = r.items
                if m.bootActive then
                    m.bootSplashView.catalogProgress = 60
                    m.bootSplashView.progress = 65
                end if
                tsk.result = invalid
            else if act = "calendar" and r.ok then
                m.scheduleView.days = r.days
                if r.days <> invalid and r.days.Count() > 0 then
                    m.exploreView.todayAiring = r.days[0].items
                end if
                if m.bootActive then
                    m.bootSplashView.catalogProgress = 100
                    m.bootSplashView.catalogDetail = "Bangumi Trending + 5 Standalone"
                    m.bootSplashView.progress = 90
                end if
                tsk.result = invalid
            else if act = "collections" and r.ok then
                m.watchlistView.bgmList = r.items
                tsk.result = invalid
            else if act = "search" then
                m.searchView.results = r.items
                tsk.result = invalid
            else if act = "subject" and r.subject <> invalid then
                m.detailsView.subject = r.subject
                m.detailsView.episodes = r.episodes
                m.detailsView.inWatchlist = IsInWatchlist(r.subject.id)
                tsk.result = invalid
            end if
        end if
    end for
end sub

' ==================== BOOT SPLASH & MODAL LEGEND COORDINATION ====================

function GetActiveRailView() as Object
    if m.inCategoryGrid then return m.categoryGridView
    if m.inSourceSync then return m.sourceSyncView
    return m.views[m.activeTabIdx]
end function

sub ShowModalLegend(backTxt as String, okTxt as String, lrTxt as String, udTxt as String)
    actView = GetActiveRailView()
    if actView <> invalid and actView.hasField("showLegend") then
        actView.showLegend = false
    end if
    m.modalLegend.fullBleed = true
    m.modalLegend.backText = backTxt
    m.modalLegend.okText = okTxt
    m.modalLegend.lrText = lrTxt
    m.modalLegend.udText = udTxt
    m.modalLegend.showUd = (udTxt <> "")
    m.modalLegend.visible = true
end sub

sub HideModalLegend(restoreViewLegend = true as Boolean)
    m.modalLegend.visible = false
    if restoreViewLegend and not m.inDetails and not m.inPlayer and not m.bootActive then
        actView = GetActiveRailView()
        if actView <> invalid and actView.hasField("showLegend") then
            actView.showLegend = true
        end if
    end if
end sub

sub onBootDismissed()
    if not m.bootActive then return
    m.bootActive = false
    m.bootSplashView.visible = false
    m.railGroup.visible = true
    m.contentArea.visible = true
    ShowTab(0)
    FocusActiveView()
end sub

sub onBootPairingRequested()
    m.bootActive = false
    m.bootSplashView.visible = false
    m.railGroup.visible = true
    m.contentArea.visible = true
    ShowTab(0)
    OpenRootPairingModal()
end sub

sub OpenRootPairingModal()
    m.pairingModal.lang = m.cfg.lang
    m.pairingModal.pcOnline = m.pcOnline
    m.pairingModal.pcName = m.pcName
    m.pairingModal.pcUrl = m.cfg.pcUrl
    m.pairingModal.phoneOnline = m.phoneOnline
    m.pairingModal.phoneUrl = m.cfg.phoneUrl
    m.pairingModal.railOffset = 0
    ShowModalLegend("Cancel", "Confirm", "Switch Action", "Select Device")
    m.pairingModal.visible = true
    m.pairingModal.callFunc("FocusContent")
end sub

sub onPairingModalAction(msg as Object)
    act = SafeStr(msg.getData(), "")
    if act = "manualIp" then
        m.pairingModal.visible = false
        HideModalLegend(false)
        m.pairingIpKb.mode = "url"
        m.pairingIpKb.title = "PC Companion LAN URL"
        m.pairingIpKb.text = m.cfg.pcUrl
        m.pairingIpKb.hint = "Example: http://192.168.1.50:19800"
        m.pairingIpKb.railOffset = 0
        m.pairingIpKb.visible = true
        m.pairingIpKb.callFunc("FocusContent")
    else if act = "wolPc" then
        ShowToast("Wake-on-LAN signal dispatched to " + m.pcName)
    else if act = "rescan" or act = "pairPc" or act = "pairPhone" then
        m.pairingModal.visible = false
        HideModalLegend()
        DiscoverPcCompanion()
        CheckCompanionHealth()
        ShowToast("Scanning LAN for companion peers...")
        FocusActiveView()
    else
        m.pairingModal.visible = false
        HideModalLegend()
        FocusActiveView()
    end if
end sub

sub onPairingModalDismissed()
    m.pairingModal.visible = false
    HideModalLegend()
    FocusActiveView()
end sub

sub onPairingIpSubmitted()
    valStr = NormalizeBaseUrl(m.pairingIpKb.text)
    m.pairingIpKb.visible = false
    if valStr <> "" then
        m.cfg.pcUrl = valStr
        SaveConfig(m.cfg)
        m.settingsView.callFunc("refreshItems")
        CheckCompanionHealth()
        ShowToast("Saved PC URL: " + valStr)
    end if
    OpenRootPairingModal()
end sub

sub onPairingIpCancelled()
    m.pairingIpKb.visible = false
    OpenRootPairingModal()
end sub

' ==================== SHELL TAB & SUBVIEW NAVIGATION ====================

sub ShowTab(idx as Integer)
    m.activeTabIdx = idx
    m.railCursorIdx = idx
    m.inDetails = false
    m.inCategoryGrid = false
    m.inSourceSync = false
    m.detailsView.visible = false
    m.categoryGridView.visible = false
    m.sourceSyncView.visible = false
    for i = 0 to m.views.Count() - 1
        m.views[i].visible = (i = idx)
    end for
    if idx = 4 then RefreshLanDownloads()
    UpdateRailVisuals()
end sub

sub JumpToTab(idx as Integer)
    ShowTab(idx)
    FocusActiveView()
end sub

sub FocusActiveView()
    m.focusOnRail = false
    UpdateRailVisuals()
    if m.inPlayer then
        m.playerView.callFunc("FocusContent")
    else if m.inDetails then
        m.detailsView.callFunc("FocusContent")
    else if m.inSourceSync then
        m.sourceSyncView.callFunc("FocusContent")
    else if m.inCategoryGrid then
        m.categoryGridView.callFunc("FocusContent")
    else
        m.views[m.activeTabIdx].callFunc("FocusContent")
    end if
end sub

sub onViewAllRequested(msg as Object)
    payload = msg.getData()
    if payload = invalid then return
    m.inCategoryGrid = true
    for each v in m.views
        v.visible = false
    end for
    m.categoryGridView.lang = m.cfg.lang
    m.categoryGridView.categoryId = SafeStr(payload.categoryId, "trending")
    m.categoryGridView.categoryTitle = SafeStr(payload.title, "Anime")
    if payload.items <> invalid and Type(payload.items) = "roArray" then
        m.categoryGridView.items = payload.items
    else
        m.categoryGridView.items = []
    end if
    m.categoryGridView.visible = true
    m.categoryGridView.callFunc("FocusContent")
end sub

sub onCategoryBack()
    m.inCategoryGrid = false
    m.categoryGridView.visible = false
    m.views[m.activeTabIdx].visible = true
    FocusActiveView()
end sub

sub onScheduleRequested()
    JumpToTab(1)
end sub

sub onHeroAnime4kToggled(msg as Object)
    enabledFlag = (msg.getData() = true)
    if enabledFlag then
        m.cfg.srMode = "on"
    else
        m.cfg.srMode = "off"
    end if
    SaveConfig(m.cfg)
    m.settingsView.callFunc("refreshItems")
end sub

sub onHeroWatchlistToggled(msg as Object)
    item = msg.getData()
    if item = invalid then return
    sid = SafeInt(item.id, SafeInt(item.subjectId, 0))
    if IsInWatchlist(sid) then
        RemoveWatchlistItem(sid)
        m.exploreView.heroInWatchlist = false
    else
        AddWatchlistItem(item)
        m.exploreView.heroInWatchlist = true
    end if
    m.watchlistView.localList = RegReadJson("watchlistJson", [])
end sub

sub onClearHistoryRequested()
    RegWriteJson("historyJson", [])
    m.exploreView.history = []
    m.watchlistView.historyList = []
    ShowToast("Watch history cleared")
end sub

sub onDownloadsExploreRequested()
    JumpToTab(0)
end sub

sub onDownloadsRescanRequested()
    DiscoverPcCompanion()
    CheckCompanionHealth()
    RefreshLanDownloads()
    ShowToast("Rescanning LAN peers & cache...")
end sub

sub onDownloadControlToast()
    ShowToast("Transfer command dispatched")
end sub

sub onOpenSourceSync()
    m.inSourceSync = true
    m.settingsView.visible = false
    m.sourceSyncView.lang = m.cfg.lang
    m.sourceSyncView.pcOnline = m.pcOnline
    m.sourceSyncView.phoneOnline = m.phoneOnline
    m.sourceSyncView.pcName = m.pcName
    m.sourceSyncView.railOffset = 280
    m.sourceSyncView.allowRailLeft = false
    m.sourceSyncView.showLegend = true
    m.sourceSyncView.visible = true
    m.sourceSyncView.callFunc("refreshSources")
    m.sourceSyncView.callFunc("FocusContent")
end sub

sub onSourceSyncBack()
    m.inSourceSync = false
    m.sourceSyncView.visible = false
    m.settingsView.visible = true
    m.settingsView.callFunc("FocusContent")
end sub

sub onWolRequested()
    ShowToast("Wake-on-LAN signal dispatched")
end sub

sub onResetDefaultsRequested()
    m.cfg = LoadConfig()
    m.exploreView.srEnabled = (m.cfg.srMode <> "off")
    ApplyLanguage(m.cfg.lang)
    m.settingsView.callFunc("refreshItems")
    ShowToast("Defaults restored")
end sub

sub onSearchSubmitted()
    q = m.searchView.searchQuery
    if q = "" then return
    m.searchTask = CreateObject("roSGNode", "BangumiTask")
    m.searchTask.action = "search"
    m.searchTask.query = q
    m.searchTask.bgmToken = m.cfg.bgmToken
    m.searchTask.observeField("result", "onBangumiResult")
    m.searchTask.control = "run"
end sub

' ==================== DETAILS & PLAYBACK FLOW ====================

sub onAnimeSelected(msg as Object)
    item = msg.getData()
    if item = invalid then return
    sid = SafeInt(item.id, SafeInt(item.subjectId, 0))
    m.inDetails = true
    m.focusOnRail = false
    m.railGroup.visible = false
    m.contentArea.visible = false

    m.detailsView.lang = m.cfg.lang
    m.detailsView.pcOnline = m.pcOnline
    m.detailsView.pcName = m.pcName
    m.detailsView.pcSuperRes = m.pcSuperRes
    m.detailsView.srEnabled = (m.cfg.srMode <> "off")
    m.detailsView.subject = item
    m.detailsView.episodes = []
    m.detailsView.sources = []
    m.detailsView.inWatchlist = IsInWatchlist(sid)
    m.detailsView.visible = true
    m.detailsView.callFunc("FocusContent")

    if sid > 0 then
        m.detailTask = CreateObject("roSGNode", "BangumiTask")
        m.detailTask.action = "subject"
        m.detailTask.subjectId = sid
        m.detailTask.bgmToken = m.cfg.bgmToken
        m.detailTask.observeField("result", "onBangumiResult")
        m.detailTask.control = "run"
    end if

    kw = SafeStr(item.title, SafeStr(item.animeTitle, ""))
    origKw = SafeStr(item.originalTitle, kw)
    if kw <> "" then
        m.detailsView.sourcesSearching = true
        m.srcSearchTask = CreateObject("roSGNode", "CompanionTask")
        m.srcSearchTask.action = "searchSources"
        m.srcSearchTask.pcUrl = m.cfg.pcUrl
        m.srcSearchTask.phoneUrl = m.cfg.phoneUrl
        m.srcSearchTask.payload = { keyword: kw, originalTitle: origKw }
        m.srcSearchTask.observeField("result", "onSourceSearchResult")
        m.srcSearchTask.control = "run"
    else
        m.detailsView.sourcesSearching = false
    end if
end sub

sub ExitDetailsView()
    if not m.inDetails then return
    m.inDetails = false
    m.detailsView.visible = false
    m.railGroup.visible = true
    m.contentArea.visible = true
    if m.inCategoryGrid then
        m.categoryGridView.visible = true
    else
        m.views[m.activeTabIdx].visible = true
    end if
    FocusActiveView()
end sub

sub onSourceSearchResult()
    m.detailsView.sourcesSearching = false
    if m.srcSearchTask = invalid or m.srcSearchTask.result = invalid then return
    r = m.srcSearchTask.result
    if r.matches <> invalid and Type(r.matches) = "roArray" then
        m.detailsView.sources = r.matches
    end if
end sub

sub onWatchlistToggled(msg as Object)
    item = msg.getData()
    if item = invalid then return
    sid = SafeInt(item.id, SafeInt(item.subjectId, 0))
    if IsInWatchlist(sid) then
        RemoveWatchlistItem(sid)
        m.detailsView.inWatchlist = false
    else
        AddWatchlistItem(item)
        m.detailsView.inWatchlist = true
    end if
    m.watchlistView.localList = RegReadJson("watchlistJson", [])
end sub

sub onPlayHeroRequested(msg as Object)
    item = msg.getData()
    if item = invalid then return
    ResolveSourcesForPlay({
        subject: item
        episodeNumber: SafeInt(item.episodeNumber, 1)
        episodeTitle: SafeStr(item.episodeTitle, "")
        resumeSec: SafeInt(item.positionSec, 0)
        useSr: (m.exploreView.srEnabled = true) and (m.cfg.srMode <> "off")
    })
end sub

sub onResumeRequested(msg as Object)
    item = msg.getData()
    if item = invalid then return
    subObj = item
    if item.subject <> invalid then subObj = item.subject
    ResolveSourcesForPlay({
        subject: subObj
        episodeNumber: SafeInt(item.episodeNumber, 1)
        episodeTitle: SafeStr(item.episodeTitle, "")
        resumeSec: SafeInt(item.positionSec, 0)
        useSr: (m.cfg.srMode = "on")
    })
end sub

sub onDownloadRequested(msg as Object)
    req = msg.getData()
    if req = invalid or req.subject = invalid then return
    m.pendingDownloadReq = req
    ResolveSourcesForPlay({
        subject: req.subject
        episodeNumber: req.episodeNumber
        episodeTitle: req.episodeTitle
        useSr: false
        forDownload: true
    })
end sub

sub onPlayRequested(msg as Object)
    req = msg.getData()
    if req = invalid or req.subject = invalid then return
    ResolveSourcesForPlay(req)
end sub

sub ResolveSourcesForPlay(req as Object)
    m.pendingPlayCtx = req
    subObj = req.subject
    m.resolverTask = CreateObject("roSGNode", "SourceResolverTask")
    m.resolverTask.subjectId = SafeInt(subObj.id, SafeInt(subObj.subjectId, 0))
    m.resolverTask.animeTitle = SafeStr(subObj.title, SafeStr(subObj.animeTitle, ""))
    m.resolverTask.originalTitle = SafeStr(subObj.originalTitle, "")
    m.resolverTask.episodeNumber = SafeInt(req.episodeNumber, 1)
    m.resolverTask.preferredSourceId = SafeStr(req.preferredSourceId, "")
    m.resolverTask.preferredRawRef = SafeStr(req.preferredRawRef, "")
    m.resolverTask.pcUrl = m.cfg.pcUrl
    m.resolverTask.phoneUrl = m.cfg.phoneUrl
    m.resolverTask.observeField("result", "onSourcesResolved")
    m.resolverTask.control = "run"
    ShowToast(T(m.cfg.lang, "loading"))
end sub

sub onSourcesResolved()
    if m.resolverTask = invalid or m.resolverTask.result = invalid or m.pendingPlayCtx = invalid then return
    res = m.resolverTask.result
    req = m.pendingPlayCtx
    streams = res.streams

    if req.forDownload = true then
        if streams <> invalid and streams.Count() > 0 then
            SendDownloadToPeer(req, streams[0].streamUrl)
        else
            ShowToast(T(m.cfg.lang, "noResults"))
        end if
        return
    end if

    if res.phoneHasOfflineDownload = true and req.skipPhonePrompt <> true then
        m.phoneOfflineDlg.animeTitle = SafeStr(req.subject.title, SafeStr(req.subject.animeTitle, ""))
        m.phoneOfflineDlg.episodeLabel = "EPISODE " + SafeInt(req.episodeNumber, 1).ToStr()
        m.phoneOfflineDlg.episodeTitle = SafeStr(req.episodeTitle, "")
        m.phoneOfflineDlg.thumbnailUrl = SafeStr(req.subject.poster, "")
        m.phoneOfflineDlg.metaText = SafeStr(req.subject.date, "")
        m.phoneOfflineDlg.cacheStatusText = "Cached on Phone"
        m.phoneOfflineDlg.offlineStatusText = "Phone App Offline"
        m.phoneOfflineDlg.title = T(m.cfg.lang, "phoneOfflinePromptTitle")
        m.phoneOfflineDlg.message = T(m.cfg.lang, "phoneOfflinePromptMsg")
        m.phoneOfflineDlg.buttons = [T(m.cfg.lang, "btnRetryPhone"), T(m.cfg.lang, "btnStreamOnline"), T(m.cfg.lang, "btnCancel")]
        ShowModalLegend("Cancel", "Confirm", "Switch Option", "Dismiss")
        m.phoneOfflineDlg.visible = true
        return
    end if

    if streams = invalid or streams.Count() = 0 then
        ShowToast(T(m.cfg.lang, "noResults"))
        return
    end if

    primary = streams[0]
    prefName = LCase(SafeStr(req.preferredSourceName, ""))
    if prefName <> "" then
        for each s in streams
            if Instr(1, LCase(SafeStr(s.sourceName, "")), prefName) > 0 then
                primary = s
                exit for
            end if
        end for
    end if
    fallbackUrl = primary.streamUrl
    fallbackHeaders = primary.headers
    for each s in streams
        if s.origin = "online" then
            fallbackUrl = s.streamUrl
            fallbackHeaders = s.headers
            exit for
        end if
    end for

    wantSr = (req.useSr = true) or (m.cfg.srMode = "on")
    if m.cfg.srMode = "off" then wantSr = false

    if wantSr and m.pcOnline and m.pcSuperRes then
        StartPlaybackWithPcSr(req, primary, fallbackUrl, streams, fallbackHeaders)
    else
        LaunchPlayerSession({
            subjectId: SafeInt(req.subject.id, SafeInt(req.subject.subjectId, 0))
            animeTitle: SafeStr(req.subject.title, SafeStr(req.subject.animeTitle, ""))
            episodeNumber: SafeInt(req.episodeNumber, 1)
            episodeTitle: SafeStr(req.episodeTitle, "")
            streamUrl: primary.streamUrl
            fallbackStreamUrl: fallbackUrl
            streamFormat: primary.streamFormat
            origin: primary.origin
            headers: primary.headers
            fallbackHeaders: fallbackHeaders
            resumeSec: SafeInt(req.resumeSec, 0)
            srSessionId: ""
            srHost: ""
            sources: streams
            subject: req.subject
            episodes: req.episodes
            preferredSourceName: SafeStr(req.preferredSourceName, "")
        })
    end if
end sub

sub SendDownloadToPeer(req as Object, streamUrl as String)
    m.dlQueueTask = CreateObject("roSGNode", "CompanionTask")
    m.dlQueueTask.action = "queueDownload"
    m.dlQueueTask.pcUrl = m.cfg.pcUrl
    m.dlQueueTask.phoneUrl = m.cfg.phoneUrl
    m.dlQueueTask.payload = {
        subjectId: SafeInt(req.subject.id, 0)
        animeTitle: SafeStr(req.subject.title, "")
        episodeNumber: SafeInt(req.episodeNumber, 1)
        episodeTitle: SafeStr(req.episodeTitle, "")
        streamUrl: streamUrl
        headers: {}
        sourceId: "roku"
    }
    m.dlQueueTask.observeField("result", "onDownloadQueued")
    m.dlQueueTask.control = "run"
end sub

sub onDownloadQueued()
    if m.dlQueueTask = invalid or m.dlQueueTask.result = invalid then return
    m.downloadsView.pendingQueue = RegReadJson("pendingDownloadsJson", [])
    if m.dlQueueTask.result.queuedOffline = true then
        msg = T(m.cfg.lang, "downloadQueuedOffline")
    else
        msg = T(m.cfg.lang, "downloadQueued")
    end if
    ShowToast(msg)
    if m.inDetails and m.detailsView.hasField("downloadStatusText") then
        m.detailsView.downloadStatusText = msg
    end if
end sub

sub StartPlaybackWithPcSr(req as Object, primary as Object, fallbackUrl as String, allStreams as Object, fallbackHeaders = invalid as Dynamic)
    m.pendingSrCtx = { req: req, primary: primary, fallbackUrl: fallbackUrl, fallbackHeaders: fallbackHeaders, allStreams: allStreams }
    hdrs = {}
    if primary.headers <> invalid and Type(primary.headers) = "roAssociativeArray" then hdrs = primary.headers
    tgtH = 1080
    if LCase(RegRead("srTarget", "1080p")) = "4k" then tgtH = 2160
    m.srTask = CreateObject("roSGNode", "CompanionTask")
    m.srTask.action = "startSr"
    m.srTask.pcUrl = m.cfg.pcUrl
    m.srTask.payload = {
        streamUrl: primary.streamUrl
        fallbackStreamUrl: fallbackUrl
        headers: hdrs
        preset: m.cfg.srPreset
        targetHeight: tgtH
        resumeSec: SafeInt(req.resumeSec, 0)
    }
    m.srTask.observeField("result", "onSrStarted")
    m.srTask.control = "run"
end sub

sub onSrStarted()
    if m.srTask = invalid or m.srTask.result = invalid or m.pendingSrCtx = invalid then return
    r = m.srTask.result
    ctx = m.pendingSrCtx
    req = ctx.req
    primary = ctx.primary
    if r.ok = true and SafeStr(r.hlsUrl, "") <> "" then
        orig = "pc_sr"
        if primary.origin = "phone_download" then orig = "phone_pc_sr"
        LaunchPlayerSession({
            subjectId: SafeInt(req.subject.id, SafeInt(req.subject.subjectId, 0))
            animeTitle: SafeStr(req.subject.title, SafeStr(req.subject.animeTitle, ""))
            episodeNumber: SafeInt(req.episodeNumber, 1)
            episodeTitle: SafeStr(req.episodeTitle, "")
            streamUrl: r.hlsUrl
            fallbackStreamUrl: ctx.fallbackUrl
            streamFormat: "hls"
            origin: orig
            headers: invalid
            fallbackHeaders: ctx.fallbackHeaders
            resumeSec: SafeInt(req.resumeSec, 0)
            srSessionId: r.sessionId
            srHost: m.cfg.pcUrl
            sources: ctx.allStreams
            subject: req.subject
            episodes: req.episodes
            preferredSourceName: SafeStr(req.preferredSourceName, "")
        })
    else
        ShowToast(T(m.cfg.lang, "pcDroppedFailover"))
        LaunchPlayerSession({
            subjectId: SafeInt(req.subject.id, SafeInt(req.subject.subjectId, 0))
            animeTitle: SafeStr(req.subject.title, SafeStr(req.subject.animeTitle, ""))
            episodeNumber: SafeInt(req.episodeNumber, 1)
            episodeTitle: SafeStr(req.episodeTitle, "")
            streamUrl: primary.streamUrl
            fallbackStreamUrl: ctx.fallbackUrl
            streamFormat: primary.streamFormat
            origin: primary.origin
            headers: primary.headers
            fallbackHeaders: ctx.fallbackHeaders
            resumeSec: SafeInt(req.resumeSec, 0)
            srSessionId: ""
            srHost: ""
            sources: ctx.allStreams
            subject: req.subject
            episodes: req.episodes
            preferredSourceName: SafeStr(req.preferredSourceName, "")
        })
    end if
end sub

sub LaunchPlayerSession(session as Object)
    m.activeSession = session
    m.lastPlayerPosSec = SafeInt(session.resumeSec, 0)
    m.bootActive = false
    m.bootSplashView.visible = false
    m.inPlayer = true
    m.focusOnRail = false
    m.railGroup.visible = false
    m.contentArea.visible = false
    m.detailsView.visible = false
    HideModalLegend()
    m.playerView.visible = true
    m.playerView.playSession = session
    m.playerView.callFunc("FocusContent")

    if session.subject <> invalid then
        SaveHistoryItem({
            subjectId: session.subjectId
            id: session.subjectId
            title: session.animeTitle
            poster: SafeStr(session.subject.poster, "")
            score: SafeStr(session.subject.score, "")
            episodeNumber: session.episodeNumber
            episodeTitle: SafeStr(session.episodeTitle, "")
        })
        m.exploreView.history = RegReadJson("historyJson", [])
        m.watchlistView.historyList = RegReadJson("historyJson", [])
    end if
end sub

sub onDownloadSelected(msg as Object)
    d = msg.getData()
    if d = invalid then return
    orig = "pc_download"
    if SafeStr(d.peerRole, "") = "phone" then orig = "phone_download"
    req = {
        subject: { id: SafeInt(d.subjectId, 0), title: SafeStr(d.animeTitle, "Anime"), poster: "", score: "" }
        episodeNumber: SafeInt(d.episodeNumber, 1)
        episodeTitle: SafeStr(d.episodeTitle, "")
        useSr: (orig = "phone_download" and m.pcOnline and m.pcSuperRes and m.cfg.srMode <> "off")
    }
    primary = {
        sourceName: SafeStr(d.deviceName, orig)
        origin: orig
        streamUrl: SafeStr(d.mediaUrl, "")
        streamFormat: DetectStreamFormat(SafeStr(d.mediaUrl, ""))
    }
    if req.useSr then
        StartPlaybackWithPcSr(req, primary, primary.streamUrl, [primary])
    else
        LaunchPlayerSession({
            subjectId: SafeInt(d.subjectId, 0)
            animeTitle: SafeStr(d.animeTitle, "Anime")
            episodeNumber: SafeInt(d.episodeNumber, 1)
            episodeTitle: SafeStr(d.episodeTitle, "")
            streamUrl: primary.streamUrl
            fallbackStreamUrl: primary.streamUrl
            streamFormat: primary.streamFormat
            origin: orig
            resumeSec: 0
            srSessionId: ""
            srHost: ""
            sources: [primary]
            subject: req.subject
            episodes: []
        })
    end if
end sub

sub onPlayerExit()
    m.inPlayer = false
    m.playerView.visible = false
    if m.inDetails then
        m.railGroup.visible = false
        m.contentArea.visible = false
        m.detailsView.visible = true
    else
        m.railGroup.visible = true
        m.contentArea.visible = true
    end if
    FocusActiveView()
end sub

sub onPlayerSwitchEpisode(msg as Object)
    delta = msg.getData()
    if m.activeSession = invalid then return
    nextEp = SafeInt(m.activeSession.episodeNumber, 1) + delta
    if nextEp < 1 then nextEp = 1
    nextTitle = "Episode " + nextEp.ToStr()
    if m.activeSession.episodes <> invalid and Type(m.activeSession.episodes) = "roArray" then
        for each ep in m.activeSession.episodes
            if ep <> invalid and SafeInt(ep.sort, -1) = nextEp then
                if SafeStr(ep.title, "") <> "" then nextTitle = ep.title
                exit for
            end if
        end for
    end if
    ResolveSourcesForPlay({
        subject: m.activeSession.subject
        episodeNumber: nextEp
        episodeTitle: nextTitle
        episodes: m.activeSession.episodes
        preferredSourceName: SafeStr(m.activeSession.preferredSourceName, "")
        useSr: (m.playerView.srActive = true)
    })
end sub

sub onPlayerToggleSr()
    if m.activeSession = invalid then return
    st = m.playerView.activeStreamState
    srIsActive = (m.playerView.srActive = true)
    if st <> invalid and st.DoesExist("srActive") then
        srIsActive = (st.srActive = true)
    end if
    curSec = SafeInt(m.playerView.currentPosition, 0)
    if curSec <= 0 and m.lastPlayerPosSec > 0 then curSec = m.lastPlayerPosSec
    if srIsActive then
        oldSid = ""
        if st <> invalid then oldSid = SafeStr(st.srSessionId, "")
        if oldSid = "" then oldSid = SafeStr(m.activeSession.srSessionId, "")
        oldHost = SafeStr(m.activeSession.srHost, m.cfg.pcUrl)
        if oldSid <> "" and oldHost <> "" then
            m.stopSrTask = CreateObject("roSGNode", "CompanionTask")
            m.stopSrTask.action = "stopSr"
            m.stopSrTask.pcUrl = oldHost
            m.stopSrTask.payload = { sessionId: oldSid, srHost: oldHost }
            m.stopSrTask.control = "run"
        end if
        fbUrl = ""
        if st <> invalid then fbUrl = SafeStr(st.fallbackStreamUrl, "")
        if fbUrl = "" then fbUrl = SafeStr(m.activeSession.fallbackStreamUrl, "")
        fbHdrs = m.activeSession.fallbackHeaders
        if st <> invalid and st.fallbackHeaders <> invalid then fbHdrs = st.fallbackHeaders
        curOrig = SafeStr(m.activeSession.origin, "online")
        if st <> invalid and SafeStr(st.origin, "") <> "" then curOrig = st.origin
        nextOrig = "online"
        if curOrig = "phone_pc_sr" or curOrig = "phone_download" then nextOrig = "phone_download"
        prefName = SafeStr(m.activeSession.preferredSourceName, "")
        if st <> invalid and SafeStr(st.sourceName, "") <> "" then prefName = st.sourceName

        m.activeSession.streamUrl = fbUrl
        m.activeSession.fallbackStreamUrl = fbUrl
        m.activeSession.streamFormat = DetectStreamFormat(fbUrl)
        m.activeSession.origin = nextOrig
        m.activeSession.headers = fbHdrs
        m.activeSession.fallbackHeaders = fbHdrs
        m.activeSession.resumeSec = curSec
        m.activeSession.srSessionId = ""
        m.activeSession.srHost = ""
        m.activeSession.preferredSourceName = prefName
        LaunchPlayerSession(m.activeSession)
    else if m.pcOnline and m.pcSuperRes then
        baseUrl = ""
        baseHeaders = invalid
        baseOrigin = "online"
        if st <> invalid and not srIsActive and SafeStr(st.streamUrl, "") <> "" then
            baseUrl = SafeStr(st.streamUrl, "")
            baseHeaders = st.headers
            baseOrigin = SafeStr(st.origin, "online")
        else
            baseUrl = SafeStr(m.activeSession.fallbackStreamUrl, "")
            if baseUrl = "" and SafeStr(m.activeSession.srSessionId, "") = "" then
                baseUrl = SafeStr(m.activeSession.streamUrl, "")
            end if
            baseHeaders = m.activeSession.fallbackHeaders
            if baseHeaders = invalid and SafeStr(m.activeSession.srSessionId, "") = "" then
                baseHeaders = m.activeSession.headers
            end if
            baseOrigin = SafeStr(m.activeSession.origin, "online")
        end if
        if baseOrigin = "pc_sr" then baseOrigin = "online"
        if baseOrigin = "phone_pc_sr" then baseOrigin = "phone_download"

        fbUrl = ""
        if st <> invalid then fbUrl = SafeStr(st.fallbackStreamUrl, "")
        if fbUrl = "" then fbUrl = SafeStr(m.activeSession.fallbackStreamUrl, "")
        if fbUrl = "" then fbUrl = baseUrl
        fbHdrs = m.activeSession.fallbackHeaders
        if st <> invalid and st.fallbackHeaders <> invalid then fbHdrs = st.fallbackHeaders
        if fbHdrs = invalid then fbHdrs = baseHeaders
        prefName = SafeStr(m.activeSession.preferredSourceName, "")
        if st <> invalid and SafeStr(st.sourceName, "") <> "" then prefName = st.sourceName

        m.activeSession.srSessionId = ""
        m.activeSession.srHost = ""
        m.activeSession.streamUrl = baseUrl
        m.activeSession.headers = baseHeaders
        m.activeSession.origin = baseOrigin
        m.activeSession.fallbackStreamUrl = fbUrl
        m.activeSession.fallbackHeaders = fbHdrs
        m.activeSession.preferredSourceName = prefName

        StartPlaybackWithPcSr({
            subject: m.activeSession.subject
            episodeNumber: m.activeSession.episodeNumber
            episodeTitle: m.activeSession.episodeTitle
            episodes: m.activeSession.episodes
            preferredSourceName: prefName
            resumeSec: curSec
        }, {
            streamUrl: baseUrl
            origin: baseOrigin
            streamFormat: DetectStreamFormat(baseUrl)
            headers: baseHeaders
        }, fbUrl, m.activeSession.sources, fbHdrs)
    else
        ShowToast(T(m.cfg.lang, "pcOffline"))
    end if
end sub

sub onPlayerSrSettingsChanged(msg as Object)
    st = msg.getData()
    if st = invalid then return
    if st.DoesExist("srMode") then m.cfg.srMode = SafeStr(st.srMode, m.cfg.srMode)
    if st.DoesExist("preset") then m.cfg.srPreset = SafeStr(st.preset, m.cfg.srPreset)
    SaveConfig(m.cfg)
    m.exploreView.srEnabled = (m.cfg.srMode <> "off")
    m.settingsView.callFunc("refreshItems")
end sub

sub onPlayerProgressReport(msg as Object)
    rep = msg.getData()
    if rep = invalid then return
    m.lastPlayerPosSec = SafeInt(rep.positionSec, 0)
    if m.activeSession <> invalid and m.activeSession.subject <> invalid then
        SaveHistoryItem({
            subjectId: SafeInt(rep.subjectId, m.activeSession.subjectId)
            id: SafeInt(rep.subjectId, m.activeSession.subjectId)
            title: SafeStr(m.activeSession.animeTitle, "")
            poster: SafeStr(m.activeSession.subject.poster, "")
            score: SafeStr(m.activeSession.subject.score, "")
            episodeNumber: SafeInt(rep.episodeNumber, m.activeSession.episodeNumber)
            episodeTitle: SafeStr(rep.episodeTitle, "")
            positionSec: SafeInt(rep.positionSec, 0)
            durationSec: SafeInt(rep.durationSec, 0)
        })
    end if
end sub

sub onPhoneOfflineChoice()
    idx = m.phoneOfflineDlg.selectedIndex
    m.phoneOfflineDlg.visible = false
    HideModalLegend()
    FocusActiveView()
    if m.pendingPlayCtx = invalid then return
    if idx = 0 then
        ResolveSourcesForPlay(m.pendingPlayCtx)
    else if idx = 1 then
        m.pendingPlayCtx.skipPhonePrompt = true
        ResolveSourcesForPlay(m.pendingPlayCtx)
    end if
end sub

sub onPhoneOfflineDismissed()
    m.phoneOfflineDlg.visible = false
    HideModalLegend()
    FocusActiveView()
end sub

sub onConfigUpdated(msg as Object)
    newCfg = msg.getData()
    if newCfg = invalid then return
    oldLang = m.cfg.lang
    m.cfg = newCfg
    m.exploreView.srEnabled = (m.cfg.srMode <> "off")
    if newCfg.lang <> oldLang then ApplyLanguage(newCfg.lang)
    CheckCompanionHealth()
end sub

sub onRefreshSources()
    m.syncSrcTask = CreateObject("roSGNode", "CompanionTask")
    m.syncSrcTask.action = "refreshSources"
    m.syncSrcTask.pcUrl = m.cfg.pcUrl
    m.syncSrcTask.phoneUrl = m.cfg.phoneUrl
    m.syncSrcTask.payload = { syncUrl: m.cfg.sourcesSyncUrl }
    m.syncSrcTask.observeField("result", "onSourcesRefreshed")
    m.syncSrcTask.control = "run"
end sub

sub onSourcesRefreshed()
    if m.syncSrcTask = invalid or m.syncSrcTask.result = invalid then return
    if m.syncSrcTask.result.ok = true then
        ShowToast("Sources updated (" + SafeStr(m.syncSrcTask.result.count, "0") + ")")
    else
        ShowToast("Source sync failed")
    end if
    m.sourceSyncView.callFunc("refreshSources")
    m.settingsView.callFunc("refreshItems")
end sub

sub onDeepLinkArgs(msg as Object)
    args = msg.getData()
    if args = invalid or Type(args) <> "roAssociativeArray" then return
    act = SafeStr(args.action, "play")

    if act = "syncConfig" then
        if args.DoesExist("pcUrl") then m.cfg.pcUrl = NormalizeBaseUrl(UrlDecodeStr(SafeStr(args.pcUrl, "")))
        if args.DoesExist("phoneUrl") then m.cfg.phoneUrl = NormalizeBaseUrl(UrlDecodeStr(SafeStr(args.phoneUrl, "")))
        if args.DoesExist("bgmToken") then m.cfg.bgmToken = UrlDecodeStr(SafeStr(args.bgmToken, ""))
        if args.DoesExist("dandanAppId") then m.cfg.dandanAppId = UrlDecodeStr(SafeStr(args.dandanAppId, ""))
        if args.DoesExist("dandanAppSecret") then m.cfg.dandanAppSecret = UrlDecodeStr(SafeStr(args.dandanAppSecret, ""))
        if args.DoesExist("lang") then m.cfg.lang = SafeStr(args.lang, "en")
        SaveConfig(m.cfg)
        if args.DoesExist("sourcesJson") then
            rawSrc = UrlDecodeStr(SafeStr(args.sourcesJson, ""))
            parsedSrc = ParseJson(rawSrc)
            if Type(parsedSrc) = "roArray" then RegWriteJson("sourcesJson", parsedSrc)
        end if
        ApplyLanguage(m.cfg.lang)
        m.settingsView.callFunc("refreshItems")
        CheckCompanionHealth()
        ShowToast(T(m.cfg.lang, "settingsSaved"))
        return
    end if

    streamUrl = UrlDecodeStr(SafeStr(args.streamUrl, ""))
    if streamUrl = "" then return

    fbUrl = UrlDecodeStr(SafeStr(args.fallbackStreamUrl, streamUrl))
    LaunchPlayerSession({
        subjectId: SafeInt(args.contentId, 0)
        animeTitle: UrlDecodeStr(SafeStr(args.title, "Anime"))
        episodeNumber: SafeInt(args.episode, 1)
        episodeTitle: UrlDecodeStr(SafeStr(args.episodeTitle, ""))
        streamUrl: streamUrl
        fallbackStreamUrl: fbUrl
        streamFormat: SafeStr(args.streamFormat, DetectStreamFormat(streamUrl))
        origin: SafeStr(args.origin, "online")
        resumeSec: SafeInt(args.resumeSec, 0)
        srSessionId: SafeStr(args.srSessionId, "")
        srHost: UrlDecodeStr(SafeStr(args.srHost, m.cfg.pcUrl))
        sources: [{ sourceName: "Companion Cast", origin: SafeStr(args.origin, "online"), streamUrl: streamUrl, streamFormat: DetectStreamFormat(streamUrl) }]
        subject: { id: SafeInt(args.contentId, 0), title: UrlDecodeStr(SafeStr(args.title, "Anime")), poster: "", score: "" }
        episodes: []
    })
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false

    if m.bootActive or m.phoneOfflineDlg.visible or m.pairingModal.visible or m.pairingIpKb.visible then
        return false
    end if

    if key = "back" then
        if m.inPlayer then return false
        if m.inDetails then
            ExitDetailsView()
            return true
        else if m.inSourceSync then
            onSourceSyncBack()
            return true
        else if m.inCategoryGrid then
            onCategoryBack()
            return true
        else if not m.focusOnRail then
            m.focusOnRail = true
            m.railCursorIdx = m.activeTabIdx
            UpdateRailVisuals()
            m.top.setFocus(true)
            return true
        else
            if m.activeTabIdx <> 0 then
                JumpToTab(0)
                return true
            end if
            nowSec = CreateObject("roDateTime").AsSeconds()
            if m.lastRailBackSec > 0 and (nowSec - m.lastRailBackSec) <= 3 then
                return false
            end if
            m.lastRailBackSec = nowSec
            ShowExitToast()
            return true
        end if
    else if key = "left" and not m.focusOnRail and not m.inPlayer and not m.inDetails and not m.inSourceSync then
        m.focusOnRail = true
        m.railCursorIdx = m.activeTabIdx
        UpdateRailVisuals()
        m.top.setFocus(true)
        return true
    else if m.focusOnRail and not m.inPlayer and not m.inDetails then
        if key = "up" then
            if m.railCursorIdx > 0 then
                m.railCursorIdx = m.railCursorIdx - 1
                ShowTab(m.railCursorIdx)
            end if
            return true
        else if key = "down" then
            if m.railCursorIdx < 5 then
                m.railCursorIdx = m.railCursorIdx + 1
                ShowTab(m.railCursorIdx)
            end if
            return true
        else if key = "right" or key = "OK" then
            FocusActiveView()
            return true
        else if key = "left" then
            return true
        end if
    end if
    return false
end function
