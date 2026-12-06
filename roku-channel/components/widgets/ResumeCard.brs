sub init()
    m.cardScale = m.top.findNode("cardScale")
    m.focusGlow = m.top.findNode("focusGlow")
    m.cardIdleBg = m.top.findNode("cardIdleBg")
    m.thumbImg = m.top.findNode("thumbImg")
    m.bottomScrim = m.top.findNode("bottomScrim")
    m.focusRing = m.top.findNode("focusRing")
    m.resumePill = m.top.findNode("resumePill")
    m.scoreBadge = m.top.findNode("scoreBadge")
    m.scoreLabel = m.top.findNode("scoreLabel")
    m.playCircle = m.top.findNode("playCircle")
    m.titleLabel = m.top.findNode("titleLabel")
    m.metaLabel = m.top.findNode("metaLabel")
    m.qualityBg = m.top.findNode("qualityBg")
    m.qualityLabel = m.top.findNode("qualityLabel")
    m.progressTrack = m.top.findNode("progressTrack")
    m.progressFill = m.top.findNode("progressFill")

    m.cardW = 375
    m.cardH = 220
    m.progressVal = 0.0
    m.showResumeAlways = false

    onSizeChanged()
end sub

sub onSizeChanged()
    w = m.top.width
    h = m.top.height
    if w <= 0 then w = 375
    if h <= 0 then h = 220

    m.cardW = Int(w)
    m.cardH = Int(h)

    m.cardScale.scaleRotateCenter = [w * 0.5, h * 0.5]
    m.focusGlow.width = m.cardW + 28
    m.focusGlow.height = m.cardH + 28
    m.cardIdleBg.width = m.cardW
    m.cardIdleBg.height = m.cardH
    m.thumbImg.width = m.cardW
    m.thumbImg.height = m.cardH
    m.thumbImg.loadWidth = m.cardW
    m.thumbImg.loadHeight = m.cardH

    scrimTop = Int(m.cardH * 0.35)
    m.bottomScrim.translation = [0, scrimTop]
    m.bottomScrim.width = m.cardW
    m.bottomScrim.height = m.cardH - scrimTop

    m.focusRing.width = m.cardW
    m.focusRing.height = m.cardH
    m.scoreBadge.translation = [m.cardW - 90, 12]
    m.playCircle.translation = [Int((m.cardW - 56) / 2), Int((m.cardH - 56) / 2)]

    m.titleLabel.translation = [14, m.cardH - 76]
    m.titleLabel.width = m.cardW - 28
    m.metaLabel.translation = [14, m.cardH - 46]
    m.metaLabel.width = m.cardW - 134
    m.qualityBg.translation = [m.cardW - 110, m.cardH - 47]

    innerW = m.cardW - 28
    m.progressTrack.translation = [14, m.cardH - 16]
    m.progressTrack.width = innerW
    m.progressFill.translation = [14, m.cardH - 16]
    m.progressFill.width = Int(innerW * m.progressVal)
end sub

sub onItemContentChanged()
    item = m.top.itemContent
    if item = invalid then return

    m.titleLabel.text = item.title

    imgUri = ""
    if item.HDPosterUrl <> invalid and item.HDPosterUrl <> "" then
        imgUri = item.HDPosterUrl
    else if item.hasField("thumbUrl") and item.thumbUrl <> invalid and item.thumbUrl <> "" then
        imgUri = item.thumbUrl
    else if item.hasField("poster") and item.poster <> invalid and item.poster <> "" then
        imgUri = item.poster
    end if
    if imgUri <> "" then
        m.thumbImg.uri = imgUri
    else
        m.thumbImg.uri = "pkg:/images/poster_placeholder.png"
    end if

    sc = ""
    if item.hasField("score") then sc = SafeFieldStr(item.score)
    if sc <> "" and sc <> "0" and sc <> "0.0" then
        m.scoreLabel.text = sc
        m.scoreBadge.visible = true
    else
        m.scoreBadge.visible = false
    end if

    metaStr = ""
    if item.hasField("metaText") and item.metaText <> invalid then
        metaStr = item.metaText
    else if item.hasField("episodeTitle") and item.episodeTitle <> invalid then
        metaStr = item.episodeTitle
    end if
    m.metaLabel.text = metaStr

    qualStr = ""
    if item.hasField("qualityText") and item.qualityText <> invalid then
        qualStr = item.qualityText
    end if
    if qualStr <> "" then
        m.qualityLabel.text = qualStr
        m.qualityBg.visible = true
    else
        m.qualityBg.visible = false
    end if

    prog = 0.0
    if item.hasField("progress") and item.progress <> invalid then
        prog = item.progress
    else if item.hasField("positionSec") and item.hasField("durationSec") then
        dur = item.durationSec
        if dur <> invalid and dur > 0 then
            prog = item.positionSec / dur
        end if
    end if
    if prog < 0.0 then prog = 0.0
    if prog > 1.0 then prog = 1.0
    m.progressVal = prog

    m.showResumeAlways = false
    if item.hasField("showResume") and item.showResume = true then
        m.showResumeAlways = true
    end if

    onSizeChanged()
    UpdateFocusVisuals(m.top.focusPercent)
end sub

sub onFocusChanged()
    UpdateFocusVisuals(m.top.focusPercent)
end sub

sub UpdateFocusVisuals(fp as Float)
    sc = 1.0 + (fp * 0.03)
    m.cardScale.scale = [sc, sc]
    m.focusGlow.opacity = fp * 0.92
    m.focusRing.opacity = fp
    m.playCircle.opacity = fp
    m.thumbImg.opacity = 0.88 + (fp * 0.12)
    m.resumePill.visible = (fp > 0.35 or m.showResumeAlways)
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
