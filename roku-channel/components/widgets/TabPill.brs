sub init()
    m.pillScale = m.top.findNode("pillScale")
    m.bg = m.top.findNode("bg")
    m.contentRow = m.top.findNode("contentRow")
    m.dot = m.top.findNode("dot")
    m.icon = m.top.findNode("icon")
    m.titleLabel = m.top.findNode("titleLabel")

    m.hasExplicitActive = false
    m.isActive = false
    m.iconColorIdle = "0xCBD5E1FF"

    onSizeChanged()
end sub

sub onSizeChanged()
    w = m.top.width
    h = m.top.height
    if w <= 0 then w = 200
    if w < 36 then w = 36
    if h <= 0 then h = 46
    if h < 36 then h = 36

    m.pillScale.scaleRotateCenter = [w * 0.5, h * 0.5]
    m.bg.width = w
    m.bg.height = h
    m.contentRow.translation = [Int(w * 0.5), Int(h * 0.5)]
    m.titleLabel.height = h
    maxW = Int(w - 24)
    if maxW < 40 then maxW = 40
    m.titleLabel.maxWidth = maxW
end sub

sub onItemChanged()
    item = m.top.itemContent
    if item = invalid then return

    m.titleLabel.text = item.title

    m.hasExplicitActive = item.hasField("active") or item.hasField("selected")
    m.isActive = false
    if item.hasField("active") and item.active = true then m.isActive = true
    if item.hasField("selected") and item.selected = true then m.isActive = true

    if item.hasField("iconUri") and item.iconUri <> invalid and item.iconUri <> "" then
        m.icon.uri = item.iconUri
        m.icon.visible = true
    else
        m.icon.visible = false
    end if

    if item.hasField("iconColor") and item.iconColor <> invalid and item.iconColor <> "" then
        m.iconColorIdle = item.iconColor
    else
        m.iconColorIdle = "0xCBD5E1FF"
    end if

    if item.hasField("dotColor") and item.dotColor <> invalid and item.dotColor <> "" then
        m.dot.blendColor = item.dotColor
        m.dot.visible = true
    else
        m.dot.visible = false
    end if

    onSizeChanged()
    UpdateVisuals(m.top.focusPercent)
end sub

sub onFocusChanged()
    UpdateVisuals(m.top.focusPercent)
end sub

sub UpdateVisuals(fp as Float)
    sc = 1.0 + (fp * 0.04)
    m.pillScale.scale = [sc, sc]

    isFoc = (fp > 0.35)
    if m.hasExplicitActive then
        if m.isActive and isFoc then
            m.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.titleLabel.color = "0x090B10FF"
            m.icon.blendColor = "0x090B10FF"
        else if m.isActive then
            m.bg.uri = "pkg:/images/ui/pill_accent.9.png"
            m.titleLabel.color = "0x090B10FF"
            m.icon.blendColor = "0x090B10FF"
        else if isFoc then
            m.bg.uri = "pkg:/images/ui/pill_surface_focus.9.png"
            m.titleLabel.color = "0xFFFFFFFF"
            m.icon.blendColor = "0xFFFFFFFF"
        else
            m.bg.uri = "pkg:/images/ui/pill_surface.9.png"
            m.titleLabel.color = "0xCBD5E1FF"
            m.icon.blendColor = m.iconColorIdle
        end if
    else
        if isFoc then
            m.bg.uri = "pkg:/images/ui/pill_accent.9.png"
            m.titleLabel.color = "0x090B10FF"
            m.icon.blendColor = "0x090B10FF"
        else
            m.bg.uri = "pkg:/images/ui/pill_surface.9.png"
            m.titleLabel.color = "0xCBD5E1FF"
            m.icon.blendColor = m.iconColorIdle
        end if
    end if
end sub
