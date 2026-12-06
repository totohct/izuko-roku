' URL, Stream Format, and String Helpers for Izuko Roku
' Pure BrightScript implementations safe on both SceneGraph render thread and Task threads.

function HexNibbleVal(b as Integer) as Integer
    if b >= 48 and b <= 57 then return b - 48 ' 0-9
    if b >= 65 and b <= 70 then return b - 55 ' A-F
    if b >= 97 and b <= 102 then return b - 87 ' a-f
    return -1
end function

function UrlEncodeStr(text as String) as String
    if text = "" then return ""
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(text)
    hexChars = "0123456789ABCDEF"
    out = ""
    count = ba.Count()
    for i = 0 to count - 1
        b = ba[i]
        isUnreserved = (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or (b >= 48 and b <= 57) or b = 45 or b = 95 or b = 46 or b = 126
        if isUnreserved then
            out = out + Chr(b)
        else
            out = out + "%" + Mid(hexChars, Int(b / 16) + 1, 1) + Mid(hexChars, (b mod 16) + 1, 1)
        end if
    end for
    return out
end function

function UrlDecodeStr(text as String) as String
    if text = "" then return ""
    inBa = CreateObject("roByteArray")
    inBa.FromAsciiString(text)
    outBa = CreateObject("roByteArray")
    count = inBa.Count()
    i = 0
    while i < count
        b = inBa[i]
        if b = 43 then ' '+' -> space
            outBa.Push(32)
            i = i + 1
        else if b = 37 and i + 2 < count then ' '%XX'
            h1 = HexNibbleVal(inBa[i + 1])
            h2 = HexNibbleVal(inBa[i + 2])
            if h1 >= 0 and h2 >= 0 then
                outBa.Push(h1 * 16 + h2)
                i = i + 3
            else
                outBa.Push(b)
                i = i + 1
            end if
        else
            outBa.Push(b)
            i = i + 1
        end if
    end while
    return outBa.ToAsciiString()
end function

function DetectStreamFormat(url as String) as String
    lower = LCase(url)
    if Instr(1, lower, ".m3u8") > 0 then return "hls"
    if Instr(1, lower, "/sr/") > 0 then return "hls"
    if Instr(1, lower, "/index.m3u8") > 0 then return "hls"
    if Instr(1, lower, ".mpd") > 0 then return "dash"
    if Instr(1, lower, ".mkv") > 0 then return "mkv"
    if Instr(1, lower, ".mp4") > 0 then return "mp4"
    return "hls"
end function

function NormalizeBaseUrl(rawUrl as String) as String
    trimmed = rawUrl.Trim()
    if trimmed = "" then return ""
    while Right(trimmed, 1) = "/"
        trimmed = Left(trimmed, Len(trimmed) - 1)
    end while
    return trimmed
end function

function FormatSecondsMMSS(sec as Integer) as String
    if sec < 0 then sec = 0
    mins = Int(sec / 60)
    remSec = sec mod 60
    mStr = mins.ToStr()
    sStr = remSec.ToStr()
    if mins < 10 then mStr = "0" + mStr
    if remSec < 10 then sStr = "0" + sStr
    return mStr + ":" + sStr
end function

function SafeStr(val as Dynamic, fallback = "" as String) as String
    if val = invalid then return fallback
    valType = Type(val)
    if valType = "roString" or valType = "String" then return val
    if valType = "roInt" or valType = "Integer" or valType = "roInteger" or valType = "LongInteger" then return val.ToStr()
    if valType = "roFloat" or valType = "Float" or valType = "Double" then return val.ToStr()
    return fallback
end function

function SafeInt(val as Dynamic, fallback = 0 as Integer) as Integer
    if val = invalid then return fallback
    valType = Type(val)
    if valType = "roInt" or valType = "Integer" or valType = "roInteger" then return val
    if valType = "roFloat" or valType = "Float" or valType = "Double" then return Int(val)
    if valType = "roString" or valType = "String" then
        if val = "" then return fallback
        return Val(val)
    end if
    return fallback
end function

function ParseDanmakuColorHex(colorInt as Integer) as String
    hexChars = "0123456789ABCDEF"
    c = colorInt
    if c <= 0 then return "0xFFFFFFFF"
    r = Int(c / 65536) mod 256
    g = Int(c / 256) mod 256
    b = c mod 256
    out = "0x"
    out = out + Mid(hexChars, Int(r / 16) + 1, 1) + Mid(hexChars, (r mod 16) + 1, 1)
    out = out + Mid(hexChars, Int(g / 16) + 1, 1) + Mid(hexChars, (g mod 16) + 1, 1)
    out = out + Mid(hexChars, Int(b / 16) + 1, 1) + Mid(hexChars, (b mod 16) + 1, 1)
    out = out + "FF"
    return out
end function
