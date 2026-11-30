sub init()
    m.cfg = LoadConfig()
    m.pcOnline = false
    m.pcSuperRes = false
    m.phoneOnline = false
    m.activeTabIdx = 0
    m.inDetails = false
    m.inPlayer = false
    m.focusOnRail = false
    m.pendingPlayCtx = invalid
    m.pendingSrBaseStream = invalid

    m.railGroup = m.top.findNode("railGroup")
    m.contentArea = m.top.findNode("contentArea")
    m.peerStatusLbl = m.top.findNode("peerStatusLbl")
    m.railList = m.top.findNode("railList")
    m.toastBg = m.top.findNode("toastBg")
    m.toastLbl = m.top.findNode("toastLbl")
    m.toastTimer = m.top.findNode("toastTimer")
    m.healthTimer = m.top.findNode("healthTimer")
    m.phoneOfflineDlg = m.top.findNode("phoneOfflineDlg")

    m.exploreView = m.top.findNode("exploreView")
    m.scheduleView = m.top.findNode("scheduleView")
    m.searchView = m.top.findNode("searchView")
    m.watchlistView = m.top.findNode("watchlistView")
    m.downloadsView = m.top.findNode("downloadsView")
    m.settingsView = m.top.findNode("settingsView")
    m.detailsView = m.top.findNode("detailsView")
    m.playerView = m.top.findNode("playerView")

    m.views = [m.exploreView, m.scheduleView, m.searchView, m.watchlistView, m.downloadsView, m.settingsView]

    m.railList.observeField("itemSelected", "onRailSelected")
    m.railList.observeField("itemFocused", "onRailFocused")

    m.exploreView.observeField("selectedItem", "onAnimeSelected")
    m.scheduleView.observeField("selectedItem", "onAnimeSelected")
    m.searchView.observeField("selectedItem", "onAnimeSelected")
    m.watchlistView.observeField("selectedItem", "onAnimeSelected")
    m.searchView.observeField("searchQuery", "onSearchSubmitted")
    m.downloadsView.observeField("playDownload", "onDownloadSelected")
    m.settingsView.observeField("configUpdated", "onConfigUpdated")
    m.settingsView.observeField("refreshSourcesRequested", "onRefreshSources")

    m.detailsView.observeField("playRequested", "onPlayRequested")
    m.detailsView.observeField("downloadRequested", "onDownloadRequested")
    m.detailsView.observeField("watchlistToggled", "onWatchlistToggled")

    m.playerView.observeField("exitRequested", "onPlayerExit")
    m.playerView.observeField("switchEpisode", "onPlayerSwitchEpisode")
    m.playerView.observeField("toggleSrRequested", "onPlayerToggleSr")
    m.playerView.observeField("progressReport", "onPlayerProgressReport")

    m.phoneOfflineDlg.observeField("selectedIndex", "onPhoneOfflineChoice")
    m.phoneOfflineDlg.observeField("dismissed", "onPhoneOfflineDismissed")
    m.toastTimer.observeField("fire", "onHideToast")
    m.healthTimer.observeField("fire", "CheckCompanionHealth")

    ApplyLanguage(m.cfg.lang)
    LoadInitialData()
    CheckCompanionHealth()
    m.healthTimer.control = "start"
    FocusActiveView()
end sub

sub ApplyLanguage(lang as String)
    m.cfg.lang = lang
    railRoot = CreateObject("roSGNode", "ContentNode")
    for each k in ["navExplore", "navSchedule", "navSearch", "navWatchlist", "navDownloads", "navSettings"]
        n = railRoot.createChild("ContentNode")
        n.title = T(lang, k)
    end for
    m.railList.content = railRoot

    for each v in m.views
        v.lang = lang
    end for
    m.detailsView.lang = lang
    m.playerView.lang = lang
    UpdatePeerStatusLabel()
end sub

sub UpdatePeerStatusLabel()
    lang = m.cfg.lang
    pcTxt = T(lang, "pcOffline")
    if m.pcOnline then
        pcTxt = T(lang, "pcOnline")
        if m.pcSuperRes then pcTxt = pcTxt + " (SR)"
    end if
    phTxt = T(lang, "phoneOffline")
    if m.phoneOnline then phTxt = T(lang, "phoneOnline")
    m.peerStatusLbl.text = pcTxt + Chr(10) + phTxt
    m.detailsView.pcOnline = m.pcOnline
    m.downloadsView.pcOnline = m.pcOnline
    m.settingsView.pcOnline = m.pcOnline
    m.settingsView.phoneOnline = m.phoneOnline
    m.playerView.pcOnline = m.pcOnline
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

sub LoadInitialData()
    m.exploreView.history = RegReadJson("historyJson", [])
    m.watchlistView.localList = RegReadJson("watchlistJson", [])
    m.watchlistView.historyList = RegReadJson("historyJson", [])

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
    if m.cfg.pcUrl = "" and m.cfg.phoneUrl = "" then return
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
    m.pcOnline = (r.pcOnline = true)
    m.pcSuperRes = (r.pcSuperRes = true)
    m.phoneOnline = (r.phoneOnline = true)
    UpdatePeerStatusLabel()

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
    end if
end sub

sub onBangumiResult()
    ' Check whichever task fired
    tasks = [m.trendTask, m.calTask, m.colTask, m.searchTask, m.detailTask]
    for each tsk in tasks
        if tsk <> invalid and tsk.result <> invalid and tsk.result.action <> invalid then
            r = tsk.result
            act = r.action
            if act = "trending" and r.ok then
                m.exploreView.trending = r.items
                tsk.result = invalid
            else if act = "calendar" and r.ok then
                m.scheduleView.days = r.days
                if r.days <> invalid and r.days.Count() > 0 then
                    m.exploreView.todayAiring = r.days[0].items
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

sub ShowTab(idx as Integer)
    m.activeTabIdx = idx
    m.inDetails = false
    m.detailsView.visible = false
    for i = 0 to m.views.Count() - 1
        m.views[i].visible = (i = idx)
    end for
    if idx = 4 then RefreshLanDownloads()
end sub

sub FocusActiveView()
    m.focusOnRail = false
    if m.inPlayer then
        m.playerView.setFocus(true)
    else if m.inDetails then
        m.detailsView.callFunc("FocusContent")
    else
        m.views[m.activeTabIdx].callFunc("FocusContent")
    end if
end sub

sub onRailFocused()
    ' Keep preview lightweight; switch on select
end sub

sub onRailSelected()
    idx = m.railList.itemSelected
    ShowTab(idx)
    FocusActiveView()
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

sub onAnimeSelected(msg as Object)
    item = msg.getData()
    if item = invalid then return
    sid = SafeInt(item.id, SafeInt(item.subjectId, 0))
    m.inDetails = true
    for each v in m.views
        v.visible = false
    end for
    m.detailsView.subject = item
    m.detailsView.episodes = []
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
end sub

sub onWatchlistToggled(msg as Object)
    item = msg.getData()
    if item = invalid then return
    sid = SafeInt(item.id, 0)
    if IsInWatchlist(sid) then
        RemoveWatchlistItem(sid)
        m.detailsView.inWatchlist = false
    else
        AddWatchlistItem(item)
        m.detailsView.inWatchlist = true
    end if
    m.watchlistView.localList = RegReadJson("watchlistJson", [])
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
    m.resolverTask.subjectId = SafeInt(subObj.id, 0)
    m.resolverTask.animeTitle = SafeStr(subObj.title, "")
    m.resolverTask.originalTitle = SafeStr(subObj.originalTitle, "")
    m.resolverTask.episodeNumber = SafeInt(req.episodeNumber, 1)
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
        m.phoneOfflineDlg.title = T(m.cfg.lang, "phoneOfflinePromptTitle")
        m.phoneOfflineDlg.message = T(m.cfg.lang, "phoneOfflinePromptMsg")
        m.phoneOfflineDlg.buttons = [T(m.cfg.lang, "btnRetryPhone"), T(m.cfg.lang, "btnStreamOnline"), T(m.cfg.lang, "btnCancel")]
        m.phoneOfflineDlg.visible = true
        return
    end if

    if streams = invalid or streams.Count() = 0 then
        ShowToast(T(m.cfg.lang, "noResults"))
        return
    end if

    primary = streams[0]
    fallbackUrl = primary.streamUrl
    for each s in streams
        if s.origin = "online" then
            fallbackUrl = s.streamUrl
            exit for
        end if
    end for

    wantSr = (req.useSr = true) or (m.cfg.srMode = "on")
    if m.cfg.srMode = "off" then wantSr = false

    if wantSr and m.pcOnline and m.pcSuperRes then
        StartPlaybackWithPcSr(req, primary, fallbackUrl, streams)
    else
        LaunchPlayerSession({
            subjectId: SafeInt(req.subject.id, 0)
            animeTitle: SafeStr(req.subject.title, "")
            episodeNumber: SafeInt(req.episodeNumber, 1)
            episodeTitle: SafeStr(req.episodeTitle, "")
            streamUrl: primary.streamUrl
            fallbackStreamUrl: fallbackUrl
            streamFormat: primary.streamFormat
            origin: primary.origin
            resumeSec: SafeInt(req.resumeSec, 0)
            srSessionId: ""
            srHost: ""
            sources: streams
            subject: req.subject
            episodes: req.episodes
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
    if m.dlQueueTask.result.queuedOffline = true then
        ShowToast(T(m.cfg.lang, "downloadQueuedOffline"))
    else
        ShowToast(T(m.cfg.lang, "downloadQueued"))
    end if
end sub

sub StartPlaybackWithPcSr(req as Object, primary as Object, fallbackUrl as String, allStreams as Object)
    m.pendingSrCtx = { req: req, primary: primary, fallbackUrl: fallbackUrl, allStreams: allStreams }
    m.srTask = CreateObject("roSGNode", "CompanionTask")
    m.srTask.action = "startSr"
    m.srTask.pcUrl = m.cfg.pcUrl
    m.srTask.payload = {
        streamUrl: primary.streamUrl
        fallbackStreamUrl: fallbackUrl
        headers: {}
        preset: m.cfg.srPreset
        targetHeight: 1080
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
            subjectId: SafeInt(req.subject.id, 0)
            animeTitle: SafeStr(req.subject.title, "")
            episodeNumber: SafeInt(req.episodeNumber, 1)
            episodeTitle: SafeStr(req.episodeTitle, "")
            streamUrl: r.hlsUrl
            fallbackStreamUrl: ctx.fallbackUrl
            streamFormat: "hls"
            origin: orig
            resumeSec: SafeInt(req.resumeSec, 0)
            srSessionId: r.sessionId
            srHost: m.cfg.pcUrl
            sources: ctx.allStreams
            subject: req.subject
            episodes: req.episodes
        })
    else
        ShowToast(T(m.cfg.lang, "pcDroppedFailover"))
        LaunchPlayerSession({
            subjectId: SafeInt(req.subject.id, 0)
            animeTitle: SafeStr(req.subject.title, "")
            episodeNumber: SafeInt(req.episodeNumber, 1)
            episodeTitle: SafeStr(req.episodeTitle, "")
            streamUrl: primary.streamUrl
            fallbackStreamUrl: ctx.fallbackUrl
            streamFormat: primary.streamFormat
            origin: primary.origin
            resumeSec: SafeInt(req.resumeSec, 0)
            srSessionId: ""
            srHost: ""
            sources: ctx.allStreams
            subject: req.subject
            episodes: req.episodes
        })
    end if
end sub

sub LaunchPlayerSession(session as Object)
    m.activeSession = session
    m.inPlayer = true
    m.railGroup.visible = false
    m.contentArea.visible = false
    m.playerView.visible = true
    m.playerView.playSession = session
    m.playerView.setFocus(true)

    if session.subject <> invalid then
        SaveHistoryItem({
            subjectId: session.subjectId
            id: session.subjectId
            title: session.animeTitle
            poster: SafeStr(session.subject.poster, "")
            score: SafeStr(session.subject.score, "")
            episodeNumber: session.episodeNumber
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
    m.railGroup.visible = true
    m.contentArea.visible = true
    FocusActiveView()
end sub

sub onPlayerSwitchEpisode(msg as Object)
    delta = msg.getData()
    if m.activeSession = invalid then return
    nextEp = SafeInt(m.activeSession.episodeNumber, 1) + delta
    if nextEp < 1 then nextEp = 1
    ResolveSourcesForPlay({
        subject: m.activeSession.subject
        episodeNumber: nextEp
        episodeTitle: "Episode " + nextEp.ToStr()
        episodes: m.activeSession.episodes
        useSr: (m.activeSession.srSessionId <> "")
    })
end sub

sub onPlayerToggleSr()
    if m.activeSession = invalid then return
    if m.activeSession.srSessionId <> "" then
        LaunchPlayerSession({
            subjectId: m.activeSession.subjectId
            animeTitle: m.activeSession.animeTitle
            episodeNumber: m.activeSession.episodeNumber
            episodeTitle: m.activeSession.episodeTitle
            streamUrl: m.activeSession.fallbackStreamUrl
            fallbackStreamUrl: m.activeSession.fallbackStreamUrl
            streamFormat: DetectStreamFormat(m.activeSession.fallbackStreamUrl)
            origin: "online"
            resumeSec: 0
            srSessionId: ""
            srHost: ""
            sources: m.activeSession.sources
            subject: m.activeSession.subject
            episodes: m.activeSession.episodes
        })
    else if m.pcOnline and m.pcSuperRes then
        StartPlaybackWithPcSr({
            subject: m.activeSession.subject
            episodeNumber: m.activeSession.episodeNumber
            episodeTitle: m.activeSession.episodeTitle
            episodes: m.activeSession.episodes
        }, {
            streamUrl: m.activeSession.streamUrl
            origin: m.activeSession.origin
            streamFormat: m.activeSession.streamFormat
        }, m.activeSession.fallbackStreamUrl, m.activeSession.sources)
    else
        ShowToast(T(m.cfg.lang, "pcOffline"))
    end if
end sub

sub onPlayerProgressReport(msg as Object)
    ' Placeholder for optional Bangumi episode mark-watched sync
end sub

sub onPhoneOfflineChoice()
    idx = m.phoneOfflineDlg.selectedIndex
    m.phoneOfflineDlg.visible = false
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
    FocusActiveView()
end sub

sub onConfigUpdated(msg as Object)
    newCfg = msg.getData()
    if newCfg = invalid then return
    oldLang = m.cfg.lang
    m.cfg = newCfg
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

    if m.phoneOfflineDlg.visible then return false

    if key = "back" then
        if m.inDetails then
            m.inDetails = false
            m.detailsView.visible = false
            m.views[m.activeTabIdx].visible = true
            FocusActiveView()
            return true
        else if not m.focusOnRail then
            m.focusOnRail = true
            m.railList.setFocus(true)
            return true
        end if
    else if key = "left" and not m.focusOnRail and not m.inPlayer then
        m.focusOnRail = true
        m.railList.setFocus(true)
        return true
    else if key = "right" and m.focusOnRail then
        FocusActiveView()
        return true
    end if
    return false
end function
