sub init()
    m.posterImg = m.top.findNode("posterImg")
    m.titleLabel = m.top.findNode("titleLabel")
    m.scoreLabel = m.top.findNode("scoreLabel")
    m.scoreBadge = m.top.findNode("scoreBadge")
    m.focusRing = m.top.findNode("focusRing")
end sub

sub onItemContentChanged()
    item = m.top.itemContent
    if item = invalid then return
    m.titleLabel.text = item.title
    if item.HDPosterUrl <> invalid and item.HDPosterUrl <> "" then
        m.posterImg.uri = item.HDPosterUrl
    else
        m.posterImg.uri = "pkg:/images/poster_placeholder.png"
    end if
    sc = ""
    if item.hasField("score") then sc = item.score
    if sc <> invalid and sc <> "" and sc <> "0" and sc <> "0.0" then
        m.scoreLabel.text = sc
        m.scoreBadge.visible = true
    else
        m.scoreBadge.visible = false
    end if
end sub

sub onFocusChanged()
    fp = m.top.focusPercent
    if fp > 0.3 then
        m.focusRing.opacity = fp
        m.titleLabel.color = "0xFFFFFFFF"
    else
        m.focusRing.opacity = 0.0
        m.titleLabel.color = "0xC9D1D9FF"
    end if
end sub
