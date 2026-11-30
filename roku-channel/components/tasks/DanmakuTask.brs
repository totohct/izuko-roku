sub init()
    m.top.functionName = "execute"
end sub

function DandanAuthHeaders(path as String, appId as String, appSecret as String) as Object
    h = { "Accept": "application/json" }
    if appId <> "" and appSecret <> "" then
        dt = CreateObject("roDateTime")
        ts = dt.AsSeconds().ToStr()
        raw = appId + ts + path + appSecret
        ba = CreateObject("roByteArray")
        ba.FromAsciiString(raw)
        digest = CreateObject("roEVPDigest")
        digest.Setup("sha256")
        hashBytes = digest.Process(ba)
        h["X-AppId"] = appId
        h["X-Timestamp"] = ts
        h["X-Signature"] = hashBytes.ToBase64String()
    end if
    return h
end function

sub execute()
    sid = m.top.subjectId
    epNum = m.top.episodeNumber
    if sid <= 0 then
        m.top.comments = []
        return
    end if

    bgmtvPath = "/api/v2/bangumi/bgmtv/" + sid.ToStr()
    headers = DandanAuthHeaders(bgmtvPath, m.top.appId, m.top.appSecret)
    res = DoHttpRequest("https://api.dandanplay.net" + bgmtvPath, "GET", "", headers, 8000)
    if not res.ok then
        m.top.comments = []
        return
    end if

    parsed = ParseJson(res.text)
    if parsed = invalid or parsed.bangumi = invalid or parsed.bangumi.episodes = invalid then
        m.top.comments = []
        return
    end if

    targetEpId = 0
    eps = parsed.bangumi.episodes
    for each ep in eps
        epNo = SafeInt(ep.episodeNumber, 0)
        if epNo = epNum then
            targetEpId = SafeInt(ep.episodeId, 0)
            exit for
        end if
    end for
    if targetEpId = 0 and eps.Count() >= epNum and epNum > 0 then
        targetEpId = SafeInt(eps[epNum - 1].episodeId, 0)
    end if
    if targetEpId <= 0 then
        m.top.comments = []
        return
    end if

    cmtPath = "/api/v2/comment/" + targetEpId.ToStr()
    cmtHeaders = DandanAuthHeaders(cmtPath, m.top.appId, m.top.appSecret)
    cmtRes = DoHttpRequest("https://api.dandanplay.net" + cmtPath + "?withRelated=true", "GET", "", cmtHeaders, 10000)
    if not cmtRes.ok then
        m.top.comments = []
        return
    end if

    cmtParsed = ParseJson(cmtRes.text)
    if cmtParsed = invalid or cmtParsed.comments = invalid then
        m.top.comments = []
        return
    end if

    out = []
    for each item in cmtParsed.comments
        pStr = SafeStr(item.p, "")
        txt = SafeStr(item.m, "")
        if pStr <> "" and txt <> "" then
            parts = pStr.Split(",")
            if parts.Count() >= 3 then
                timeVal = Val(parts[0])
                colorVal = SafeInt(parts[2], 16777215)
                out.Push({
                    time: timeVal
                    color: ParseDanmakuColorHex(colorVal)
                    text: txt
                })
            end if
        end if
        if out.Count() >= 2500 then exit for
    end for
    m.top.comments = out
end sub
