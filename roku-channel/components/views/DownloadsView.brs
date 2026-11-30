sub init()
    m.headerLbl = m.top.findNode("headerLbl")
    m.subLbl = m.top.findNode("subLbl")
    m.emptyLbl = m.top.findNode("emptyLbl")
    m.dlList = m.top.findNode("dlList")
    m.dlList.observeField("itemSelected", "onSelected")
end sub

sub FocusContent()
    if m.dlList.content <> invalid and m.dlList.content.getChildCount() > 0 then
        m.dlList.setFocus(true)
    else
        m.top.setFocus(true)
    end if
end sub

sub onDataChanged()
    lang = m.top.lang
    m.headerLbl.text = T(lang, "navDownloads")
    if m.top.pcOnline then
        m.subLbl.text = T(lang, "originPhonePcSr") + " · OK = Play"
    else
        m.subLbl.text = "OK = Play"
    end if

    items = m.top.items
    root = CreateObject("roSGNode", "ContentNode")
    if items <> invalid and Type(items) = "roArray" and items.Count() > 0 then
        m.emptyLbl.visible = false
        for each d in items
            if d <> invalid then
                roleTag = "[" + UCase(SafeStr(d.peerRole, "LAN")) + "]"
                if SafeStr(d.peerRole, "") = "phone" and m.top.pcOnline then
                    roleTag = roleTag + " + " + T(lang, "srReady")
                end if
                c = root.createChild("ContentNode")
                c.title = roleTag + "  " + SafeStr(d.animeTitle, "Anime") + " — EP " + SafeStr(d.episodeNumber, "1") + " " + SafeStr(d.episodeTitle, "")
                c.addFields({ rawDownload: d })
            end if
        end for
    else
        m.emptyLbl.text = T(lang, "noDownloads")
        m.emptyLbl.visible = true
    end if
    m.dlList.content = root
end sub

sub onSelected()
    n = m.dlList.content.getChild(m.dlList.itemSelected)
    if n <> invalid and n.hasField("rawDownload") then
        m.top.playDownload = n.rawDownload
    end if
end sub
