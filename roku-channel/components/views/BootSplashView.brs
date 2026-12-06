sub init()
    m.hwPillLbl = m.top.findNode("hwPillLbl")
    m.buildPillLbl = m.top.findNode("buildPillLbl")
    m.brandSubLbl = m.top.findNode("brandSubLbl")
    m.headlineLbl = m.top.findNode("headlineLbl")
    m.progressFill = m.top.findNode("progressFill")
    m.progressPctLbl = m.top.findNode("progressPctLbl")
    m.tipLbl = m.top.findNode("tipLbl")
    m.bootTimer = m.top.findNode("bootTimer")

    m.cards = []
    for i = 0 to 3
        s = i.ToStr()
        m.cards.Push({
            grp: m.top.findNode("card" + s)
            glow: m.top.findNode("card" + s + "Glow")
            ring: m.top.findNode("card" + s + "Ring")
            focusTag: m.top.findNode("card" + s + "FocusTag")
            icon: m.top.findNode("card" + s + "Icon")
            pill: m.top.findNode("card" + s + "Pill")
            pillIcon: m.top.findNode("card" + s + "PillIcon")
            pillLbl: m.top.findNode("card" + s + "PillLbl")
            titleLbl: m.top.findNode("card" + s + "Title")
            detailLbl: m.top.findNode("card" + s + "Detail")
        })
    end for

    m.focusIdx = 2
    m.dismissTriggered = false

    m.bootTimer.observeField("fire", "onBootTimerFired")
    m.top.observeField("visible", "onVisibleChanged")
    onPropsChanged()
end sub

sub onVisibleChanged()
    if m.top.visible then
        m.dismissTriggered = false
        onPropsChanged()
        FocusContent()
    else
        m.bootTimer.control = "stop"
    end if
end sub

sub FocusContent()
    UpdateFocusVisuals()
    m.top.setFocus(true)
    if m.top.visible and not m.dismissTriggered then
        m.bootTimer.control = "stop"
        m.bootTimer.control = "start"
    end if
end sub

sub onBootTimerFired()
    if m.top.visible and not m.dismissTriggered then
        m.dismissTriggered = true
        m.top.dismissed = true
    end if
end sub

sub onPropsChanged()
    lang = SafeStr(m.top.lang, "en")
    if lang = "zh-TW" or lang = "zh-CN" then
        m.brandSubLbl.text = "CINEMA OS · 影院系統啟動中"
        m.tipLbl.text = "提示：保持 HCT TV PC 或手機端在 Wi-Fi 上線，即可使用 4K 直連與 Anime4K 超解像 · 按 OK 立即進入"
    else
        m.brandSubLbl.text = "CINEMA OS"
        m.tipLbl.text = "Tip: Keep HCT TV PC or Android Companion open on Wi-Fi for 4K Disk Direct & Anime4K GPU Super-Resolution."
    end if

    if m.top.statusHeadline <> "" then
        m.headlineLbl.text = m.top.statusHeadline
    else if lang = "zh-TW" or lang = "zh-CN" then
        m.headlineLbl.text = "正在初始化 10-Foot 劇院介面與區域網路裝置..."
    else
        m.headlineLbl.text = "Initializing 10-Foot Cinema Theater & Companion LAN..."
    end if

    ' Card 0: CJK Font Engine
    c0 = m.cards[0]
    if m.top.cjkFontReady then
        c0.pill.uri = "pkg:/images/ui/pill_emerald.9.png"
        c0.pillLbl.color = "0x34D399FF"
        c0.pillLbl.text = "VERIFIED"
        c0.icon.blendColor = "0x34D399FF"
        c0.detailLbl.text = "pkg:/fonts/cjk.ttf · 21,738 Glyphs"
    else
        c0.pill.uri = "pkg:/images/ui/pill_amber.9.png"
        c0.pillLbl.color = "0xFBBF24FF"
        c0.pillLbl.text = "LOADING"
        c0.icon.blendColor = "0xFBBF24FF"
    end if

    ' Card 1: PC Companion LAN
    c1 = m.cards[1]
    pcSt = LCase(SafeStr(m.top.pcStatus, "probing"))
    pcHost = SafeStr(m.top.pcHostName, "HCT TV PC")
    if pcHost = "" then pcHost = "HCT TV PC"
    gpuTxt = SafeStr(m.top.pcGpuText, "LAN Cluster")
    if gpuTxt = "" then gpuTxt = "LAN Cluster"
    if pcSt = "online" then
        c1.pill.uri = "pkg:/images/ui/pill_emerald.9.png"
        c1.pillIcon.blendColor = "0x34D399FF"
        c1.pillLbl.color = "0x34D399FF"
        if m.top.pcLatencyMs >= 0 then
            c1.pillLbl.text = "ONLINE · " + m.top.pcLatencyMs.ToStr() + "ms"
        else
            c1.pillLbl.text = "ONLINE"
        end if
        c1.icon.blendColor = "0x34D399FF"
        c1.detailLbl.text = pcHost + " · " + gpuTxt
    else if pcSt = "offline" or pcSt = "standalone" then
        c1.pill.uri = "pkg:/images/ui/pill_amber.9.png"
        c1.pillIcon.blendColor = "0xFBBF24FF"
        c1.pillLbl.color = "0xFBBF24FF"
        c1.pillLbl.text = "STANDALONE"
        c1.icon.blendColor = "0x94A3B8FF"
        c1.detailLbl.text = pcHost + " · Press OK to Pair"
    else
        c1.pill.uri = "pkg:/images/ui/pill_glass.9.png"
        c1.pillIcon.blendColor = "0x6C8CFFFF"
        c1.pillLbl.color = "0x6C8CFFFF"
        c1.pillLbl.text = "PROBING..."
        c1.icon.blendColor = "0x6C8CFFFF"
        c1.detailLbl.text = pcHost + " · Scanning LAN"
    end if

    ' Card 2: Phone Companion
    c2 = m.cards[2]
    phSt = LCase(SafeStr(m.top.phoneStatus, "probing"))
    phHost = SafeStr(m.top.phoneHostName, "Phone Companion")
    if phHost = "" then phHost = "Phone Companion"
    if phSt = "online" then
        c2.pill.uri = "pkg:/images/ui/pill_emerald.9.png"
        c2.pillIcon.blendColor = "0x34D399FF"
        c2.pillLbl.color = "0x34D399FF"
        c2.pillLbl.text = "ONLINE"
        c2.icon.blendColor = "0x34D399FF"
        c2.detailLbl.text = phHost + " · Cast Ready"
    else if phSt = "offline" or phSt = "standby" then
        c2.pill.uri = "pkg:/images/ui/pill_glass.9.png"
        c2.pillIcon.blendColor = "0x94A3B8FF"
        c2.pillLbl.color = "0xCBD5E1FF"
        c2.pillLbl.text = "STANDBY"
        c2.icon.blendColor = "0x94A3B8FF"
        c2.detailLbl.text = "mDNS / LAN Mobile Cast"
    else
        c2.pill.uri = "pkg:/images/ui/pill_glass.9.png"
        c2.pillIcon.blendColor = "0x6C8CFFFF"
        c2.pillLbl.color = "0x6C8CFFFF"
        c2.pillLbl.text = "PROBING..."
        c2.icon.blendColor = "0x6C8CFFFF"
        c2.detailLbl.text = "mDNS Scanning LAN for Mobile Cast"
    end if

    ' Card 3: Catalog & Kazumi Rules
    c3 = m.cards[3]
    catPct = m.top.catalogProgress
    if catPct < 0 then catPct = 0
    if catPct > 100 then catPct = 100
    if catPct >= 100 then
        c3.pill.uri = "pkg:/images/ui/pill_emerald.9.png"
        c3.pillLbl.color = "0x34D399FF"
        c3.pillLbl.text = "READY"
        c3.icon.blendColor = "0x34D399FF"
    else
        c3.pill.uri = "pkg:/images/ui/pill_amber.9.png"
        c3.pillLbl.color = "0xFFD166FF"
        c3.pillLbl.text = "SYNCING " + catPct.ToStr() + "%"
        c3.icon.blendColor = "0xFFD166FF"
    end if
    if m.top.catalogDetail <> "" then
        c3.detailLbl.text = m.top.catalogDetail
    else
        c3.detailLbl.text = "Bangumi Trending + 5 Standalone"
    end if

    ' Progress bar
    pct = m.top.progress
    if pct < 0 then pct = 0
    if pct > 100 then pct = 100
    m.progressFill.width = Int(1016 * pct / 100)
    if pct >= 100 then
        m.progressFill.color = "0x34D399FF"
    else
        m.progressFill.color = "0x6C8CFFFF"
    end if
    m.progressPctLbl.text = pct.ToStr() + "%"

    UpdateFocusVisuals()
end sub

sub UpdateFocusVisuals()
    for i = 0 to 3
        card = m.cards[i]
        isFoc = (i = m.focusIdx)
        card.glow.visible = isFoc
        card.ring.visible = isFoc
        card.focusTag.visible = isFoc
        if isFoc then
            card.grp.scale = [1.02, 1.02]
        else
            card.grp.scale = [1.0, 1.0]
        end if
    end for
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or not m.top.visible then return false
    if key = "left" then
        if m.focusIdx > 0 then
            m.focusIdx = m.focusIdx - 1
            UpdateFocusVisuals()
        end if
        return true
    else if key = "right" then
        if m.focusIdx < 3 then
            m.focusIdx = m.focusIdx + 1
            UpdateFocusVisuals()
        end if
        return true
    else if key = "up" or key = "down" then
        return true
    else if key = "OK" then
        m.bootTimer.control = "stop"
        m.dismissTriggered = true
        if (m.focusIdx = 1 and LCase(SafeStr(m.top.pcStatus, "")) <> "online") or (m.focusIdx = 2 and LCase(SafeStr(m.top.phoneStatus, "")) <> "online") then
            m.top.pairingRequested = true
        else
            m.top.dismissed = true
        end if
        return true
    else if key = "back" then
        m.bootTimer.control = "stop"
        m.dismissTriggered = true
        m.top.dismissed = true
        return true
    end if
    return false
end function
