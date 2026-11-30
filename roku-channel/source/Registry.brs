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

sub AddWatchlistItem(item as Object)
    list = RegReadJson("watchlistJson", [])
    if Type(list) <> "roArray" then list = []
    out = []
    itemIdStr = item.id.ToStr()
    out.Push(item)
    for each existing in list
        if existing <> invalid and existing.id <> invalid and existing.id.ToStr() <> itemIdStr then
            out.Push(existing)
        end if
    end for
    RegWriteJson("watchlistJson", out)
end sub

sub RemoveWatchlistItem(subjectId as Dynamic)
    list = RegReadJson("watchlistJson", [])
    if Type(list) <> "roArray" then return
    idStr = subjectId.ToStr()
    out = []
    for each existing in list
        if existing <> invalid and existing.id <> invalid and existing.id.ToStr() <> idStr then
            out.Push(existing)
        end if
    end for
    RegWriteJson("watchlistJson", out)
end sub

function IsInWatchlist(subjectId as Dynamic) as Boolean
    list = RegReadJson("watchlistJson", [])
    if Type(list) <> "roArray" then return false
    idStr = subjectId.ToStr()
    for each existing in list
        if existing <> invalid and existing.id <> invalid and existing.id.ToStr() = idStr then
            return true
        end if
    end for
    return false
end function

sub SaveHistoryItem(entry as Object)
    list = RegReadJson("historyJson", [])
    if Type(list) <> "roArray" then list = []
    idStr = entry.subjectId.ToStr()
    out = [entry]
    for each existing in list
        if existing <> invalid and existing.subjectId <> invalid and existing.subjectId.ToStr() <> idStr then
            out.Push(existing)
        end if
        if out.Count() >= 40 then exit for
    end for
    RegWriteJson("historyJson", out)
end sub
