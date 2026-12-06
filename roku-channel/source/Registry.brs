' Persistent Roku Registry helpers for Izuko Roku

function RegGetSection() as Object
    return CreateObject("roRegistrySection", "izuko_roku_v1")
end function

function RegRead(key as String, defaultVal = "" as String) as String
    sec = RegGetSection()
    if sec.Exists(key) then
        val = sec.Read(key)
        if val <> invalid and val <> "" then
            return val
        end if
    end if
    return defaultVal
end function

sub RegWrite(key as String, value as String)
    sec = RegGetSection()
    sec.Write(key, value)
    sec.Flush()
end sub

function RegReadJson(key as String, defaultObj as Dynamic) as Dynamic
    raw = RegRead(key, "")
    if raw = "" then return defaultObj
    parsed = ParseJson(raw)
    if parsed = invalid then return defaultObj
    return parsed
end function

sub RegWriteJson(key as String, obj as Dynamic)
    if obj = invalid then return
    RegWrite(key, FormatJson(obj))
end sub

function LoadConfig() as Object
    cfg = {
        lang: RegRead("lang", "en")
        bgmToken: RegRead("bgmToken", "")
        dandanAppId: RegRead("dandanAppId", "")
        dandanAppSecret: RegRead("dandanAppSecret", "")
        pcUrl: RegRead("pcUrl", "")
        phoneUrl: RegRead("phoneUrl", "")
        srMode: RegRead("srMode", "auto")
        srPreset: RegRead("srPreset", "heavy")
        sourcesSyncUrl: RegRead("sourcesSyncUrl", "")
    }
    return cfg
end function

sub SaveConfig(cfg as Object)
    if cfg = invalid then return
    if cfg.DoesExist("lang") then RegWrite("lang", cfg.lang)
    if cfg.DoesExist("bgmToken") then RegWrite("bgmToken", cfg.bgmToken)
    if cfg.DoesExist("dandanAppId") then RegWrite("dandanAppId", cfg.dandanAppId)
    if cfg.DoesExist("dandanAppSecret") then RegWrite("dandanAppSecret", cfg.dandanAppSecret)
    if cfg.DoesExist("pcUrl") then RegWrite("pcUrl", cfg.pcUrl)
    if cfg.DoesExist("phoneUrl") then RegWrite("phoneUrl", cfg.phoneUrl)
    if cfg.DoesExist("srMode") then RegWrite("srMode", cfg.srMode)
    if cfg.DoesExist("srPreset") then RegWrite("srPreset", cfg.srPreset)
    if cfg.DoesExist("sourcesSyncUrl") then RegWrite("sourcesSyncUrl", cfg.sourcesSyncUrl)
end sub

function RegSafeIdStr(val as Dynamic) as String
    if val = invalid then return "0"
    valType = Type(val)
    if valType = "roString" or valType = "String" then return val
    if valType = "roInt" or valType = "Integer" or valType = "roInteger" or valType = "LongInteger" then return val.ToStr()
    if valType = "roFloat" or valType = "Float" or valType = "Double" then return Int(val).ToStr()
    return "0"
end function

sub AddWatchlistItem(item as Object)
    if item = invalid then return
    list = RegReadJson("watchlistJson", [])
    if Type(list) <> "roArray" then list = []
    out = []
    itemIdStr = RegSafeIdStr(item.id)
    if itemIdStr = "0" then itemIdStr = RegSafeIdStr(item.subjectId)
    out.Push(item)
    for each existing in list
        if existing <> invalid then
            exId = RegSafeIdStr(existing.id)
            if exId = "0" then exId = RegSafeIdStr(existing.subjectId)
            if exId <> itemIdStr then
                out.Push(existing)
            end if
        end if
    end for
    RegWriteJson("watchlistJson", out)
end sub

sub RemoveWatchlistItem(subjectId as Dynamic)
    list = RegReadJson("watchlistJson", [])
    if Type(list) <> "roArray" then return
    idStr = RegSafeIdStr(subjectId)
    out = []
    for each existing in list
        if existing <> invalid then
            exId = RegSafeIdStr(existing.id)
            if exId = "0" then exId = RegSafeIdStr(existing.subjectId)
            if exId <> idStr then
                out.Push(existing)
            end if
        end if
    end for
    RegWriteJson("watchlistJson", out)
end sub

function IsInWatchlist(subjectId as Dynamic) as Boolean
    list = RegReadJson("watchlistJson", [])
    if Type(list) <> "roArray" then return false
    idStr = RegSafeIdStr(subjectId)
    for each existing in list
        if existing <> invalid then
            exId = RegSafeIdStr(existing.id)
            if exId = "0" then exId = RegSafeIdStr(existing.subjectId)
            if exId = idStr then
                return true
            end if
        end if
    end for
    return false
end function

sub SaveHistoryItem(entry as Object)
    if entry = invalid then return
    list = RegReadJson("historyJson", [])
    if Type(list) <> "roArray" then list = []
    idStr = RegSafeIdStr(entry.subjectId)
    if idStr = "0" then idStr = RegSafeIdStr(entry.id)
    out = [entry]
    for each existing in list
        if existing <> invalid then
            exId = RegSafeIdStr(existing.subjectId)
            if exId = "0" then exId = RegSafeIdStr(existing.id)
            if exId <> idStr then
                out.Push(existing)
            end if
        end if
        if out.Count() >= 40 then exit for
    end for
    RegWriteJson("historyJson", out)
end sub
