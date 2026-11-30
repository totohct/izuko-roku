' URL, Stream Format, and String Helpers for Izuko Roku

function UrlEncodeStr(text as String) as String
    xfer = CreateObject("roUrlTransfer")
    return xfer.Escape(text)
end function

function UrlDecodeStr(text as String) as String
    xfer = CreateObject("roUrlTransfer")
    return xfer.Unescape(text)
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
