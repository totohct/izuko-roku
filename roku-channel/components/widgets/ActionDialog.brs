sub init()
    m.titleLbl = m.top.findNode("titleLbl")
    m.msgLbl = m.top.findNode("msgLbl")
    m.btnList = m.top.findNode("btnList")
    m.btnList.observeField("itemSelected", "onBtnSelected")
end sub

sub onTextChanged()
    m.titleLbl.text = m.top.title
    m.msgLbl.text = m.top.message
end sub

sub onButtonsChanged()
    root = CreateObject("roSGNode", "ContentNode")
    for each b in m.top.buttons
        n = root.createChild("ContentNode")
        n.title = b
    end for
    m.btnList.content = root
    m.btnList.setFocus(true)
end sub

sub onBtnSelected()
    m.top.selectedIndex = m.btnList.itemSelected
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if not press then return false
    if key = "back" then
        m.top.dismissed = true
        return true
    end if
    return false
end function
