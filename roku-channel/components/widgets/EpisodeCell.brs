sub init()
    m.bg = m.top.findNode("bg")
    m.focusBar = m.top.findNode("focusBar")
    m.numLabel = m.top.findNode("numLabel")
    m.titleLabel = m.top.findNode("titleLabel")
end sub

sub onItemChanged()
    item = m.top.itemContent
    if item = invalid then return
    epSort = "1"
    if item.hasField("epSort") then epSort = item.epSort.ToStr()
    m.numLabel.text = "EP " + epSort
    m.titleLabel.text = item.title
end sub

sub onFocusChanged()
    fp = m.top.focusPercent
    if fp > 0.3 then
        m.bg.color = "0x2E3B56FF"
        m.focusBar.opacity = 1.0
    else
        m.bg.color = "0x1F2737FF"
        m.focusBar.opacity = 0.0
    end if
end sub
