sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.pairingLbl = m.top.findNode("pairingLbl")
    m.settingsList = m.top.findNode("settingsList")
    m.toastLbl = m.top.findNode("toastLbl")
    m.editKey = ""
    m.settingsList.observeField("itemSelected", "onRowSelected")
end sub

sub FocusContent()
    refreshItems()
    m.settingsList.setFocus(true)
end sub

sub refreshItems()
    cfg = LoadConfig()
    lang = cfg.lang
    m.headerLbl.text = T(lang, "navSettings")
    m.pairingLbl.text = T(lang, "pairingInfo")

    pcTag = T(lang, "pcOffline")
    if m.top.pcOnline then pcTag = T(lang, "pcOnline")
    phTag = T(lang, "phoneOffline")
    if m.top.phoneOnline then phTag = T(lang, "phoneOnline")

    rows = [
        { key: "lang", text: T(lang, "settingsLang") + ": " + cfg.lang }
        { key: "pcUrl", text: T(lang, "settingsPcUrl") + " [" + pcTag + "]: " + cfg.pcUrl }
        { key: "phoneUrl", text: T(lang, "settingsPhoneUrl") + " [" + phTag + "]: " + cfg.phoneUrl }
        { key: "srMode", text: T(lang, "settingsSrMode") + ": " + cfg.srMode }
        { key: "srPreset", text: T(lang, "settingsSrPreset") + ": " + cfg.srPreset }
        { key: "bgmToken", text: T(lang, "settingsBgmToken") + ": " + MaskedVal(cfg.bgmToken) }
        { key: "refresh", text: T(lang, "settingsRefreshSources") }
    ]

    root = CreateObject("roSGNode", "ContentNode")
    for each r in rows
        n = root.createChild("ContentNode")
        n.title = r.text
        n.id = r.key
    end for
    m.settingsList.content = root
end sub

function MaskedVal(v as String) as String
    if v = "" then return "(not set)"
    if Len(v) <= 6 then return "******"
    return Left(v, 4) + "****" + Right(v, 2)
end function

sub onRowSelected()
    n = m.settingsList.content.getChild(m.settingsList.itemSelected)
    if n = invalid then return
    cfg = LoadConfig()
    k = n.id

    if k = "lang" then
        if cfg.lang = "en" then cfg.lang = "zh-TW" else cfg.lang = "en"
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        m.toastLbl.text = T(cfg.lang, "settingsSaved")
        refreshItems()
        return
    else if k = "srMode" then
        if cfg.srMode = "auto" then
            cfg.srMode = "on"
        else if cfg.srMode = "on" then
            cfg.srMode = "off"
        else
            cfg.srMode = "auto"
        end if
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        m.toastLbl.text = T(cfg.lang, "settingsSaved")
        refreshItems()
        return
    else if k = "srPreset" then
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
        m.toastLbl.text = T(cfg.lang, "settingsSaved")
        refreshItems()
        return
    else if k = "refresh" then
        m.top.refreshSourcesRequested = true
        m.toastLbl.text = T(cfg.lang, "loading")
        return
    end if

    m.editKey = k
    dlg = CreateObject("roSGNode", "StandardKeyboardDialog")
    dlg.title = n.title
    if k = "pcUrl" then dlg.text = cfg.pcUrl
    if k = "phoneUrl" then dlg.text = cfg.phoneUrl
    if k = "bgmToken" then dlg.text = cfg.bgmToken
    dlg.buttons = [T(cfg.lang, "settingsSave"), T(cfg.lang, "btnCancel")]
    dlg.observeField("buttonSelected", "onDlgBtn")
    m.activeDlg = dlg
    m.top.getScene().dialog = dlg
end sub

sub onDlgBtn()
    if m.activeDlg = invalid then return
    idx = m.activeDlg.buttonSelected
    txt = m.activeDlg.text.Trim()
    m.top.getScene().dialog = invalid
    if idx = 0 then
        cfg = LoadConfig()
        if m.editKey = "pcUrl" then cfg.pcUrl = NormalizeBaseUrl(txt)
        if m.editKey = "phoneUrl" then cfg.phoneUrl = NormalizeBaseUrl(txt)
        if m.editKey = "bgmToken" then cfg.bgmToken = txt
        SaveConfig(cfg)
        m.top.configUpdated = cfg
        m.toastLbl.text = T(cfg.lang, "settingsSaved")
        refreshItems()
    end if
    m.settingsList.setFocus(true)
end sub
