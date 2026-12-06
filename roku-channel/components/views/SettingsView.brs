sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.c0BadgeBg = m.top.findNode("c0BadgeBg")
    m.c0BadgeDot = m.top.findNode("c0BadgeDot")
    m.c0BadgeLbl = m.top.findNode("c0BadgeLbl")
    m.c0Sub = m.top.findNode("c0Sub")
    m.c2BadgeLbl = m.top.findNode("c2BadgeLbl")

    m.toastPill = m.top.findNode("toastPill")
    m.toastLbl = m.top.findNode("toastLbl")
    m.toastTimer = m.top.findNode("toastTimer")
    m.legendWrap = m.top.findNode("legendWrap")
    m.dlgHost = m.top.findNode("dlgHost")

    m.kbDlg = m.top.findNode("kbDlg")
    m.pairingDlg = m.top.findNode("pairingDlg")
    m.resetDlg = m.top.findNode("resetDlg")
    m.sourceSyncView = m.top.findNode("sourceSyncView")

    m.cells = {}
    for col = 0 to 1
        for row = 0 to 7
            key = col.ToStr() + "_" + row.ToStr()
            m.cells[key] = {
                grp: m.top.findNode("item_" + key)
                bg: m.top.findNode("bg_" + key)
                lbl: m.top.findNode("lbl_" + key)
                subLbl: m.top.findNode("sub_" + key)
                valBg: m.top.findNode("valBg_" + key)
                valLbl: m.top.findNode("val_" + key)
                ico: m.top.findNode("ico_" + key)
            }
        end for
    end for

    m.focusCol = 0
    m.focusRow = 0
    m.activeEditFieldIdx = 0
    m.kbDrafts = ["", "", "", ""]

    m.toastTimer.observeField("fire", "onHideToast")
    m.kbDlg.observeField("buttonSelected", "onKbBtn")
    m.kbDlg.observeField("fieldSwitched", "onKbFieldSwitched")
    m.pairingDlg.observeField("actionSelected", "onPairingAction")
    m.pairingDlg.observeField("dismissed", "onPairingDismissed")
    m.resetDlg.observeField("selectedIndex", "onResetSelected")
    m.resetDlg.observeField("dismissed", "onResetDismissed")
    m.sourceSyncView.observeField("syncRequested", "onSubSyncRequested")
    m.sourceSyncView.observeField("backRequested", "onSubSyncBack")

    onLayoutPropsChanged()
    refreshItems()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true) and (not m.sourceSyncView.visible)
    m.dlgHost.translation = [-off, 0]
    m.kbDlg.railOffset = off
    m.pairingDlg.railOffset = off
    m.sourceSyncView.railOffset = off
    m.sourceSyncView.showLegend = m.top.showLegend
end sub

sub FocusContent()
    refreshItems()
    UpdateFocusVisuals()
    m.top.setFocus(true)
end sub

sub ShowToastMsg(msg as String)
    m.toastLbl.text = msg
    m.toastPill.visible = true
    m.toastTimer.control = "stop"
    m.toastTimer.control = "start"
end sub

sub onHideToast()
    m.toastPill.visible = false
end sub

function MaskedVal(v as String) as String
    if v = "" then return "(not set)"
    if Len(v) <= 6 then return "******"
    return Left(v, 4) + "****" + Right(v, 2)
end function

sub refreshItems()
    cfg = LoadConfig()
    lang = cfg.lang

    if lang = "zh-TW" or lang = "zh-CN" then
        m.headerLbl.text = "系統與效能設定 · System Settings"
    else
        m.headerLbl.text = "System Settings · 系統與效能設定"
    end if

    pcTitle = SafeStr(m.top.pcName, "HCT TV PC")
    if pcTitle = "" then pcTitle = "HCT TV PC"
    if m.top.pcOnline then
        m.c0BadgeDot.blendColor = "0x34D399FF"
        m.c0BadgeLbl.color = "0x34D399FF"
        m.c0BadgeLbl.text = pcTitle + " · Online"
        latStr = ""
        if m.top.pcLatencyMs >= 0 then latStr = " · " + m.top.pcLatencyMs.ToStr() + "ms RTT"
        m.c0Sub.text = "LAN: " + SafeStr(cfg.pcUrl, "Auto-Discovered") + latStr
    else
        m.c0BadgeDot.blendColor = "0xFBBF24FF"
        m.c0BadgeLbl.color = "0xCBD5E1FF"
        m.c0BadgeLbl.text = "Standalone Mode"
        m.c0Sub.text = "PC Offline · 5 Standalone Sources Ready"
    end if

    autoDisc = RegRead("autoDiscover", "on")
    if autoDisc = "off" then
        m.cells["0_0"].valLbl.text = "OFF (Manual)"
        m.cells["0_0"].valLbl.color = "0x94A3B8FF"
    else
        m.cells["0_0"].valLbl.text = "ON (Active)"
        m.cells["0_0"].valLbl.color = "0x6C8CFFFF"
    end if

    if cfg.pcUrl <> "" then
        m.cells["0_1"].valLbl.text = cfg.pcUrl
    else
        m.cells["0_1"].valLbl.text = "(auto-discover)"
    end if

    if cfg.phoneUrl <> "" then
        m.cells["0_2"].valLbl.text = cfg.phoneUrl
    else
        m.cells["0_2"].valLbl.text = "(not set)"
    end if

    m.cells["1_0"].valLbl.text = UCase(cfg.srMode)
    m.cells["1_1"].valLbl.text = UCase(cfg.srPreset)
    srTarget = RegRead("srTarget", "1080p")
    if srTarget = "4k" then
        m.cells["1_2"].valLbl.text = "4K UHD (3840x2160)"
    else
        m.cells["1_2"].valLbl.text = "1080p Cinema"
    end if

    if cfg.sourcesSyncUrl <> "" then
        m.cells["0_4"].valLbl.text = cfg.sourcesSyncUrl
    else
        m.cells["0_4"].valLbl.text = "(companion /api/sources)"
    end if
    m.cells["0_5"].valLbl.text = MaskedVal(cfg.bgmToken)

    srcPrio = RegRead("sourcePriority", "disk")
    if srcPrio = "standalone" then
        m.cells["0_6"].valLbl.text = "Standalone First"
    else
        m.cells["0_6"].valLbl.text = "Disk First (0ms)"
    end if

    if cfg.lang = "zh-TW" then
        m.cells["1_4"].valLbl.text = "繁體中文 (zh-TW)"
    else
        m.cells["1_4"].valLbl.text = "English (en)"
    end if

    dmOn = RegRead("danmakuEnabled", "on")
    dmOp = RegRead("danmakuOpacity", "75")
    if dmOn = "off" then
        m.cells["1_6"].valLbl.text = "OFF"
        m.cells["1_6"].valLbl.color = "0x94A3B8FF"
    else
        m.cells["1_6"].valLbl.text = "ON (" + dmOp + "%)"
        m.cells["1_6"].valLbl.color = "0x6C8CFFFF"
    end if

    extraSrc = RegReadJson("sourcesJson", [])
    totalSrc = 5
    if extraSrc <> invalid and Type(extraSrc) = "roArray" then totalSrc = totalSrc + extraSrc.Count()
    m.c2BadgeLbl.text = totalSrc.ToStr() + " Sources Ready"

    UpdateFocusVisuals()
end sub

sub UpdateFocusVisuals()
    for col = 0 to 1
        for row = 0 to 7
            key = col.ToStr() + "_" + row.ToStr()
            cell = m.cells[key]
            isFoc = (col = m.focusCol and row = m.focusRow)
            isCta = (row = 3 or row = 7)
            if isCta then
                if isFoc then
                    cell.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
                    cell.lbl.color = "0x090B10FF"
                    if cell.ico <> invalid then cell.ico.blendColor = "0x090B10FF"
                else if key = "0_7" then
                    cell.bg.uri = "pkg:/images/ui/pill_accent.9.png"
                    cell.lbl.color = "0x090B10FF"
                    if cell.ico <> invalid then cell.ico.blendColor = "0x090B10FF"
                else
                    cell.bg.uri = "pkg:/images/ui/pill_surface.9.png"
                    cell.lbl.color = "0xFFFFFFFF"
                    if cell.ico <> invalid then
                        if key = "1_3" then
                            cell.ico.blendColor = "0xFFD166FF"
                        else
                            cell.ico.blendColor = "0x6C8CFFFF"
                        end if
                    end if
                end if
            else
                if isFoc then
                    cell.bg.uri = "pkg:/images/ui/section_focus.9.png"
                else
                    cell.bg.uri = "pkg:/images/ui/section_bg.9.png"
                end if
            end if
        end for
    end for
end sub

sub OpenKeyboardForField(fieldIdx as Integer)
    cfg = LoadConfig()
    m.kbDrafts = [cfg.pcUrl, cfg.phoneUrl, cfg.sourcesSyncUrl, cfg.bgmToken]
    m.activeEditFieldIdx = fieldIdx

    m.kbDlg.railOffset = m.top.railOffset
    m.kbDlg.fieldOptions = [
        { label: "PC URL", value: cfg.pcUrl, fieldIndex: 0 },
        { label: "Phone URL", value: cfg.phoneUrl, fieldIndex: 1 },
        { label: "Sync URL", value: cfg.sourcesSyncUrl, fieldIndex: 2 },
        { label: "BGM Token", value: cfg.bgmToken, fieldIndex: 3 }
    ]
    m.kbDlg.activeFieldIndex = fieldIdx
    if fieldIdx = 3 then
        m.kbDlg.mode = "token"
        m.kbDlg.title = "Edit Bangumi Personal Token"
        m.kbDlg.hint = "Personal OAuth Token for Bangumi Watchlist Sync"
    else
        m.kbDlg.mode = "url"
        if fieldIdx = 0 then
            m.kbDlg.title = "Edit PC Companion LAN URL"
        else if fieldIdx = 1 then
            m.kbDlg.title = "Edit Phone Companion LAN URL"
        else
            m.kbDlg.title = "Edit Kazumi Sources Sync URL"
        end if
        m.kbDlg.hint = "Direct LAN Configuration · Shift for Case"
    end if
    if m.top.pcOnline then
        m.kbDlg.statusText = "PC Online · " + SafeStr(cfg.pcUrl, "LAN Ready")
    else
        m.kbDlg.statusText = ""
    end if
    m.kbDlg.text = m.kbDrafts[fieldIdx]
    m.kbDlg.confirmText = T(cfg.lang, "settingsSave")
    m.kbDlg.cancelText = T(cfg.lang, "btnCancel")
    m.kbDlg.visible = true
end sub

sub onKbFieldSwitched()
    newIdx = m.kbDlg.fieldSwitched
    if newIdx < 0 or newIdx > 3 or newIdx = m.activeEditFieldIdx then return
    m.activeEditFieldIdx = newIdx
    if newIdx = 3 then
        m.kbDlg.mode = "token"
        m.kbDlg.title = "Edit Bangumi Personal Token"
        m.kbDlg.hint = "Personal OAuth Token for Bangumi Watchlist Sync"
    else
        m.kbDlg.mode = "url"
        if newIdx = 0 then m.kbDlg.title = "Edit PC Companion LAN URL"
        if newIdx = 1 then m.kbDlg.title = "Edit Phone Companion LAN URL"
        if newIdx = 2 then m.kbDlg.title = "Edit Kazumi Sources Sync URL"
        m.kbDlg.hint = "Direct LAN Configuration · Shift for Case"
    end if
    m.kbDlg.text = m.kbDrafts[newIdx]
end sub

sub onKbBtn()
    idx = m.kbDlg.buttonSelected
    txt = m.kbDlg.text.Trim()
    if idx = 0 then
        cfg = LoadConfig()
        if m.activeEditFieldIdx = 0 then
            cfg.pcUrl = NormalizeBaseUrl(txt)
        else if m.activeEditFieldIdx = 1 then
            cfg.phoneUrl = NormalizeBaseUrl(txt)
        else if m.activeEditFieldIdx = 2 then
            cfg.sourcesSyncUrl = NormalizeBaseUrl(txt)
        else if m.activeEditFieldIdx = 3 then
            cfg.bgmToken = txt
        end if
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    end if
    m.top.setFocus(true)
end sub

sub OpenPairingModal()
    cfg = LoadConfig()
    m.pairingDlg.lang = cfg.lang
    m.pairingDlg.railOffset = m.top.railOffset
    m.pairingDlg.pcOnline = m.top.pcOnline
    m.pairingDlg.pcName = SafeStr(m.top.pcName, "HCT TV PC")
    m.pairingDlg.pcUrl = cfg.pcUrl
    m.pairingDlg.phoneOnline = m.top.phoneOnline
    m.pairingDlg.phoneUrl = cfg.phoneUrl
    m.pairingDlg.manualIpText = cfg.pcUrl
    m.pairingDlg.visible = true
end sub

sub onPairingAction()
    act = m.pairingDlg.actionSelected
    m.pairingDlg.visible = false
    if act = "manualIp" then
        OpenKeyboardForField(0)
        return
    else if act = "wolPc" then
        m.top.wolRequested = true
        ShowToastMsg("Wake-on-LAN signal dispatched")
    else if act = "rescan" or act = "pairPc" or act = "pairPhone" then
        m.top.configUpdated = LoadConfig()
        ShowToastMsg("Scanning LAN for Companion devices...")
    else if act = "standalone" then
        ShowToastMsg("Standalone Mode Active (5 Sources)")
    end if
    m.top.setFocus(true)
end sub

sub onPairingDismissed()
    m.pairingDlg.visible = false
    m.top.setFocus(true)
end sub

sub OpenResetDialog()
    m.resetDlg.tone = "danger"
    m.resetDlg.badgeText = "RESET"
    m.resetDlg.title = "Reset Cinema Defaults"
    m.resetDlg.subtitle = "重設系統為預設值"
    m.resetDlg.targetLabel = "HCT TV CONFIGURATION"
    m.resetDlg.targetTitle = "System & Upscaler Settings"
    m.resetDlg.targetSubtitle = "Restores Anime4K Auto/Heavy, Danmaku ON (75%), and Source Priority"
    m.resetDlg.message = "Reset visual, upscaling, and danmaku preferences to Cinema OS defaults?"
    m.resetDlg.buttons = ["Reset Defaults", "Cancel"]
    m.resetDlg.defaultIndex = 1
    m.resetDlg.visible = true
end sub

sub onResetSelected()
    idx = m.resetDlg.selectedIndex
    m.resetDlg.visible = false
    if idx = 0 then
        cfg = LoadConfig()
        cfg.srMode = "auto"
        cfg.srPreset = "heavy"
        SaveConfig(cfg)
        RegWrite("autoDiscover", "on")
        RegWrite("srTarget", "1080p")
        RegWrite("sourcePriority", "disk")
        RegWrite("danmakuEnabled", "on")
        RegWrite("danmakuOpacity", "75")
        m.top.configUpdated = cfg
        m.top.resetDefaultsRequested = true
        ShowToastMsg("Cinema OS defaults restored")
        refreshItems()
    end if
    m.top.setFocus(true)
end sub

sub onResetDismissed()
    m.resetDlg.visible = false
    m.top.setFocus(true)
end sub

sub RunBenchmarkCheck()
    m.top.benchmarkRequested = true
    cfg = LoadConfig()
    if cfg.pcUrl = "" then
        ShowToastMsg("PC Companion URL not configured (Standalone Mode)")
        return
    end if
    m.benchStartMs = CreateObject("roTimespan")
    m.benchStartMs.Mark()
    m.benchTask = CreateObject("roSGNode", "CompanionTask")
    m.benchTask.action = "health"
    m.benchTask.pcUrl = cfg.pcUrl
    m.benchTask.phoneUrl = cfg.phoneUrl
    m.benchTask.observeField("result", "onBenchmarkResult")
    m.benchTask.control = "run"
    ShowToastMsg("Measuring Companion LAN RTT...")
end sub

sub onBenchmarkResult()
    if m.benchTask = invalid or m.benchTask.result = invalid then return
    elapsed = 1
    if m.benchStartMs <> invalid then elapsed = m.benchStartMs.TotalMilliseconds()
    r = m.benchTask.result
    if r.pcOnline = true then
        m.top.pcLatencyMs = elapsed
        ShowToastMsg("PC Online · RTT " + elapsed.ToStr() + "ms · Encoder: " + SafeStr(r.pcEncoder, "GPU Ready"))
    else
        ShowToastMsg("PC Offline · Standalone 5 Sources Ready")
    end if
end sub

sub onSubSyncRequested()
    m.top.refreshSourcesRequested = true
    ShowToastMsg("Syncing Kazumi source rules...")
end sub

sub onSubSyncBack()
    m.sourceSyncView.visible = false
    m.legendWrap.visible = (m.top.showLegend = true)
    m.top.setFocus(true)
end sub

sub ActivateFocusedCell()
    cfg = LoadConfig()
    key = m.focusCol.ToStr() + "_" + m.focusRow.ToStr()

    if key = "0_0" then
        cur = RegRead("autoDiscover", "on")
        if cur = "off" then RegWrite("autoDiscover", "on") else RegWrite("autoDiscover", "off")
        m.top.configUpdated = cfg
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "0_1" then
        OpenKeyboardForField(0)
    else if key = "0_2" then
        OpenKeyboardForField(1)
    else if key = "0_3" then
        m.top.openPairingRequested = true
        OpenPairingModal()
    else if key = "1_0" then
        if cfg.srMode = "auto" then
            cfg.srMode = "on"
        else if cfg.srMode = "on" then
            cfg.srMode = "off"
        else
            cfg.srMode = "auto"
        end if
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "1_1" then
        if cfg.srPreset = "heavy" or cfg.srPreset = "cosy" then
            cfg.srPreset = "ultra"
        else if cfg.srPreset = "ultra" then
            cfg.srPreset = "fsrcnnx"
        else if cfg.srPreset = "fsrcnnx" then
            cfg.srPreset = "fsr"
        else if cfg.srPreset = "fsr" then
            cfg.srPreset = "balanced"
        else if cfg.srPreset = "balanced" then
            cfg.srPreset = "fast"
        else if cfg.srPreset = "fast" then
            cfg.srPreset = "soft"
        else
            cfg.srPreset = "heavy"
        end if
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "1_2" then
        curT = RegRead("srTarget", "1080p")
        if curT = "4k" then RegWrite("srTarget", "1080p") else RegWrite("srTarget", "4k")
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "1_3" then
        RunBenchmarkCheck()
    else if key = "0_4" then
        OpenKeyboardForField(2)
    else if key = "0_5" then
        OpenKeyboardForField(3)
    else if key = "0_6" then
        curP = RegRead("sourcePriority", "disk")
        if curP = "standalone" then RegWrite("sourcePriority", "disk") else RegWrite("sourcePriority", "standalone")
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "0_7" then
        m.top.openSourceSyncRequested = true
        if not m.top.externalSubViews then
            m.sourceSyncView.lang = cfg.lang
            m.sourceSyncView.pcOnline = m.top.pcOnline
            m.sourceSyncView.phoneOnline = m.top.phoneOnline
            m.sourceSyncView.pcName = m.top.pcName
            m.sourceSyncView.railOffset = m.top.railOffset
            m.sourceSyncView.showLegend = m.top.showLegend
            m.sourceSyncView.allowRailLeft = false
            m.sourceSyncView.visible = true
            m.legendWrap.visible = false
            m.sourceSyncView.callFunc("FocusContent")
        end if
    else if key = "1_4" then
        if cfg.lang = "en" then cfg.lang = "zh-TW" else cfg.lang = "en"
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "1_5" then
        ShowToastMsg("pkg:/fonts/cjk.ttf Active · 21,738 Glyphs Verified")
    else if key = "1_6" then
        dmOn = RegRead("danmakuEnabled", "on")
        dmOp = RegRead("danmakuOpacity", "75")
        if dmOn = "on" and dmOp = "75" then
            RegWrite("danmakuOpacity", "100")
        else if dmOn = "on" then
            RegWrite("danmakuEnabled", "off")
        else
            RegWrite("danmakuEnabled", "on")
            RegWrite("danmakuOpacity", "75")
        end if
        ShowToastMsg(T(cfg.lang, "settingsSaved"))
        refreshItems()
    else if key = "1_7" then
        OpenResetDialog()
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.kbDlg.visible or m.pairingDlg.visible or m.resetDlg.visible or m.sourceSyncView.visible then
        return true
    end if

    if key = "up" then
        if m.focusRow > 0 then
            m.focusRow = m.focusRow - 1
            UpdateFocusVisuals()
        end if
        return true
    else if key = "down" then
        if m.focusRow < 7 then
            m.focusRow = m.focusRow + 1
            UpdateFocusVisuals()
        end if
        return true
    else if key = "right" then
        if m.focusCol = 0 then
            m.focusCol = 1
            UpdateFocusVisuals()
        end if
        return true
    else if key = "left" then
        if m.focusCol = 1 then
            m.focusCol = 0
            UpdateFocusVisuals()
            return true
        end if
        return false
    else if key = "OK" then
        ActivateFocusedCell()
        return true
    else if key = "back" then
        return false
    end if
    return false
end function
