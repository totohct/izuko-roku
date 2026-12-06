sub init()
    m.titleLbl = m.top.findNode("titleLbl")
    m.subtitleLbl = m.top.findNode("subtitleLbl")
    m.thumbImg = m.top.findNode("thumbImg")
    m.durBg = m.top.findNode("durBg")
    m.durLbl = m.top.findNode("durLbl")
    m.epBadgeLbl = m.top.findNode("epBadgeLbl")
    m.metaLbl = m.top.findNode("metaLbl")
    m.animeTitleLbl = m.top.findNode("animeTitleLbl")
    m.epTitleLbl = m.top.findNode("epTitleLbl")
    m.cacheLbl = m.top.findNode("cacheLbl")
    m.offlineLbl = m.top.findNode("offlineLbl")
    m.msgLbl = m.top.findNode("msgLbl")

    m.btnNodes = [
        { grp: m.top.findNode("btn0"), bg: m.top.findNode("btn0Bg"), icon: m.top.findNode("btn0Icon"), lbl: m.top.findNode("btn0Lbl"), iconUri: "pkg:/images/icons/refresh.png", idleIconColor: "0x6C8CFFFF", defaultIconUri: "pkg:/images/icons/refresh.png", defaultIdleIconColor: "0x6C8CFFFF" },
        { grp: m.top.findNode("btn1"), bg: m.top.findNode("btn1Bg"), icon: m.top.findNode("btn1Icon"), lbl: m.top.findNode("btn1Lbl"), iconUri: "pkg:/images/icons/cloud_queue.png", idleIconColor: "0x6C8CFFFF", defaultIconUri: "pkg:/images/icons/cloud_queue.png", defaultIdleIconColor: "0x6C8CFFFF" },
        { grp: m.top.findNode("btn2"), bg: m.top.findNode("btn2Bg"), icon: m.top.findNode("btn2Icon"), lbl: m.top.findNode("btn2Lbl"), iconUri: "pkg:/images/icons/close.png", idleIconColor: "0x94A3B8FF", defaultIconUri: "pkg:/images/icons/close.png", defaultIdleIconColor: "0x94A3B8FF" }
    ]

    m.btnCount = 0
    m.focusedIdx = 0

    m.top.observeField("visible", "onVisibleChanged")
    onPropsChanged()
    onButtonsChanged()
end sub

sub onVisibleChanged()
    if m.top.visible then
        onPropsChanged()
        onButtonsChanged()
        FocusContent()
    end if
end sub

sub onPropsChanged()
    m.titleLbl.text = m.top.title
    m.subtitleLbl.text = m.top.subtitle
    m.msgLbl.text = m.top.message

    if m.top.thumbnailUrl <> "" then
        m.thumbImg.uri = m.top.thumbnailUrl
    else
        m.thumbImg.uri = "pkg:/images/poster_placeholder.png"
    end if

    if m.top.durationText <> "" then
        m.durBg.visible = true
        m.durLbl.text = m.top.durationText
    else
        m.durBg.visible = false
    end if

    epLbl = m.top.episodeLabel
    if epLbl = "" then epLbl = "EPISODE"
    m.epBadgeLbl.text = epLbl

    m.metaLbl.text = m.top.metaText
    if m.top.animeTitle <> "" then
        m.animeTitleLbl.text = m.top.animeTitle
    else
        m.animeTitleLbl.text = m.top.title
    end if
    m.epTitleLbl.text = m.top.episodeTitle

    if m.top.cacheStatusText <> "" then
        m.cacheLbl.text = m.top.cacheStatusText
    else
        m.cacheLbl.text = "Cached on Phone"
    end if
    if m.top.offlineStatusText <> "" then
        m.offlineLbl.text = m.top.offlineStatusText
    else
        m.offlineLbl.text = "Phone App Offline"
    end if
end sub

sub onButtonsChanged()
    btns = m.top.buttons
    if btns = invalid then btns = []
    cnt = btns.Count()
    if cnt > 3 then cnt = 3
    m.btnCount = cnt

    if cnt = 1 then
        bw = 360
        gap = 0
        startX = Int((916 - bw) / 2)
    else if cnt = 2 then
        bw = 448
        gap = 20
        startX = 0
    else
        bw = 292
        gap = 20
        startX = 0
    end if

    for i = 0 to 2
        bn = m.btnNodes[i]
        if i < cnt then
            bn.grp.visible = true
            bn.grp.translation = [startX + i * (bw + gap), 0]
            bn.grp.scaleRotateCenter = [bw * 0.5, 28]
            bn.bg.width = bw
            bn.bg.height = 56

            btnTxt = btns[i]
            lTxt = LCase(btnTxt)
            isCancel = (Instr(1, lTxt, "cancel") > 0 or Instr(1, lTxt, "close") > 0 or Instr(1, btnTxt, "取消") > 0 or Instr(1, btnTxt, "キャンセル") > 0)
            if isCancel or (cnt = 2 and i = 1 and Instr(1, lTxt, "stream") = 0 and Instr(1, lTxt, "online") = 0 and Instr(1, btnTxt, "線上") = 0 and Instr(1, btnTxt, "在线") = 0 and Instr(1, btnTxt, "オンライン") = 0) then
                bn.iconUri = "pkg:/images/icons/close.png"
                bn.idleIconColor = "0x94A3B8FF"
            else
                bn.iconUri = bn.defaultIconUri
                bn.idleIconColor = bn.defaultIdleIconColor
            end if

            bn.icon.uri = bn.iconUri
            bn.lbl.width = bw - 68
            bn.lbl.height = 56
            bn.lbl.text = btnTxt
        else
            bn.grp.visible = false
        end if
    end for

    if m.focusedIdx >= cnt then m.focusedIdx = 0
    UpdateButtonStyles()
end sub

sub FocusContent()
    m.focusedIdx = 0
    UpdateButtonStyles()
    m.top.setFocus(true)
end sub

sub UpdateButtonStyles()
    for i = 0 to m.btnCount - 1
        bn = m.btnNodes[i]
        if i = m.focusedIdx then
            bn.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            bn.icon.blendColor = "0x090B10FF"
            bn.lbl.color = "0x090B10FF"
            bn.grp.scale = [1.03, 1.03]
        else
            bn.bg.uri = "pkg:/images/ui/pill_surface.9.png"
            bn.icon.blendColor = bn.idleIconColor
            bn.grp.scale = [1.0, 1.0]
            if i = m.btnCount - 1 and m.btnCount > 1 then
                bn.lbl.color = "0xCBD5E1FF"
            else
                bn.lbl.color = "0xF1F5F9FF"
            end if
        end if
    end for
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or not m.top.visible then return false

    if key = "back" then
        m.top.dismissed = true
        return true
    else if key = "left" then
        if m.btnCount > 1 then
            m.focusedIdx = (m.focusedIdx - 1 + m.btnCount) mod m.btnCount
            UpdateButtonStyles()
        end if
        return true
    else if key = "right" then
        if m.btnCount > 1 then
            m.focusedIdx = (m.focusedIdx + 1) mod m.btnCount
            UpdateButtonStyles()
        end if
        return true
    else if key = "OK" then
        if m.btnCount > 0 then
            m.top.selectedIndex = m.focusedIdx
        end if
        return true
    end if

    return true
end function
