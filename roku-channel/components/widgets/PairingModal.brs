sub init()
    m.modalRoot = m.top.findNode("modalRoot")
    m.titleLbl = m.top.findNode("titleLbl")
    m.projLbl = m.top.findNode("projLbl")
    m.subLbl = m.top.findNode("subLbl")
    m.discoveryLbl = m.top.findNode("discoveryLbl")

    m.row0 = m.top.findNode("row0")
    m.row0Bg = m.top.findNode("row0Bg")
    m.row0FocusTag = m.top.findNode("row0FocusTag")
    m.row0Icon = m.top.findNode("row0Icon")
    m.row0Title = m.top.findNode("row0Title")
    m.row0LanTag = m.top.findNode("row0LanTag")
    m.row0Dot = m.top.findNode("row0Dot")
    m.row0Status = m.top.findNode("row0Status")
    m.row0CtaBg = m.top.findNode("row0CtaBg")
    m.row0CtaIcon = m.top.findNode("row0CtaIcon")
    m.row0CtaLbl = m.top.findNode("row0CtaLbl")

    m.row1 = m.top.findNode("row1")
    m.row1Bg = m.top.findNode("row1Bg")
    m.row1FocusTag = m.top.findNode("row1FocusTag")
    m.row1Icon = m.top.findNode("row1Icon")
    m.row1Title = m.top.findNode("row1Title")
    m.row1LanTag = m.top.findNode("row1LanTag")
    m.row1Dot = m.top.findNode("row1Dot")
    m.row1Status = m.top.findNode("row1Status")
    m.row1CtaBg = m.top.findNode("row1CtaBg")
    m.row1CtaIcon = m.top.findNode("row1CtaIcon")
    m.row1CtaLbl = m.top.findNode("row1CtaLbl")

    m.row2 = m.top.findNode("row2")
    m.row2Bg = m.top.findNode("row2Bg")
    m.row2FocusTag = m.top.findNode("row2FocusTag")
    m.row2Icon = m.top.findNode("row2Icon")
    m.row2Status = m.top.findNode("row2Status")
    m.row2CtaBg = m.top.findNode("row2CtaBg")
    m.row2CtaIcon = m.top.findNode("row2CtaIcon")
    m.row2CtaLbl = m.top.findNode("row2CtaLbl")

    m.btnStandalone = m.top.findNode("btnStandalone")
    m.btnStandaloneBg = m.top.findNode("btnStandaloneBg")
    m.btnStandaloneLbl = m.top.findNode("btnStandaloneLbl")
    m.btnRescan = m.top.findNode("btnRescan")
    m.btnRescanBg = m.top.findNode("btnRescanBg")
    m.btnRescanIcon = m.top.findNode("btnRescanIcon")
    m.btnRescanLbl = m.top.findNode("btnRescanLbl")

    m.focusIdx = 0

    m.top.observeField("visible", "onVisibleChanged")
    onPropsChanged()
end sub

sub onVisibleChanged()
    if m.top.visible then
        onPropsChanged()
        FocusContent()
    end if
end sub

sub onPropsChanged()
    m.modalRoot.translation = [-m.top.railOffset, 0]
    m.projLbl.text = "This Projector: " + m.top.projectorInfo
    m.discoveryLbl.text = m.top.discoveryText

    srcCnt = m.top.standaloneCount
    if srcCnt <= 0 then srcCnt = 5
    m.btnStandaloneLbl.text = "Continue in Standalone Mode (" + srcCnt.ToStr() + " Sources)"

    ' Row 0: PC Cluster
    pcTitle = m.top.pcName
    if pcTitle = "" then pcTitle = "HCT TV PC"
    m.row0Title.text = pcTitle + " (PC Cluster)"
    m.row0LanTag.visible = m.top.pcOnline
    if m.top.pcOnline then
        m.row0Dot.blendColor = "0x34D399FF"
        m.row0Status.color = "0x34D399FF"
        if m.top.pcStatusText <> "" then
            m.row0Status.text = m.top.pcStatusText
        else if m.top.pcUrl <> "" then
            m.row0Status.text = "Online · Ready to Stream 4K Anime4K (" + m.top.pcUrl + ")"
        else
            m.row0Status.text = "Online · Ready to Stream 4K Anime4K"
        end if
        m.row0CtaIcon.uri = "pkg:/images/icons/link.png"
        m.row0CtaLbl.text = "Pair Now"
    else
        m.row0Dot.blendColor = "0xF59E0BFF"
        m.row0Status.color = "0x94A3B8FF"
        if m.top.pcStatusText <> "" then
            m.row0Status.text = m.top.pcStatusText
        else if m.top.pcUrl <> "" then
            m.row0Status.text = "Offline · Wake-on-LAN Ready (" + m.top.pcUrl + ")"
        else
            m.row0Status.text = "Offline · Wake-on-LAN Ready"
        end if
        m.row0CtaIcon.uri = "pkg:/images/icons/power_settings_new.png"
        m.row0CtaLbl.text = "Send Wake-on-LAN"
    end if

    ' Row 1: Phone Companion
    phTitle = m.top.phoneName
    if phTitle = "" then phTitle = "Phone Companion"
    m.row1Title.text = phTitle
    m.row1LanTag.visible = m.top.phoneOnline
    if m.top.phoneOnline then
        m.row1Dot.blendColor = "0x34D399FF"
        m.row1Status.color = "0x34D399FF"
        if m.top.phoneStatusText <> "" then
            m.row1Status.text = m.top.phoneStatusText
        else if m.top.phoneUrl <> "" then
            m.row1Status.text = "Online · Ready to Sync Sources & Push CJK Text (" + m.top.phoneUrl + ")"
        else
            m.row1Status.text = "Online · Ready to Sync Sources & Push CJK Text"
        end if
    else
        m.row1Dot.blendColor = "0x94A3B8FF"
        m.row1Status.color = "0x94A3B8FF"
        if m.top.phoneStatusText <> "" then
            m.row1Status.text = m.top.phoneStatusText
        else
            m.row1Status.text = "Offline · Open Phone Companion on LAN"
        end if
    end if
    m.row1CtaIcon.uri = "pkg:/images/icons/link.png"
    m.row1CtaLbl.text = "Pair Now"

    ' Row 2: Manual IP
    if m.top.manualIpText <> "" then
        m.row2Status.text = "Specify Companion IP Address manually: " + m.top.manualIpText
    else
        m.row2Status.text = "Specify Companion IP Address manually (e.g. 192.168.4.12:19800)"
    end if

    UpdateFocusVisuals()
end sub

sub FocusContent()
    if m.top.phoneOnline and not m.top.pcOnline then
        m.focusIdx = 1
    else
        m.focusIdx = 0
    end if
    UpdateFocusVisuals()
    m.top.setFocus(true)
end sub

sub UpdateFocusVisuals()
    ' Row 0
    if m.focusIdx = 0 then
        m.row0Bg.uri = "pkg:/images/ui/section_focus.9.png"
        m.row0FocusTag.visible = true
        m.row0.scale = [1.01, 1.01]
        m.row0Icon.blendColor = "0x6C8CFFFF"
        m.row0CtaBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.row0CtaIcon.blendColor = "0x090B10FF"
        m.row0CtaLbl.color = "0x090B10FF"
    else
        m.row0Bg.uri = "pkg:/images/ui/section_bg.9.png"
        m.row0FocusTag.visible = false
        m.row0.scale = [1.0, 1.0]
        m.row0Icon.blendColor = "0x94A3B8FF"
        m.row0CtaBg.uri = "pkg:/images/ui/pill_surface.9.png"
        if m.top.pcOnline then
            m.row0CtaIcon.blendColor = "0x6C8CFFFF"
        else
            m.row0CtaIcon.blendColor = "0xF59E0BFF"
        end if
        m.row0CtaLbl.color = "0xE2E8F0FF"
    end if

    ' Row 1
    if m.focusIdx = 1 then
        m.row1Bg.uri = "pkg:/images/ui/section_focus.9.png"
        m.row1FocusTag.visible = true
        m.row1.scale = [1.01, 1.01]
        m.row1Icon.blendColor = "0x6C8CFFFF"
        m.row1CtaBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.row1CtaIcon.blendColor = "0x090B10FF"
        m.row1CtaLbl.color = "0x090B10FF"
    else
        m.row1Bg.uri = "pkg:/images/ui/section_bg.9.png"
        m.row1FocusTag.visible = false
        m.row1.scale = [1.0, 1.0]
        m.row1Icon.blendColor = "0x94A3B8FF"
        m.row1CtaBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.row1CtaIcon.blendColor = "0xE2E8F0FF"
        m.row1CtaLbl.color = "0xE2E8F0FF"
    end if

    ' Row 2
    if m.focusIdx = 2 then
        m.row2Bg.uri = "pkg:/images/ui/section_focus.9.png"
        m.row2FocusTag.visible = true
        m.row2.scale = [1.01, 1.01]
        m.row2Icon.blendColor = "0x6C8CFFFF"
        m.row2CtaBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.row2CtaIcon.blendColor = "0x090B10FF"
        m.row2CtaLbl.color = "0x090B10FF"
    else
        m.row2Bg.uri = "pkg:/images/ui/section_bg.9.png"
        m.row2FocusTag.visible = false
        m.row2.scale = [1.0, 1.0]
        m.row2Icon.blendColor = "0x94A3B8FF"
        m.row2CtaBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.row2CtaIcon.blendColor = "0x6C8CFFFF"
        m.row2CtaLbl.color = "0xCBD5E1FF"
    end if

    ' Footer buttons
    if m.focusIdx = 3 then
        m.btnStandaloneBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.btnStandaloneLbl.color = "0x090B10FF"
        m.btnStandalone.scale = [1.03, 1.03]
    else
        m.btnStandaloneBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.btnStandaloneLbl.color = "0xCBD5E1FF"
        m.btnStandalone.scale = [1.0, 1.0]
    end if

    if m.focusIdx = 4 then
        m.btnRescanBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.btnRescan.scale = [1.03, 1.03]
    else
        m.btnRescanBg.uri = "pkg:/images/ui/pill_accent.9.png"
        m.btnRescan.scale = [1.0, 1.0]
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or not m.top.visible then return false

    if key = "back" then
        m.top.dismissed = true
        return true
    else if key = "up" then
        if m.focusIdx = 4 or m.focusIdx = 3 then
            m.focusIdx = 2
        else if m.focusIdx > 0 then
            m.focusIdx = m.focusIdx - 1
        end if
        UpdateFocusVisuals()
        return true
    else if key = "down" then
        if m.focusIdx < 2 then
            m.focusIdx = m.focusIdx + 1
        else if m.focusIdx = 2 then
            m.focusIdx = 4
        end if
        UpdateFocusVisuals()
        return true
    else if key = "left" then
        if m.focusIdx = 4 then
            m.focusIdx = 3
            UpdateFocusVisuals()
        end if
        return true
    else if key = "right" then
        if m.focusIdx = 3 then
            m.focusIdx = 4
            UpdateFocusVisuals()
        end if
        return true
    else if key = "OK" then
        if m.focusIdx = 0 then
            if m.top.pcOnline then
                m.top.actionSelected = "pairPc"
            else
                m.top.actionSelected = "wolPc"
            end if
        else if m.focusIdx = 1 then
            m.top.actionSelected = "pairPhone"
        else if m.focusIdx = 2 then
            m.top.actionSelected = "manualIp"
        else if m.focusIdx = 3 then
            m.top.actionSelected = "standalone"
        else if m.focusIdx = 4 then
            m.top.actionSelected = "rescan"
        end if
        return true
    end if

    return true
end function
