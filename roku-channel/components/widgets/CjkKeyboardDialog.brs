sub init()
    m.stageRoot = m.top.findNode("stageRoot")
    m.scrim = m.top.findNode("scrim")
    m.modal = m.top.findNode("modal")
    m.hdrIcon = m.top.findNode("hdrIcon")
    m.titleLbl = m.top.findNode("titleLbl")
    m.subLbl = m.top.findNode("subLbl")
    m.statusPillBg = m.top.findNode("statusPillBg")
    m.statusDot = m.top.findNode("statusDot")
    m.statusLbl = m.top.findNode("statusLbl")

    m.inputBoxBg = m.top.findNode("inputBoxBg")
    m.inputIcon = m.top.findNode("inputIcon")
    m.inputLbl = m.top.findNode("inputLbl")
    m.imePillBg = m.top.findNode("imePillBg")
    m.imePillLbl = m.top.findNode("imePillLbl")
    m.reachablePill = m.top.findNode("reachablePill")
    m.reachableLbl = m.top.findNode("reachableLbl")
    m.clearTopBg = m.top.findNode("clearTopBg")
    m.clearTopIcon = m.top.findNode("clearTopIcon")
    m.clearTopLbl = m.top.findNode("clearTopLbl")

    m.stripTitleLbl = m.top.findNode("stripTitleLbl")
    m.stripHintLbl = m.top.findNode("stripHintLbl")
    m.stripRow = m.top.findNode("stripRow")
    m.pagerBg = m.top.findNode("pagerBg")
    m.pagerLbl = m.top.findNode("pagerLbl")
    m.keyGridGroup = m.top.findNode("keyGridGroup")

    m.btnCancelBg = m.top.findNode("btnCancelBg")
    m.btnCancelLbl = m.top.findNode("btnCancelLbl")
    m.btnClearBg = m.top.findNode("btnClearBg")
    m.btnClearLbl = m.top.findNode("btnClearLbl")
    m.btnConfirmBg = m.top.findNode("btnConfirmBg")
    m.btnConfirmIcon = m.top.findNode("btnConfirmIcon")
    m.btnConfirmLbl = m.top.findNode("btnConfirmLbl")

    m.editBuffer = ""
    m.lastExternalText = ""
    m.lastModeProp = ""
    m.lastTitleProp = ""
    m.pinyinBuffer = ""
    m.resolvedMode = "cjk"
    m.shiftActive = false
    m.focusZone = "keys"
    m.keyRow = 2
    m.keyCol = 3
    m.stripIdx = 0
    m.footerIdx = 2
    m.syncingText = false

    m.candidates = []
    m.candPage = 0
    m.candPageSize = 6
    m.totalCandPages = 1
    m.stripItems = []
    m.keyMatrix = []

    ' Pre-allocate 6 strip pill groups (height >= 36px for pill_surface / pill_accent)
    m.stripPills = []
    stripFont = MakeCjkFont(15)
    for idx = 0 to 5
        grp = CreateObject("roSGNode", "Group")
        grp.visible = false
        bg = CreateObject("roSGNode", "Poster")
        bg.uri = "pkg:/images/ui/pill_surface.9.png"
        bg.height = 40
        bg.width = 160
        grp.appendChild(bg)

        dot = CreateObject("roSGNode", "Poster")
        dot.uri = "pkg:/images/icons/dot_16.png"
        dot.width = 8
        dot.height = 8
        dot.translation = [14, 16]
        dot.blendColor = "0x090B10FF"
        dot.visible = false
        grp.appendChild(dot)

        lbl = CreateObject("roSGNode", "Label")
        lbl.font = stripFont
        lbl.height = 40
        lbl.width = 136
        lbl.translation = [14, 0]
        lbl.vertAlign = "center"
        lbl.horizAlign = "center"
        lbl.color = "0xE2E8F0FF"
        grp.appendChild(lbl)

        m.stripRow.appendChild(grp)
        m.stripPills.Push({
            grp: grp
            bg: bg
            dot: dot
            lbl: lbl
        })
    end for

    ' Pre-allocate 4x12 keycap slots (48 nodes)
    m.keySlots = []
    keyFont = MakeCjkFont(20)
    subKeyFont = MakeCjkFont(14)
    for r = 0 to 3
        rowSlots = []
        for c = 0 to 11
            kGrp = CreateObject("roSGNode", "Group")
            kGrp.visible = false

            kBg = CreateObject("roSGNode", "Poster")
            kBg.uri = "pkg:/images/ui/key_idle.9.png"
            kBg.width = 94
            kBg.height = 70
            kGrp.appendChild(kBg)

            kIcon = CreateObject("roSGNode", "Poster")
            kIcon.width = 22
            kIcon.height = 22
            kIcon.blendColor = "0xE2E8F0FF"
            kIcon.visible = false
            kGrp.appendChild(kIcon)

            kLbl = CreateObject("roSGNode", "Label")
            kLbl.font = keyFont
            kLbl.width = 94
            kLbl.height = 70
            kLbl.horizAlign = "center"
            kLbl.vertAlign = "center"
            kLbl.color = "0xFFFFFFFF"
            kGrp.appendChild(kLbl)

            m.keyGridGroup.appendChild(kGrp)
            rowSlots.Push({
                grp: kGrp
                bg: kBg
                icon: kIcon
                lbl: kLbl
                mainFont: keyFont
                subFont: subKeyFont
            })
        end for
        m.keySlots.Push(rowSlots)
    end for

    m.top.observeField("visible", "onVisibleChanged")
end sub

function ResolveEffectiveMode() as String
    rawMode = LCase(m.top.mode.Trim())
    if rawMode = "cjk" or rawMode = "en" or rawMode = "url" or rawMode = "token" then
        return rawMode
    end if
    titleProbe = LCase(m.top.title + " " + m.top.hint)
    if Instr(1, titleProbe, "token") > 0 or Instr(1, titleProbe, "oauth") > 0 or Instr(1, titleProbe, "令牌") > 0 or Instr(1, titleProbe, "密钥") > 0 or Instr(1, titleProbe, "密鑰") > 0 or Instr(1, titleProbe, "トークン") > 0 then
        return "token"
    else if Instr(1, titleProbe, "url") > 0 or Instr(1, titleProbe, "http://") > 0 or Instr(1, titleProbe, "https://") > 0 or Instr(1, titleProbe, "192.") > 0 or Instr(1, titleProbe, "lan ") > 0 or Instr(1, titleProbe, "lan位") > 0 or Instr(1, titleProbe, "網址") > 0 or Instr(1, titleProbe, "网址") > 0 or Instr(1, titleProbe, "位址") > 0 or Instr(1, titleProbe, "地址") > 0 or Instr(1, titleProbe, "伺服器") > 0 or Instr(1, titleProbe, "服务器") > 0 or Instr(1, titleProbe, "サーバー") > 0 or Instr(1, titleProbe, "アドレス") > 0 then
        return "url"
    end if
    if m.top.title.Trim() = "" then
        textLower = LCase(m.top.text.Trim())
        if Left(textLower, 7) = "http://" or Left(textLower, 8) = "https://" then
            return "url"
        end if
    end if
    return "cjk"
end function

sub onVisibleChanged()
    if m.top.visible then
        m.editBuffer = m.top.text
        m.lastExternalText = m.top.text
        m.lastModeProp = m.top.mode
        m.lastTitleProp = m.top.title
        m.pinyinBuffer = ""
        m.candPage = 0
        m.stripIdx = 0
        m.shiftActive = false
        m.resolvedMode = ResolveEffectiveMode()
        ApplyStageGeometry()
        RebuildModeLayout()
        RefreshStrip()
        FocusContent()
    end if
end sub

sub onPropsChanged()
    ApplyStageGeometry()
    if not m.syncingText and m.top.text <> m.lastExternalText then
        m.editBuffer = m.top.text
        m.lastExternalText = m.top.text
    end if
    if m.top.mode <> m.lastModeProp or (m.top.mode = "" and m.top.title <> m.lastTitleProp) then
        m.lastModeProp = m.top.mode
        m.lastTitleProp = m.top.title
        nextMode = ResolveEffectiveMode()
        if nextMode <> m.resolvedMode then
            m.resolvedMode = nextMode
            RebuildModeLayout()
        end if
    end if
    RefreshStrip()
    UpdateAllVisuals()
end sub

sub ApplyStageGeometry()
    off = m.top.railOffset
    if off < 0 then off = 0
    m.stageRoot.translation = [-off, 0]
    m.scrim.translation = [off, 0]
    m.scrim.width = 1920 - off
    if off = 0 then
        m.modal.translation = [320, 130]
    else
        m.modal.translation = [460, 130]
    end if
end sub

sub FocusContent()
    m.focusZone = "keys"
    if m.resolvedMode = "url" or m.resolvedMode = "token" then
        m.keyRow = 0
        m.keyCol = 7
    else
        m.keyRow = 2
        m.keyCol = 3
    end if
    UpdateAllVisuals()
    m.top.setFocus(true)
end sub

sub RebuildModeLayout()
    m.keyMatrix = []
    if m.resolvedMode = "url" or m.resolvedMode = "token" then
        BuildUrlTokenMatrix()
    else
        BuildCjkEnMatrix()
    end if

    ' Position and populate key nodes
    for r = 0 to 3
        rowKeys = []
        if r < m.keyMatrix.Count() then rowKeys = m.keyMatrix[r]
        for c = 0 to 11
            slot = m.keySlots[r][c]
            if c < rowKeys.Count() then
                kd = rowKeys[c]
                slot.grp.visible = true
                slot.grp.translation = [kd.x, r * 98]
                slot.grp.scaleRotateCenter = [kd.w * 0.5, 42]
                slot.bg.width = kd.w
                slot.bg.height = 84
                if kd.icon <> "" then
                    slot.icon.uri = kd.icon
                    slot.icon.visible = true
                    if kd.label = "" then
                        slot.icon.translation = [Int((kd.w - 22) / 2), 31]
                        slot.lbl.visible = false
                    else
                        slot.icon.translation = [16, 31]
                        slot.lbl.visible = true
                        slot.lbl.font = slot.subFont
                        slot.lbl.translation = [42, 0]
                        slot.lbl.width = kd.w - 48
                        slot.lbl.height = 84
                        slot.lbl.text = kd.label
                    end if
                else
                    slot.icon.visible = false
                    slot.lbl.visible = true
                    if Len(kd.label) > 2 then
                        slot.lbl.font = slot.subFont
                    else
                        slot.lbl.font = slot.mainFont
                    end if
                    slot.lbl.translation = [0, 0]
                    slot.lbl.width = kd.w
                    slot.lbl.height = 84
                    slot.lbl.text = kd.label
                end if
            else
                slot.grp.visible = false
            end if
        end for
    end for

    if m.keyMatrix.Count() > 0 then
        if m.keyRow < 0 then m.keyRow = 0
        if m.keyRow >= m.keyMatrix.Count() then m.keyRow = m.keyMatrix.Count() - 1
        rowCount = m.keyMatrix[m.keyRow].Count()
        if rowCount > 0 then
            if m.keyCol < 0 then m.keyCol = 0
            if m.keyCol >= rowCount then m.keyCol = rowCount - 1
        else
            m.keyCol = 0
        end if
    else
        m.keyRow = 0
        m.keyCol = 0
    end if
end sub

sub BuildCjkEnMatrix()
    ' 1216px total width -> 10 cols: 10 * 112 + 9 * 10 = 1210px, start x = 3
    kw = 112
    gap = 10
    x0 = 3

    row0 = []
    r0Labels = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    for i = 0 to 9
        ch = r0Labels[i]
        row0.Push({ x: x0 + i * (kw + gap), w: kw, kind: "char", val: ch, label: ch, icon: "" })
    end for

    row1 = []
    r1Labels = ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"]
    for i = 0 to 9
        ch = r1Labels[i]
        row1.Push({ x: x0 + i * (kw + gap), w: kw, kind: "alpha", val: LCase(ch), label: ch, icon: "" })
    end for

    row2 = []
    r2Labels = ["A", "S", "D", "F", "G", "H", "J", "K", "L"]
    for i = 0 to 8
        ch = r2Labels[i]
        row2.Push({ x: x0 + i * (kw + gap), w: kw, kind: "alpha", val: LCase(ch), label: ch, icon: "" })
    end for
    row2.Push({ x: x0 + 9 * (kw + gap), w: kw, kind: "bs", val: "", label: "", icon: "pkg:/images/icons/backspace.png" })

    row3 = []
    modeW = kw * 2 + gap
    modeLabel = "中 / EN"
    if m.resolvedMode = "en" then modeLabel = "EN / 中"
    row3.Push({ x: x0, w: modeW, kind: "mode", val: "", label: modeLabel, icon: "pkg:/images/icons/language.png" })

    r3Labels = ["Z", "X", "C", "V", "B", "N", "M"]
    for i = 0 to 6
        ch = r3Labels[i]
        colIdx = i + 2
        row3.Push({ x: x0 + colIdx * (kw + gap), w: kw, kind: "alpha", val: LCase(ch), label: ch, icon: "" })
    end for
    row3.Push({ x: x0 + 9 * (kw + gap), w: kw, kind: "space", val: " ", label: "Space", icon: "" })

    m.keyMatrix = [row0, row1, row2, row3]
end sub

sub BuildUrlTokenMatrix()
    ' 1216px total width -> 12 cols: 12 * 94 + 11 * 8 = 1216px, start x = 0
    kw = 94
    gap = 8

    row0 = []
    r0Labels = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ":", "/"]
    for i = 0 to 11
        ch = r0Labels[i]
        row0.Push({ x: i * (kw + gap), w: kw, kind: "char", val: ch, label: ch, icon: "" })
    end for

    row1 = []
    r1Chars = ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", ".", "-"]
    for i = 0 to 11
        ch = r1Chars[i]
        disp = ch
        if i <= 9 and m.shiftActive then disp = UCase(ch)
        row1.Push({ x: i * (kw + gap), w: kw, kind: "alpha", val: disp, label: disp, icon: "" })
    end for

    row2 = []
    r2Chars = ["a", "s", "d", "f", "g", "h", "j", "k", "l", "_"]
    for i = 0 to 9
        ch = r2Chars[i]
        disp = ch
        if i <= 8 and m.shiftActive then disp = UCase(ch)
        row2.Push({ x: i * (kw + gap), w: kw, kind: "alpha", val: disp, label: disp, icon: "" })
    end for
    delW = kw * 2 + gap
    row2.Push({ x: 10 * (kw + gap), w: delW, kind: "bs", val: "", label: "Delete", icon: "pkg:/images/icons/backspace.png" })

    ' Row 3: Shift (145) + Z..M (7 * 94) + http:// or token_ (145) + Space (196) = 1216px
    row3 = []
    shiftW = 145
    shiftLbl = "Shift (a/A)"
    if m.shiftActive then shiftLbl = "Shift (A/a)"
    row3.Push({ x: 0, w: shiftW, kind: "shift", val: "", label: shiftLbl, icon: "pkg:/images/icons/keyboard_capslock.png" })

    curX = shiftW + gap
    r3Chars = ["z", "x", "c", "v", "b", "n", "m"]
    for i = 0 to 6
        ch = r3Chars[i]
        disp = ch
        if m.shiftActive then disp = UCase(ch)
        row3.Push({ x: curX, w: kw, kind: "alpha", val: disp, label: disp, icon: "" })
        curX = curX + kw + gap
    end for

    prefixVal = "http://"
    if m.resolvedMode = "token" then prefixVal = "https://"
    row3.Push({ x: curX, w: 145, kind: "insert", val: prefixVal, label: prefixVal, icon: "" })
    curX = curX + 145 + gap
    row3.Push({ x: curX, w: 1216 - curX, kind: "space", val: " ", label: "Space", icon: "" })

    m.keyMatrix = [row0, row1, row2, row3]
end sub

function SafeStripStr(val as Dynamic) as String
    if val = invalid then return ""
    vt = Type(val)
    if vt = "roString" or vt = "String" then return val
    if vt = "roInt" or vt = "Integer" or vt = "roInteger" or vt = "LongInteger" or vt = "roFloat" or vt = "Float" or vt = "Double" or vt = "roDouble" then
        return val.ToStr()
    end if
    return ""
end function

function EstimateStripPillWidth(label as String) as Integer
    est = 40
    n = Len(label)
    for i = 1 to n
        ch = Mid(label, i, 1)
        if Asc(ch) <= 127 then
            est = est + 9
        else
            est = est + 16
        end if
    end for
    if est < 92 then est = 92
    if est > 225 then est = 225
    return est
end function

sub LayoutStripPills()
    maxStripW = 1216
    if m.pagerBg.visible then maxStripW = 1076
    gap = 8

    cnt = m.stripItems.Count()
    if cnt > 6 then cnt = 6
    if cnt <= 0 then
        for i = 0 to 5
            m.stripPills[i].grp.visible = false
        end for
        return
    end if

    widths = []
    totalPillW = 0
    for i = 0 to cnt - 1
        pw = EstimateStripPillWidth(m.stripItems[i].label)
        widths.Push(pw)
        totalPillW = totalPillW + pw
    end for

    availPillW = maxStripW - (cnt - 1) * gap
    if totalPillW > availPillW and availPillW > 0 then
        scaledTotal = 0
        for i = 0 to cnt - 1
            sw = Int(widths[i] * availPillW / totalPillW)
            if sw < 92 then sw = 92
            widths[i] = sw
            scaledTotal = scaledTotal + sw
        end for
        excess = scaledTotal - availPillW
        while excess > 0
            trimmed = false
            for i = 0 to cnt - 1
                if excess <= 0 then exit for
                if widths[i] > 92 then
                    widths[i] = widths[i] - 1
                    excess = excess - 1
                    trimmed = true
                end if
            end for
            if not trimmed then exit while
        end while
    end if

    curX = 0
    for i = 0 to 5
        sp = m.stripPills[i]
        if i < cnt and curX + widths[i] <= maxStripW then
            sp.grp.visible = true
            sp.grp.translation = [curX, 0]
            sp.bg.width = widths[i]
            sp.lbl.text = m.stripItems[i].label
            curX = curX + widths[i] + gap
        else
            sp.grp.visible = false
        end if
    end for
end sub

sub RefreshStrip()
    wasOnPager = (m.focusZone = "strip" and m.pagerBg.visible and m.stripIdx = m.stripItems.Count())
    m.stripItems = []
    if m.resolvedMode = "cjk" then
        if m.pinyinBuffer <> "" then
            res = PinyinLookupCandidates(m.pinyinBuffer, 60)
            m.candidates = res.candidates
            m.imePillLbl.text = "拼音 IME: " + res.segmented
        else
            m.candidates = []
            m.imePillLbl.text = "拼音 IME: 输入字母选字"
        end if
        pageObj = PinyinGetPage(m.candidates, m.candPage, m.candPageSize)
        m.candPage = pageObj.page
        m.totalCandPages = pageObj.totalPages
        if m.candidates.Count() > 0 then
            for i = 0 to pageObj.items.Count() - 1
                cand = pageObj.items[i]
                m.stripItems.Push({
                    kind: "cand"
                    label: (i + 1).ToStr() + ". " + cand.text
                    cand: cand
                })
            end for
        else
            presets = ["葬送的芙莉莲", "药师少女的独语", "迷宫饭", "我推的孩子", "咒术回战", "鬼灭之刃"]
            for i = 0 to presets.Count() - 1
                m.stripItems.Push({
                    kind: "preset"
                    label: (i + 1).ToStr() + ". " + presets[i]
                    value: presets[i]
                })
            end for
        end if
    else if m.resolvedMode = "en" then
        titles = ["Frieren: Beyond Journey's End", "The Apothecary Diaries", "Delicious in Dungeon", "Oshi no Ko", "Jujutsu Kaisen", "Dandadan"]
        q = LCase(m.editBuffer.Trim())
        matched = []
        if q <> "" then
            for each titleItem in titles
                if Instr(1, LCase(titleItem), q) > 0 then matched.Push(titleItem)
            end for
        end if
        if matched.Count() = 0 then matched = titles
        for i = 0 to matched.Count() - 1
            if i >= 6 then exit for
            m.stripItems.Push({
                kind: "preset"
                label: (i + 1).ToStr() + ". " + matched[i]
                value: matched[i]
            })
        end for
    else
        quickChips = []
        if m.resolvedMode = "url" then
            quickChips = [
                { kind: "chip", label: "http://192.168.", value: "http://192.168." },
                { kind: "chip", label: ".4.", value: ".4." },
                { kind: "chip", label: ":19800", value: ":19800" },
                { kind: "chip", label: ":8765", value: ":8765" }
            ]
        else
            quickChips = [
                { kind: "chip", label: "bgm_oauth_", value: "bgm_oauth_" },
                { kind: "chip", label: "https://", value: "https://" },
                { kind: "chip", label: "Bearer ", value: "Bearer " }
            ]
        end if

        fieldChips = []
        opts = m.top.fieldOptions
        if opts <> invalid and Type(opts) = "roArray" then
            for i = 0 to opts.Count() - 1
                opt = opts[i]
                if Type(opt) = "roAssociativeArray" then
                    optLabel = ""
                    if opt.DoesExist("label") then optLabel = SafeStripStr(opt.label)
                    hasVal = opt.DoesExist("value")
                    optVal = ""
                    if hasVal then optVal = SafeStripStr(opt.value)
                    fIdx = i
                    if opt.DoesExist("fieldIndex") and opt.fieldIndex <> invalid then fIdx = opt.fieldIndex
                    if optLabel <> "" then
                        fieldChips.Push({ kind: "field", label: optLabel, value: optVal, hasValue: hasVal, fieldIndex: fIdx })
                    end if
                else if Type(opt) = "roString" or Type(opt) = "String" then
                    fieldChips.Push({ kind: "field", label: opt, value: opt, hasValue: true, fieldIndex: i })
                end if
            end for
        end if

        maxQuick = 6 - fieldChips.Count()
        if maxQuick < 0 then maxQuick = 0
        for i = 0 to quickChips.Count() - 1
            if i >= maxQuick or m.stripItems.Count() >= 6 then exit for
            m.stripItems.Push(quickChips[i])
        end for
        for i = 0 to fieldChips.Count() - 1
            if m.stripItems.Count() >= 6 then exit for
            m.stripItems.Push(fieldChips[i])
        end for
    end if

    m.pagerBg.visible = (m.resolvedMode = "cjk" and m.candidates.Count() > 0)
    LayoutStripPills()
    visCnt = VisibleStripCount()
    if wasOnPager and m.pagerBg.visible then
        m.stripIdx = m.stripItems.Count()
    else if visCnt > 0 then
        if m.stripIdx >= visCnt then m.stripIdx = visCnt - 1
        if m.stripIdx < 0 then m.stripIdx = 0
    else
        m.stripIdx = 0
    end if
end sub

sub UpdateAllVisuals()
    ' Header & mode badges
    tStr = m.top.title
    if tStr = "" then
        if m.resolvedMode = "url" then
            tStr = "Edit LAN URL"
        else if m.resolvedMode = "token" then
            tStr = "Edit API Token"
        else if m.resolvedMode = "en" then
            tStr = "Search Anime"
        else
            tStr = "搜尋動畫 · Search Anime"
        end if
    end if
    m.titleLbl.text = tStr

    if m.top.hint <> "" then
        m.subLbl.text = m.top.hint
    else if m.resolvedMode = "url" or m.resolvedMode = "token" then
        m.subLbl.text = "Direct LAN Configuration · Shift for Case"
    else
        m.subLbl.text = "PC LAN Cluster + Standalone Disk Index"
    end if

    if m.top.statusText <> "" then
        m.statusLbl.text = m.top.statusText
    else
        m.statusLbl.text = "pkg:/fonts/cjk.ttf Loaded · Standalone Ready"
    end if

    if m.resolvedMode = "url" then
        m.hdrIcon.uri = "pkg:/images/icons/link.png"
        m.inputIcon.uri = "pkg:/images/icons/dns.png"
        m.imePillBg.visible = false
        m.reachablePill.visible = (m.top.statusText <> "")
        m.reachableLbl.text = m.top.statusText
        m.stripTitleLbl.text = "QUICK INSERT"
        m.stripHintLbl.text = "Up to Quick Chips"
        m.pagerBg.visible = false
        m.clearTopLbl.text = "Clear"
    else if m.resolvedMode = "token" then
        m.hdrIcon.uri = "pkg:/images/icons/key.png"
        m.inputIcon.uri = "pkg:/images/icons/key.png"
        m.imePillBg.visible = false
        m.reachablePill.visible = (m.top.statusText <> "")
        m.reachableLbl.text = m.top.statusText
        m.stripTitleLbl.text = "QUICK INSERT"
        m.stripHintLbl.text = "Up to Quick Chips"
        m.pagerBg.visible = false
        m.clearTopLbl.text = "Clear"
    else if m.resolvedMode = "en" then
        m.hdrIcon.uri = "pkg:/images/icons/keyboard.png"
        m.inputIcon.uri = "pkg:/images/icons/search.png"
        m.imePillBg.visible = true
        m.imePillLbl.text = "Query: " + m.editBuffer
        m.reachablePill.visible = false
        m.stripTitleLbl.text = "ENGLISH QUICK SUGGESTIONS"
        m.stripHintLbl.text = "Up to Select Suggestion"
        m.pagerBg.visible = false
        m.clearTopLbl.text = "Clear"
    else
        m.hdrIcon.uri = "pkg:/images/icons/keyboard.png"
        m.inputIcon.uri = "pkg:/images/icons/search.png"
        m.imePillBg.visible = true
        m.reachablePill.visible = false
        m.stripTitleLbl.text = "PINYIN IME CANDIDATES · 简体拼音候选词"
        m.stripHintLbl.text = "Up to Select · ◀ ▶ Page Candidates"
        m.pagerBg.visible = (m.candidates.Count() > 0)
        m.pagerLbl.text = "◀ " + (m.candPage + 1).ToStr() + " / " + m.totalCandPages.ToStr() + " ▶"
        m.clearTopLbl.text = "清空"
    end if

    ' Input Preview
    if m.editBuffer = "" and m.pinyinBuffer = "" and m.top.placeholder <> "" then
        m.inputLbl.text = m.top.placeholder
        m.inputLbl.color = "0x94A3B8FF"
    else
        preview = m.editBuffer
        if m.resolvedMode = "cjk" and m.pinyinBuffer <> "" then
            preview = preview + "[" + m.pinyinBuffer + "]"
        end if
        m.inputLbl.text = preview + "|"
        m.inputLbl.color = "0xFFFFFFFF"
    end if

    if m.imePillBg.visible or m.reachablePill.visible then
        m.inputLbl.width = 640
    else
        m.inputLbl.width = 1010
    end if

    ' Clear top button focus
    if m.focusZone = "topbar" then
        m.clearTopBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
        m.clearTopIcon.blendColor = "0x090B10FF"
        m.clearTopLbl.color = "0x090B10FF"
    else
        m.clearTopBg.uri = "pkg:/images/ui/pill_surface.9.png"
        m.clearTopIcon.blendColor = "0xE2E8F0FF"
        m.clearTopLbl.color = "0xE2E8F0FF"
    end if

    ' Strip pills layout & focus
    LayoutStripPills()
    for i = 0 to 5
        sp = m.stripPills[i]
        if sp.grp.visible and i < m.stripItems.Count() then
            pillW = Int(sp.bg.width)
            isFoc = (m.focusZone = "strip" and m.stripIdx = i)
            if isFoc then
                sp.bg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
                sp.dot.visible = true
                sp.lbl.translation = [26, 0]
                sp.lbl.width = pillW - 36
                sp.lbl.color = "0x090B10FF"
            else
                sp.bg.uri = "pkg:/images/ui/pill_surface.9.png"
                sp.dot.visible = false
                sp.lbl.translation = [10, 0]
                sp.lbl.width = pillW - 20
                sp.lbl.color = "0xE2E8F0FF"
            end if
        end if
    end for

    if m.pagerBg.visible then
        if m.focusZone = "strip" and m.stripIdx = m.stripItems.Count() then
            m.pagerBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.pagerLbl.color = "0x090B10FF"
        else
            m.pagerBg.uri = "pkg:/images/ui/pill_surface.9.png"
            m.pagerLbl.color = "0xCBD5E1FF"
        end if
    end if

    ' Key matrix focus
    for r = 0 to m.keyMatrix.Count() - 1
        rowKeys = m.keyMatrix[r]
        for c = 0 to rowKeys.Count() - 1
            slot = m.keySlots[r][c]
            kd = rowKeys[c]
            isKeyFoc = (m.focusZone = "keys" and m.keyRow = r and m.keyCol = c)
            if isKeyFoc then
                slot.bg.uri = "pkg:/images/ui/key_focus.9.png"
                slot.grp.scale = [1.05, 1.05]
                slot.icon.blendColor = "0x090B10FF"
                slot.lbl.color = "0x090B10FF"
            else
                slot.bg.uri = "pkg:/images/ui/key_idle.9.png"
                slot.grp.scale = [1.0, 1.0]
                if kd.kind = "mode" or (kd.kind = "shift" and m.shiftActive) then
                    slot.icon.blendColor = "0x6C8CFFFF"
                    slot.lbl.color = "0x6C8CFFFF"
                else if kd.kind = "bs" or kd.kind = "space" or kd.kind = "insert" or kd.kind = "shift" then
                    slot.icon.blendColor = "0xE2E8F0FF"
                    slot.lbl.color = "0xCBD5E1FF"
                else
                    slot.icon.blendColor = "0xE2E8F0FF"
                    slot.lbl.color = "0xFFFFFFFF"
                end if
            end if
        end for
    end for

    ' Footer buttons
    cLabel = m.top.cancelText
    if cLabel = "" then cLabel = "Cancel"
    m.btnCancelLbl.text = cLabel

    okLabel = m.top.confirmText
    if okLabel = "" then okLabel = "OK"
    m.btnConfirmLbl.text = okLabel
    if m.resolvedMode = "url" or m.resolvedMode = "token" then
        m.btnConfirmIcon.uri = "pkg:/images/icons/check.png"
    else
        m.btnConfirmIcon.uri = "pkg:/images/icons/search.png"
    end if

    m.btnCancelBg.uri = "pkg:/images/ui/pill_surface.9.png"
    m.btnCancelBg.scale = [1.0, 1.0]
    m.btnCancelLbl.color = "0xCBD5E1FF"

    m.btnClearBg.uri = "pkg:/images/ui/pill_surface.9.png"
    m.btnClearBg.scale = [1.0, 1.0]
    m.btnClearLbl.color = "0xCBD5E1FF"

    m.btnConfirmBg.uri = "pkg:/images/ui/pill_accent.9.png"
    m.btnConfirmBg.scale = [1.0, 1.0]
    m.btnConfirmIcon.blendColor = "0x090B10FF"
    m.btnConfirmLbl.color = "0x090B10FF"

    if m.focusZone = "footer" then
        if m.footerIdx = 0 then
            m.btnCancelBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.btnCancelBg.scale = [1.03, 1.03]
            m.btnCancelLbl.color = "0x090B10FF"
        else if m.footerIdx = 1 then
            m.btnClearBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.btnClearBg.scale = [1.03, 1.03]
            m.btnClearLbl.color = "0x090B10FF"
        else
            m.btnConfirmBg.uri = "pkg:/images/ui/pill_accent_focus.9.png"
            m.btnConfirmBg.scale = [1.03, 1.03]
        end if
    end if
end sub

function FindClosestCol(targetRow as Integer, curCenterX as Float) as Integer
    rowKeys = m.keyMatrix[targetRow]
    bestIdx = 0
    bestDist = 99999.0
    for i = 0 to rowKeys.Count() - 1
        kd = rowKeys[i]
        cx = kd.x + kd.w * 0.5
        d = Abs(cx - curCenterX)
        if d < bestDist then
            bestDist = d
            bestIdx = i
        end if
    end for
    return bestIdx
end function

sub ClearBuffers()
    m.editBuffer = ""
    m.pinyinBuffer = ""
    m.candPage = 0
    RefreshStrip()
    UpdateAllVisuals()
end sub

sub BackspaceOne()
    if m.resolvedMode = "cjk" and m.pinyinBuffer <> "" then
        if Len(m.pinyinBuffer) > 1 then
            m.pinyinBuffer = Left(m.pinyinBuffer, Len(m.pinyinBuffer) - 1)
        else
            m.pinyinBuffer = ""
        end if
        m.candPage = 0
        RefreshStrip()
    else if Len(m.editBuffer) > 0 then
        if Len(m.editBuffer) > 1 then
            m.editBuffer = Left(m.editBuffer, Len(m.editBuffer) - 1)
        else
            m.editBuffer = ""
        end if
        RefreshStrip()
    end if
    UpdateAllVisuals()
end sub

sub ActivateStripItem(idx as Integer)
    if idx < 0 then return
    if idx >= m.stripItems.Count() then
        if m.pagerBg.visible and m.totalCandPages > 1 then
            m.candPage = (m.candPage + 1) mod m.totalCandPages
            RefreshStrip()
            if m.pagerBg.visible then m.stripIdx = m.stripItems.Count()
            UpdateAllVisuals()
        end if
        return
    end if

    item = m.stripItems[idx]
    if item.kind = "cand" then
        m.editBuffer = m.editBuffer + item.cand.text
        m.pinyinBuffer = PinyinConsumeCandidate(m.pinyinBuffer, item.cand)
        m.candPage = 0
        RefreshStrip()
        if m.pinyinBuffer = "" then
            m.focusZone = "keys"
        end if
    else if item.kind = "preset" then
        m.editBuffer = item.value
        m.pinyinBuffer = ""
        m.candPage = 0
        RefreshStrip()
        m.focusZone = "footer"
        m.footerIdx = 2
    else if item.kind = "chip" then
        m.editBuffer = m.editBuffer + item.value
    else if item.kind = "field" then
        if item.DoesExist("hasValue") and item.hasValue then
            m.editBuffer = item.value
        else
            m.editBuffer = ""
        end if
        m.top.activeFieldIndex = item.fieldIndex
        m.top.fieldSwitched = item.fieldIndex
    end if
    UpdateAllVisuals()
end sub

sub ActivateCurrentKey()
    kd = m.keyMatrix[m.keyRow][m.keyCol]
    if kd.kind = "alpha" then
        if m.resolvedMode = "cjk" then
            m.pinyinBuffer = m.pinyinBuffer + kd.val
            m.candPage = 0
            RefreshStrip()
        else
            m.editBuffer = m.editBuffer + kd.val
            if m.resolvedMode = "en" then RefreshStrip()
        end if
    else if kd.kind = "char" then
        if m.resolvedMode = "cjk" and m.pinyinBuffer <> "" then
            numVal = Val(kd.val)
            if numVal >= 1 and numVal <= 6 then
                pickIdx = Int(numVal) - 1
                if pickIdx < m.stripItems.Count() and m.stripItems[pickIdx].kind = "cand" then
                    ActivateStripItem(pickIdx)
                    return
                end if
            end if
        end if
        m.editBuffer = m.editBuffer + kd.val
        if m.resolvedMode = "en" then RefreshStrip()
    else if kd.kind = "bs" then
        BackspaceOne()
        return
    else if kd.kind = "space" then
        if m.resolvedMode = "cjk" and m.pinyinBuffer <> "" and m.candidates.Count() > 0 then
            cand0 = m.candidates[0]
            m.editBuffer = m.editBuffer + cand0.text
            m.pinyinBuffer = PinyinConsumeCandidate(m.pinyinBuffer, cand0)
            m.candPage = 0
            RefreshStrip()
        else
            m.editBuffer = m.editBuffer + " "
        end if
    else if kd.kind = "mode" then
        if m.pinyinBuffer <> "" then
            m.editBuffer = m.editBuffer + m.pinyinBuffer
            m.pinyinBuffer = ""
        end if
        if m.resolvedMode = "cjk" then
            m.resolvedMode = "en"
        else
            m.resolvedMode = "cjk"
        end if
        m.candPage = 0
        RebuildModeLayout()
        RefreshStrip()
    else if kd.kind = "shift" then
        m.shiftActive = not m.shiftActive
        RebuildModeLayout()
    else if kd.kind = "insert" then
        m.editBuffer = m.editBuffer + kd.val
    end if
    UpdateAllVisuals()
end sub

sub SubmitDialog(btnIdx as Integer)
    if btnIdx = 0 then
        if m.resolvedMode = "cjk" and m.pinyinBuffer <> "" then
            m.editBuffer = m.editBuffer + m.pinyinBuffer
            m.pinyinBuffer = ""
        end if
        m.syncingText = true
        m.top.text = m.editBuffer
        m.lastExternalText = m.editBuffer
        m.syncingText = false
        m.top.visible = false
        m.top.submitted = true
        m.top.buttonSelected = 0
    else
        m.top.visible = false
        m.top.cancelled = true
        m.top.buttonSelected = 1
    end if
end sub

function VisibleStripCount() as Integer
    cnt = 0
    for i = 0 to 5
        if m.stripPills[i].grp.visible then cnt = cnt + 1
    end for
    return cnt
end function

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press or not m.top.visible then return false

    if key = "back" then
        SubmitDialog(1)
        return true
    else if key = "play" then
        SubmitDialog(0)
        return true
    else if key = "replay" then
        BackspaceOne()
        return true
    else if key = "fastforward" then
        if m.pagerBg.visible and m.totalCandPages > 1 then
            m.candPage = (m.candPage + 1) mod m.totalCandPages
            RefreshStrip()
            UpdateAllVisuals()
        end if
        return true
    else if key = "rewind" then
        if m.pagerBg.visible and m.totalCandPages > 1 then
            m.candPage = (m.candPage - 1 + m.totalCandPages) mod m.totalCandPages
            RefreshStrip()
            UpdateAllVisuals()
        end if
        return true
    end if

    if m.focusZone = "topbar" then
        if key = "OK" then
            ClearBuffers()
        else if key = "down" then
            visCnt = VisibleStripCount()
            if visCnt > 0 then
                m.focusZone = "strip"
                m.stripIdx = 0
            else
                m.focusZone = "keys"
                m.keyRow = 0
                m.keyCol = m.keyMatrix[0].Count() - 1
            end if
            UpdateAllVisuals()
        end if
        return true
    else if m.focusZone = "strip" then
        visCnt = VisibleStripCount()
        maxIdx = visCnt - 1
        if m.pagerBg.visible then maxIdx = m.stripItems.Count()
        if key = "left" then
            if m.stripIdx > 0 then
                if m.stripIdx = m.stripItems.Count() then
                    m.stripIdx = visCnt - 1
                else
                    m.stripIdx = m.stripIdx - 1
                end if
            else if m.pagerBg.visible and m.candPage > 0 then
                m.candPage = m.candPage - 1
                RefreshStrip()
                m.stripIdx = VisibleStripCount() - 1
            end if
            UpdateAllVisuals()
        else if key = "right" then
            if m.stripIdx < visCnt - 1 then
                m.stripIdx = m.stripIdx + 1
            else if m.pagerBg.visible and m.candPage < m.totalCandPages - 1 then
                m.candPage = m.candPage + 1
                RefreshStrip()
                m.stripIdx = 0
            else if m.pagerBg.visible and m.stripIdx < m.stripItems.Count() then
                m.stripIdx = m.stripItems.Count()
            end if
            UpdateAllVisuals()
        else if key = "up" then
            m.focusZone = "topbar"
            UpdateAllVisuals()
        else if key = "down" then
            m.focusZone = "keys"
            m.keyRow = 0
            if m.keyCol >= m.keyMatrix[0].Count() then m.keyCol = 0
            UpdateAllVisuals()
        else if key = "OK" then
            ActivateStripItem(m.stripIdx)
        end if
        return true
    else if m.focusZone = "keys" then
        rowLen = m.keyMatrix[m.keyRow].Count()
        if key = "left" then
            m.keyCol = (m.keyCol - 1 + rowLen) mod rowLen
            UpdateAllVisuals()
        else if key = "right" then
            m.keyCol = (m.keyCol + 1) mod rowLen
            UpdateAllVisuals()
        else if key = "up" then
            if m.keyRow > 0 then
                curKd = m.keyMatrix[m.keyRow][m.keyCol]
                curCenter = curKd.x + curKd.w * 0.5
                m.keyRow = m.keyRow - 1
                m.keyCol = FindClosestCol(m.keyRow, curCenter)
            else
                visCnt = VisibleStripCount()
                if visCnt > 0 then
                    m.focusZone = "strip"
                    if m.pagerBg.visible and m.stripIdx = m.stripItems.Count() then
                        ' keep pager focus if previously on pager
                    else if m.stripIdx >= visCnt or m.stripIdx < 0 then
                        m.stripIdx = 0
                    end if
                else
                    m.focusZone = "topbar"
                end if
            end if
            UpdateAllVisuals()
        else if key = "down" then
            if m.keyRow < 3 then
                curKd = m.keyMatrix[m.keyRow][m.keyCol]
                curCenter = curKd.x + curKd.w * 0.5
                m.keyRow = m.keyRow + 1
                m.keyCol = FindClosestCol(m.keyRow, curCenter)
            else
                m.focusZone = "footer"
                curKd = m.keyMatrix[m.keyRow][m.keyCol]
                curCenter = curKd.x + curKd.w * 0.5
                if curCenter < 760 then
                    m.footerIdx = 0
                else if curCenter < 1010 then
                    m.footerIdx = 1
                else
                    m.footerIdx = 2
                end if
            end if
            UpdateAllVisuals()
        else if key = "OK" then
            ActivateCurrentKey()
        end if
        return true
    else if m.focusZone = "footer" then
        if key = "left" then
            m.footerIdx = (m.footerIdx - 1 + 3) mod 3
            UpdateAllVisuals()
        else if key = "right" then
            m.footerIdx = (m.footerIdx + 1) mod 3
            UpdateAllVisuals()
        else if key = "up" then
            m.focusZone = "keys"
            m.keyRow = 3
            if m.footerIdx = 0 then
                m.keyCol = 0
            else if m.footerIdx = 1 then
                m.keyCol = m.keyMatrix[3].Count() - 2
            else
                m.keyCol = m.keyMatrix[3].Count() - 1
            end if
            UpdateAllVisuals()
        else if key = "OK" then
            if m.footerIdx = 0 then
                SubmitDialog(1)
            else if m.footerIdx = 1 then
                ClearBuffers()
            else
                SubmitDialog(0)
            end if
        end if
        return true
    end if

    return true
end function
