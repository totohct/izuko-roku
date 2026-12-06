sub init()
    m.bgRect = m.top.findNode("bgRect")
    m.headerLbl = m.top.findNode("headerLbl")
    m.countsLbl = m.top.findNode("countsLbl")
    m.repoLbl = m.top.findNode("repoLbl")
    m.syncBtn = m.top.findNode("syncBtn")
    m.syncBtnBg = m.top.findNode("syncBtnBg")
    m.syncBtnIcon = m.top.findNode("syncBtnIcon")
    m.syncBtnLbl = m.top.findNode("syncBtnLbl")
    m.avgLatLbl = m.top.findNode("avgLatLbl")
    m.totalSrcLbl = m.top.findNode("totalSrcLbl")
    m.queueOrderLbl = m.top.findNode("queueOrderLbl")
    m.cardsHost = m.top.findNode("cardsHost")
    m.pagePillBg = m.top.findNode("pagePillBg")
    m.pagePillLbl = m.top.findNode("pagePillLbl")
    m.legendWrap = m.top.findNode("legendWrap")

    m.sources = []
    m.disabledMap = {}
    m.page = 0
    m.focusZone = "cards"
    m.focusCardSlot = 0

    ' Pre-allocate 6 source card slots (2 cols x 3 rows)
    m.cardNodes = []
    titleFont = MakeCjkFont(18)
    subFont = MakeCjkFont(12)
    pillFont = MakeCjkFont(11)

    for idx = 0 to 5
        col = idx mod 2
        row = Int(idx / 2)
        cx = 40 + col * 790
        cy = 300 + row * 150

        grp = CreateObject("roSGNode", "Group")
        grp.translation = [cx, cy]
        grp.scaleRotateCenter = [385, 66]
        grp.visible = false

        bg = CreateObject("roSGNode", "Poster")
        bg.uri = "pkg:/images/ui/section_bg.9.png"
        bg.width = 770
        bg.height = 132
        grp.appendChild(bg)

        dot = CreateObject("roSGNode", "Poster")
        dot.uri = "pkg:/images/icons/dot_16.png"
        dot.width = 12
        dot.height = 12
        dot.translation = [20, 24]
        dot.blendColor = "0x34D399FF"
        grp.appendChild(dot)

        titleLbl = CreateObject("roSGNode", "Label")
        titleLbl.font = titleFont
        titleLbl.translation = [42, 16]
        titleLbl.width = 430
        titleLbl.height = 28
        titleLbl.vertAlign = "center"
        titleLbl.maxLines = 1
        titleLbl.color = "0xFFFFFFFF"
        grp.appendChild(titleLbl)

        prioBg = CreateObject("roSGNode", "Poster")
        prioBg.uri = "pkg:/images/ui/pill_glass.9.png"
        prioBg.translation = [484, 14]
        prioBg.width = 116
        prioBg.height = 32
        grp.appendChild(prioBg)

        prioLbl = CreateObject("roSGNode", "Label")
        prioLbl.font = pillFont
        prioLbl.width = 116
        prioLbl.height = 32
        prioLbl.horizAlign = "center"
        prioLbl.vertAlign = "center"
        prioLbl.color = "0x34D399FF"
        prioBg.appendChild(prioLbl)

        subLbl = CreateObject("roSGNode", "Label")
        subLbl.font = subFont
        subLbl.translation = [42, 46]
        subLbl.width = 560
        subLbl.height = 22
        subLbl.vertAlign = "center"
        subLbl.maxLines = 1
        subLbl.color = "0x94A3B8FF"
        grp.appendChild(subLbl)

        ' Toggle track (48x24 using keycap_ok / keycap_return >= 20/24)
        togBg = CreateObject("roSGNode", "Poster")
        togBg.uri = "pkg:/images/ui/keycap_ok.9.png"
        togBg.translation = [646, 18]
        togBg.width = 48
        togBg.height = 24
        grp.appendChild(togBg)

        togKnob = CreateObject("roSGNode", "Poster")
        togKnob.uri = "pkg:/images/icons/dot_16.png"
        togKnob.translation = [28, 4]
        togKnob.width = 16
        togKnob.height = 16
        togKnob.blendColor = "0x090B10FF"
        togBg.appendChild(togKnob)

        testCircle = CreateObject("roSGNode", "Poster")
        testCircle.uri = "pkg:/images/icons/circle_56.png"
        testCircle.translation = [708, 12]
        testCircle.width = 36
        testCircle.height = 36
        testCircle.blendColor = "0x151B28FF"
        grp.appendChild(testCircle)

        testIcon = CreateObject("roSGNode", "Poster")
        testIcon.uri = "pkg:/images/icons/play_arrow.png"
        testIcon.translation = [9, 9]
        testIcon.width = 18
        testIcon.height = 18
        testIcon.blendColor = "0xCBD5E1FF"
        testCircle.appendChild(testIcon)

        divider = CreateObject("roSGNode", "Rectangle")
        divider.translation = [20, 80]
        divider.width = 730
        divider.height = 1
        divider.color = "0x232B3EFF"
        grp.appendChild(divider)

        kindBg = CreateObject("roSGNode", "Poster")
        kindBg.uri = "pkg:/images/ui/pill_glass.9.png"
        kindBg.translation = [20, 90]
        kindBg.width = 220
        kindBg.height = 32
        grp.appendChild(kindBg)

        kindLbl = CreateObject("roSGNode", "Label")
        kindLbl.font = pillFont
        kindLbl.width = 220
        kindLbl.height = 32
        kindLbl.horizAlign = "center"
        kindLbl.vertAlign = "center"
        kindLbl.color = "0xCBD5E1FF"
        kindBg.appendChild(kindLbl)

        latBg = CreateObject("roSGNode", "Poster")
        latBg.uri = "pkg:/images/ui/pill_emerald.9.png"
        latBg.translation = [254, 90]
        latBg.width = 136
        latBg.height = 32
        grp.appendChild(latBg)

        latLbl = CreateObject("roSGNode", "Label")
        latLbl.font = pillFont
        latLbl.width = 136
        latLbl.height = 32
        latLbl.horizAlign = "center"
        latLbl.vertAlign = "center"
        latLbl.color = "0x34D399FF"
        latBg.appendChild(latLbl)

        descLbl = CreateObject("roSGNode", "Label")
        descLbl.font = subFont
        descLbl.translation = [404, 90]
        descLbl.width = 346
        descLbl.height = 32
        descLbl.horizAlign = "right"
        descLbl.vertAlign = "center"
        descLbl.maxLines = 1
        descLbl.color = "0x94A3B8FF"
        grp.appendChild(descLbl)

        m.cardsHost.appendChild(grp)
        m.cardNodes.Push({
            grp: grp
            bg: bg
            dot: dot
            titleLbl: titleLbl
            prioLbl: prioLbl
            subLbl: subLbl
            togBg: togBg
            togKnob: togKnob
            latBg: latBg
            latLbl: latLbl
            kindLbl: kindLbl
            descLbl: descLbl
        })
    end for

    onLayoutPropsChanged()
    refreshSources()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.bgRect.width = 1920 - off
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
end sub

sub FocusContent()
    refreshSources()
    if m.sources.Count() > 0 then
        m.focusZone = "cards"
        m.focusCardSlot = 0
    else
        m.focusZone = "syncBtn"
    end if
    UpdateFocusVisuals()
    m.top.setFocus(true)
end sub

sub LoadDisabledMap()
    m.disabledMap = {}
    arr = RegReadJson("disabledSourcesJson", [])
    if arr <> invalid and Type(arr) = "roArray" then
        for each sid in arr
            if sid <> invalid then m.disabledMap[SafeStr(sid, "")] = true
        end for
    end if
end sub

sub SaveDisabledMap()
    out = []
    for each k in m.disabledMap
        if m.disabledMap[k] = true then out.Push(k)
    end for
    RegWriteJson("disabledSourcesJson", out)
    m.top.sourcesUpdated = m.sources
end sub

sub refreshSources()
    LoadDisabledMap()
    m.sources = []

    if m.top.pcOnline then
        pcLabel = SafeStr(m.top.pcName, "HCT TV PC")
        if pcLabel = "" then pcLabel = "HCT TV PC"
        m.sources.Push({
            id: "pc_lan_cache"
            name: pcLabel + " Disk Cache"
            sub: "Online · 10GbE LAN Direct Storage"
            kind: "10GbE Direct Disk"
            lat: "0ms LAN"
            desc: "Internal Local Direct Read"
        })
    end if

    standaloneDefs = [
        { id: "standalone_girigiri", name: "girigiri愛動漫", sub: "Online · 1080p HLS Fast", kind: "Standalone + Kazumi", lat: "42ms", desc: "Direct HLS Stream · Zero Transcode" },
        { id: "standalone_xifan", name: "稀饭动漫 Next", sub: "Online · 1080p Direct MP4", kind: "Standalone + Kazumi", lat: "68ms", desc: "Multi-mirror RPC API" },
        { id: "standalone_yinghuazz", name: "樱花动漫", sub: "Online · Multi-Line CDN", kind: "Standalone Fallback", lat: "95ms", desc: "Direct HTML + player_aaaa" },
        { id: "standalone_7sefun", name: "七色番", sub: "Online · Direct MP4 Mirror", kind: "Standalone Fallback", lat: "110ms", desc: "Base64 + URLDecode Extractor" },
        { id: "standalone_ani", name: "ANi (1080P)", sub: "Online · RSS Direct MP4", kind: "Standalone Direct", lat: "84ms", desc: "1080P MP4 Feed" }
    ]
    for each sd in standaloneDefs
        m.sources.Push(sd)
    end for

    extra = RegReadJson("sourcesJson", [])
    extraCnt = 0
    if extra <> invalid and Type(extra) = "roArray" then
        extraCnt = extra.Count()
        for each ex in extra
            if ex <> invalid then
                exId = SafeStr(ex.id, SafeStr(ex.sourceId, SafeStr(ex.name, "")))
                exName = SafeStr(ex.name, SafeStr(ex.sourceName, exId))
                if exName <> "" then
                    m.sources.Push({
                        id: exId
                        name: exName
                        sub: "Companion Synced Kazumi Rule"
                        kind: "Kazumi Rule"
                        lat: SafeStr(ex.latency, "Synced")
                        desc: SafeStr(ex.baseUrl, "Companion Scraper")
                    })
                end if
            end if
        end for
    end if

    totalCnt = m.sources.Count()
    m.totalSrcLbl.text = totalCnt.ToStr() + " Loaded"
    m.countsLbl.text = "5 STANDALONE · " + extraCnt.ToStr() + " SYNCED"
    m.repoLbl.text = "Repo: KazumiRules · " + SafeStr(m.top.lastSyncedText, "Ready")

    qText = ""
    enabledIdx = 0
    for i = 0 to totalCnt - 1
        src = m.sources[i]
        isEn = not m.disabledMap.DoesExist(src.id)
        if isEn then
            enabledIdx = enabledIdx + 1
            if qText <> "" then qText = qText + " → "
            qText = qText + enabledIdx.ToStr() + ". " + src.name
        end if
    end for
    if qText = "" then qText = "All sources disabled — enable at least one source"
    m.queueOrderLbl.text = qText

    RenderSourcePage()
    UpdateFocusVisuals()
end sub

sub RenderSourcePage()
    totalCnt = m.sources.Count()
    totalPages = Int((totalCnt + 5) / 6)
    if totalPages < 1 then totalPages = 1
    if m.page >= totalPages then m.page = totalPages - 1
    if m.page < 0 then m.page = 0

    m.pagePillBg.visible = (totalPages > 1)
    m.pagePillLbl.text = "PAGE " + (m.page + 1).ToStr() + " OF " + totalPages.ToStr()

    baseIdx = m.page * 6
    for i = 0 to 5
        cn = m.cardNodes[i]
        sIdx = baseIdx + i
        if sIdx < totalCnt then
            src = m.sources[sIdx]
            cn.grp.visible = true
            isEn = not m.disabledMap.DoesExist(src.id)
            cn.titleLbl.text = src.name
            cn.prioLbl.text = "PRIORITY " + (sIdx + 1).ToStr()
            cn.subLbl.text = src.sub
            cn.kindLbl.text = src.kind
            cn.descLbl.text = src.desc
            if isEn then
                cn.dot.blendColor = "0x34D399FF"
                cn.togBg.uri = "pkg:/images/ui/keycap_ok.9.png"
                cn.togKnob.translation = [28, 4]
                cn.togKnob.blendColor = "0x090B10FF"
                cn.latBg.uri = "pkg:/images/ui/pill_emerald.9.png"
                cn.latLbl.color = "0x34D399FF"
                cn.latLbl.text = src.lat
            else
                cn.dot.blendColor = "0xFBBF24FF"
                cn.togBg.uri = "pkg:/images/ui/keycap_return.9.png"
                cn.togKnob.translation = [4, 4]
                cn.togKnob.blendColor = "0x94A3B8FF"
                cn.latBg.uri = "pkg:/images/ui/pill_amber.9.png"
                cn.latLbl.color = "0xFBBF24FF"
                cn.latLbl.text = "Disabled"
            end if
        else
            cn.grp.visible = false
        end if
    end for
end sub

sub UpdateFocusVisuals()
    if m.focusZone = "syncBtn" then
        m.syncBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.syncBtn.scale = [1.04, 1.04]
    else
        m.syncBtnBg.uri = "pkg:/images/ui/pill_accent.9.png"
        m.syncBtn.scale = [1.0, 1.0]
    end if

    for i = 0 to 5
        cn = m.cardNodes[i]
        if cn.grp.visible then
            if m.focusZone = "cards" and m.focusCardSlot = i then
                cn.bg.uri = "pkg:/images/ui/section_focus.9.png"
                cn.grp.scale = [1.02, 1.02]
            else
                cn.bg.uri = "pkg:/images/ui/section_bg.9.png"
                cn.grp.scale = [1.0, 1.0]
            end if
        end if
    end for
end sub

function VisibleSlotCount() as Integer
    cnt = 0
    for i = 0 to 5
        if m.cardNodes[i].grp.visible then cnt = cnt + 1
    end for
    return cnt
end function

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or not m.top.visible then return false
    visCnt = VisibleSlotCount()
    totalPages = Int((m.sources.Count() + 5) / 6)
    if totalPages < 1 then totalPages = 1

    if m.focusZone = "syncBtn" then
        if key = "down" and visCnt > 0 then
            m.focusZone = "cards"
            m.focusCardSlot = 0
            UpdateFocusVisuals()
            return true
        else if key = "left" then
            if m.top.allowRailLeft then return false
            return true
        else if key = "OK" then
            m.top.syncRequested = true
            return true
        else if key = "back" then
            m.top.backRequested = true
            return true
        end if
    else if m.focusZone = "cards" then
        col = m.focusCardSlot mod 2
        row = Int(m.focusCardSlot / 2)
        if key = "left" then
            if col = 1 then
                m.focusCardSlot = m.focusCardSlot - 1
                UpdateFocusVisuals()
                return true
            else if m.top.allowRailLeft then
                return false
            end if
            return true
        else if key = "right" then
            if col = 0 and m.focusCardSlot + 1 < visCnt then
                m.focusCardSlot = m.focusCardSlot + 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "up" then
            if row > 0 then
                m.focusCardSlot = m.focusCardSlot - 2
                UpdateFocusVisuals()
            else if m.page > 0 then
                m.page = m.page - 1
                RenderSourcePage()
                m.focusCardSlot = VisibleSlotCount() - 1
                UpdateFocusVisuals()
            else
                m.focusZone = "syncBtn"
                UpdateFocusVisuals()
            end if
            return true
        else if key = "down" then
            if m.focusCardSlot + 2 < visCnt then
                m.focusCardSlot = m.focusCardSlot + 2
                UpdateFocusVisuals()
            else if m.page < totalPages - 1 then
                m.page = m.page + 1
                RenderSourcePage()
                m.focusCardSlot = 0
                UpdateFocusVisuals()
            end if
            return true
        else if key = "OK" then
            sIdx = m.page * 6 + m.focusCardSlot
            if sIdx >= 0 and sIdx < m.sources.Count() then
                src = m.sources[sIdx]
                if m.disabledMap.DoesExist(src.id) then
                    m.disabledMap.Delete(src.id)
                else
                    m.disabledMap[src.id] = true
                end if
                SaveDisabledMap()
                refreshSources()
                m.top.testSourceRequested = src
            end if
            return true
        else if key = "back" then
            m.focusZone = "syncBtn"
            UpdateFocusVisuals()
            return true
        end if
    end if
    return true
end function
