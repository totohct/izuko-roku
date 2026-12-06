sub init()
    m.video = m.top.findNode("video")
    m.danmaku = m.top.findNode("danmaku")
    m.osdGroup = m.top.findNode("osdGroup")
    m.osdTopRightGroup = m.top.findNode("osdTopRightGroup")
    m.titleLbl = m.top.findNode("titleLbl")
    m.epBadgeLbl = m.top.findNode("epBadgeLbl")
    m.originBadgeDot = m.top.findNode("originBadgeDot")
    m.originBadgeLbl = m.top.findNode("originBadgeLbl")
    m.streamSpecLbl = m.top.findNode("streamSpecLbl")

    m.scrubPreviewCard = m.top.findNode("scrubPreviewCard")
    m.scrubPreviewImg = m.top.findNode("scrubPreviewImg")
    m.scrubTimeLbl = m.top.findNode("scrubTimeLbl")

    m.osdPanelBg = m.top.findNode("osdPanelBg")
    m.timeLbl = m.top.findNode("timeLbl")
    m.durLbl = m.top.findNode("durLbl")
    m.timelineActivePill = m.top.findNode("timelineActivePill")
    m.progressTrack = m.top.findNode("progressTrack")
    m.bufferedFill = m.top.findNode("bufferedFill")
    m.progressFill = m.top.findNode("progressFill")
    m.scrubThumb = m.top.findNode("scrubThumb")
    m.osdInlineHintBg = m.top.findNode("osdInlineHintBg")
    m.osdDiagGroup = m.top.findNode("osdDiagGroup")
    m.osdDiagSourceLbl = m.top.findNode("osdDiagSourceLbl")
    m.osdDiagBadgeBg = m.top.findNode("osdDiagBadgeBg")
    m.osdDiagBadgeLbl = m.top.findNode("osdDiagBadgeLbl")

    m.btns = []
    for i = 0 to 5
        s = i.ToStr()
        m.btns.Push({
            grp: m.top.findNode("btn" + s)
            bg: m.top.findNode("btn" + s + "Bg")
            icon: m.top.findNode("btn" + s + "Icon")
            lbl: m.top.findNode("btn" + s + "Lbl")
        })
    end for

    m.toastBg = m.top.findNode("toastBg")
    m.toastIcon = m.top.findNode("toastIcon")
    m.toastLbl = m.top.findNode("toastLbl")

    m.rightDrawerGroup = m.top.findNode("rightDrawerGroup")
    m.sourcePickerGroup = m.top.findNode("sourcePickerGroup")
    m.srcCountLbl = m.top.findNode("srcCountLbl")
    m.srcQuickDmkBg = m.top.findNode("srcQuickDmkBg")
    m.srcQuickDmkLbl = m.top.findNode("srcQuickDmkLbl")
    m.srcQuickSrBg = m.top.findNode("srcQuickSrBg")
    m.srcQuickSrLbl = m.top.findNode("srcQuickSrLbl")
    m.srcFooterDot = m.top.findNode("srcFooterDot")
    m.srcFooterDetail = m.top.findNode("srcFooterDetail")

    m.srcSlots = []
    for i = 0 to 5
        s = i.ToStr()
        m.srcSlots.Push({
            grp: m.top.findNode("srcSlot" + s)
            bg: m.top.findNode("srcSlot" + s + "Bg")
            dot: m.top.findNode("srcSlot" + s + "Dot")
            title: m.top.findNode("srcSlot" + s + "Title")
            badge: m.top.findNode("srcSlot" + s + "Badge")
            badgeLbl: m.top.findNode("srcSlot" + s + "BadgeLbl")
            meta: m.top.findNode("srcSlot" + s + "Meta")
        })
    end for

    m.settingsDrawerGroup = m.top.findNode("settingsDrawerGroup")
    m.setDrawerSub = m.top.findNode("setDrawerSub")
    m.srStateBadge = m.top.findNode("srStateBadge")
    m.srStateLbl = m.top.findNode("srStateLbl")
    m.srModeNodes = []
    for i = 0 to 3
        s = i.ToStr()
        m.srModeNodes.Push({ bg: m.top.findNode("srMode" + s), lbl: m.top.findNode("srMode" + s + "Lbl") })
    end for
    m.srTargetNodes = []
    for i = 0 to 1
        s = i.ToStr()
        m.srTargetNodes.Push({ bg: m.top.findNode("srTarget" + s), lbl: m.top.findNode("srTarget" + s + "Lbl") })
    end for
    m.velNodes = []
    for i = 0 to 3
        s = i.ToStr()
        m.velNodes.Push({ bg: m.top.findNode("vel" + s), lbl: m.top.findNode("vel" + s + "Lbl") })
    end for
    m.dmkToggleBtn = m.top.findNode("dmkToggleBtn")
    m.dmkToggleLbl = m.top.findNode("dmkToggleLbl")
    m.dmkOpacityBg = m.top.findNode("dmkOpacityBg")
    m.dmkOpacityLbl = m.top.findNode("dmkOpacityLbl")
    m.dmkOpacityFill = m.top.findNode("dmkOpacityFill")
    m.dmkSpdNodes = []
    for i = 0 to 2
        s = i.ToStr()
        m.dmkSpdNodes.Push({ bg: m.top.findNode("dmkSpd" + s), lbl: m.top.findNode("dmkSpd" + s + "Lbl") })
    end for
    m.dmkSclNodes = []
    for i = 0 to 3
        s = i.ToStr()
        m.dmkSclNodes.Push({ bg: m.top.findNode("dmkScl" + s), lbl: m.top.findNode("dmkScl" + s + "Lbl") })
    end for
    m.setFooterDot = m.top.findNode("setFooterDot")
    m.setFooterStatusLbl = m.top.findNode("setFooterStatusLbl")

    m.upNextGroup = m.top.findNode("upNextGroup")
    m.upNextTimerLbl = m.top.findNode("upNextTimerLbl")
    m.upNextThumb = m.top.findNode("upNextThumb")
    m.upNextEpLbl = m.top.findNode("upNextEpLbl")
    m.upNextTitleLbl = m.top.findNode("upNextTitleLbl")
    m.upNextSubLbl = m.top.findNode("upNextSubLbl")
    m.btnUpNextPlayBg = m.top.findNode("btnUpNextPlayBg")
    m.btnUpNextPlayLbl = m.top.findNode("btnUpNextPlayLbl")
    m.btnUpNextCreditsBg = m.top.findNode("btnUpNextCreditsBg")
    m.btnUpNextCreditsLbl = m.top.findNode("btnUpNextCreditsLbl")
    m.upNextLegend = m.top.findNode("upNextLegend")

    m.failoverDlg = m.top.findNode("failoverDlg")

    m.osdTimer = m.top.findNode("osdTimer")
    m.heartbeatTimer = m.top.findNode("heartbeatTimer")
    m.probeTimer = m.top.findNode("probeTimer")
    m.toastTimer = m.top.findNode("toastTimer")
    m.upNextTimer = m.top.findNode("upNextTimer")

    ' Persisted settings state
    m.playbackRate = 1.0
    LoadDanmakuPrefs()

    m.btnIdx = 1
    m.focusOnTimeline = false
    m.osdVisible = true
    m.activeDrawer = "" ' "" | "sources" | "settings"
    m.srcCursor = 0
    m.srcWindowStart = 0
    m.activeSourceIdx = 0
    m.setRow = 0
    m.setCol = 0

    m.upNextDismissed = false
    m.upNextCountdown = 8
    m.upNextFocusIdx = 0

    m.lastKnownPosition = 0.0
    m.lastReportedBucket = -1
    m.scrubPreviewSec = -1.0
    m.pendingSeek = 0.0
    m.missedHeartbeats = 0
    m.activeStreamUrl = ""
    m.activeOrigin = "online"
    m.activeSourceName = "Direct Stream"
    m.activeHeaders = invalid
    m.fallbackStreamUrl = ""
    m.fallbackHeaders = invalid
    m.srSessionId = ""
    m.srHost = ""
    m.sessionData = invalid
    m.didFailoverFromPc = false
    m.pcReconnectNotified = false
    m.pcReconnectToastVisible = false

    m.video.observeField("state", "onVideoState")
    m.video.observeField("position", "onVideoPosition")
    m.osdTimer.observeField("fire", "HideOsd")
    m.toastTimer.observeField("fire", "HideToast")
    m.heartbeatTimer.observeField("fire", "onHeartbeatFire")
    m.probeTimer.observeField("fire", "onProbePcFire")
    m.upNextTimer.observeField("fire", "onUpNextTick")
    m.failoverDlg.observeField("selectedIndex", "onFailoverDlgSelected")
    m.failoverDlg.observeField("dismissed", "onFailoverDlgDismissed")
    SyncActiveStreamState()
end sub

sub SyncActiveStreamState()
    isSr = (m.srSessionId <> "")
    m.top.srActive = isSr
    m.top.activeStreamState = {
        srActive: isSr
        srSessionId: m.srSessionId
        streamUrl: m.activeStreamUrl
        headers: m.activeHeaders
        origin: m.activeOrigin
        fallbackStreamUrl: m.fallbackStreamUrl
        fallbackHeaders: m.fallbackHeaders
        sourceName: m.activeSourceName
    }
end sub

sub FocusContent()
    ShowOsd()
    m.top.setFocus(true)
end sub

function LocStr(lang as String, enText as String, zhText as String) as String
    if lang = "zh-TW" or lang = "zh-CN" or lang = "ja" then return zhText
    return enText
end function

sub onLangChanged()
    UpdateOriginBadge()
    UpdateButtons()
    RefreshSettingsDrawer()
end sub

sub onPcOnlineChanged()
    if m.top.pcOnline and m.didFailoverFromPc and not m.pcReconnectNotified then
        m.pcReconnectNotified = true
        m.pcReconnectToastVisible = true
        ShowToast(LocStr(m.top.lang, "PC is back online — press [▲ UP] to re-enable Anime4K · 電腦已重新連線", "電腦已重新連線 — 按 [▲ UP] 重新開啟 Anime4K 超解像"), "emerald")
    end if
    if m.activeDrawer = "settings" then RefreshSettingsDrawer()
    if m.activeDrawer = "sources" then RefreshSourcePickerDrawer()
end sub

sub LoadDanmakuPrefs()
    dmkRaw = LCase(RegRead("danmakuEnabled", "on"))
    m.danmakuEnabled = (dmkRaw <> "false" and dmkRaw <> "off" and dmkRaw <> "0")
    opVal = Val(RegRead("danmakuOpacity", "85"))
    if opVal > 1.0 and opVal <= 100.0 then opVal = opVal / 100.0
    if opVal < 0.25 or opVal > 1.0 then opVal = 0.85
    m.danmakuOpacity = opVal
    m.danmakuSpeedScale = Val(RegRead("danmakuSpeed", "1.0"))
    if m.danmakuSpeedScale < 0.5 or m.danmakuSpeedScale > 2.0 then m.danmakuSpeedScale = 1.0
    m.danmakuFontScale = Val(RegRead("danmakuScale", "1.0"))
    if m.danmakuFontScale < 0.6 or m.danmakuFontScale > 1.8 then m.danmakuFontScale = 1.0
    m.srPreset = RegRead("srPreset", "heavy")
    m.srTarget = RegRead("srTarget", "1080p")
    ApplyDanmakuStyle()
end sub

sub ApplyDanmakuStyle()
    m.danmaku.enabled = m.danmakuEnabled
    m.danmaku.opacity = m.danmakuOpacity
    m.danmaku.speedScale = m.danmakuSpeedScale
    m.danmaku.fontScale = m.danmakuFontScale
end sub

sub SaveDanmakuStyle()
    RegWrite("danmakuEnabled", IIfStr(m.danmakuEnabled, "on", "off"))
    RegWrite("danmakuOpacity", Int(m.danmakuOpacity * 100.0 + 0.5).ToStr())
    RegWrite("danmakuSpeed", m.danmakuSpeedScale.ToStr())
    RegWrite("danmakuScale", m.danmakuFontScale.ToStr())
end sub

function IIfStr(cond as Boolean, aVal as String, bVal as String) as String
    if cond then return aVal
    return bVal
end function

sub onPlaySessionSet()
    s = m.top.playSession
    if s = invalid then return
    LoadDanmakuPrefs()
    m.sessionData = s
    m.activeStreamUrl = SafeStr(s.streamUrl, "")
    m.activeOrigin = SafeStr(s.origin, "online")
    m.activeHeaders = s.headers
    m.fallbackStreamUrl = SafeStr(s.fallbackStreamUrl, "")
    m.fallbackHeaders = s.fallbackHeaders
    m.srSessionId = SafeStr(s.srSessionId, "")
    m.srHost = SafeStr(s.srHost, "")
    resumePos = SafeInt(s.resumeSec, 0)
    m.top.currentPosition = resumePos
    m.lastKnownPosition = resumePos * 1.0
    m.lastReportedBucket = -1
    m.scrubPreviewSec = -1.0
    m.pendingSeek = m.lastKnownPosition
    m.missedHeartbeats = 0
    m.didFailoverFromPc = false
    m.pcReconnectNotified = false
    m.pcReconnectToastVisible = false
    m.focusOnTimeline = false
    m.btnIdx = 1
    m.activeDrawer = ""
    m.rightDrawerGroup.visible = false
    m.sourcePickerGroup.visible = false
    m.settingsDrawerGroup.visible = false
    m.upNextDismissed = false
    m.upNextGroup.visible = false
    m.upNextLegend.visible = false
    m.upNextTimer.control = "stop"
    m.failoverDlg.visible = false
    m.toastBg.visible = false
    m.scrubPreviewCard.visible = false

    m.activeSourceName = SafeStr(s.preferredSourceName, "")
    if m.activeSourceName = "" and s.sources <> invalid and Type(s.sources) = "roArray" and s.sources.Count() > 0 then
        m.activeSourceName = SafeStr(s.sources[0].sourceName, "Direct Stream")
    end if
    if m.activeSourceName = "" then m.activeSourceName = "Direct Stream"
    m.activeSourceIdx = 0
    SyncActiveStreamState()

    epNum = SafeInt(s.episodeNumber, 1)
    epTitle = SafeStr(s.episodeTitle, "")
    aTitle = SafeStr(s.animeTitle, "Anime")
    if epTitle <> "" then
        m.titleLbl.text = aTitle + " · " + epTitle
    else
        m.titleLbl.text = aTitle
    end if
    m.epBadgeLbl.text = "EPISODE " + epNum.ToStr()

    thumbUri = ""
    if s.subject <> invalid then thumbUri = SafeStr(s.subject.poster, "")
    if thumbUri <> "" then
        m.scrubPreviewImg.uri = thumbUri
        m.upNextThumb.uri = thumbUri
    else
        m.scrubPreviewImg.uri = "pkg:/images/poster_placeholder.png"
        m.upNextThumb.uri = "pkg:/images/poster_placeholder.png"
    end if

    fmtTxt = UCase(SafeStr(s.streamFormat, DetectStreamFormat(m.activeStreamUrl)))
    if m.srSessionId <> "" then
        m.streamSpecLbl.text = fmtTxt + " · Anime4K"
    else
        m.streamSpecLbl.text = fmtTxt + " · Direct"
    end if

    UpdateOriginBadge()
    UpdateTimelineGeometry()
    UpdateButtons()
    StartVideoPlayback(m.activeStreamUrl, SafeStr(s.streamFormat, ""), m.activeHeaders)
    LoadDanmaku(SafeInt(s.subjectId, 0), epNum)

    if m.srSessionId <> "" and m.srHost <> "" then
        m.heartbeatTimer.control = "start"
        m.probeTimer.control = "stop"
    else
        m.heartbeatTimer.control = "stop"
    end if
    ShowOsd()
    m.top.setFocus(true)
end sub

sub StartVideoPlayback(url as String, fmt as String, headers = invalid as Dynamic)
    if url = "" then return
    if fmt = "" then fmt = DetectStreamFormat(url)
    content = CreateObject("roSGNode", "ContentNode")
    content.url = url
    content.streamFormat = fmt
    content.title = m.titleLbl.text
    if headers <> invalid and Type(headers) = "roAssociativeArray" then
        cleanHdrs = {}
        for each hk in headers
            hv = SafeStr(headers[hk], "")
            if hv <> "" then cleanHdrs[hk] = hv
        end for
        if cleanHdrs.Count() > 0 then
            content.HttpHeaders = cleanHdrs
        end if
    end if

    m.video.setCertificatesFile("common:/certs/ca-bundle.crt")
    m.video.initClientCertificates()
    m.video.content = content
    m.video.control = "play"
end sub

sub LoadDanmaku(sid as Integer, epNum as Integer)
    if sid <= 0 then
        m.danmaku.comments = []
        return
    end if
    cfg = LoadConfig()
    m.dmkTask = CreateObject("roSGNode", "DanmakuTask")
    m.dmkTask.subjectId = sid
    m.dmkTask.episodeNumber = epNum
    m.dmkTask.appId = cfg.dandanAppId
    m.dmkTask.appSecret = cfg.dandanAppSecret
    m.dmkTask.observeField("comments", "onDanmakuLoaded")
    m.dmkTask.control = "run"
end sub

sub onDanmakuLoaded()
    if m.dmkTask <> invalid then
        m.danmaku.comments = m.dmkTask.comments
    end if
end sub

sub UpdateOriginBadge()
    lang = SafeStr(m.top.lang, "en")
    if m.activeOrigin = "pc_sr" then
        m.originBadgeLbl.text = T(lang, "originPcSr")
        m.originBadgeDot.blendColor = "0x34D399FF"
    else if m.activeOrigin = "phone_pc_sr" then
        m.originBadgeLbl.text = T(lang, "originPhonePcSr")
        m.originBadgeDot.blendColor = "0x34D399FF"
    else if m.activeOrigin = "pc_download" then
        m.originBadgeLbl.text = T(lang, "originPcDl")
        m.originBadgeDot.blendColor = "0x34D399FF"
    else if m.activeOrigin = "phone_download" then
        m.originBadgeLbl.text = T(lang, "originPhoneDl")
        m.originBadgeDot.blendColor = "0x6C8CFFFF"
    else
        m.originBadgeLbl.text = T(lang, "originOnline")
        m.originBadgeDot.blendColor = "0x6C8CFFFF"
    end if
    m.osdDiagSourceLbl.text = m.activeSourceName
    if m.srSessionId <> "" then
        m.osdDiagBadgeBg.uri = "pkg:/images/ui/pill_emerald.9.png"
        m.osdDiagBadgeLbl.color = "0x34D399FF"
        m.osdDiagBadgeLbl.text = "ROCm SR"
    else if m.activeOrigin = "pc_download" or m.activeOrigin = "phone_download" then
        m.osdDiagBadgeBg.uri = "pkg:/images/ui/pill_emerald.9.png"
        m.osdDiagBadgeLbl.color = "0x34D399FF"
        m.osdDiagBadgeLbl.text = "0ms LOCAL"
    else
        m.osdDiagBadgeBg.uri = "pkg:/images/ui/pill_glass.9.png"
        m.osdDiagBadgeLbl.color = "0xCBD5E1FF"
        m.osdDiagBadgeLbl.text = "DIRECT"
    end if
end sub

sub UpdateTimelineGeometry()
    drawerOpen = m.rightDrawerGroup.visible
    panelW = 1824
    if drawerOpen then panelW = 1362
    m.osdPanelBg.width = panelW
    m.osdTopRightGroup.visible = (not drawerOpen)
    m.osdInlineHintBg.visible = (not drawerOpen)
    m.osdDiagGroup.translation = [panelW - 390, 73]

    m.durLbl.translation = [panelW - 118, 14]

    trackX = 170
    if m.focusOnTimeline then
        trackX = 352
        m.timelineActivePill.visible = true
    else
        m.timelineActivePill.visible = false
    end if
    trackW = panelW - trackX - 134
    if trackW < 240 then trackW = 240

    trackH = 10
    fillCol = "0x6C8CFFFF"
    thumbCol = "0xFFFFFFFF"
    if m.focusOnTimeline then
        trackH = 12
        fillCol = "0xFFD166FF"
        thumbCol = "0xFFD166FF"
        m.timeLbl.color = "0xFFD166FF"
    else
        m.timeLbl.color = "0xFFFFFFFF"
    end if

    m.progressTrack.translation = [trackX, 25]
    m.progressTrack.width = trackW
    m.progressTrack.height = trackH

    m.bufferedFill.translation = [trackX, 25]
    m.bufferedFill.height = trackH

    m.progressFill.translation = [trackX, 25]
    m.progressFill.height = trackH
    m.progressFill.color = fillCol
    m.scrubThumb.blendColor = thumbCol

    dur = m.video.duration
    dispPos = m.video.position
    if m.scrubPreviewSec >= 0.0 then dispPos = m.scrubPreviewSec
    if dispPos < 0 then dispPos = 0

    pct = 0.0
    if dur > 0 then pct = dispPos / dur
    if pct < 0.0 then pct = 0.0
    if pct > 1.0 then pct = 1.0

    fillW = Int(pct * trackW)
    if fillW < 8 then fillW = 8
    if fillW > trackW then fillW = trackW
    m.progressFill.width = fillW

    bufW = Int((pct + 0.12) * trackW)
    if bufW > trackW then bufW = trackW
    m.bufferedFill.width = bufW

    m.scrubThumb.translation = [trackX + fillW - 10, 20]

    if (m.focusOnTimeline or m.scrubPreviewSec >= 0.0) and m.osdVisible and not drawerOpen then
        m.scrubPreviewCard.visible = true
        m.scrubTimeLbl.text = FormatSecondsMMSS(Int(dispPos))
        thumbAbsX = 48 + trackX + fillW
        cardX = thumbAbsX - 114
        maxX = 48 + panelW - 228
        if cardX < 48 then cardX = 48
        if cardX > maxX then cardX = maxX
        m.scrubPreviewCard.translation = [cardX, 750]
    else
        m.scrubPreviewCard.visible = false
    end if
end sub

sub UpdateButtons()
    lang = SafeStr(m.top.lang, "en")
    if m.video.state = "paused" then
        m.btns[1].icon.uri = "pkg:/images/icons/play_arrow.png"
    else
        m.btns[1].icon.uri = "pkg:/images/icons/pause.png"
    end if

    if m.danmakuEnabled then
        m.btns[3].lbl.text = LocStr(lang, "彈幕 ON", "彈幕 開")
        m.btns[3].icon.blendColor = "0x34D399FF"
    else
        m.btns[3].lbl.text = LocStr(lang, "彈幕 OFF", "彈幕 關")
        m.btns[3].icon.blendColor = "0x94A3B8FF"
    end if

    if m.srSessionId <> "" then
        m.btns[4].lbl.text = "Anime4K ON · 彈幕"
    else
        m.btns[4].lbl.text = "ROCm SR / 彈幕"
    end if
    m.btns[5].lbl.text = LocStr(lang, "Sources", "切換片源")

    ' Circle icon buttons 0..2
    for i = 0 to 2
        b = m.btns[i]
        isFoc = (not m.focusOnTimeline and m.activeDrawer = "" and m.btnIdx = i)
        if isFoc then
            b.bg.blendColor = "0x6C8CFFFF"
            b.icon.blendColor = "0x090B10FF"
            b.grp.scale = [1.08, 1.08]
        else
            if i = 1 then
                b.bg.blendColor = "0x273147FF"
                b.icon.blendColor = "0xFFFFFFFF"
            else
                b.bg.blendColor = "0x1E2536FF"
                b.icon.blendColor = "0xCBD5E1FF"
            end if
            b.grp.scale = [1.0, 1.0]
        end if
    end for

    ' Pill buttons 3..5
    for i = 3 to 5
        b = m.btns[i]
        isFoc = (not m.focusOnTimeline and m.activeDrawer = "" and m.btnIdx = i)
        if isFoc then
            b.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            b.lbl.color = "0x090B10FF"
            b.icon.blendColor = "0x090B10FF"
            b.grp.scale = [1.03, 1.03]
        else
            b.bg.uri = "pkg:/images/ui/pill_surface.9.png"
            b.lbl.color = "0xFFFFFFFF"
            if i = 3 then
                b.icon.blendColor = IIfStr(m.danmakuEnabled, "0x34D399FF", "0x94A3B8FF")
            else if i = 4 then
                b.icon.blendColor = IIfStr(m.srSessionId <> "", "0x34D399FF", "0x6C8CFFFF")
            else
                b.icon.blendColor = "0xCBD5E1FF"
            end if
            b.grp.scale = [1.0, 1.0]
        end if
    end for

    UpdateTimelineGeometry()
end sub

sub ShowOsd()
    if m.upNextGroup.visible then return
    m.osdVisible = true
    m.osdGroup.visible = true
    m.osdTimer.control = "stop"
    if m.video.state <> "paused" and m.activeDrawer = "" then
        m.osdTimer.control = "start"
    end if
    UpdateTimelineGeometry()
end sub

sub HideOsd()
    if m.video.state = "paused" or m.activeDrawer <> "" then return
    m.osdVisible = false
    m.osdGroup.visible = false
    m.scrubPreviewSec = -1.0
    m.scrubPreviewCard.visible = false
end sub

sub ShowToast(msg as String, tone = "glass" as String)
    m.toastLbl.text = msg
    if tone = "emerald" then
        m.toastBg.uri = "pkg:/images/ui/pill_emerald.9.png"
        m.toastIcon.uri = "pkg:/images/icons/desktop_windows.png"
        m.toastIcon.blendColor = "0x34D399FF"
        m.toastLbl.color = "0xECFDF5FF"
    else if tone = "amber" then
        m.toastBg.uri = "pkg:/images/ui/pill_amber.9.png"
        m.toastIcon.uri = "pkg:/images/icons/warning.png"
        m.toastIcon.blendColor = "0xFBBF24FF"
        m.toastLbl.color = "0xFDE68AFF"
    else
        m.toastBg.uri = "pkg:/images/ui/pill_glass.9.png"
        m.toastIcon.uri = "pkg:/images/icons/info.png"
        m.toastIcon.blendColor = "0x6C8CFFFF"
        m.toastLbl.color = "0xFFFFFFFF"
    end if
    m.toastBg.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub HideToast()
    m.toastBg.visible = false
    m.pcReconnectToastVisible = false
end sub

function HasNextEpisode() as Boolean
    if m.sessionData = invalid then return false
    curEp = SafeInt(m.sessionData.episodeNumber, 1)
    eps = m.sessionData.episodes
    if eps <> invalid and Type(eps) = "roArray" and eps.Count() > 0 then
        for each ep in eps
            if ep <> invalid and SafeInt(ep.sort, 0) > curEp then return true
        end for
        return false
    end if
    if m.sessionData.subject <> invalid then
        totalEps = SafeInt(m.sessionData.subject.eps, 0)
        if totalEps > curEp then return true
    end if
    return false
end function

sub ShowUpNextCard()
    if m.sessionData = invalid then return
    curEp = SafeInt(m.sessionData.episodeNumber, 1)
    nextEp = curEp + 1
    nextTitle = "Episode " + nextEp.ToStr()
    if m.sessionData.episodes <> invalid and Type(m.sessionData.episodes) = "roArray" then
        for each ep in m.sessionData.episodes
            if ep <> invalid and SafeInt(ep.sort, -1) = nextEp and SafeStr(ep.title, "") <> "" then
                nextTitle = ep.title
                exit for
            end if
        end for
    end if

    m.upNextCountdown = 8
    m.upNextFocusIdx = 0
    m.upNextEpLbl.text = "EP " + nextEp.ToStr()
    m.upNextTitleLbl.text = SafeStr(m.sessionData.animeTitle, "Anime")
    m.upNextSubLbl.text = nextTitle
    m.osdGroup.visible = false
    m.osdVisible = false
    m.upNextGroup.visible = true
    m.upNextLegend.visible = true
    UpdateUpNextVisuals()
    m.upNextTimer.control = "stop"
    m.upNextTimer.control = "start"
end sub

sub DismissUpNext(markDismissed as Boolean)
    m.upNextTimer.control = "stop"
    m.upNextGroup.visible = false
    m.upNextLegend.visible = false
    if markDismissed then m.upNextDismissed = true
end sub

sub UpdateUpNextVisuals()
    secStr = m.upNextCountdown.ToStr()
    if m.upNextCountdown < 10 then secStr = "0" + secStr
    m.upNextTimerLbl.text = secStr + "s"
    m.btnUpNextPlayLbl.text = "Play Now (" + secStr + "s)"
    if m.upNextFocusIdx = 0 then
        m.btnUpNextPlayBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.btnUpNextPlayLbl.color = "0x090B10FF"
        m.btnUpNextCreditsBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.btnUpNextCreditsLbl.color = "0xE2E8F0FF"
    else
        m.btnUpNextPlayBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.btnUpNextPlayLbl.color = "0xFFFFFFFF"
        m.btnUpNextCreditsBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.btnUpNextCreditsLbl.color = "0x090B10FF"
    end if
end sub

sub onUpNextTick()
    if not m.upNextGroup.visible then
        m.upNextTimer.control = "stop"
        return
    end if
    m.upNextCountdown = m.upNextCountdown - 1
    if m.upNextCountdown <= 0 then
        DismissUpNext(true)
        StopActiveSrSession()
        m.top.switchEpisode = 1
        return
    end if
    UpdateUpNextVisuals()
end sub

sub onVideoPosition()
    vidPos = m.video.position
    dur = m.video.duration
    if vidPos > 0 then
        m.lastKnownPosition = vidPos
        m.top.currentPosition = Int(vidPos)
    end if
    m.danmaku.position = vidPos

    if not m.focusOnTimeline and m.scrubPreviewSec >= 0.0 and Abs(vidPos - m.scrubPreviewSec) <= 3.0 then
        m.scrubPreviewSec = -1.0
    end if
    if not m.focusOnTimeline and m.scrubPreviewSec < 0.0 then
        m.timeLbl.text = FormatSecondsMMSS(Int(vidPos))
    end if
    m.durLbl.text = FormatSecondsMMSS(Int(dur))
    if m.osdVisible then UpdateTimelineGeometry()

    if dur > 90 and (dur - vidPos) <= 20 and (dur - vidPos) > 1 and not m.upNextDismissed and not m.upNextGroup.visible and m.activeDrawer = "" and not m.failoverDlg.visible and HasNextEpisode() then
        ShowUpNextCard()
    end if

    if m.sessionData <> invalid and vidPos >= 10 then
        bucket = Int(vidPos / 10)
        if bucket <> m.lastReportedBucket then
            m.lastReportedBucket = bucket
            m.top.progressReport = {
                subjectId: SafeInt(m.sessionData.subjectId, 0)
                episodeNumber: SafeInt(m.sessionData.episodeNumber, 1)
                positionSec: Int(vidPos)
                durationSec: Int(dur)
                episodeTitle: SafeStr(m.sessionData.episodeTitle, "")
            }
        end if
    end if
end sub

sub onVideoState()
    st = m.video.state
    m.danmaku.paused = (st = "paused" or st = "buffering" or st = "stopped" or st = "error")
    UpdateButtons()

    if st = "playing" and m.pendingSeek > 3.0 then
        seekTarget = m.pendingSeek
        m.pendingSeek = 0.0
        m.video.seek = seekTarget
    else if st = "finished" then
        DismissUpNext(true)
        StopActiveSrSession()
        m.top.switchEpisode = 1
    else if st = "error" then
        HandleStreamDisconnect()
    end if
end sub

sub HandleStreamDisconnect()
    lang = SafeStr(m.top.lang, "en")
    if m.srSessionId <> "" and m.fallbackStreamUrl <> "" and m.fallbackStreamUrl <> m.activeStreamUrl then
        m.srSessionId = ""
        m.heartbeatTimer.control = "stop"
        m.didFailoverFromPc = true
        m.probeTimer.control = "start"
        m.activeStreamUrl = m.fallbackStreamUrl
        m.activeOrigin = "online"
        m.activeHeaders = m.fallbackHeaders
        SyncActiveStreamState()
        UpdateOriginBadge()
        UpdateButtons()
        m.pendingSeek = m.lastKnownPosition
        ShowToast(T(lang, "pcDroppedFailover") + " (" + FormatSecondsMMSS(Int(m.lastKnownPosition)) + ")", "amber")
        StartVideoPlayback(m.fallbackStreamUrl, DetectStreamFormat(m.fallbackStreamUrl), m.fallbackHeaders)
        return
    end if

    if m.activeOrigin = "phone_download" and m.fallbackStreamUrl <> "" and m.fallbackStreamUrl <> m.activeStreamUrl then
        m.activeStreamUrl = m.fallbackStreamUrl
        m.activeOrigin = "online"
        m.activeHeaders = m.fallbackHeaders
        SyncActiveStreamState()
        UpdateOriginBadge()
        m.pendingSeek = m.lastKnownPosition
        ShowToast(T(lang, "phoneDroppedFailover") + " (" + FormatSecondsMMSS(Int(m.lastKnownPosition)) + ")", "amber")
        StartVideoPlayback(m.fallbackStreamUrl, DetectStreamFormat(m.fallbackStreamUrl), m.fallbackHeaders)
        return
    end if

    if m.activeOrigin = "phone_download" then
        if m.sessionData <> invalid then
            m.failoverDlg.animeTitle = SafeStr(m.sessionData.animeTitle, "")
            m.failoverDlg.episodeLabel = "EPISODE " + SafeInt(m.sessionData.episodeNumber, 1).ToStr()
            m.failoverDlg.episodeTitle = SafeStr(m.sessionData.episodeTitle, "")
            if m.sessionData.subject <> invalid then
                m.failoverDlg.thumbnailUrl = SafeStr(m.sessionData.subject.poster, "")
            end if
        end if
        m.failoverDlg.title = T(lang, "phoneOfflinePromptTitle")
        m.failoverDlg.message = T(lang, "phoneOfflinePromptMsg")
        m.failoverDlg.buttons = [T(lang, "btnRetryPhone"), T(lang, "btnStreamOnline"), T(lang, "btnCancel")]
        m.failoverDlg.visible = true
    end if
end sub

sub onHeartbeatFire()
    if m.srSessionId = "" or m.srHost = "" then return
    m.hbTask = CreateObject("roSGNode", "CompanionTask")
    m.hbTask.action = "heartbeatSr"
    m.hbTask.pcUrl = m.srHost
    m.hbTask.payload = { sessionId: m.srSessionId, srHost: m.srHost }
    m.hbTask.observeField("result", "onHeartbeatResult")
    m.hbTask.control = "run"
end sub

sub onHeartbeatResult()
    if m.hbTask = invalid then return
    res = m.hbTask.result
    if res = invalid or not res.ok then
        m.missedHeartbeats = m.missedHeartbeats + 1
        if m.missedHeartbeats >= 2 then
            HandleStreamDisconnect()
        end if
        return
    end if
    m.missedHeartbeats = 0
    if res.data <> invalid and SafeStr(res.data.status, "") = "fallback" then
        fb = SafeStr(res.data.fallbackStreamUrl, m.fallbackStreamUrl)
        if fb <> "" then
            m.fallbackStreamUrl = fb
            HandleStreamDisconnect()
        end if
    end if
end sub

sub onProbePcFire()
    if not m.didFailoverFromPc or m.pcReconnectNotified then return
    cfg = LoadConfig()
    if cfg.pcUrl = "" then return
    m.probeTask = CreateObject("roSGNode", "CompanionTask")
    m.probeTask.action = "health"
    m.probeTask.pcUrl = cfg.pcUrl
    m.probeTask.observeField("result", "onProbePcResult")
    m.probeTask.control = "run"
end sub

sub onProbePcResult()
    if m.probeTask = invalid or m.probeTask.result = invalid then return
    if m.probeTask.result.pcOnline = true and not m.pcReconnectNotified then
        m.pcReconnectNotified = true
        m.pcReconnectToastVisible = true
        ShowToast(LocStr(m.top.lang, "PC is back online — press [▲ UP] to re-enable Anime4K · 電腦已重新連線", "電腦已重新連線 — 按 [▲ UP] 重新開啟 Anime4K 超解像"), "emerald")
    end if
end sub

sub StopActiveSrSession()
    m.heartbeatTimer.control = "stop"
    m.probeTimer.control = "stop"
    if m.srSessionId <> "" and m.srHost <> "" then
        tsk = CreateObject("roSGNode", "CompanionTask")
        tsk.action = "stopSr"
        tsk.pcUrl = m.srHost
        tsk.payload = { sessionId: m.srSessionId, srHost: m.srHost }
        tsk.control = "run"
        m.srSessionId = ""
    end if
    SyncActiveStreamState()
end sub

' ==================== SCREEN 08: SOURCE PICKER DRAWER ====================

sub OpenSourcePicker()
    if m.sessionData = invalid or m.sessionData.sources = invalid then
        ShowToast(LocStr(m.top.lang, "No alternative streams resolved", "目前沒有其他可用路線"), "glass")
        return
    end if
    if Type(m.sessionData.sources) <> "roArray" or m.sessionData.sources.Count() = 0 then return
    m.activeDrawer = "sources"
    m.rightDrawerGroup.visible = true
    m.sourcePickerGroup.visible = true
    m.settingsDrawerGroup.visible = false
    m.scrubPreviewCard.visible = false
    m.focusOnTimeline = false
    m.srcCursor = m.activeSourceIdx
    m.srcWindowStart = 0
    m.osdTimer.control = "stop"
    RefreshSourcePickerDrawer()
    UpdateButtons()
    m.top.setFocus(true)
end sub

sub RefreshSourcePickerDrawer()
    srcs = []
    if m.sessionData <> invalid and m.sessionData.sources <> invalid and Type(m.sessionData.sources) = "roArray" then
        srcs = m.sessionData.sources
    end if
    cnt = srcs.Count()
    m.srcCountLbl.text = cnt.ToStr() + " FOUND"

    if m.srcCursor < cnt then
        if m.srcCursor < m.srcWindowStart then m.srcWindowStart = m.srcCursor
        if m.srcCursor >= m.srcWindowStart + 6 then m.srcWindowStart = m.srcCursor - 5
        if m.srcWindowStart < 0 then m.srcWindowStart = 0
    end if

    visCnt = cnt - m.srcWindowStart
    if visCnt > 6 then visCnt = 6

    for i = 0 to 5
        slot = m.srcSlots[i]
        sIdx = m.srcWindowStart + i
        if sIdx < cnt then
            s = srcs[sIdx]
            slot.grp.visible = true
            isCur = (sIdx = m.activeSourceIdx)
            isFoc = (m.srcCursor = sIdx)
            slot.title.text = SafeStr(s.sourceName, "Source")
            fmt = UCase(SafeStr(s.streamFormat, DetectStreamFormat(SafeStr(s.streamUrl, ""))))
            orig = SafeStr(s.origin, "online")
            slot.meta.text = fmt + " · " + orig
            if isCur then
                slot.dot.blendColor = "0x34D399FF"
                slot.badge.uri = "pkg:/images/ui/pill_emerald.9.png"
                slot.badgeLbl.color = "0x34D399FF"
                slot.badgeLbl.text = "ACTIVE"
            else
                slot.dot.blendColor = "0x6C8CFFFF"
                slot.badge.uri = "pkg:/images/ui/pill_glass.9.png"
                slot.badgeLbl.color = "0xCBD5E1FF"
                slot.badgeLbl.text = fmt
            end if
            if isFoc then
                slot.bg.uri = "pkg:/images/ui/section_focus.9.png"
            else
                slot.bg.uri = "pkg:/images/ui/section_bg.9.png"
            end if
        else
            slot.grp.visible = false
        end if
    end for

    if m.danmakuEnabled then
        m.srcQuickDmkLbl.text = "即時彈幕 ON"
    else
        m.srcQuickDmkLbl.text = "即時彈幕 OFF"
    end if
    if m.srcCursor = cnt then
        m.srcQuickDmkBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.srcQuickDmkLbl.color = "0x090B10FF"
    else
        m.srcQuickDmkBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.srcQuickDmkLbl.color = "0xFFFFFFFF"
    end if

    if m.srcCursor = cnt + 1 then
        m.srcQuickSrBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.srcQuickSrLbl.color = "0x090B10FF"
    else
        m.srcQuickSrBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.srcQuickSrLbl.color = "0xFFFFFFFF"
    end if

    if m.top.pcOnline then
        m.srcFooterDot.blendColor = "0x34D399FF"
        m.srcFooterDetail.text = SafeStr(m.top.pcName, "HCT TV PC") + " online · Failover & GPU SR ready."
    else
        m.srcFooterDot.blendColor = "0xFBBF24FF"
        m.srcFooterDetail.text = "Standalone direct stream mode · 5 sources active."
    end if
end sub

sub SwitchToSourceIndex(sIdx as Integer)
    if m.sessionData = invalid or m.sessionData.sources = invalid then return
    srcs = m.sessionData.sources
    if sIdx < 0 or sIdx >= srcs.Count() then return
    CloseDrawer()
    StopActiveSrSession()
    m.activeSourceIdx = sIdx
    s = srcs[sIdx]
    m.activeStreamUrl = SafeStr(s.streamUrl, "")
    m.activeOrigin = SafeStr(s.origin, "online")
    m.activeSourceName = SafeStr(s.sourceName, "Source")
    m.activeHeaders = s.headers
    m.fallbackStreamUrl = m.activeStreamUrl
    m.fallbackHeaders = s.headers
    m.pendingSeek = m.lastKnownPosition
    SyncActiveStreamState()
    UpdateOriginBadge()
    UpdateButtons()
    StartVideoPlayback(m.activeStreamUrl, SafeStr(s.streamFormat, ""), m.activeHeaders)
    ShowToast(LocStr(m.top.lang, "Switched source: ", "已切換片源: ") + m.activeSourceName, "glass")
end sub

' ==================== SCREEN 09: ANIME4K & DANMAKU DRAWER ====================

sub OpenSettingsDrawer()
    m.activeDrawer = "settings"
    m.rightDrawerGroup.visible = true
    m.sourcePickerGroup.visible = false
    m.settingsDrawerGroup.visible = true
    m.scrubPreviewCard.visible = false
    m.focusOnTimeline = false
    m.setRow = 0
    m.setCol = 0
    m.osdTimer.control = "stop"
    RefreshSettingsDrawer()
    UpdateButtons()
    m.top.setFocus(true)
end sub

sub CloseDrawer()
    m.activeDrawer = ""
    m.rightDrawerGroup.visible = false
    m.sourcePickerGroup.visible = false
    m.settingsDrawerGroup.visible = false
    ShowOsd()
    UpdateButtons()
    m.top.setFocus(true)
end sub

function CurrentSrModeCol() as Integer
    if m.srSessionId = "" and RegRead("srMode", "auto") = "off" then return 0
    p = LCase(m.srPreset)
    if p = "off" then return 0
    if p = "fast" or p = "soft" then return 1
    if p = "balanced" or p = "fsrcnnx" or p = "fsr" then return 2
    return 3 ' heavy / ultra -> Mode A+A
end function

sub RefreshSettingsDrawer()
    enc = SafeStr(m.top.pcEncoder, "")
    if enc <> "" then
        m.setDrawerSub.text = enc + " · Anime4K & Danmaku"
    else
        m.setDrawerSub.text = "AMD ROCm HIP Hardware Upscaler"
    end if

    srCol = CurrentSrModeCol()
    if m.srSessionId <> "" then
        m.srStateBadge.uri = "pkg:/images/ui/pill_emerald.9.png"
        m.srStateLbl.color = "0x34D399FF"
        m.srStateLbl.text = "ACTIVE"
    else if m.top.pcOnline then
        m.srStateBadge.uri = "pkg:/images/ui/pill_glass.9.png"
        m.srStateLbl.color = "0x6C8CFFFF"
        m.srStateLbl.text = "READY"
    else
        m.srStateBadge.uri = "pkg:/images/ui/pill_amber.9.png"
        m.srStateLbl.color = "0xFBBF24FF"
        m.srStateLbl.text = "OFFLINE"
    end if

    for i = 0 to 3
        isSel = (i = srCol)
        isFoc = (m.setRow = 0 and m.setCol = i)
        StyleSegmentedPill(m.srModeNodes[i], isSel, isFoc)
    end for

    tgtIdx = 0
    if LCase(m.srTarget) = "4k" then tgtIdx = 1
    for i = 0 to 1
        StyleSegmentedPill(m.srTargetNodes[i], (i = tgtIdx), (m.setRow = 1 and m.setCol = i))
    end for

    velVals = [0.75, 1.0, 1.25, 1.5]
    for i = 0 to 3
        isSel = (Abs(m.playbackRate - velVals[i]) < 0.05)
        StyleSegmentedPill(m.velNodes[i], isSel, (m.setRow = 2 and m.setCol = i))
    end for

    if m.danmakuEnabled then
        m.dmkToggleLbl.text = "ON"
    else
        m.dmkToggleLbl.text = "OFF"
    end if
    if m.setRow = 3 then
        m.dmkToggleBtn.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.dmkToggleLbl.color = "0x090B10FF"
    else if m.danmakuEnabled then
        m.dmkToggleBtn.uri = "pkg:/images/ui/pill_emerald.9.png"
        m.dmkToggleLbl.color = "0x34D399FF"
    else
        m.dmkToggleBtn.uri = "pkg:/images/ui/pill_surface.9.png"
        m.dmkToggleLbl.color = "0x94A3B8FF"
    end if

    opPct = Int(m.danmakuOpacity * 100.0 + 0.5)
    m.dmkOpacityLbl.text = "Opacity · 透明度: " + opPct.ToStr() + "%   (◀ ▶)"
    m.dmkOpacityFill.width = Int(346 * m.danmakuOpacity)
    if m.setRow = 4 then
        m.dmkOpacityBg.uri = "pkg:/images/ui/section_focus.9.png"
    else
        m.dmkOpacityBg.uri = "pkg:/images/ui/section_bg.9.png"
    end if

    spdIdx = 1
    if m.danmakuSpeedScale < 0.85 then spdIdx = 0
    if m.danmakuSpeedScale > 1.2 then spdIdx = 2
    for i = 0 to 2
        StyleSegmentedPill(m.dmkSpdNodes[i], (i = spdIdx), (m.setRow = 5 and m.setCol = i))
    end for

    sclVals = [0.8, 1.0, 1.25, 1.5]
    sclIdx = 1
    for i = 0 to 3
        if Abs(m.danmakuFontScale - sclVals[i]) < 0.05 then sclIdx = i
    end for
    for i = 0 to 3
        StyleSegmentedPill(m.dmkSclNodes[i], (i = sclIdx), (m.setRow = 6 and m.setCol = i))
    end for

    if m.srSessionId <> "" then
        m.setFooterDot.blendColor = "0x34D399FF"
        m.setFooterStatusLbl.text = "SR: Active (" + m.srPreset + " · " + m.srTarget + ") · 0 Drops"
    else if m.top.pcOnline then
        m.setFooterDot.blendColor = "0x6C8CFFFF"
        m.setFooterStatusLbl.text = "SR: Standby (" + m.srPreset + ") · PC Online"
    else
        m.setFooterDot.blendColor = "0xFBBF24FF"
        m.setFooterStatusLbl.text = "PC Offline · Danmaku Local Overlay Active"
    end if
end sub

sub StyleSegmentedPill(nodePair as Object, isSelected as Boolean, isFocused as Boolean)
    if isFocused then
        nodePair.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        nodePair.lbl.color = "0x090B10FF"
    else if isSelected then
        nodePair.bg.uri = "pkg:/images/ui/pill_accent.9.png"
        nodePair.lbl.color = "0xFFFFFFFF"
    else
        nodePair.bg.uri = "pkg:/images/ui/pill_surface.9.png"
        nodePair.lbl.color = "0xE2E8F0FF"
    end if
end sub

function MaxColForSettingsRow(rowIdx as Integer) as Integer
    if rowIdx = 0 or rowIdx = 2 or rowIdx = 6 then return 3
    if rowIdx = 1 then return 1
    if rowIdx = 5 then return 2
    return 0
end function

sub ApplySettingsDrawerSelection()
    if m.setRow = 0 then
        presets = ["off", "fast", "balanced", "heavy"]
        chosen = presets[m.setCol]
        if chosen = "off" then
            RegWrite("srMode", "off")
            m.top.srSettingsChanged = { srMode: "off", preset: m.srPreset, target: m.srTarget }
            if m.srSessionId <> "" then
                SyncActiveStreamState()
                m.top.toggleSrRequested = true
            end if
        else
            m.srPreset = chosen
            RegWrite("srMode", "on")
            RegWrite("srPreset", chosen)
            m.top.srSettingsChanged = { srMode: "on", preset: m.srPreset, target: m.srTarget }
            if m.srSessionId = "" and m.top.pcOnline then
                SyncActiveStreamState()
                m.top.toggleSrRequested = true
            end if
        end if
    else if m.setRow = 1 then
        if m.setCol = 0 then m.srTarget = "1080p" else m.srTarget = "4k"
        RegWrite("srTarget", m.srTarget)
        m.top.srSettingsChanged = { srMode: RegRead("srMode", "auto"), preset: m.srPreset, target: m.srTarget }
    else if m.setRow = 2 then
        velVals = [0.75, 1.0, 1.25, 1.5]
        m.playbackRate = velVals[m.setCol]
        m.video.playbackSpeed = m.playbackRate
    else if m.setRow = 3 then
        m.danmakuEnabled = not m.danmakuEnabled
        ApplyDanmakuStyle()
        SaveDanmakuStyle()
        UpdateButtons()
    else if m.setRow = 5 then
        spdVals = [0.67, 1.0, 1.5]
        m.danmakuSpeedScale = spdVals[m.setCol]
        ApplyDanmakuStyle()
        SaveDanmakuStyle()
    else if m.setRow = 6 then
        sclVals = [0.8, 1.0, 1.25, 1.5]
        m.danmakuFontScale = sclVals[m.setCol]
        ApplyDanmakuStyle()
        SaveDanmakuStyle()
    end if
    RefreshSettingsDrawer()
end sub

' ==================== FAILOVER DIALOG HANDLERS ====================

sub onFailoverDlgSelected()
    idx = m.failoverDlg.selectedIndex
    m.failoverDlg.visible = false
    m.top.setFocus(true)
    if idx = 0 then
        m.pendingSeek = m.lastKnownPosition
        StartVideoPlayback(m.activeStreamUrl, DetectStreamFormat(m.activeStreamUrl), m.activeHeaders)
    else if idx = 1 and m.fallbackStreamUrl <> "" then
        m.activeStreamUrl = m.fallbackStreamUrl
        m.activeOrigin = "online"
        m.activeHeaders = m.fallbackHeaders
        m.pendingSeek = m.lastKnownPosition
        SyncActiveStreamState()
        UpdateOriginBadge()
        StartVideoPlayback(m.fallbackStreamUrl, DetectStreamFormat(m.fallbackStreamUrl), m.fallbackHeaders)
    else
        StopActiveSrSession()
        m.video.control = "stop"
        m.top.exitRequested = true
    end if
end sub

sub onFailoverDlgDismissed()
    m.failoverDlg.visible = false
    StopActiveSrSession()
    m.video.control = "stop"
    m.top.exitRequested = true
end sub

' ==================== KEY ROUTING & LAYERED BACK ====================

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.failoverDlg.visible then return false

    ' 1. Right Slide-Over Drawer (Screen 08 / 09)
    if m.activeDrawer = "sources" then
        cnt = 0
        if m.sessionData <> invalid and m.sessionData.sources <> invalid and Type(m.sessionData.sources) = "roArray" then
            cnt = m.sessionData.sources.Count()
        end if
        if key = "back" then
            CloseDrawer()
            return true
        else if key = "up" then
            if m.srcCursor > 0 then
                if m.srcCursor = cnt + 1 then
                    m.srcCursor = cnt - 1
                    if m.srcCursor < 0 then m.srcCursor = 0
                else
                    m.srcCursor = m.srcCursor - 1
                end if
                RefreshSourcePickerDrawer()
            end if
            return true
        else if key = "down" then
            if m.srcCursor < cnt then
                m.srcCursor = m.srcCursor + 1
                RefreshSourcePickerDrawer()
            end if
            return true
        else if key = "left" then
            if m.srcCursor = cnt + 1 then
                m.srcCursor = cnt
                RefreshSourcePickerDrawer()
            end if
            return true
        else if key = "right" then
            if m.srcCursor = cnt then
                m.srcCursor = cnt + 1
                RefreshSourcePickerDrawer()
            end if
            return true
        else if key = "OK" then
            if m.srcCursor < cnt then
                SwitchToSourceIndex(m.srcCursor)
            else if m.srcCursor = cnt then
                m.danmakuEnabled = not m.danmakuEnabled
                ApplyDanmakuStyle()
                SaveDanmakuStyle()
                RefreshSourcePickerDrawer()
                UpdateButtons()
            else
                OpenSettingsDrawer()
            end if
            return true
        end if
        return true
    end if

    if m.activeDrawer = "settings" then
        if key = "back" then
            CloseDrawer()
            return true
        else if key = "up" then
            if m.setRow > 0 then
                m.setRow = m.setRow - 1
                maxC = MaxColForSettingsRow(m.setRow)
                if m.setCol > maxC then m.setCol = maxC
                RefreshSettingsDrawer()
            end if
            return true
        else if key = "down" then
            if m.setRow < 6 then
                m.setRow = m.setRow + 1
                maxC = MaxColForSettingsRow(m.setRow)
                if m.setCol > maxC then m.setCol = maxC
                RefreshSettingsDrawer()
            end if
            return true
        else if key = "left" then
            if m.setRow = 4 then
                m.danmakuOpacity = m.danmakuOpacity - 0.10
                if m.danmakuOpacity < 0.25 then m.danmakuOpacity = 0.25
                ApplyDanmakuStyle()
                SaveDanmakuStyle()
                RefreshSettingsDrawer()
            else if m.setCol > 0 then
                m.setCol = m.setCol - 1
                RefreshSettingsDrawer()
            end if
            return true
        else if key = "right" then
            if m.setRow = 4 then
                m.danmakuOpacity = m.danmakuOpacity + 0.10
                if m.danmakuOpacity > 1.0 then m.danmakuOpacity = 1.0
                ApplyDanmakuStyle()
                SaveDanmakuStyle()
                RefreshSettingsDrawer()
            else
                maxC = MaxColForSettingsRow(m.setRow)
                if m.setCol < maxC then
                    m.setCol = m.setCol + 1
                    RefreshSettingsDrawer()
                end if
            end if
            return true
        else if key = "OK" then
            ApplySettingsDrawerSelection()
            return true
        end if
        return true
    end if

    ' 2. Up Next Card (Screen 12)
    if m.upNextGroup.visible then
        if key = "left" or key = "right" then
            if m.upNextFocusIdx = 0 then m.upNextFocusIdx = 1 else m.upNextFocusIdx = 0
            UpdateUpNextVisuals()
            return true
        else if key = "OK" then
            if m.upNextFocusIdx = 0 then
                DismissUpNext(true)
                StopActiveSrSession()
                m.top.switchEpisode = 1
            else
                DismissUpNext(true)
                ShowOsd()
            end if
            return true
        else if key = "back" or key = "up" or key = "down" then
            DismissUpNext(true)
            ShowOsd()
            return true
        end if
        return true
    end if

    ' 3. Screen 17 PC Reconnect Toast shortcut (▲ UP)
    if m.pcReconnectToastVisible and key = "up" then
        HideToast()
        SyncActiveStreamState()
        m.top.toggleSrRequested = true
        return true
    end if

    wasOsdVisible = m.osdVisible
    ShowOsd()

    ' 4. Normal Playback / Scrubbing / Transport OSD
    if key = "back" then
        if m.focusOnTimeline then
            m.focusOnTimeline = false
            m.scrubPreviewSec = -1.0
            UpdateButtons()
            return true
        end if
        DismissUpNext(true)
        StopActiveSrSession()
        m.video.control = "stop"
        m.top.exitRequested = true
        return true
    else if key = "left" then
        if wasOsdVisible and not m.focusOnTimeline then
            m.scrubPreviewSec = -1.0
            if m.btnIdx > 0 then
                m.btnIdx = m.btnIdx - 1
            end if
            UpdateButtons()
        else
            basePos = m.video.position
            if m.scrubPreviewSec >= 0.0 then basePos = m.scrubPreviewSec
            seekTarget = basePos - 10.0
            if seekTarget < 0.0 then seekTarget = 0.0
            m.scrubPreviewSec = seekTarget
            m.timeLbl.text = FormatSecondsMMSS(Int(seekTarget))
            UpdateTimelineGeometry()
            m.video.seek = seekTarget
        end if
        return true
    else if key = "right" then
        if wasOsdVisible and not m.focusOnTimeline then
            m.scrubPreviewSec = -1.0
            if m.btnIdx < 5 then
                m.btnIdx = m.btnIdx + 1
            end if
            UpdateButtons()
        else
            basePos = m.video.position
            if m.scrubPreviewSec >= 0.0 then basePos = m.scrubPreviewSec
            seekTarget = basePos + 10.0
            dur = m.video.duration
            if dur > 0 and seekTarget > dur then seekTarget = dur
            m.scrubPreviewSec = seekTarget
            m.timeLbl.text = FormatSecondsMMSS(Int(seekTarget))
            UpdateTimelineGeometry()
            m.video.seek = seekTarget
        end if
        return true
    else if key = "up" then
        m.focusOnTimeline = true
        m.scrubPreviewSec = m.video.position
        UpdateButtons()
        return true
    else if key = "down" then
        m.focusOnTimeline = false
        m.scrubPreviewSec = -1.0
        UpdateButtons()
        return true
    else if key = "play" then
        if m.video.state = "paused" then
            m.video.control = "resume"
        else
            m.video.control = "pause"
        end if
        return true
    else if key = "OK" then
        if m.focusOnTimeline then
            m.focusOnTimeline = false
            m.scrubPreviewSec = -1.0
            UpdateButtons()
            return true
        end if
        if m.btnIdx = 0 then
            DismissUpNext(true)
            StopActiveSrSession()
            m.top.switchEpisode = -1
        else if m.btnIdx = 1 then
            if m.video.state = "paused" then
                m.video.control = "resume"
            else
                m.video.control = "pause"
            end if
        else if m.btnIdx = 2 then
            DismissUpNext(true)
            StopActiveSrSession()
            m.top.switchEpisode = 1
        else if m.btnIdx = 3 then
            m.danmakuEnabled = not m.danmakuEnabled
            ApplyDanmakuStyle()
            SaveDanmakuStyle()
            UpdateButtons()
        else if m.btnIdx = 4 then
            OpenSettingsDrawer()
        else if m.btnIdx = 5 then
            OpenSourcePicker()
        end if
        return true
    else if key = "fastforward" then
        m.video.seek = m.video.position + 15
        return true
    else if key = "rewind" then
        seekBack = m.video.position - 15
        if seekBack < 0 then seekBack = 0
        m.video.seek = seekBack
        return true
    end if

    return false
end function
