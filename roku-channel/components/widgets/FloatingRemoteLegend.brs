sub init()
    m.pillBg = m.top.findNode("pillBg")
    m.innerRow = m.top.findNode("innerRow")
    m.backLbl = m.top.findNode("backLbl")
    m.okLbl = m.top.findNode("okLbl")
    m.lrLbl = m.top.findNode("lrLbl")
    m.udDiv = m.top.findNode("udDiv")
    m.udGroup = m.top.findNode("udGroup")
    m.udLbl = m.top.findNode("udLbl")

    onPropsChanged()
end sub

sub onPropsChanged()
    backStr = m.top.backText
    if backStr = "" then backStr = "Return"
    okStr = m.top.okText
    if okStr = "" then okStr = "Select"
    lrStr = m.top.lrText
    if lrStr = "" then lrStr = "Browse"
    udStr = m.top.udText
    if udStr = "" then udStr = "Rows"

    m.backLbl.text = backStr
    m.okLbl.text = okStr
    m.lrLbl.text = lrStr
    m.udLbl.text = udStr

    showUd = m.top.showUd
    m.udDiv.visible = showUd
    m.udGroup.visible = showUd

    UpdatePillLayout(backStr, okStr, lrStr, udStr, showUd)
end sub

sub UpdatePillLayout(backStr as String, okStr as String, lrStr as String, udStr as String, showUd as Boolean)
    br = m.innerRow.boundingRect()
    contentW = 0
    if br <> invalid and br.width > 0 then
        contentW = Int(br.width)
    else
        charCount = Len(backStr) + Len(okStr) + Len(lrStr)
        contentW = 240
        if showUd then
            contentW = 330
            charCount = charCount + Len(udStr)
        end if
        for ci = 1 to charCount
            contentW = contentW + 10
        end for
    end if

    pillW = contentW + 56
    if pillW < 260 then pillW = 260
    m.pillBg.width = pillW
    m.innerRow.translation = [28, 21]

    centerX = 1100
    if m.top.fullBleed then centerX = 960
    m.pillBg.translation = [centerX - Int(pillW / 2), 1024]
end sub
