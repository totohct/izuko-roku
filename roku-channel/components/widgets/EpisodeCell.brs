sub init()
    m.cellScale = m.top.findNode("cellScale")
    m.bg = m.top.findNode("bg")
    m.focusDot = m.top.findNode("focusDot")
    m.numLabel = m.top.findNode("numLabel")
    m.finaleBadge = m.top.findNode("finaleBadge")
    m.finaleLbl = m.top.findNode("finaleLbl")
    m.diskBadge = m.top.findNode("diskBadge")
    m.watchedIcon = m.top.findNode("watchedIcon")
    m.titleLabel = m.top.findNode("titleLabel")

    m.cellW = 218
    m.cellH = 78
    m.isCached = false
    m.isWatched = false
    m.isFinale = false
    m.isSpecial = false
    m.badgeText = ""

    onSizeChanged()
end sub

sub onSizeChanged()
    w = m.top.width
    h = m.top.height
    if w <= 0 then w = 218
    if h <= 0 then h = 78

    m.cellW = Int(w)
    m.cellH = Int(h)

    m.cellScale.scaleRotateCenter = [w * 0.5, h * 0.5]
    m.bg.width = m.cellW
    m.bg.height = m.cellH

    topY = 10
    if m.cellH < 76 then topY = 8

    m.focusDot.translation = [12, topY + 9]
    m.finaleBadge.translation = [m.cellW - 70, topY + 2]
    m.diskBadge.translation = [m.cellW - 56, topY + 2]
    m.watchedIcon.translation = [m.cellW - 30, topY + 4]

    titleY = m.cellH - 34
    if m.cellH < 76 then titleY = m.cellH - 32
    m.titleLabel.translation = [12, titleY]
    m.titleLabel.width = m.cellW - 24

    UpdateVisuals(m.top.focusPercent)
end sub

sub onItemChanged()
    item = m.top.itemContent
    if item = invalid then return

    epSort = "1"
    if item.hasField("epSort") and item.epSort <> invalid then
        epSort = item.epSort.ToStr()
    end if
    prefix = "EP"
    if item.hasField("prefix") and item.prefix <> invalid and item.prefix <> "" then
        prefix = item.prefix
    end if
    m.numLabel.text = prefix + " " + epSort
    m.titleLabel.text = item.title

    m.isCached = (item.hasField("isCached") and item.isCached = true) or (item.hasField("cached") and item.cached = true)
    m.isWatched = (item.hasField("isWatched") and item.isWatched = true) or (item.hasField("watched") and item.watched = true)
    m.isFinale = (item.hasField("isFinale") and item.isFinale = true)
    m.isSpecial = (item.hasField("isSpecial") and item.isSpecial = true)

    m.badgeText = ""
    if item.hasField("badgeText") and item.badgeText <> invalid then
        m.badgeText = item.badgeText
    end if

    UpdateVisuals(m.top.focusPercent)
end sub

sub onFocusChanged()
    UpdateVisuals(m.top.focusPercent)
end sub

sub UpdateVisuals(fp as Float)
    sc = 1.0 + (fp * 0.03)
    m.cellScale.scale = [sc, sc]

    isFoc = (fp > 0.3)
    if isFoc then
        m.bg.uri = "pkg:/images/ui/ep_focus.9.png"
        m.focusDot.visible = true
        m.numLabel.translation = [26, m.focusDot.translation[1] - 9]
        m.numLabel.width = m.cellW - 96
        m.titleLabel.color = "0xF1F5F9FF"
    else
        if m.isCached then
            m.bg.uri = "pkg:/images/ui/ep_cached.9.png"
        else
            m.bg.uri = "pkg:/images/ui/ep_idle.9.png"
        end if
        m.focusDot.visible = false
        topY = 10
        if m.cellH < 76 then topY = 8
        m.numLabel.translation = [12, topY]
        m.numLabel.width = m.cellW - 76
        m.titleLabel.color = "0x94A3B8FF"
    end if

    if m.isSpecial and not isFoc then
        m.cellScale.opacity = 0.70
    else
        m.cellScale.opacity = 1.0
    end if

    if m.isFinale or (isFoc and m.badgeText <> "") then
        tagStr = m.badgeText
        if tagStr = "" then tagStr = "FINALE"
        m.finaleLbl.text = tagStr
        m.finaleBadge.visible = true
        m.diskBadge.visible = false
        m.watchedIcon.visible = false
    else if m.isCached then
        m.finaleBadge.visible = false
        m.diskBadge.visible = true
        m.watchedIcon.visible = false
    else if m.isWatched then
        m.finaleBadge.visible = false
        m.diskBadge.visible = false
        m.watchedIcon.visible = true
    else
        m.finaleBadge.visible = false
        m.diskBadge.visible = false
        m.watchedIcon.visible = false
    end if
end sub
