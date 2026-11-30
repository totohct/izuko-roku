sub init()
    m.video = m.top.findNode("video")
    m.danmaku = m.top.findNode("danmaku")
    m.osdGroup = m.top.findNode("osdGroup")
    m.titleLbl = m.top.findNode("titleLbl")
    m.originBadgeLbl = m.top.findNode("originBadgeLbl")
    m.timeLbl = m.top.findNode("timeLbl")
    m.progressFill = m.top.findNode("progressFill")
    m.toastBg = m.top.findNode("toastBg")
    m.toastLbl = m.top.findNode("toastLbl")
    m.sourcePicker = m.top.findNode("sourcePicker")
    m.srcList = m.top.findNode("srcList")
    m.failoverDlg = m.top.findNode("failoverDlg")

    m.btnPlayBg = m.top.findNode("btnPlayBg")
    m.btnPlayLbl = m.top.findNode("btnPlayLbl")
    m.btnPrevBg = m.top.findNode("btnPrevBg")
    m.btnPrevLbl = m.top.findNode("btnPrevLbl")
    m.btnNextBg = m.top.findNode("btnNextBg")
    m.btnNextLbl = m.top.findNode("btnNextLbl")
    m.btnDmkBg = m.top.findNode("btnDmkBg")
    m.btnDmkLbl = m.top.findNode("btnDmkLbl")
    m.btnSrBg = m.top.findNode("btnSrBg")
    m.btnSrLbl = m.top.findNode("btnSrLbl")
    m.btnSrcBg = m.top.findNode("btnSrcBg")
    m.btnSrcLbl = m.top.findNode("btnSrcLbl")

    m.osdTimer = m.top.findNode("osdTimer")
    m.heartbeatTimer = m.top.findNode("heartbeatTimer")
    m.probeTimer = m.top.findNode("probeTimer")
    m.toastTimer = m.top.findNode("toastTimer")

    m.btnIdx = 0
    m.osdVisible = true
    m.danmakuEnabled = true
    m.lastKnownPosition = 0.0
    m.pendingSeek = 0.0
    m.missedHeartbeats = 0
    m.activeStreamUrl = ""
    m.activeOrigin = "online"
    m.fallbackStreamUrl = ""
    m.srSessionId = ""
    m.srHost = ""
    m.sessionData = invalid
    m.didFailoverFromPc = false
    m.pcReconnectNotified = false

    m.video.observeField("state", "onVideoState")
    m.video.observeField("position", "onVideoPosition")
    m.osdTimer.observeField("fire", "HideOsd")
    m.toastTimer.observeField("fire", "HideToast")
    m.heartbeatTimer.observeField("fire", "onHeartbeatFire")
    m.probeTimer.observeField("fire", "onProbePcFire")
    m.srcList.observeField("itemSelected", "onSourcePicked")
    m.failoverDlg.observeField("selectedIndex", "onFailoverDlgSelected")
    m.failoverDlg.observeField("dismissed", "onFailoverDlgDismissed")
end sub

sub onPlaySessionSet()
    s = m.top.playSession
    if s = invalid then return
    m.sessionData = s
    m.activeStreamUrl = SafeStr(s.streamUrl, "")
    m.activeOrigin = SafeStr(s.origin, "online")
    m.fallbackStreamUrl = SafeStr(s.fallbackStreamUrl, "")
    m.srSessionId = SafeStr(s.srSessionId, "")
    m.srHost = SafeStr(s.srHost, "")
    m.lastKnownPosition = SafeInt(s.resumeSec, 0) * 1.0
    m.pendingSeek = m.lastKnownPosition
    m.missedHeartbeats = 0
    m.didFailoverFromPc = false
    m.pcReconnectNotified = false

    m.titleLbl.text = SafeStr(s.animeTitle, "Anime") + " — EP " + SafeStr(s.episodeNumber, "1") + " " + SafeStr(s.episodeTitle, "")
    UpdateOriginBadge()
    UpdateButtons()
    StartVideoPlayback(m.activeStreamUrl, SafeStr(s.streamFormat, ""))
    LoadDanmaku(SafeInt(s.subjectId, 0), SafeInt(s.episodeNumber, 1))

    if m.srSessionId <> "" and m.srHost <> "" then
        m.heartbeatTimer.control = "start"
        m.probeTimer.control = "stop"
    else
        m.heartbeatTimer.control = "stop"
    end if
    ShowOsd()
    m.top.setFocus(true)
end sub

sub StartVideoPlayback(url as String, fmt as String)
    if url = "" then return
    if fmt = "" then fmt = DetectStreamFormat(url)
    content = CreateObject("roSGNode", "ContentNode")
    content.url = url
    content.streamFormat = fmt
    content.title = m.titleLbl.text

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
    lang = m.top.lang
    if m.activeOrigin = "pc_sr" then
        m.originBadgeLbl.text = T(lang, "originPcSr")
    else if m.activeOrigin = "phone_pc_sr" then
        m.originBadgeLbl.text = T(lang, "originPhonePcSr")
    else if m.activeOrigin = "pc_download" then
        m.originBadgeLbl.text = T(lang, "originPcDl")
    else if m.activeOrigin = "phone_download" then
        m.originBadgeLbl.text = T(lang, "originPhoneDl")
    else
        m.originBadgeLbl.text = T(lang, "originOnline")
    end if
end sub

sub UpdateButtons()
    lang = m.top.lang
    if m.video.state = "paused" then
        m.btnPlayLbl.text = "Resume"
    else
        m.btnPlayLbl.text = "Pause"
    end if
    m.btnPrevLbl.text = T(lang, "prevEp")
    m.btnNextLbl.text = T(lang, "nextEp")
    if m.danmakuEnabled then
        m.btnDmkLbl.text = T(lang, "danmakuOn")
    else
        m.btnDmkLbl.text = T(lang, "danmakuOff")
    end if
    if m.srSessionId <> "" then
        m.btnSrLbl.text = T(lang, "srToggleOn")
    else
        m.btnSrLbl.text = T(lang, "srToggleOff")
    end if
    m.btnSrcLbl.text = T(lang, "switchSource")

    bgs = [m.btnPlayBg, m.btnPrevBg, m.btnNextBg, m.btnDmkBg, m.btnSrBg, m.btnSrcBg]
    for i = 0 to 5
        if i = m.btnIdx then
            bgs[i].color = "0x5B8CFFFF"
        else
            bgs[i].color = "0x1F2737FF"
        end if
    end for
end sub

sub ShowOsd()
    m.osdVisible = true
    m.osdGroup.visible = true
    m.osdTimer.control = "stop"
    if m.video.state <> "paused" then
        m.osdTimer.control = "start"
    end if
end sub

sub HideOsd()
    if m.video.state = "paused" then return
    m.osdVisible = false
    m.osdGroup.visible = false
end sub

sub ShowToast(msg as String)
    m.toastLbl.text = msg
    m.toastBg.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub HideToast()
    m.toastBg.visible = false
end sub

sub onVideoPosition()
    vidPos = m.video.position
    dur = m.video.duration
    if vidPos > 0 then m.lastKnownPosition = vidPos
    m.danmaku.position = vidPos
    m.timeLbl.text = FormatSecondsMMSS(Int(vidPos)) + " / " + FormatSecondsMMSS(Int(dur))
    if dur > 0 then
        w = Int((vidPos / dur) * 1800)
        if w < 8 then w = 8
        if w > 1800 then w = 1800
        m.progressFill.width = w
    end if
    if m.sessionData <> invalid and Int(vidPos) mod 10 = 0 then
        m.top.progressReport = {
            subjectId: SafeInt(m.sessionData.subjectId, 0)
            episodeNumber: SafeInt(m.sessionData.episodeNumber, 1)
            positionSec: Int(vidPos)
        }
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
        StopActiveSrSession()
        m.top.switchEpisode = 1
    else if st = "error" then
        HandleStreamDisconnect()
    end if
end sub

sub HandleStreamDisconnect()
    lang = m.top.lang
    if m.srSessionId <> "" and m.fallbackStreamUrl <> "" and m.fallbackStreamUrl <> m.activeStreamUrl then
        m.srSessionId = ""
        m.heartbeatTimer.control = "stop"
        m.didFailoverFromPc = true
        m.probeTimer.control = "start"
        m.activeStreamUrl = m.fallbackStreamUrl
        m.activeOrigin = "online"
        UpdateOriginBadge()
        UpdateButtons()
        m.pendingSeek = m.lastKnownPosition
        ShowToast(T(lang, "pcDroppedFailover") + " (" + FormatSecondsMMSS(Int(m.lastKnownPosition)) + ")")
        StartVideoPlayback(m.fallbackStreamUrl, DetectStreamFormat(m.fallbackStreamUrl))
        return
    end if

    if m.activeOrigin = "phone_download" and m.fallbackStreamUrl <> "" and m.fallbackStreamUrl <> m.activeStreamUrl then
        m.activeStreamUrl = m.fallbackStreamUrl
        m.activeOrigin = "online"
        UpdateOriginBadge()
        m.pendingSeek = m.lastKnownPosition
        ShowToast(T(lang, "phoneDroppedFailover") + " (" + FormatSecondsMMSS(Int(m.lastKnownPosition)) + ")")
        StartVideoPlayback(m.fallbackStreamUrl, DetectStreamFormat(m.fallbackStreamUrl))
        return
    end if

    if m.activeOrigin = "phone_download" then
        m.failoverDlg.title = T(lang, "phoneOfflinePromptTitle")
        m.failoverDlg.message = T(lang, "phoneOfflinePromptMsg")
        m.failoverDlg.buttons = [T(lang, "btnRetryPhone"), T(lang, "btnCancel")]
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
        ShowToast(T(m.top.lang, "pcBackOnline"))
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
end sub

sub OpenSourcePicker()
    if m.sessionData = invalid or m.sessionData.sources = invalid then return
    root = CreateObject("roSGNode", "ContentNode")
    for each s in m.sessionData.sources
        n = root.createChild("ContentNode")
        n.title = SafeStr(s.sourceName, "Source")
        n.addFields({ rawSource: s })
    end for
    if root.getChildCount() = 0 then return
    m.srcList.content = root
    m.sourcePicker.visible = true
    m.srcList.setFocus(true)
end sub

sub onSourcePicked()
    n = m.srcList.content.getChild(m.srcList.itemSelected)
    m.sourcePicker.visible = false
    m.top.setFocus(true)
    if n <> invalid and n.hasField("rawSource") and n.rawSource <> invalid then
        StopActiveSrSession()
        s = n.rawSource
        m.activeStreamUrl = SafeStr(s.streamUrl, "")
        m.activeOrigin = SafeStr(s.origin, "online")
        m.fallbackStreamUrl = m.activeStreamUrl
        m.pendingSeek = m.lastKnownPosition
        UpdateOriginBadge()
        UpdateButtons()
        StartVideoPlayback(m.activeStreamUrl, SafeStr(s.streamFormat, ""))
    end if
end sub

sub onFailoverDlgSelected()
    idx = m.failoverDlg.selectedIndex
    m.failoverDlg.visible = false
    m.top.setFocus(true)
    if idx = 0 then
        m.pendingSeek = m.lastKnownPosition
        StartVideoPlayback(m.activeStreamUrl, DetectStreamFormat(m.activeStreamUrl))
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

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false

    if m.sourcePicker.visible then
        if key = "back" then
            m.sourcePicker.visible = false
            m.top.setFocus(true)
            return true
        end if
        return false
    end if

    ShowOsd()

    if key = "back" then
        StopActiveSrSession()
        m.video.control = "stop"
        m.top.exitRequested = true
        return true
    else if key = "left" then
        if m.osdVisible and m.btnIdx > 0 then
            m.btnIdx = m.btnIdx - 1
            UpdateButtons()
        else
            m.video.seek = m.video.position - 10
        end if
        return true
    else if key = "right" then
        if m.osdVisible and m.btnIdx < 5 then
            m.btnIdx = m.btnIdx + 1
            UpdateButtons()
        else
            m.video.seek = m.video.position + 10
        end if
        return true
    else if key = "up" then
        OpenSourcePicker()
        return true
    else if key = "play" then
        if m.video.state = "paused" then
            m.video.control = "resume"
        else
            m.video.control = "pause"
        end if
        return true
    else if key = "OK" then
        if m.btnIdx = 0 then
            if m.video.state = "paused" then
                m.video.control = "resume"
            else
                m.video.control = "pause"
            end if
        else if m.btnIdx = 1 then
            StopActiveSrSession()
            m.top.switchEpisode = -1
        else if m.btnIdx = 2 then
            StopActiveSrSession()
            m.top.switchEpisode = 1
        else if m.btnIdx = 3 then
            m.danmakuEnabled = not m.danmakuEnabled
            m.danmaku.enabled = m.danmakuEnabled
            UpdateButtons()
        else if m.btnIdx = 4 then
            m.top.toggleSrRequested = true
        else if m.btnIdx = 5 then
            OpenSourcePicker()
        end if
        return true
    else if key = "fastforward" then
        m.video.seek = m.video.position + 15
        return true
    else if key = "rewind" then
        m.video.seek = m.video.position - 15
        return true
    end if
    return false
end function
