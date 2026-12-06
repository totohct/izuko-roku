' Standalone Roku anime sources (no PC / companion required).
' Safe ONLY on Task threads (uses DoHttpRequest / roUrlTransfer).
' Verified live endpoints:
'   1. girigiri愛動漫 (m3u8.girigirilove.com Vod JSON API -> direct MP4/M3U8)
'   2. 稀饭动漫 Next (api.xifanacg.com RPC JSON API -> issue-web-playback MP4/M3U8)
'   3. 樱花动漫 (www.yinghuazz.com HTML + player_aaaa -> M3U8)
'   4. 七色番 (www.7sefun.top HTML + player_aaaa Base64+URLDecode -> MP4)
'   5. ANi 直链 (share.dmhy.org RSS -> resources.ani.rip direct 1080P MP4)

function StandaloneUserAgent() as String
    return "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
end function

function StandaloneXifanHeaders() as Object
    key = "sb_publishable_OBIVAWACIX6lPXrO98_z24_HcsmalkA"
    return {
        "User-Agent": StandaloneUserAgent()
        "apikey": key
        "Authorization": "Bearer " + key
        "Origin": "https://next.xifanacg.com"
        "Content-Type": "application/json"
        "Accept": "application/json"
    }
end function

function StandaloneCleanKeyword(kw as String) as String
    out = kw.Trim()
    if out = "" then return ""
    re = CreateObject("roRegex", "[！!？?：:·~～「」『』\[\]()（）]+", "g")
    out = re.ReplaceAll(out, " ")
    reSp = CreateObject("roRegex", "\s+", "g")
    out = reSp.ReplaceAll(out, " ").Trim()
    return out
end function

function StandaloneStripHtml(raw as String) as String
    if raw = "" then return ""
    re = CreateObject("roRegex", "<[^>]+>", "g")
    txt = re.ReplaceAll(raw, "")
    txt = txt.Replace("&nbsp;", " ").Replace("&amp;", "&").Replace("&lt;", "<").Replace("&gt;", ">").Replace("&quot;", """")
    reSp = CreateObject("roRegex", "\s+", "g")
    return reSp.ReplaceAll(txt, " ").Trim()
end function

function StandaloneAbsUrl(baseOrigin as String, rawUrl as String) as String
    trimmed = rawUrl.Trim()
    if trimmed = "" then return ""
    lower = LCase(trimmed)
    if Left(lower, 7) = "http://" or Left(lower, 8) = "https://" then return trimmed
    if Left(trimmed, 2) = "//" then return "https:" + trimmed
    cleanBase = NormalizeBaseUrl(baseOrigin)
    if Left(trimmed, 1) = "/" then return cleanBase + trimmed
    return cleanBase + "/" + trimmed
end function

function StandaloneEncodeNonAsciiUrl(rawUrl as String) as String
    if rawUrl = "" then return ""
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(rawUrl)
    hexChars = "0123456789ABCDEF"
    out = ""
    cnt = ba.Count()
    for idx = 0 to cnt - 1
        byteVal = ba[idx]
        if byteVal >= 33 and byteVal <= 126 then
            out = out + Chr(byteVal)
        else
            out = out + "%" + Mid(hexChars, Int(byteVal / 16) + 1, 1) + Mid(hexChars, (byteVal mod 16) + 1, 1)
        end if
    end for
    return out
end function

function StandaloneIsDirectMediaUrl(rawUrl as String) as Boolean
    lower = LCase(rawUrl)
    if Left(lower, 7) <> "http://" and Left(lower, 8) <> "https://" then return false
    if Instr(1, lower, ".mp4") > 0 then return true
    if Instr(1, lower, ".m3u8") > 0 then return true
    if Instr(1, lower, ".mpd") > 0 then return true
    if Instr(1, lower, "d=mp4") > 0 then return true
    return false
end function

function StandaloneProbeMediaPlayable(mediaUrl as String, hdrs = invalid as Dynamic) as Boolean
    if mediaUrl = "" then return false
    safeUrl = StandaloneEncodeNonAsciiUrl(mediaUrl)
    reqHdrs = { "User-Agent": StandaloneUserAgent() }
    if hdrs <> invalid and Type(hdrs) = "roAssociativeArray" then
        for each hk in hdrs
            reqHdrs[hk] = SafeStr(hdrs[hk], "")
        end for
    end if
    if Instr(1, LCase(safeUrl), ".m3u8") = 0 then
        reqHdrs["Range"] = "bytes=0-1023"
    end if
    res = DoHttpRequest(safeUrl, "GET", "", reqHdrs, 4000)
    if not res.ok and res.status <> 206 then return false
    lower = LCase(res.text)
    if Instr(1, lower, "<html") > 0 or Instr(1, lower, "<!doctype") > 0 then return false
    if Instr(1, LCase(safeUrl), ".m3u8") > 0 then
        return Instr(1, res.text, "#EXTM3U") > 0
    end if
    return true
end function

function StandaloneExtractEpisodeNumber(label as String, fallbackNum as Integer) as Integer
    if label <> "" then
        re = CreateObject("roRegex", "(\d+)", "")
        mArr = re.Match(label)
        if mArr.Count() >= 2 then
            num = SafeInt(mArr[1], 0)
            if num > 0 then return num
        end if
    end if
    return fallbackNum
end function

function StandaloneFindEpisodeRef(episodes as Object, epNum as Integer) as String
    if Type(episodes) <> "roArray" or episodes.Count() = 0 then return ""
    for each ep in episodes
        if ep <> invalid and SafeInt(ep.episodeNumber, 0) = epNum then
            return SafeStr(ep.rawRef, "")
        end if
    end for
    if epNum >= 1 and epNum <= episodes.Count() then
        return SafeStr(episodes[epNum - 1].rawRef, "")
    end if
    return ""
end function

function StandaloneMakeSourceMatch(srcId as String, srcName as String, titleStr as String, roadStr as String, epRefs as Object) as Object
    return {
        sourceId: srcId
        sourceName: srcName
        sourceKind: "standalone"
        title: titleStr
        animeTitle: titleStr
        roadName: roadStr
        epCount: epRefs.Count()
        episodes: epRefs
    }
end function

function StandaloneSourceNameFromId(srcId as String) as String
    if srcId = "standalone_girigiri" then return "girigiri愛動漫"
    if srcId = "standalone_xifan" then return "稀饭动漫 Next"
    if srcId = "standalone_yinghuazz" then return "樱花动漫"
    if srcId = "standalone_7sefun" then return "七色番"
    if srcId = "standalone_ani" then return "ANi (1080P)"
    return "Online"
end function

' =============================================================================
' Source 1: girigiri愛動漫 (m3u8.girigirilove.com JSON API)
' =============================================================================

function StandaloneSearchGirigiri(keyword as String) as Object
    matches = []
    if keyword = "" then return matches
    hdrs = { "User-Agent": StandaloneUserAgent(), "Accept": "application/json" }
    listUrl = "https://m3u8.girigirilove.com/api.php/Vod/get_list?vod_name=" + UrlEncodeStr(keyword) + "&limit=4&offset=0"
    res = DoHttpRequest(listUrl, "GET", "", hdrs, 5500)
    parsed = invalid
    if res.ok then parsed = ParseJson(res.text)

    rows = invalid
    if parsed <> invalid and parsed.info <> invalid and Type(parsed.info.rows) = "roArray" then
        rows = parsed.info.rows
    end if
    if (rows = invalid or rows.Count() = 0) then
        cleanKw = StandaloneCleanKeyword(keyword)
        if cleanKw <> "" and cleanKw <> keyword then
            res2 = DoHttpRequest("https://m3u8.girigirilove.com/api.php/Vod/get_list?vod_name=" + UrlEncodeStr(cleanKw) + "&limit=4&offset=0", "GET", "", hdrs, 5500)
            if res2.ok then
                parsed2 = ParseJson(res2.text)
                if parsed2 <> invalid and parsed2.info <> invalid and Type(parsed2.info.rows) = "roArray" then
                    rows = parsed2.info.rows
                end if
            end if
        end if
    end if
    if rows = invalid or Type(rows) <> "roArray" then return matches

    limitCnt = 2
    if rows.Count() < limitCnt then limitCnt = rows.Count()
    for idx = 0 to limitCnt - 1
        row = rows[idx]
        if row <> invalid then
            vid = SafeInt(row.vod_id, 0)
            if vid > 0 then
                dUrl = "https://m3u8.girigirilove.com/api.php/Vod/get_detail?vod_id=" + vid.ToStr()
                dRes = DoHttpRequest(dUrl, "GET", "", hdrs, 5500)
                if dRes.ok then
                    dJson = ParseJson(dRes.text)
                    info = invalid
                    if dJson <> invalid then
                        if dJson.info <> invalid then
                            info = dJson.info
                        else if Type(dJson.list) = "roArray" and dJson.list.Count() > 0 then
                            info = dJson.list[0]
                        end if
                    end if
                    if info <> invalid then
                        animeName = SafeStr(info.vod_name, SafeStr(row.vod_name, keyword))
                        playFrom = SafeStr(info.vod_play_from, "Line").Split("$$$")
                        playUrls = SafeStr(info.vod_play_url, "").Split("$$$")
                        for lineIdx = 0 to playUrls.Count() - 1
                            rawLine = playUrls[lineIdx].Trim()
                            if rawLine <> "" then
                                rName = "Line " + (lineIdx + 1).ToStr()
                                if lineIdx < playFrom.Count() and playFrom[lineIdx].Trim() <> "" then
                                    rName = playFrom[lineIdx].Trim()
                                end if
                                if LCase(rName) = "chs" then rName = "简中"
                                if LCase(rName) = "cht" then rName = "繁中"
                                epRefs = []
                                rawEps = rawLine.Split("#")
                                for epIdx = 0 to rawEps.Count() - 1
                                    epItem = rawEps[epIdx].Trim()
                                    if epItem <> "" then
                                        dollarPos = Instr(1, epItem, "$")
                                        epLabel = ""
                                        epMedia = epItem
                                        if dollarPos > 0 then
                                            epLabel = Left(epItem, dollarPos - 1).Trim()
                                            epMedia = Mid(epItem, dollarPos + 1).Trim()
                                        end if
                                        lowerM = LCase(epMedia)
                                        if Left(lowerM, 7) = "http://" or Left(lowerM, 8) = "https://" then
                                            epNum = StandaloneExtractEpisodeNumber(epLabel, epIdx + 1)
                                            epRefs.Push({
                                                episodeNumber: epNum
                                                rawRef: StandaloneEncodeNonAsciiUrl(epMedia)
                                            })
                                        end if
                                    end if
                                end for
                                if epRefs.Count() > 0 then
                                    matches.Push(StandaloneMakeSourceMatch("standalone_girigiri", "girigiri愛動漫", animeName, rName, epRefs))
                                end if
                            end if
                        end for
                    end if
                end if
            end if
        end if
    end for
    return matches
end function

' =============================================================================
' Source 2: 稀饭动漫 Next (api.xifanacg.com JSON RPC)
' =============================================================================

function StandaloneSearchXifan(keyword as String) as Object
    matches = []
    if keyword = "" then return matches
    hdrs = StandaloneXifanHeaders()
    body = FormatJson({
        search_term: keyword
        page_number: 1
        items_per_page: 5
        sort_by: "bangumi_score"
        sort_order: "desc"
        filter_only_published: true
    })
    res = DoHttpRequest("https://api.xifanacg.com/rest/v1/rpc/search_animes", "POST", body, hdrs, 5500)
    arr = invalid
    if res.ok then arr = ParseJson(res.text)
    if (Type(arr) <> "roArray" or arr.Count() = 0) then
        cleanKw = StandaloneCleanKeyword(keyword)
        if cleanKw <> "" and cleanKw <> keyword then
            body2 = FormatJson({
                search_term: cleanKw
                page_number: 1
                items_per_page: 5
                sort_by: "bangumi_score"
                sort_order: "desc"
                filter_only_published: true
            })
            res2 = DoHttpRequest("https://api.xifanacg.com/rest/v1/rpc/search_animes", "POST", body2, hdrs, 5500)
            if res2.ok then arr = ParseJson(res2.text)
        end if
    end if
    if Type(arr) <> "roArray" or arr.Count() = 0 then return matches

    limitCnt = 2
    if arr.Count() < limitCnt then limitCnt = arr.Count()
    for idx = 0 to limitCnt - 1
        item = arr[idx]
        if item <> invalid then
            aid = SafeInt(item.id, 0)
            animeName = SafeStr(item.title, keyword)
            if aid > 0 then
                dBody = FormatJson({ p_id: aid })
                dRes = DoHttpRequest("https://api.xifanacg.com/rest/v1/rpc/get_anime_detail", "POST", dBody, hdrs, 5500)
                if dRes.ok then
                    det = ParseJson(dRes.text)
                    if det <> invalid then
                        foundGrouped = false
                        if Type(det.sources) = "roArray" and det.sources.Count() > 0 then
                            for each grp in det.sources
                                if grp <> invalid and Type(grp.episodes) = "roArray" and grp.episodes.Count() > 0 then
                                    rName = SafeStr(grp.name, "主线")
                                    epRefs = []
                                    epIdx = 0
                                    for each ep in grp.episodes
                                        epIdx = epIdx + 1
                                        if ep <> invalid then
                                            eid = SafeStr(ep.id, "")
                                            if eid <> "" then
                                                epNum = SafeInt(ep.episode_number, epIdx)
                                                if epNum <= 0 then epNum = epIdx
                                                epRefs.Push({
                                                    episodeNumber: epNum
                                                    rawRef: "xifan://" + eid + "|" + rName
                                                })
                                            end if
                                        end if
                                    end for
                                    if epRefs.Count() > 0 then
                                        foundGrouped = true
                                        matches.Push(StandaloneMakeSourceMatch("standalone_xifan", "稀饭动漫 Next", animeName, rName, epRefs))
                                    end if
                                end if
                            end for
                        end if
                        if (not foundGrouped) and Type(det.episodes) = "roArray" and det.episodes.Count() > 0 then
                            epRefs = []
                            epIdx = 0
                            for each ep in det.episodes
                                epIdx = epIdx + 1
                                if ep <> invalid then
                                    eid = SafeStr(ep.id, "")
                                    if eid <> "" then
                                        epNum = SafeInt(ep.episode_number, epIdx)
                                        if epNum <= 0 then epNum = epIdx
                                        epRefs.Push({
                                            episodeNumber: epNum
                                            rawRef: "xifan://" + eid + "|Default"
                                        })
                                    end if
                                end if
                            end for
                            if epRefs.Count() > 0 then
                                matches.Push(StandaloneMakeSourceMatch("standalone_xifan", "稀饭动漫 Next", animeName, "主线", epRefs))
                            end if
                        end if
                    end if
                end if
            end if
        end if
    end for
    return matches
end function

function StandaloneResolveXifan(rawRef as String) as Object
    out = { ok: false, streamUrl: "", streamFormat: "", sourceName: "稀饭动漫 Next", headers: {} }
    rest = rawRef
    if Left(rest, 8) = "xifan://" then rest = Mid(rest, 9)
    pipePos = Instr(1, rest, "|")
    epIdStr = rest
    chName = ""
    if pipePos > 0 then
        epIdStr = Left(rest, pipePos - 1)
        chName = Mid(rest, pipePos + 1)
    end if
    epIdNum = SafeInt(epIdStr, 0)
    if epIdNum <= 0 then return out

    hdrs = StandaloneXifanHeaders()
    body = FormatJson({ action: "fallback", episode_id: epIdNum })
    res = DoHttpRequest("https://api.xifanacg.com/functions/v1/issue-web-playback", "POST", body, hdrs, 6000)
    if not res.ok then return out
    pv = ParseJson(res.text)
    if pv = invalid or Type(pv.candidates) <> "roArray" or pv.candidates.Count() = 0 then return out

    ordered = []
    for each cand in pv.candidates
        if cand <> invalid then
            cUrl = SafeStr(cand.url, "").Trim()
            cSrc = SafeStr(cand.source_name, "稀饭动漫 Next")
            if cUrl <> "" and (Left(LCase(cUrl), 4) = "http") then
                if chName <> "" and (LCase(cSrc) = LCase(chName) or Instr(1, cSrc, chName) > 0) then
                    ordered.Push({ url: StandaloneEncodeNonAsciiUrl(cUrl), name: cSrc })
                end if
            end if
        end if
    end for
    for each cand in pv.candidates
        if cand <> invalid then
            cUrl = SafeStr(cand.url, "").Trim()
            cSrc = SafeStr(cand.source_name, "稀饭动漫 Next")
            if cUrl <> "" and (Left(LCase(cUrl), 4) = "http") then
                encUrl = StandaloneEncodeNonAsciiUrl(cUrl)
                already = false
                for each ex in ordered
                    if ex.url = encUrl then
                        already = true
                        exit for
                    end if
                end for
                if not already then ordered.Push({ url: encUrl, name: cSrc })
            end if
        end if
    end for

    for each candItem in ordered
        if StandaloneProbeMediaPlayable(candItem.url) then
            return {
                ok: true
                streamUrl: candItem.url
                streamFormat: DetectStreamFormat(candItem.url)
                sourceName: "稀饭动漫 Next · " + candItem.name
                headers: {}
            }
        end if
    end for
    if ordered.Count() > 0 then
        return {
            ok: true
            streamUrl: ordered[0].url
            streamFormat: DetectStreamFormat(ordered[0].url)
            sourceName: "稀饭动漫 Next · " + ordered[0].name
            headers: {}
        }
    end if
    return out
end function

' =============================================================================
' Source 3: 樱花动漫 (www.yinghuazz.com HTML + player_aaaa)
' =============================================================================

function StandaloneSearchYinghuazz(keyword as String) as Object
    matches = []
    kw = StandaloneCleanKeyword(keyword)
    if kw = "" then return matches
    baseOrigin = "https://www.yinghuazz.com"
    hdrs = { "User-Agent": StandaloneUserAgent(), "Referer": baseOrigin + "/" }
    searchUrl = baseOrigin + "/index.php/vod/search.html?wd=" + UrlEncodeStr(kw)
    res = DoHttpRequest(searchUrl, "GET", "", hdrs, 5500)
    if not res.ok or res.text = "" then return matches

    reHit = CreateObject("roRegex", "class=""title""[^>]*>\s*<a[^>]+href=""(/index\.php/vod/detail/id/\d+\.html)""[^>]*>([\s\S]*?)</a>", "i")
    allHits = reHit.MatchAll(res.text)
    if allHits.Count() = 0 then return matches

    reRoadTitle = CreateObject("roRegex", "<h3[^>]*class=""title""[^>]*>([\s\S]*?)</h3>", "i")
    reLink = CreateObject("roRegex", "<a[^>]+href=""(/index\.php/vod/play/[^""]+)""[^>]*>([\s\S]*?)</a>", "i")

    seenHref = {}
    hitLimit = 2
    parsedCount = 0
    for each hit in allHits
        if parsedCount >= hitLimit then exit for
        if hit.Count() >= 3 then
            dHref = hit[1]
            if not seenHref.DoesExist(dHref) then
                seenHref[dHref] = true
                parsedCount = parsedCount + 1
                animeName = StandaloneStripHtml(hit[2])
                if animeName = "" then animeName = kw
                dRes = DoHttpRequest(baseOrigin + dHref, "GET", "", hdrs, 5500)
                if dRes.ok and dRes.text <> "" then
                    dHtml = dRes.text
                    roadNames = []
                    for each rm in reRoadTitle.MatchAll(dHtml)
                        if rm.Count() >= 2 then
                            rn = StandaloneStripHtml(rm[1])
                            if rn <> "" and rn <> "剧情简介" and rn <> "猜你喜欢" and Instr(1, rn, "榜单") = 0 then
                                roadNames.Push(rn)
                            end if
                        end if
                    end for

                    ' Slice each <ul class="stui-content__playlist...">...</ul> safely using Instr
                    scanPos = 1
                    blockIdx = 0
                    while blockIdx < 4
                        ulStart = Instr(scanPos, dHtml, "stui-content__playlist")
                        if ulStart = 0 then exit while
                        tagEnd = Instr(ulStart, dHtml, ">")
                        ulClose = Instr(ulStart, dHtml, "</ul>")
                        if tagEnd = 0 or ulClose = 0 or ulClose <= tagEnd then exit while
                        ulInner = Mid(dHtml, tagEnd + 1, ulClose - tagEnd - 1)
                        scanPos = ulClose + 5

                        epRefs = []
                        epIdx = 0
                        for each lm in reLink.MatchAll(ulInner)
                            if lm.Count() >= 3 then
                                epHref = lm[1].Trim()
                                epLbl = StandaloneStripHtml(lm[2])
                                if epHref <> "" and epLbl <> "" and Instr(1, epLbl, "立即播放") = 0 then
                                    epIdx = epIdx + 1
                                    epNum = StandaloneExtractEpisodeNumber(epLbl, epIdx)
                                    epRefs.Push({
                                        episodeNumber: epNum
                                        rawRef: baseOrigin + epHref
                                    })
                                end if
                            end if
                        end for

                        if epRefs.Count() > 0 then
                            rName = "线路 " + (blockIdx + 1).ToStr()
                            if blockIdx < roadNames.Count() then rName = roadNames[blockIdx]
                            matches.Push(StandaloneMakeSourceMatch("standalone_yinghuazz", "樱花动漫", animeName, rName, epRefs))
                        end if
                        blockIdx = blockIdx + 1
                    end while
                end if
            end if
        end if
    end for
    return matches
end function

' =============================================================================
' Source 4: 七色番 (www.7sefun.top HTML + player_aaaa)
' =============================================================================

function StandaloneSearch7sefun(keyword as String) as Object
    matches = []
    kw = StandaloneCleanKeyword(keyword)
    if kw = "" then return matches
    baseOrigin = "https://www.7sefun.top"
    hdrs = { "User-Agent": StandaloneUserAgent(), "Referer": baseOrigin + "/" }
    searchUrl = baseOrigin + "/vodsearch/-------------.html?wd=" + UrlEncodeStr(kw)
    res = DoHttpRequest(searchUrl, "GET", "", hdrs, 6000)
    if not res.ok or res.text = "" then return matches

    reHref = CreateObject("roRegex", "<a[^>]+class=""video-wrapper""[^>]+href=""(/voddetail/\d+\.html)""", "i")
    reName = CreateObject("roRegex", "class=""video-by""[^>]*>([\s\S]*?)<", "i")
    hrefHits = reHref.MatchAll(res.text)
    nameHits = reName.MatchAll(res.text)
    if hrefHits.Count() = 0 then return matches

    reCh = CreateObject("roRegex", "class=""chat-stream-bfq[^""]*""[^>]*>([\s\S]*?)</li>", "i")
    rePlay = CreateObject("roRegex", "href=""(/vodplay/\d+-(\d+)-(\d+)\.html)""[^>]*>([\s\S]*?)</a>", "i")

    limitCnt = 2
    if hrefHits.Count() < limitCnt then limitCnt = hrefHits.Count()
    for idx = 0 to limitCnt - 1
        dHref = hrefHits[idx][1]
        animeName = kw
        if idx < nameHits.Count() and nameHits[idx].Count() >= 2 then
            nm = StandaloneStripHtml(nameHits[idx][1])
            if nm <> "" then animeName = nm
        end if

        dRes = DoHttpRequest(baseOrigin + dHref, "GET", "", hdrs, 6000)
        if dRes.ok and dRes.text <> "" then
            dHtml = dRes.text
            chNames = []
            for each cm in reCh.MatchAll(dHtml)
                if cm.Count() >= 2 then
                    cn = StandaloneStripHtml(cm[1])
                    if cn <> "" then
                        ' Deduplicate repeated inner span text like "七色A线 七色A线"
                        halfLen = Int(Len(cn) / 2)
                        if halfLen > 1 and Left(cn, halfLen) = Right(cn, halfLen) then
                            cn = Left(cn, halfLen)
                        end if
                        chNames.Push(cn)
                    end if
                end if
            end for

            sidMap = {}
            sidOrder = []
            for each pm in rePlay.MatchAll(dHtml)
                if pm.Count() >= 5 then
                    pHref = pm[1]
                    sidKey = pm[2]
                    nidVal = SafeInt(pm[3], 1)
                    epLbl = StandaloneStripHtml(pm[4])
                    if not sidMap.DoesExist(sidKey) then
                        sidMap[sidKey] = []
                        sidOrder.Push(sidKey)
                    end if
                    epNum = StandaloneExtractEpisodeNumber(epLbl, nidVal)
                    sidMap[sidKey].Push({
                        episodeNumber: epNum
                        rawRef: baseOrigin + pHref
                    })
                end if
            end for

            for sIdx = 0 to sidOrder.Count() - 1
                sKey = sidOrder[sIdx]
                epRefs = sidMap[sKey]
                if epRefs.Count() > 0 then
                    rName = "七色Line " + sKey
                    if sIdx < chNames.Count() then rName = chNames[sIdx]
                    matches.Push(StandaloneMakeSourceMatch("standalone_7sefun", "七色番", animeName, rName, epRefs))
                end if
            end for
        end if
    end for
    return matches
end function

' =============================================================================
' Source 5: ANi 直链 (share.dmhy.org RSS -> resources.ani.rip direct 1080P MP4)
' =============================================================================

function StandaloneAniSeasonFolder(pubDateStr as String) as Object
    monthMap = {
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
        "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12
    }
    daysInMonth = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    re = CreateObject("roRegex", "(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})", "")
    mArr = re.Match(pubDateStr)
    if mArr.Count() >= 4 then
        dayVal = SafeInt(mArr[1], 1)
        monKey = LCase(mArr[2])
        yrVal = SafeInt(mArr[3], 2026)
        monVal = 10
        if monthMap.DoesExist(monKey) then monVal = monthMap[monKey]

        ' ANi rounds up +14 days into Jan/Apr/Jul/Oct season folder
        dayVal = dayVal + 14
        maxD = daysInMonth[monVal - 1]
        if monVal = 2 and ((yrVal mod 4 = 0 and yrVal mod 100 <> 0) or (yrVal mod 400 = 0)) then maxD = 29
        if dayVal > maxD then
            monVal = monVal + 1
            if monVal > 12 then
                monVal = 1
                yrVal = yrVal + 1
            end if
        end if
        sMonth = "10"
        if monVal <= 3 then
            sMonth = "01"
        else if monVal <= 6 then
            sMonth = "04"
        else if monVal <= 9 then
            sMonth = "07"
        end if
        return { year: yrVal, month: sMonth, rawYear: SafeInt(mArr[3], 2026) }
    end if

    dt = CreateObject("roDateTime")
    yrNow = dt.GetYear()
    monNow = dt.GetMonth()
    sNow = "10"
    if monNow <= 3 then
        sNow = "01"
    else if monNow <= 6 then
        sNow = "04"
    else if monNow <= 9 then
        sNow = "07"
    end if
    return { year: yrNow, month: sNow, rawYear: yrNow }
end function

function StandaloneMatchesAniKeyword(titleText as String, keyword as String) as Boolean
    kw = LCase(keyword.Trim())
    if kw = "" then return true
    titleLower = LCase(titleText)
    if Instr(1, titleLower, kw) > 0 then return true
    cleanKw = LCase(StandaloneCleanKeyword(keyword))
    if cleanKw <> "" and Instr(1, titleLower, cleanKw) > 0 then return true
    tokens = cleanKw.Split(" ")
    for each tok in tokens
        if Len(tok) >= 2 and Instr(1, titleLower, tok) > 0 then return true
    end for
    return false
end function

function StandaloneSearchAni(keyword as String) as Object
    matches = []
    kw = StandaloneCleanKeyword(keyword)
    if kw = "" then return matches
    hdrs = { "User-Agent": StandaloneUserAgent() }
    rssUrl = "https://share.dmhy.org/topics/rss/rss.xml?keyword=" + UrlEncodeStr("ANi " + kw)
    res = DoHttpRequest(rssUrl, "GET", "", hdrs, 5000)
    if not res.ok or res.text = "" then return matches

    dtNow = CreateObject("roDateTime")
    currYear = dtNow.GetYear()

    reItem = CreateObject("roRegex", "<item>[\s\S]*?<title>([\s\S]*?)</title>[\s\S]*?<pubDate>([\s\S]*?)</pubDate>[\s\S]*?</item>", "i")
    reTitle = CreateObject("roRegex", "^\[ANi\]\s+(?:.+?\s[/-]\s\s)?((.+?)\s-\s(\d+(?:\.\d+)?)[^\[]*\[.+\])\s*\[MP4\]$", "")

    groups = {}
    groupOrder = []
    for each itemM in reItem.MatchAll(res.text)
        if itemM.Count() >= 3 then
            rawTitle = itemM[1].Replace("<![CDATA[", "").Replace("]]>", "").Trim()
            pubDate = itemM[2].Trim()
            tMatch = reTitle.Match(rawTitle)
            if tMatch.Count() >= 4 then
                filePart = tMatch[1]
                seriesName = tMatch[2].Trim()
                epNum = SafeInt(tMatch[3], 1)
                if StandaloneMatchesAniKeyword(seriesName, kw) or StandaloneMatchesAniKeyword(rawTitle, kw) then
                    folder = StandaloneAniSeasonFolder(pubDate)
                    ' ANi purges files older than ~1 year from resources.ani.rip
                    if currYear - folder.rawYear <= 1 then
                        mp4Url = "https://resources.ani.rip/" + folder.year.ToStr() + "-" + folder.month + "/%5BANi%5D%20" + UrlEncodeStr(filePart) + "?d=mp4"
                        if not groups.DoesExist(seriesName) then
                            groups[seriesName] = []
                            groupOrder.Push(seriesName)
                        end if
                        groups[seriesName].Push({
                            episodeNumber: epNum
                            rawRef: mp4Url
                        })
                    end if
                end if
            end if
        end if
    end for

    for each seriesName in groupOrder
        eps = groups[seriesName]
        if eps.Count() > 0 then
            eps.SortBy("episodeNumber")
            dedup = []
            seenEp = {}
            for each ep in eps
                epKey = ep.episodeNumber.ToStr()
                if not seenEp.DoesExist(epKey) then
                    seenEp[epKey] = true
                    dedup.Push(ep)
                end if
            end for
            matches.Push(StandaloneMakeSourceMatch("standalone_ani", "ANi (1080P)", seriesName, "1080P MP4", dedup))
        end if
    end for
    return matches
end function

' =============================================================================
' HTML player_aaaa & Media URL Extractor
' =============================================================================

function StandaloneExtractPlayerAaaaUrl(html as String) as String
    if html = "" then return ""
    re = CreateObject("roRegex", "player_aaaa\s*=\s*(\{[\s\S]*?\})\s*[;<]", "")
    mArr = re.Match(html)
    if mArr.Count() < 2 then return ""
    jsonObj = ParseJson(mArr[1])
    if jsonObj = invalid then return ""
    rawUrl = SafeStr(jsonObj.url, "").Trim()
    if rawUrl = "" then return ""

    enc = SafeInt(jsonObj.encrypt, 0)
    decoded = rawUrl
    if enc = 1 then
        decoded = UrlDecodeStr(rawUrl)
    else if enc = 2 then
        ba = CreateObject("roByteArray")
        ba.FromBase64String(rawUrl)
        b64Str = ba.ToAsciiString()
        if b64Str <> "" then
            decoded = UrlDecodeStr(b64Str)
        end if
    end if
    decoded = decoded.Replace("\/", "/").Trim()
    lower = LCase(decoded)
    if Left(lower, 7) = "http://" or Left(lower, 8) = "https://" then
        return StandaloneEncodeNonAsciiUrl(decoded)
    end if
    return ""
end function

function StandaloneSniffMediaUrl(htmlOrJson as String) as String
    if htmlOrJson = "" then return ""
    fromPlayer = StandaloneExtractPlayerAaaaUrl(htmlOrJson)
    if fromPlayer <> "" and StandaloneIsDirectMediaUrl(fromPlayer) then
        return fromPlayer
    end if
    normalized = htmlOrJson.Replace("\/", "/")
    re = CreateObject("roRegex", "https?://[^\s""'<>\\]+\.(?:m3u8|mp4|mpd)(?:\?[^\s""'<>\\]*)?", "i")
    mArr = re.Match(normalized)
    if mArr.Count() >= 1 then
        return StandaloneEncodeNonAsciiUrl(mArr[0])
    end if
    return ""
end function

' =============================================================================
' Public API Required by CompanionTask & SourceResolverTask
' =============================================================================

function StandaloneSearchSources(keyword as String, origTitle as String) as Object
    allMatches = []
    kw = keyword.Trim()
    if kw = "" then kw = origTitle.Trim()
    if kw = "" then return allMatches

    ' 1. Girigiri JSON API (fast, direct MP4/M3U8)
    for each item in StandaloneSearchGirigiri(kw)
        allMatches.Push(item)
    end for

    ' 2. Xifan Next JSON RPC (fast, direct MP4/M3U8)
    for each item in StandaloneSearchXifan(kw)
        allMatches.Push(item)
    end for

    ' 3. Yinghuazz HTML + player_aaaa (direct M3U8)
    for each item in StandaloneSearchYinghuazz(kw)
        allMatches.Push(item)
    end for

    ' 4. 7sefun HTML + player_aaaa (direct MP4)
    for each item in StandaloneSearch7sefun(kw)
        allMatches.Push(item)
    end for

    ' 5. ANi RSS (recent 1080P MP4s)
    for each item in StandaloneSearchAni(kw)
        allMatches.Push(item)
    end for

    return allMatches
end function

function StandaloneResolveEpisode(sourceId as String, rawRef as String) as Object
    srcName = StandaloneSourceNameFromId(sourceId)
    failOut = { ok: false, streamUrl: "", streamFormat: "", sourceName: srcName, headers: {} }
    ref = rawRef.Trim()
    if ref = "" then return failOut

    if sourceId = "standalone_xifan" or Left(ref, 8) = "xifan://" then
        return StandaloneResolveXifan(ref)
    end if

    if StandaloneIsDirectMediaUrl(ref) then
        safeUrl = StandaloneEncodeNonAsciiUrl(ref)
        if sourceId = "standalone_ani" and not StandaloneProbeMediaPlayable(safeUrl) then
            return failOut
        end if
        return {
            ok: true
            streamUrl: safeUrl
            streamFormat: DetectStreamFormat(safeUrl)
            sourceName: srcName
            headers: {}
        }
    end if

    if Left(LCase(ref), 4) = "http" then
        hdrs = {
            "User-Agent": StandaloneUserAgent()
            "Referer": ref
        }
        res = DoHttpRequest(ref, "GET", "", hdrs, 6000)
        if not res.ok or res.text = "" then return failOut

        sniffed = StandaloneSniffMediaUrl(res.text)
        if sniffed <> "" then
            return {
                ok: true
                streamUrl: sniffed
                streamFormat: DetectStreamFormat(sniffed)
                sourceName: srcName
                headers: {}
            }
        end if

        embedUrl = StandaloneExtractPlayerAaaaUrl(res.text)
        if embedUrl <> "" and embedUrl <> ref then
            res2 = DoHttpRequest(embedUrl, "GET", "", { "User-Agent": StandaloneUserAgent(), "Referer": ref }, 5500)
            if res2.ok and res2.text <> "" then
                sniffed2 = StandaloneSniffMediaUrl(res2.text)
                if sniffed2 <> "" then
                    return {
                        ok: true
                        streamUrl: sniffed2
                        streamFormat: DetectStreamFormat(sniffed2)
                        sourceName: srcName
                        headers: {}
                    }
                end if
            end if
        end if
    end if

    return failOut
end function

sub StandaloneAppendUniqueStream(streams as Object, seenUrls as Object, candStream as Object)
    if candStream = invalid or not candStream.ok then return
    sUrl = SafeStr(candStream.streamUrl, "")
    if sUrl = "" or seenUrls.DoesExist(sUrl) then return
    seenUrls[sUrl] = true
    streams.Push({
        origin: "online"
        sourceName: SafeStr(candStream.sourceName, "Online")
        title: SafeStr(candStream.title, "")
        streamUrl: sUrl
        streamFormat: SafeStr(candStream.streamFormat, DetectStreamFormat(sUrl))
        headers: candStream.headers
    })
end sub

function StandaloneResolveForAnime(title as String, origTitle as String, epNum as Integer) as Object
    streams = []
    seenUrls = {}
    kw = title.Trim()
    if kw = "" then kw = origTitle.Trim()
    if kw = "" then return streams

    ' 1. Girigiri (fast JSON, direct MP4/M3U8)
    for each gm in StandaloneSearchGirigiri(kw)
        ref = StandaloneFindEpisodeRef(gm.episodes, epNum)
        if ref <> "" then
            resolved = StandaloneResolveEpisode(gm.sourceId, ref)
            if resolved.ok then
                resolved.sourceName = gm.sourceName + " · " + gm.roadName
                resolved.title = gm.animeTitle
                StandaloneAppendUniqueStream(streams, seenUrls, resolved)
            end if
        end if
        if streams.Count() >= 3 then exit for
    end for

    ' 2. Xifan Next (fast JSON RPC)
    for each xm in StandaloneSearchXifan(kw)
        ref = StandaloneFindEpisodeRef(xm.episodes, epNum)
        if ref <> "" then
            resolved = StandaloneResolveEpisode(xm.sourceId, ref)
            if resolved.ok then
                resolved.title = xm.animeTitle
                StandaloneAppendUniqueStream(streams, seenUrls, resolved)
            end if
        end if
        if streams.Count() >= 4 then exit for
    end for

    ' 3. Yinghuazz fallback if < 2 streams found so far
    if streams.Count() < 2 then
        for each ym in StandaloneSearchYinghuazz(kw)
            ref = StandaloneFindEpisodeRef(ym.episodes, epNum)
            if ref <> "" then
                resolved = StandaloneResolveEpisode(ym.sourceId, ref)
                if resolved.ok then
                    resolved.sourceName = ym.sourceName + " · " + ym.roadName
                    resolved.title = ym.animeTitle
                    StandaloneAppendUniqueStream(streams, seenUrls, resolved)
                end if
            end if
            if streams.Count() >= 3 then exit for
        end for
    end if

    ' 4. 7sefun fallback if < 2 streams found so far
    if streams.Count() < 2 then
        for each sm in StandaloneSearch7sefun(kw)
            ref = StandaloneFindEpisodeRef(sm.episodes, epNum)
            if ref <> "" then
                resolved = StandaloneResolveEpisode(sm.sourceId, ref)
                if resolved.ok then
                    resolved.sourceName = sm.sourceName + " · " + sm.roadName
                    resolved.title = sm.animeTitle
                    StandaloneAppendUniqueStream(streams, seenUrls, resolved)
                end if
            end if
            if streams.Count() >= 3 then exit for
        end for
    end if

    ' 5. ANi RSS fallback if still < 2 streams
    if streams.Count() < 2 then
        for each am in StandaloneSearchAni(kw)
            ref = StandaloneFindEpisodeRef(am.episodes, epNum)
            if ref <> "" then
                resolved = StandaloneResolveEpisode(am.sourceId, ref)
                if resolved.ok then
                    resolved.sourceName = am.sourceName + " · " + am.roadName
                    resolved.title = am.animeTitle
                    StandaloneAppendUniqueStream(streams, seenUrls, resolved)
                end if
            end if
            if streams.Count() >= 3 then exit for
        end for
    end if

    return streams
end function
