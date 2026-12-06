sub init()
    m.top.functionName = "execute"
end sub

function CheckPeerDownloads(baseUrl as String, originTag as String, sid as Integer, epNum as Integer) as Object
    out = { online: false, match: invalid, records: [] }
    clean = NormalizeBaseUrl(baseUrl)
    if clean = "" then return out
    res = DoHttpRequest(clean + "/api/downloads", "GET", "", invalid, 1800)
    if not res.ok then return out
    parsed = ParseJson(res.text)
    if parsed = invalid or Type(parsed) <> "roArray" then return out
    out.online = true
    out.records = parsed
    for each rec in parsed
        if rec <> invalid and SafeStr(rec.status, "") = "completed" then
            if SafeInt(rec.subjectId, 0) = sid and SafeInt(rec.episodeNumber, 0) = epNum then
                out.match = {
                    sourceName: SafeStr(rec.deviceName, originTag) + " (" + originTag + ")"
                    origin: originTag
                    streamUrl: SafeStr(rec.mediaUrl, "")
                    streamFormat: DetectStreamFormat(SafeStr(rec.mediaUrl, ""))
                    headers: {}
                }
                exit for
            end if
        end if
    end for
    return out
end function

sub CacheKnownPhoneIndex(records as Object)
    items = []
    for each rec in records
        if rec <> invalid and SafeStr(rec.status, "") = "completed" then
            items.Push({
                subjectId: SafeInt(rec.subjectId, 0)
                episodeNumber: SafeInt(rec.episodeNumber, 0)
                animeTitle: SafeStr(rec.animeTitle, "")
                episodeTitle: SafeStr(rec.episodeTitle, "")
            })
        end if
    end for
    RegWriteJson("knownPhoneDownloadsJson", items)
end sub

function IsKnownOnPhoneOffline(sid as Integer, epNum as Integer) as Boolean
    items = RegReadJson("knownPhoneDownloadsJson", [])
    if Type(items) <> "roArray" then return false
    for each it in items
        if it <> invalid and SafeInt(it.subjectId, 0) = sid and SafeInt(it.episodeNumber, 0) = epNum then
            return true
        end if
    end for
    return false
end function

function ResolveMacCms(src as Object, keyword as String, epNum as Integer) as Object
    streams = []
    apiUrl = NormalizeBaseUrl(SafeStr(src.baseUrl, ""))
    if apiUrl = "" then return streams
    sep = "?"
    if Instr(1, apiUrl, "?") > 0 then sep = "&"
    reqUrl = apiUrl + sep + "ac=detail&wd=" + UrlEncodeStr(keyword)
    res = DoHttpRequest(reqUrl, "GET", "", { "Accept": "application/json" }, 6000)
    if not res.ok then return streams
    parsed = ParseJson(res.text)
    if parsed = invalid or parsed.list = invalid or Type(parsed.list) <> "roArray" then return streams
    for each vod in parsed.list
        if vod <> invalid then
            playFrom = SafeStr(vod.vod_play_from, "Line").Split("$$$")
            playUrl = SafeStr(vod.vod_play_url, "").Split("$$$")
            lineIdx = 0
            for each rawLine in playUrl
                lineName = "Line " + (lineIdx + 1).ToStr()
                if lineIdx < playFrom.Count() and playFrom[lineIdx] <> "" then lineName = playFrom[lineIdx]
                eps = rawLine.Split("#")
                pickedUrl = ""
                if epNum > 0 and epNum <= eps.Count() then
                    epPart = eps[epNum - 1].Split("$")
                    if epPart.Count() >= 2 then
                        pickedUrl = epPart[1]
                    else if epPart.Count() = 1 then
                        pickedUrl = epPart[0]
                    end if
                end if
                if pickedUrl <> "" and (Left(LCase(pickedUrl), 4) = "http") then
                    streams.Push({
                        sourceName: SafeStr(src.name, "MacCMS") + " · " + lineName
                        origin: "online"
                        streamUrl: pickedUrl
                        streamFormat: DetectStreamFormat(pickedUrl)
                        headers: {}
                    })
                end if
                lineIdx = lineIdx + 1
            end for
        end if
        if streams.Count() >= 8 then exit for
    end for
    return streams
end function

function ResolveJellyfin(src as Object, keyword as String, epNum as Integer) as Object
    streams = []
    baseUrl = NormalizeBaseUrl(SafeStr(src.baseUrl, ""))
    apiKey = SafeStr(src.apiKey, "")
    if baseUrl = "" or apiKey = "" then return streams
    searchUrl = baseUrl + "/Items?SearchTerm=" + UrlEncodeStr(keyword) + "&IncludeItemTypes=Series&Recursive=true&api_key=" + UrlEncodeStr(apiKey)
    res = DoHttpRequest(searchUrl, "GET", "", { "Accept": "application/json" }, 6000)
    if not res.ok then return streams
    parsed = ParseJson(res.text)
    if parsed = invalid or parsed.Items = invalid or parsed.Items.Count() = 0 then return streams
    seriesId = SafeStr(parsed.Items[0].Id, "")
    if seriesId = "" then return streams
    epUrl = baseUrl + "/Shows/" + seriesId + "/Episodes?api_key=" + UrlEncodeStr(apiKey)
    epRes = DoHttpRequest(epUrl, "GET", "", { "Accept": "application/json" }, 6000)
    if not epRes.ok then return streams
    epParsed = ParseJson(epRes.text)
    if epParsed = invalid or epParsed.Items = invalid then return streams
    for each ep in epParsed.Items
        idx = SafeInt(ep.IndexNumber, 0)
        if idx = epNum then
            itemId = SafeStr(ep.Id, "")
            if itemId <> "" then
                directUrl = baseUrl + "/Videos/" + itemId + "/stream?static=true&api_key=" + UrlEncodeStr(apiKey)
                streams.Push({
                    sourceName: SafeStr(src.name, "Jellyfin")
                    origin: "online"
                    streamUrl: directUrl
                    streamFormat: "mp4"
                    headers: {}
                })
            end if
        end if
    end for
    return streams
end function

function ResolveOneViaCompanion(baseUrl as String, sid as String, rawRef as String) as Dynamic
    clean = NormalizeBaseUrl(baseUrl)
    if clean = "" or sid = "" or rawRef = "" then return invalid
    body = FormatJson({ sourceId: sid, rawRef: rawRef })
    res = DoHttpRequest(clean + "/api/sources/resolve-one", "POST", body, { "Content-Type": "application/json" }, 15000)
    if not res.ok then return invalid
    parsed = ParseJson(res.text)
    if parsed <> invalid and parsed.ok = true and SafeStr(parsed.streamUrl, "") <> "" then
        hdrs = {}
        if Type(parsed.headers) = "roAssociativeArray" then hdrs = parsed.headers
        return {
            sourceName: sid
            origin: "online"
            streamUrl: SafeStr(parsed.streamUrl, "")
            streamFormat: SafeStr(parsed.streamFormat, DetectStreamFormat(SafeStr(parsed.streamUrl, "")))
            headers: hdrs
        }
    end if
    return invalid
end function

function ResolveViaCompanion(baseUrl as String, sid as Integer, keyword as String, origTitle as String, epNum as Integer, prefId as String, prefRef as String) as Object
    streams = []
    clean = NormalizeBaseUrl(baseUrl)
    if clean = "" then return streams
    if prefId <> "" and prefRef <> "" then
        fastHit = ResolveOneViaCompanion(clean, prefId, prefRef)
        if fastHit <> invalid then
            streams.Push(fastHit)
            return streams
        end if
    end if
    body = FormatJson({
        subjectId: sid
        keyword: keyword
        originalTitle: origTitle
        episodeNumber: epNum
        preferredSourceId: prefId
        rawRef: prefRef
    })
    res = DoHttpRequest(clean + "/api/sources/resolve", "POST", body, { "Content-Type": "application/json" }, 20000)
    if not res.ok then return streams
    parsed = ParseJson(res.text)
    if parsed <> invalid and parsed.streams <> invalid and Type(parsed.streams) = "roArray" then
        for each s in parsed.streams
            if s <> invalid and SafeStr(s.streamUrl, "") <> "" then
                hdrs = {}
                if Type(s.headers) = "roAssociativeArray" then hdrs = s.headers
                streams.Push({
                    sourceName: SafeStr(s.sourceName, "Companion")
                    origin: SafeStr(s.origin, "online")
                    streamUrl: SafeStr(s.streamUrl, "")
                    streamFormat: DetectStreamFormat(SafeStr(s.streamUrl, ""))
                    headers: hdrs
                })
            end if
        end for
    end if
    return streams
end function

sub execute()
    sid = m.top.subjectId
    epNum = m.top.episodeNumber
    title = m.top.animeTitle
    origTitle = m.top.originalTitle
    prefId = SafeStr(m.top.preferredSourceId, "")
    prefRef = SafeStr(m.top.preferredRawRef, "")
    pcUrl = NormalizeBaseUrl(m.top.pcUrl)
    phoneUrl = NormalizeBaseUrl(m.top.phoneUrl)

    allStreams = []
    pcDl = CheckPeerDownloads(pcUrl, "pc_download", sid, epNum)
    if pcDl.match <> invalid then
        allStreams.Push(pcDl.match)
    end if

    phoneDl = CheckPeerDownloads(phoneUrl, "phone_download", sid, epNum)
    if phoneDl.online then
        CacheKnownPhoneIndex(phoneDl.records)
        if phoneDl.match <> invalid then
            allStreams.Push(phoneDl.match)
        end if
    end if

    phoneOfflineHit = false
    if not phoneDl.online and pcDl.match = invalid then
        phoneOfflineHit = IsKnownOnPhoneOffline(sid, epNum)
    end if

    ' Direct standalone Roku preferred source resolution (no PC needed)
    isStandalonePref = (Left(prefId, 11) = "standalone_")
    if isStandalonePref and prefRef <> "" then
        sRes = StandaloneResolveEpisode(prefId, prefRef)
        if sRes.ok = true and SafeStr(sRes.streamUrl, "") <> "" then
            allStreams.Push({
                sourceName: SafeStr(sRes.sourceName, StandaloneSourceNameFromId(prefId))
                origin: "online"
                streamUrl: sRes.streamUrl
                streamFormat: SafeStr(sRes.streamFormat, DetectStreamFormat(sRes.streamUrl))
                headers: sRes.headers
            })
        end if
    end if

    ' Direct standalone Roku sources configured in registry
    sources = RegReadJson("sourcesJson", [])
    if Type(sources) = "roArray" then
        for each src in sources
            if src <> invalid and (src.enabled = invalid or src.enabled = true) then
                kind = LCase(SafeStr(src.kind, "maccms_json"))
                if kind = "maccms_json" then
                    found = ResolveMacCms(src, title, epNum)
                    if found.Count() = 0 and origTitle <> "" and origTitle <> title then
                        found = ResolveMacCms(src, origTitle, epNum)
                    end if
                    for each f in found
                        allStreams.Push(f)
                    end for
                else if kind = "jellyfin" then
                    found = ResolveJellyfin(src, title, epNum)
                    for each f in found
                        allStreams.Push(f)
                    end for
                else if kind = "direct_hls" then
                    tmpl = SafeStr(src.baseUrl, "")
                    if tmpl <> "" then
                        resolved = tmpl.Replace("{ep}", epNum.ToStr())
                        allStreams.Push({
                            sourceName: SafeStr(src.name, "Direct HLS")
                            origin: "online"
                            streamUrl: resolved
                            streamFormat: DetectStreamFormat(resolved)
                            headers: {}
                        })
                    end if
                end if
            end if
        end for
    end if

    ' Also ask PC or Phone companion to resolve Kazumi rules / dynamic subscriptions when online
    compPrefId = prefId
    compPrefRef = prefRef
    if isStandalonePref then
        compPrefId = ""
        compPrefRef = ""
    end if
    if pcDl.online and pcUrl <> "" then
        compStreams = ResolveViaCompanion(pcUrl, sid, title, origTitle, epNum, compPrefId, compPrefRef)
        for each cs in compStreams
            allStreams.Push(cs)
        end for
    else if phoneDl.online and phoneUrl <> "" then
        compStreams = ResolveViaCompanion(phoneUrl, sid, title, origTitle, epNum, compPrefId, compPrefRef)
        for each cs in compStreams
            allStreams.Push(cs)
        end for
    end if

    ' Fallback to built-in standalone Roku sources whenever PC is offline or returned 0 streams
    if allStreams.Count() = 0 then
        standaloneStreams = StandaloneResolveForAnime(title, origTitle, epNum)
        for each ss in standaloneStreams
            allStreams.Push(ss)
        end for
    end if

    m.top.result = {
        streams: allStreams
        phoneHasOfflineDownload: phoneOfflineHit
        pcOnline: pcDl.online
        phoneOnline: phoneDl.online
    }
end sub
