sub init()
    m.cardScale = m.top.findNode("cardScale")
    m.focusGlow = m.top.findNode("focusGlow")
    m.cardShadow = m.top.findNode("cardShadow")
    m.cardIdleBg = m.top.findNode("cardIdleBg")
    m.posterImg = m.top.findNode("posterImg")
    m.cardSheen = m.top.findNode("cardSheen")
    m.bottomScrim = m.top.findNode("bottomScrim")
    m.focusRing = m.top.findNode("focusRing")
    m.topLeftBadge = m.top.findNode("topLeftBadge")
    m.topLeftLabel = m.top.findNode("topLeftLabel")
    m.scoreBadge = m.top.findNode("scoreBadge")
    m.scoreLabel = m.top.findNode("scoreLabel")
    m.playCircle = m.top.findNode("playCircle")
    m.bottomLeftTag = m.top.findNode("bottomLeftTag")
    m.bottomLeftLbl = m.top.findNode("bottomLeftLbl")
    m.bottomRightTag = m.top.findNode("bottomRightTag")
    m.bottomRightLbl = m.top.findNode("bottomRightLbl")
    m.titleLabel = m.top.findNode("titleLabel")
    m.subtitleLabel = m.top.findNode("subtitleLabel")

    m.posterW = 296
    m.posterH = 444
    m.badgeText = ""
    m.badgeTone = ""
    m.hasSubtitle = false

    onSizeChanged()
end sub

sub onSizeChanged()
    w = m.top.width
    h = m.top.height
    if w <= 0 then w = 296
    if w < 60 then w = 60
    if h <= 0 then h = 508

    captionH = 60
    if w < 250 then captionH = 50
    posterW = Int(w)
    posterH = Int(h - captionH - 4)
    if posterH < 120 then posterH = 120

    m.posterW = posterW
    m.posterH = posterH

    m.cardScale.scaleRotateCenter = [posterW * 0.5, posterH * 0.5]
    m.focusGlow.width = posterW + 28
    m.focusGlow.height = posterH + 28
    m.cardShadow.width = posterW + 8
    m.cardShadow.height = posterH + 8
    m.cardIdleBg.width = posterW
    m.cardIdleBg.height = posterH
    m.posterImg.width = posterW
    m.posterImg.height = posterH
    m.posterImg.loadWidth = posterW
    m.posterImg.loadHeight = posterH
    m.cardSheen.width = posterW
    m.cardSheen.height = posterH

    scrimTop = Int(posterH * 0.45)
    m.bottomScrim.translation = [0, scrimTop]
    m.bottomScrim.width = posterW
    m.bottomScrim.height = posterH - scrimTop

    m.focusRing.width = posterW
    m.focusRing.height = posterH

    m.scoreBadge.translation = [posterW - 90, 10]
    m.playCircle.translation = [Int((posterW - 56) / 2), Int((posterH - 56) / 2)]

    m.bottomLeftTag.translation = [10, posterH - 34]
    brWCur = Int(m.bottomRightTag.width)
    if brWCur <= 0 then brWCur = 100
    m.bottomRightTag.translation = [posterW - brWCur - 10, posterH - 34]

    m.titleLabel.translation = [0, posterH + 8]
    m.titleLabel.width = posterW
    m.subtitleLabel.translation = [0, posterH + 36]
    m.subtitleLabel.width = posterW

    if m.hasSubtitle then
        m.titleLabel.maxLines = 1
        m.titleLabel.wrap = false
        m.titleLabel.height = 26
        m.subtitleLabel.visible = true
    else
        m.titleLabel.maxLines = 2
        m.titleLabel.wrap = true
        m.titleLabel.height = captionH
        m.subtitleLabel.visible = false
    end if

    UpdateTopLeftBadge(m.top.focusPercent)
end sub

sub onItemContentChanged()
    item = m.top.itemContent
    if item = invalid then return

    m.titleLabel.text = item.title

    imgUri = ""
    if item.HDPosterUrl <> invalid and item.HDPosterUrl <> "" then
        imgUri = item.HDPosterUrl
    else if item.hasField("poster") and item.poster <> invalid and item.poster <> "" then
        imgUri = item.poster
    end if
    if imgUri <> "" then
        m.posterImg.uri = imgUri
    else
        m.posterImg.uri = "pkg:/images/poster_placeholder.png"
    end if

    sc = ""
    if item.hasField("score") then sc = SafeFieldStr(item.score)
    if sc <> "" and sc <> "0" and sc <> "0.0" then
        m.scoreLabel.text = sc
        m.scoreBadge.visible = true
    else
        m.scoreBadge.visible = false
    end if

    m.badgeText = ""
    if item.hasField("badgeText") and item.badgeText <> invalid then
        m.badgeText = item.badgeText
    end if
    m.badgeTone = ""
    if item.hasField("badgeTone") and item.badgeTone <> invalid then
        m.badgeTone = LCase(item.badgeTone)
    end if

    subStr = ""
    if item.hasField("subtitle") and item.subtitle <> invalid then
        subStr = item.subtitle
    end if
    m.hasSubtitle = (subStr <> "")
    m.subtitleLabel.text = subStr

    blStr = ""
    if item.hasField("bottomLeftTag") and item.bottomLeftTag <> invalid then
        blStr = item.bottomLeftTag
    end if
    if blStr <> "" then
        blW = Len(blStr) * 9 + 20
        if blW < 64 then blW = 64
        maxBlW = m.posterW - 20
        if maxBlW < 32 then maxBlW = 32
        if blW > maxBlW then blW = maxBlW
        m.bottomLeftTag.width = blW
        m.bottomLeftLbl.width = blW
        m.bottomLeftLbl.text = blStr
        m.bottomLeftTag.visible = true
    else
        m.bottomLeftTag.visible = false
    end if

    brStr = ""
    if item.hasField("bottomRightTag") and item.bottomRightTag <> invalid then
        brStr = item.bottomRightTag
    end if
    if brStr <> "" then
        brW = Len(brStr) * 9 + 20
        if brW < 64 then brW = 64
        if brW > 140 then brW = 140
        m.bottomRightTag.translation = [m.posterW - brW - 10, m.posterH - 34]
        m.bottomRightTag.width = brW
        m.bottomRightLbl.width = brW
        m.bottomRightLbl.text = brStr
        m.bottomRightTag.visible = true
    else
        m.bottomRightTag.visible = false
    end if

    onSizeChanged()
end sub

sub UpdateTopLeftBadge(fp as Float)
    if m.badgeText <> "" then
        bw = Len(m.badgeText) * 10 + 26
        if bw < 76 then bw = 76
        maxBw = m.posterW - 104
        if maxBw < 48 then maxBw = 48
        if bw > maxBw then bw = maxBw
        if bw < 48 then bw = 48
        m.topLeftBadge.width = bw
        m.topLeftLabel.width = bw
        m.topLeftLabel.text = m.badgeText

        if m.badgeTone = "emerald" then
            m.topLeftBadge.uri = "pkg:/images/ui/pill_emerald.9.png"
            m.topLeftBadge.height = 32
            m.topLeftLabel.height = 32
            m.topLeftLabel.color = "0x34D399FF"
        else if m.badgeTone = "amber" then
            m.topLeftBadge.uri = "pkg:/images/ui/pill_amber.9.png"
            m.topLeftBadge.height = 32
            m.topLeftLabel.height = 32
            m.topLeftLabel.color = "0xFBBF24FF"
        else if m.badgeTone = "accent" then
            m.topLeftBadge.uri = "pkg:/images/ui/pill_accent.9.png"
            m.topLeftBadge.height = 36
            m.topLeftLabel.height = 36
            m.topLeftLabel.color = "0x090B10FF"
        else
            m.topLeftBadge.uri = "pkg:/images/ui/pill_glass.9.png"
            m.topLeftBadge.height = 32
            m.topLeftLabel.height = 32
            m.topLeftLabel.color = "0xE2E8F0FF"
        end if
        m.topLeftBadge.visible = true
    else if fp > 0.35 then
        m.topLeftBadge.uri = "pkg:/images/ui/pill_accent.9.png"
        m.topLeftBadge.width = 96
        m.topLeftBadge.height = 36
        m.topLeftLabel.width = 96
        m.topLeftLabel.height = 36
        m.topLeftLabel.color = "0x090B10FF"
        m.topLeftLabel.text = "FOCUSED"
        m.topLeftBadge.visible = true
    else
        m.topLeftBadge.visible = false
    end if
end sub

sub onFocusChanged()
    fp = m.top.focusPercent
    sc = 1.0 + (fp * 0.03)
    m.cardScale.scale = [sc, sc]
    m.focusGlow.opacity = fp * 0.92
    m.cardSheen.opacity = fp * 0.45
    m.focusRing.opacity = fp
    m.playCircle.opacity = fp
    m.posterImg.opacity = 0.88 + (fp * 0.12)

    if fp > 0.25 then
        m.titleLabel.color = "0xFFFFFFFF"
    else
        m.titleLabel.color = "0xCBD5E1FF"
    end if

    UpdateTopLeftBadge(fp)
end sub

function SafeFieldStr(val as Dynamic) as String
    if val = invalid then return ""
    vt = Type(val)
    if vt = "roString" or vt = "String" then return val
    if vt = "roInt" or vt = "Integer" or vt = "roInteger" or vt = "LongInteger" or vt = "roFloat" or vt = "Float" or vt = "Double" or vt = "roDouble" then
        return val.ToStr()
    end if
    return ""
end function
