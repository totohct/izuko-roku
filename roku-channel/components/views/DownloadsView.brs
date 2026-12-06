sub init()
    m.loadedGroup = m.top.findNode("loadedGroup")
    m.emptyGroup = m.top.findNode("emptyGroup")

    m.diskTitleLbl = m.top.findNode("diskTitleLbl")
    m.diskHealthLbl = m.top.findNode("diskHealthLbl")
    m.diskSubLbl = m.top.findNode("diskSubLbl")
    m.peakSpeedLbl = m.top.findNode("peakSpeedLbl")
    m.refreshBtn = m.top.findNode("refreshBtn")
    m.refreshBtnBg = m.top.findNode("refreshBtnBg")
    m.refreshBtnIcon = m.top.findNode("refreshBtnIcon")
    m.refreshBtnLbl = m.top.findNode("refreshBtnLbl")
    m.capCachedFill = m.top.findNode("capCachedFill")
    m.capActiveFill = m.top.findNode("capActiveFill")
    m.capCachedLbl = m.top.findNode("capCachedLbl")
    m.capActiveLbl = m.top.findNode("capActiveLbl")
    m.capFreeLbl = m.top.findNode("capFreeLbl")
    m.capRightLbl = m.top.findNode("capRightLbl")

    m.activeSection = m.top.findNode("activeSection")
    m.activeHdrLbl = m.top.findNode("activeHdrLbl")
    m.activeTelemetryLbl = m.top.findNode("activeTelemetryLbl")
    m.activeEmptyBar = m.top.findNode("activeEmptyBar")
    m.cachedSection = m.top.findNode("cachedSection")
    m.cachedHdrLbl = m.top.findNode("cachedHdrLbl")
    m.manageBtn = m.top.findNode("manageBtn")
    m.manageBtnBg = m.top.findNode("manageBtnBg")
    m.manageBtnLbl = m.top.findNode("manageBtnLbl")
    m.cachedGrid = m.top.findNode("cachedGrid")

    m.txCards = []
    for i = 0 to 1
        s = i.ToStr()
        m.txCards.Push({
            grp: m.top.findNode("txCard" + s)
            bg: m.top.findNode("txCard" + s + "Bg")
            statusBg: m.top.findNode("txCard" + s + "StatusBg")
            statusLbl: m.top.findNode("txCard" + s + "StatusLbl")
            tagLbl: m.top.findNode("txCard" + s + "TagLbl")
            titleLbl: m.top.findNode("txCard" + s + "Title")
            subLbl: m.top.findNode("txCard" + s + "Sub")
            speedLbl: m.top.findNode("txCard" + s + "SpeedLbl")
            pauseBtn: m.top.findNode("tx" + s + "PauseBtn")
            pauseBg: m.top.findNode("tx" + s + "PauseBg")
            pauseIcon: m.top.findNode("tx" + s + "PauseIcon")
            pauseLbl: m.top.findNode("tx" + s + "PauseLbl")
            cancelBtn: m.top.findNode("tx" + s + "CancelBtn")
            cancelBg: m.top.findNode("tx" + s + "CancelBg")
            cancelIcon: m.top.findNode("tx" + s + "CancelIcon")
            cancelLbl: m.top.findNode("tx" + s + "CancelLbl")
            pctLbl: m.top.findNode("txCard" + s + "PctLbl")
            sizeLbl: m.top.findNode("txCard" + s + "SizeLbl")
            fill: m.top.findNode("txCard" + s + "Fill")
        })
    end for

    m.emptyDiskIcon = m.top.findNode("emptyDiskIcon")
    m.emptyDiskLbl = m.top.findNode("emptyDiskLbl")
    m.emptyHeadlineLbl = m.top.findNode("emptyHeadlineLbl")
    m.pendingQueueLbl = m.top.findNode("pendingQueueLbl")
    m.emptyCta0 = m.top.findNode("emptyCta0")
    m.emptyCta0Bg = m.top.findNode("emptyCta0Bg")
    m.emptyCta0Icon = m.top.findNode("emptyCta0Icon")
    m.emptyCta0Lbl = m.top.findNode("emptyCta0Lbl")
    m.emptyCta1 = m.top.findNode("emptyCta1")
    m.emptyCta1Bg = m.top.findNode("emptyCta1Bg")
    m.emptyCta1Icon = m.top.findNode("emptyCta1Icon")
    m.emptyCta1Lbl = m.top.findNode("emptyCta1Lbl")

    m.legendWrap = m.top.findNode("legendWrap")
    m.legend = m.top.findNode("legend")
    m.dlgHost = m.top.findNode("dlgHost")
    m.confirmDlg = m.top.findNode("confirmDlg")

    m.activeItems = []
    m.cachedItems = []
    m.focusZone = "emptyCta"
    m.emptyCtaIdx = 0
    m.txFocusSlot = 0
    m.txFocusBtn = 0
    m.pendingActionKind = ""
    m.pendingActionItem = invalid

    m.cachedGrid.observeField("itemSelected", "onCachedSelected")
    m.confirmDlg.observeField("selectedIndex", "onConfirmSelected")
    m.confirmDlg.observeField("dismissed", "onConfirmDismissed")

    onLayoutPropsChanged()
    onDataChanged()
end sub

sub onLayoutPropsChanged()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.legendWrap.translation = [-off, 0]
    m.legendWrap.visible = (m.top.showLegend = true)
    m.dlgHost.translation = [-off, 0]
end sub

sub FocusContent()
    if m.loadedGroup.visible then
        if m.cachedItems.Count() > 0 then
            m.focusZone = "cachedGrid"
            UpdateFocusVisuals()
            m.cachedGrid.setFocus(true)
        else if m.activeItems.Count() > 0 then
            m.focusZone = "transfers"
            m.txFocusSlot = 0
            m.txFocusBtn = 0
            UpdateFocusVisuals()
            m.top.setFocus(true)
        else
            m.focusZone = "refreshBtn"
            UpdateFocusVisuals()
            m.top.setFocus(true)
        end if
    else
        m.focusZone = "emptyCta"
        m.emptyCtaIdx = 0
        UpdateFocusVisuals()
        m.top.setFocus(true)
    end if
end sub

sub onDataChanged()
    items = m.top.items
    if items = invalid or Type(items) <> "roArray" then items = []

    m.activeItems = []
    m.cachedItems = []
    for each d in items
        if d <> invalid then
            st = LCase(SafeStr(d.status, "completed"))
            if st = "downloading" or st = "queued" or st = "active" or st = "paused" then
                m.activeItems.Push(d)
            else
                m.cachedItems.Push(d)
            end if
        end if
    end for

    wasLoaded = m.loadedGroup.visible
    hasLoaded = (m.activeItems.Count() + m.cachedItems.Count() > 0)
    m.loadedGroup.visible = hasLoaded
    m.emptyGroup.visible = not hasLoaded

    zoneBecameInvalid = false
    if hasLoaded then
        PopulateLoadedView()
        if m.focusZone = "emptyCta" then
            zoneBecameInvalid = true
            if m.cachedItems.Count() > 0 then
                m.focusZone = "cachedGrid"
            else if m.activeItems.Count() > 0 then
                m.focusZone = "transfers"
            else
                m.focusZone = "refreshBtn"
            end if
        else if m.focusZone = "cachedGrid" and m.cachedItems.Count() = 0 then
            zoneBecameInvalid = true
            if m.activeItems.Count() > 0 then
                m.focusZone = "transfers"
            else
                m.focusZone = "refreshBtn"
            end if
        else if m.focusZone = "transfers" and m.activeItems.Count() = 0 then
            zoneBecameInvalid = true
            if m.cachedItems.Count() > 0 then
                m.focusZone = "cachedGrid"
            else
                m.focusZone = "refreshBtn"
            end if
        else if m.focusZone = "transfers" and m.txFocusSlot >= m.activeItems.Count() then
            m.txFocusSlot = m.activeItems.Count() - 1
            if m.txFocusSlot < 0 then m.txFocusSlot = 0
        end if
    else
        PopulateEmptyView()
        if m.focusZone <> "emptyCta" then zoneBecameInvalid = true
        m.focusZone = "emptyCta"
    end if

    if (wasLoaded <> hasLoaded or zoneBecameInvalid) and m.top.isInFocusChain() and (not m.confirmDlg.visible) then
        FocusContent()
    else
        UpdateFocusVisuals()
    end if
end sub

sub PopulateLoadedView()
    lang = m.top.lang
    if lang = "zh-TW" or lang = "zh-CN" then
        m.cachedHdrLbl.text = "本機 / 區域網路快取 · Cached on Disk"
    else
        m.cachedHdrLbl.text = "Cached on Disk · 可離線零緩衝播放"
    end if

    sInfo = m.top.storageInfo
    if sInfo <> invalid and Type(sInfo) = "roAssociativeArray" then
        devName = SafeStr(sInfo.deviceName, "HCT TV PC Disk")
        m.diskTitleLbl.text = devName
        m.diskHealthLbl.text = SafeStr(sInfo.healthText, "Disk Gen4 · Healthy")
        peak = SafeInt(sInfo.peakMbps, 0)
        if peak > 0 then m.peakSpeedLbl.text = peak.ToStr() + " MB/s Peak"
        totGb = Val(SafeStr(sInfo.totalGb, "0"))
        usedGb = Val(SafeStr(sInfo.usedGb, "0"))
        cachedGb = Val(SafeStr(sInfo.cachedGb, "0"))
        activeGb = Val(SafeStr(sInfo.activeGb, "0"))
        freeGb = Val(SafeStr(sInfo.freeGb, "0"))
        if totGb > 0 then
            cW = Int(1520 * cachedGb / totGb)
            aW = Int(1520 * activeGb / totGb)
            if cW > 1520 then cW = 1520
            if cW + aW > 1520 then aW = 1520 - cW
            m.capCachedFill.width = cW
            m.capActiveFill.translation = [20 + cW + 2, 80]
            m.capActiveFill.width = aW
            m.capCachedLbl.text = SafeStr(sInfo.cachedGb, "0") + " GB Cached"
            m.capActiveLbl.text = SafeStr(sInfo.activeGb, "0") + " GB Active"
            m.capFreeLbl.text = SafeStr(sInfo.freeGb, "0") + " GB Free"
            m.capRightLbl.text = SafeStr(sInfo.usedGb, "0") + " / " + SafeStr(sInfo.totalGb, "0") + " GB USED"
        end if
    else
        m.diskTitleLbl.text = "HCT TV PC Disk"
        m.diskHealthLbl.text = "Disk Gen4 · Healthy"
        m.capCachedLbl.text = m.cachedItems.Count().ToStr() + " Cached Items"
        m.capActiveLbl.text = m.activeItems.Count().ToStr() + " Active Queue"
        m.capFreeLbl.text = "10GbE LAN Direct"
        m.capRightLbl.text = m.cachedItems.Count().ToStr() + " ITEMS READY"
    end if

    if m.top.pcOnline then
        m.activeTelemetryLbl.text = "PC Online · 10GbE LAN Direct"
    else if m.top.phoneOnline then
        m.activeTelemetryLbl.text = "Phone Companion Online"
    else
        m.activeTelemetryLbl.text = "Standalone Mode"
    end if

    m.activeHdrLbl.text = "Active Transfers · 下載佇列 (" + m.activeItems.Count().ToStr() + ")"
    if m.activeItems.Count() = 0 then
        m.activeEmptyBar.visible = true
        m.txCards[0].grp.visible = false
        m.txCards[1].grp.visible = false
        m.cachedSection.translation = [40, 280]
        m.cachedGrid.clippingRect = [-18, -18, 1596, 704]
    else
        m.activeEmptyBar.visible = false
        m.cachedSection.translation = [40, 416]
        m.cachedGrid.clippingRect = [-18, -18, 1596, 550]
        for i = 0 to 1
            card = m.txCards[i]
            if i < m.activeItems.Count() then
                d = m.activeItems[i]
                card.grp.visible = true
                st = LCase(SafeStr(d.status, "active"))
                if st = "paused" then
                    card.statusBg.uri = "pkg:/images/ui/pill_amber.9.png"
                    card.statusLbl.color = "0xFBBF24FF"
                    card.statusLbl.text = "PAUSED"
                    card.pauseLbl.text = "Resume"
                else if st = "queued" then
                    card.statusBg.uri = "pkg:/images/ui/pill_glass.9.png"
                    card.statusLbl.color = "0xCBD5E1FF"
                    card.statusLbl.text = "QUEUED"
                    card.pauseLbl.text = "Pause"
                else
                    card.statusBg.uri = "pkg:/images/ui/pill_emerald.9.png"
                    card.statusLbl.color = "0x34D399FF"
                    card.statusLbl.text = "ACTIVE"
                    card.pauseLbl.text = "Pause"
                end if
                card.tagLbl.text = UCase(SafeStr(d.peerRole, "PC")) + " · " + SafeStr(d.qualityText, "HD")
                card.titleLbl.text = SafeStr(d.animeTitle, "Anime") + " · EP " + SafeStr(d.episodeNumber, "1")
                dev = SafeStr(d.deviceName, SafeStr(d.peerHost, "Companion"))
                card.subLbl.text = "Source: " + dev + " · " + SafeStr(d.episodeTitle, "")
                sp = SafeStr(d.speedText, "LAN")
                card.speedLbl.text = sp
                pct = SafeInt(d.progressPct, 0)
                if pct < 0 then pct = 0
                if pct > 100 then pct = 100
                card.pctLbl.text = pct.ToStr() + "% COMPLETED"
                card.sizeLbl.text = SafeStr(d.sizeText, "")
                card.fill.width = Int(730 * pct / 100)
            else
                card.grp.visible = false
            end if
        end for
    end if

    m.manageBtnLbl.text = "Manage Storage (" + m.cachedItems.Count().ToStr() + ") →"

    root = CreateObject("roSGNode", "ContentNode")
    for each d in m.cachedItems
        c = root.createChild("ContentNode")
        c.id = SafeStr(d.subjectId, "0")
        c.title = SafeStr(d.animeTitle, "Anime")
        c.HDPosterUrl = SafeStr(d.poster, SafeStr(d.thumbUrl, ""))
        epStr = "EP " + SafeStr(d.episodeNumber, "1")
        roleTag = UCase(SafeStr(d.peerRole, "LAN"))
        c.addFields({
            score: SafeStr(d.score, "")
            badgeText: epStr + " Cached"
            badgeTone: "emerald"
            subtitle: roleTag + " · " + SafeStr(d.episodeTitle, "Disk Direct")
            bottomLeftTag: "Disk Direct"
            rawDownload: d
        })
    end for
    m.cachedGrid.content = root
end sub

sub PopulateEmptyView()
    if m.top.pcOnline then
        m.emptyDiskIcon.blendColor = "0x34D399FF"
        m.emptyDiskLbl.text = "HCT TV PC Disk · Ready (10GbE LAN)"
    else if m.top.phoneOnline then
        m.emptyDiskIcon.blendColor = "0x6C8CFFFF"
        m.emptyDiskLbl.text = "Phone Companion Connected · Ready"
    else
        m.emptyDiskIcon.blendColor = "0xFBBF24FF"
        m.emptyDiskLbl.text = "Standalone Mode · PC Offline"
    end if

    pq = m.top.pendingQueue
    if pq = invalid or Type(pq) <> "roArray" or pq.Count() = 0 then
        pq = RegReadJson("pendingDownloadsJson", [])
    end if
    if pq = invalid or Type(pq) <> "roArray" then pq = []

    if pq.Count() = 0 then
        m.pendingQueueLbl.text = "Pending Reconnect Queue (0 Episodes) · Auto-syncs when PC/Phone connects"
    else
        summaryParts = ""
        limitCnt = pq.Count() - 1
        if limitCnt > 1 then limitCnt = 1
        for i = 0 to limitCnt
            it = pq[i]
            if it <> invalid then
                if summaryParts <> "" then summaryParts = summaryParts + " | "
                summaryParts = summaryParts + SafeStr(it.animeTitle, "Anime") + " EP " + SafeStr(it.episodeNumber, "1")
            end if
        end for
        m.pendingQueueLbl.text = "Pending Reconnect Queue (" + pq.Count().ToStr() + "): " + summaryParts
    end if
end sub

sub UpdateFocusVisuals()
    if m.focusZone = "refreshBtn" then
        m.refreshBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.refreshBtnIcon.blendColor = "0x090B10FF"
        m.refreshBtnLbl.color = "0x090B10FF"
        m.refreshBtn.scale = [1.04, 1.04]
    else
        m.refreshBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.refreshBtnIcon.blendColor = "0x6C8CFFFF"
        m.refreshBtnLbl.color = "0xFFFFFFFF"
        m.refreshBtn.scale = [1.0, 1.0]
    end if

    for i = 0 to 1
        card = m.txCards[i]
        cardFoc = (m.focusZone = "transfers" and m.txFocusSlot = i)
        if cardFoc then
            card.bg.uri = "pkg:/images/ui/section_focus.9.png"
        else
            card.bg.uri = "pkg:/images/ui/panel_dark.9.png"
        end if

        if cardFoc and m.txFocusBtn = 0 then
            card.pauseBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            card.pauseIcon.blendColor = "0x090B10FF"
            card.pauseLbl.color = "0x090B10FF"
        else
            card.pauseBg.uri = "pkg:/images/ui/pill_surface.9.png"
            card.pauseIcon.blendColor = "0xCBD5E1FF"
            card.pauseLbl.color = "0xFFFFFFFF"
        end if

        if cardFoc and m.txFocusBtn = 1 then
            card.cancelBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            card.cancelIcon.blendColor = "0x090B10FF"
            card.cancelLbl.color = "0x090B10FF"
        else
            card.cancelBg.uri = "pkg:/images/ui/pill_surface.9.png"
            card.cancelIcon.blendColor = "0xFB7185FF"
            card.cancelLbl.color = "0xFB7185FF"
        end if
    end for

    if m.focusZone = "manageBtn" then
        m.manageBtnBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.manageBtnLbl.color = "0x090B10FF"
        m.manageBtn.scale = [1.04, 1.04]
    else
        m.manageBtnBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.manageBtnLbl.color = "0xE2E8F0FF"
        m.manageBtn.scale = [1.0, 1.0]
    end if

    if m.focusZone = "emptyCta" and m.emptyCtaIdx = 0 then
        m.emptyCta0Bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.emptyCta0Icon.blendColor = "0x090B10FF"
        m.emptyCta0Lbl.color = "0x090B10FF"
        m.emptyCta0.scale = [1.03, 1.03]
    else
        m.emptyCta0Bg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.emptyCta0Icon.blendColor = "0x6C8CFFFF"
        m.emptyCta0Lbl.color = "0xE2E8F0FF"
        m.emptyCta0.scale = [1.0, 1.0]
    end if

    if m.focusZone = "emptyCta" and m.emptyCtaIdx = 1 then
        m.emptyCta1Bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.emptyCta1Icon.blendColor = "0x090B10FF"
        m.emptyCta1Lbl.color = "0x090B10FF"
        m.emptyCta1.scale = [1.03, 1.03]
    else
        m.emptyCta1Bg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.emptyCta1Icon.blendColor = "0x6C8CFFFF"
        m.emptyCta1Lbl.color = "0xE2E8F0FF"
        m.emptyCta1.scale = [1.0, 1.0]
    end if

    if m.emptyGroup.visible then
        m.legend.lrText = "Switch Action"
        m.legend.udText = "Nav Rail"
    else
        m.legend.lrText = "Browse"
        m.legend.udText = "Rows"
    end if
end sub

sub onCachedSelected()
    n = m.cachedGrid.content.getChild(m.cachedGrid.itemSelected)
    if n <> invalid and n.hasField("rawDownload") and n.rawDownload <> invalid then
        m.top.playDownload = n.rawDownload
    end if
end sub

sub OpenCancelDialog(kind as String, targetItem as Object)
    m.pendingActionKind = kind
    m.pendingActionItem = targetItem
    m.confirmDlg.tone = "danger"
    m.confirmDlg.badgeText = "ACTION"
    if kind = "transfer" then
        m.confirmDlg.title = "Cancel Active Transfer"
        m.confirmDlg.subtitle = "取消下載任務"
        m.confirmDlg.targetLabel = "ACTIVE TRANSFER"
    else
        m.confirmDlg.title = "Delete Cached Episode"
        m.confirmDlg.subtitle = "刪除本機快取"
        m.confirmDlg.targetLabel = "CACHED EPISODE"
    end if
    m.confirmDlg.targetTitle = SafeStr(targetItem.animeTitle, "Anime") + " · EP " + SafeStr(targetItem.episodeNumber, "1")
    m.confirmDlg.targetSubtitle = SafeStr(targetItem.deviceName, "Companion Storage")
    m.confirmDlg.message = "Remove this download from Companion LAN storage?"
    m.confirmDlg.buttons = ["Confirm Remove", "Cancel"]
    m.confirmDlg.defaultIndex = 1
    m.confirmDlg.visible = true
end sub

sub onConfirmSelected()
    idx = m.confirmDlg.selectedIndex
    m.confirmDlg.visible = false
    if idx = 0 and m.pendingActionItem <> invalid then
        m.top.cancelRequested = m.pendingActionItem
    end if
    m.pendingActionItem = invalid
    UpdateFocusVisuals()
    if m.focusZone = "cachedGrid" and m.cachedItems.Count() > 0 then
        m.cachedGrid.setFocus(true)
    else
        m.top.setFocus(true)
    end if
end sub

sub onConfirmDismissed()
    m.confirmDlg.visible = false
    m.pendingActionItem = invalid
    UpdateFocusVisuals()
    if m.focusZone = "cachedGrid" and m.cachedItems.Count() > 0 then
        m.cachedGrid.setFocus(true)
    else
        m.top.setFocus(true)
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if m.confirmDlg.visible then return true

    if m.emptyGroup.visible then
        if key = "left" then
            if m.emptyCtaIdx = 1 then
                m.emptyCtaIdx = 0
                UpdateFocusVisuals()
                return true
            end if
            return false
        else if key = "right" then
            if m.emptyCtaIdx = 0 then
                m.emptyCtaIdx = 1
                UpdateFocusVisuals()
            end if
            return true
        else if key = "OK" then
            if m.emptyCtaIdx = 0 then
                m.top.exploreRequested = true
            else
                m.top.rescanRequested = true
            end if
            return true
        else if key = "back" then
            return false
        end if
        return false
    end if

    if m.focusZone = "cachedGrid" then
        if key = "up" and m.cachedGrid.itemFocused < 5 then
            m.focusZone = "manageBtn"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" and (m.cachedGrid.itemFocused <= 0 or (m.cachedGrid.itemFocused mod 5) = 0) then
            return false
        else if key = "back" then
            if m.activeItems.Count() > 0 then
                m.focusZone = "transfers"
                UpdateFocusVisuals()
                m.top.setFocus(true)
            else
                m.focusZone = "refreshBtn"
                UpdateFocusVisuals()
                m.top.setFocus(true)
            end if
            return true
        end if
    else if m.focusZone = "manageBtn" then
        if key = "down" and m.cachedItems.Count() > 0 then
            m.focusZone = "cachedGrid"
            UpdateFocusVisuals()
            m.cachedGrid.setFocus(true)
            return true
        else if key = "up" then
            if m.activeItems.Count() > 0 then
                m.focusZone = "transfers"
            else
                m.focusZone = "refreshBtn"
            end if
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "back" then
            m.focusZone = "refreshBtn"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            return false
        else if key = "OK" and m.cachedItems.Count() > 0 then
            selIdx = m.cachedGrid.itemFocused
            if selIdx < 0 or selIdx >= m.cachedItems.Count() then selIdx = 0
            OpenCancelDialog("cached", m.cachedItems[selIdx])
            return true
        end if
    else if m.focusZone = "transfers" then
        if key = "up" or key = "back" then
            m.focusZone = "refreshBtn"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "down" then
            m.focusZone = "manageBtn"
            UpdateFocusVisuals()
            m.top.setFocus(true)
            return true
        else if key = "left" then
            if m.txFocusBtn = 1 then
                m.txFocusBtn = 0
                UpdateFocusVisuals()
                return true
            else if m.txFocusSlot = 1 then
                m.txFocusSlot = 0
                m.txFocusBtn = 1
                UpdateFocusVisuals()
                return true
            end if
            return false
        else if key = "right" then
            if m.txFocusBtn = 0 then
                m.txFocusBtn = 1
            else if m.txFocusSlot = 0 and m.activeItems.Count() > 1 then
                m.txFocusSlot = 1
                m.txFocusBtn = 0
            end if
            UpdateFocusVisuals()
            return true
        else if key = "OK" and m.txFocusSlot < m.activeItems.Count() then
            txItem = m.activeItems[m.txFocusSlot]
            if m.txFocusBtn = 0 then
                m.top.pauseRequested = txItem
            else
                OpenCancelDialog("transfer", txItem)
            end if
            return true
        end if
    else if m.focusZone = "refreshBtn" then
        if key = "down" then
            if m.activeItems.Count() > 0 then
                m.focusZone = "transfers"
                UpdateFocusVisuals()
                m.top.setFocus(true)
            else if m.cachedItems.Count() > 0 then
                m.focusZone = "manageBtn"
                UpdateFocusVisuals()
                m.top.setFocus(true)
            end if
            return true
        else if key = "left" or key = "back" then
            return false
        else if key = "OK" then
            m.top.rescanRequested = true
            return true
        end if
    end if
    return false
end function
