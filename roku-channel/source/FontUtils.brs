' Pan-CJK static TrueType font helpers for Roku SceneGraph (pkg:/fonts/cjk.ttf)

function MakeCjkFont(size as Integer) as Object
    f = CreateObject("roSGNode", "Font")
    f.uri = "pkg:/fonts/cjk.ttf"
    f.size = size
    return f
end function

sub ApplyCjkFont(node as Dynamic, size as Integer)
    if node = invalid then return
    node.font = MakeCjkFont(size)
end sub

sub ApplyListCjkFonts(listNode as Dynamic, size as Integer, focusedSize as Integer)
    if listNode = invalid then return
    listNode.font = MakeCjkFont(size)
    listNode.focusedFont = MakeCjkFont(focusedSize)
end sub

sub ApplyRowListCjkFont(rowList as Dynamic, size as Integer)
    if rowList = invalid then return
    rowList.rowLabelFont = MakeCjkFont(size)
end sub
