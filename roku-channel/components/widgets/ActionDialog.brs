sub init()
    m.cardGroup = m.top.findNode("cardGroup")
    m.cardBg = m.top.findNode("cardBg")
    m.hdrIcon = m.top.findNode("hdrIcon")
    m.titleLbl = m.top.findNode("titleLbl")
    m.badgePill = m.top.findNode("badgePill")
    m.badgeLbl = m.top.findNode("badgeLbl")
    m.subtitleLbl = m.top.findNode("subtitleLbl")

    m.targetBox = m.top.findNode("targetBox")
    m.targetLabelLbl = m.top.findNode("targetLabelLbl")
    m.targetTitleLbl = m.top.findNode("targetTitleLbl")
    m.targetSubLbl = m.top.findNode("targetSubLbl")
    m.metricPill = m.top.findNode("metricPill")
    m.metricLbl = m.top.findNode("metricLbl")
    m.detail1Icon = m.top.findNode("detail1Icon")
    m.detail1Lbl = m.top.findNode("detail1Lbl")
    m.detail2Icon = m.top.findNode("detail2Icon")
    m.detail2Lbl = m.top.findNode("detail2Lbl")

    m.msgLbl = m.top.findNode("msgLbl")
    m.btnRow = m.top.findNode("btnRow")
    m.btnNodes = [
        { grp: m.top.findNode("btn0"), bg: m.top.findNode("btn0Bg"), lbl: m.top.findNode("btn0Lbl") },
        { grp: m.top.findNode("btn1"), bg: m.top.findNode("btn1Bg"), lbl: m.top.findNode("btn1Lbl") },
        { grp: m.top.findNode("btn2"), bg: m.top.findNode("btn2Bg"), lbl: m.top.findNode("btn2Lbl") }
    ]

    m.btnCount = 0
    m.focusedIdx = 0

    m.top.observeField("visible", "onVisibleChanged")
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

    tone = LCase(m.top.tone)
    if tone = "accent" then
        m.hdrIcon.uri = "pkg:/images/icons/warning.png"
        m.hdrIcon.blendColor = "0x6C8CFFFF"
        m.subtitleLbl.color = "0x94A3B8FF"
        m.badgePill.uri = "pkg:/images/ui/pill_glass.9.png"
        m.badgePill.translation = [534, 35]
        m.badgePill.height = 34
        m.badgeLbl.height = 34
    else
        m.hdrIcon.uri = "pkg:/images/icons/delete_forever.png"
        m.hdrIcon.blendColor = "0xFB7185FF"
        m.subtitleLbl.color = "0xFB7185FF"
        m.badgePill.uri = "pkg:/images/ui/pill_rose.9.png"
        m.badgePill.translation = [534, 28]
        m.badgePill.height = 48
        m.badgeLbl.height = 48
    end if

    if m.top.badgeText <> "" then
        m.badgePill.visible = true
        m.badgeLbl.text = m.top.badgeText
        m.titleLbl.width = 430
        m.subtitleLbl.width = 430
    else
        m.badgePill.visible = false
        m.titleLbl.width = 574
        m.subtitleLbl.width = 574
    end if

    if m.top.subtitle <> "" then
        m.subtitleLbl.visible = true
        m.subtitleLbl.text = m.top.subtitle
    else
        m.subtitleLbl.visible = false
    end if

    hasTarget = (m.top.targetTitle <> "")
    if hasTarget then
        m.targetBox.visible = true
        m.targetLabelLbl.text = m.top.targetLabel
        m.targetTitleLbl.text = m.top.targetTitle
        m.targetSubLbl.text = m.top.targetSubtitle

        if m.top.targetMetric <> "" then
            m.metricPill.visible = true
            m.metricLbl.text = m.top.targetMetric
        else
            m.metricPill.visible = false
        end if

        m.detail1Icon.visible = (m.top.detailLine1 <> "")
        m.detail1Lbl.text = m.top.detailLine1
        m.detail2Icon.visible = (m.top.detailLine2 <> "")
        m.detail2Lbl.text = m.top.detailLine2

        cardH = 540
        m.cardBg.height = cardH
        m.cardGroup.translation = [610, Int((1080 - cardH) / 2)]
        m.msgLbl.translation = [32, 280]
        m.msgLbl.height = 136
        m.msgLbl.maxLines = 4
        m.btnRow.translation = [32, 452]
    else
        m.targetBox.visible = false
        cardH = 410
        m.cardBg.height = cardH
        m.cardGroup.translation = [610, Int((1080 - cardH) / 2)]
        msgY = 96
        if m.subtitleLbl.visible then msgY = 104
        m.msgLbl.translation = [32, msgY]
        m.msgLbl.height = 200
        m.msgLbl.maxLines = 5
        m.btnRow.translation = [32, 326]
    end if

    m.msgLbl.text = m.top.message
end sub

sub onButtonsChanged()
    btns = m.top.buttons
    if btns = invalid then btns = []
    cnt = btns.Count()
    if cnt > 3 then cnt = 3
    m.btnCount = cnt

    if cnt = 1 then
        bw = 320
        gap = 0
        startX = Int((636 - bw) / 2)
    else if cnt = 2 then
        bw = 308
        gap = 20
        startX = 0
    else
        bw = 202
        gap = 15
        startX = 0
    end if

    for i = 0 to 2
        bn = m.btnNodes[i]
        if i < cnt then
            bn.grp.visible = true
            bn.grp.translation = [startX + i * (bw + gap), 0]
            bn.grp.scaleRotateCenter = [bw * 0.5, 24]
            bn.bg.width = bw
            bn.bg.height = 48
            bn.lbl.width = bw
            bn.lbl.height = 48
            bn.lbl.text = btns[i]
        else
            bn.grp.visible = false
        end if
    end for

    if m.focusedIdx >= cnt then
        if cnt > 0 then
            m.focusedIdx = cnt - 1
        else
            m.focusedIdx = 0
        end if
    end if
    UpdateButtonStyles()
end sub

sub FocusContent()
    if m.btnCount <= 0 then
        m.focusedIdx = 0
    else if m.top.defaultIndex >= 0 and m.top.defaultIndex < m.btnCount then
        m.focusedIdx = m.top.defaultIndex
    else
        m.focusedIdx = m.btnCount - 1
    end if
    UpdateButtonStyles()
    m.top.setFocus(true)
end sub

sub UpdateButtonStyles()
    tone = LCase(m.top.tone)
    for i = 0 to m.btnCount - 1
        bn = m.btnNodes[i]
        if i = m.focusedIdx then
            bn.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            bn.lbl.color = "0x090B10FF"
            bn.grp.scale = [1.03, 1.03]
        else
            bn.bg.uri = "pkg:/images/ui/pill_surface.9.png"
            bn.grp.scale = [1.0, 1.0]
            if i = 0 and tone = "danger" and m.btnCount > 1 then
                bn.lbl.color = "0xFB7185FF"
            else
                bn.lbl.color = "0xCBD5E1FF"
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
