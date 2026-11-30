sub init()
    m.top.functionName = "execute"
end sub

function BgmHeaders(token as String) as Object
    h = {
        "User-Agent": "IzukoRoku/1.0 (https://github.com/GrahamZen/izuko-tv)"
        "Accept": "application/json"
        "Content-Type": "application/json"
    }
    if token <> "" then
        h["Authorization"] = "Bearer " + token
    end if
    return h
end function

function NormalizeBgmSubject(raw as Object) as Object
    if raw = invalid then return invalid
    title = SafeStr(raw.name_cn, "")
    if title = "" then title = SafeStr(raw.name, "Unknown")
    poster = ""
    if raw.images <> invalid then
        poster = SafeStr(raw.images.large, "")
        if poster = "" then poster = SafeStr(raw.images.common, "")
        if poster = "" then poster = SafeStr(raw.images.medium, "")
    end if
    score = "0.0"
    if raw.rating <> invalid and raw.rating.score <> invalid then
        score = SafeStr(raw.rating.score, "0.0")
    else if raw.score <> invalid then
        score = SafeStr(raw.score, "0.0")
    end if
    tags = []
    if raw.tags <> invalid and Type(raw.tags) = "roArray" then
        for each tg in raw.tags
            if tg <> invalid and tg.name <> invalid then
                tags.Push(SafeStr(tg.name, ""))
            end if
            if tags.Count() >= 5 then exit for
        end for
    end if
    return {
        id: SafeInt(raw.id, 0)
        title: title
        originalTitle: SafeStr(raw.name, title)
        poster: poster
        score: score
        summary: SafeStr(raw.summary, "")
        date: SafeStr(raw.date, SafeStr(raw.air_date, ""))
        eps: SafeInt(raw.eps, 0)
        tags: tags
    }
end function

sub execute()
    act = m.top.action
    token = m.top.bgmToken
    headers = BgmHeaders(token)

    if act = "trending" then
        payload = FormatJson({
            keyword: ""
            sort: "heat"
            filter: { type: [2] }
        })
        res = DoHttpRequest("https://api.bgm.tv/v0/search/subjects?limit=20&offset=0", "POST", payload, headers, 12000)
        items = []
        if res.ok then
            parsed = ParseJson(res.text)
            if parsed <> invalid and parsed.data <> invalid then
                for each raw in parsed.data
                    n = NormalizeBgmSubject(raw)
                    if n <> invalid then items.Push(n)
                end for
            end if
        end if
        m.top.result = { action: act, ok: res.ok, items: items, error: res.error }
        return
    end if

    if act = "calendar" then
        res = DoHttpRequest("https://api.bgm.tv/calendar", "GET", "", headers, 12000)
        days = []
        if res.ok then
            parsed = ParseJson(res.text)
            if parsed <> invalid and Type(parsed) = "roArray" then
                for each dayObj in parsed
                    dayItems = []
                    if dayObj.items <> invalid then
                        for each raw in dayObj.items
                            n = NormalizeBgmSubject(raw)
                            if n <> invalid then dayItems.Push(n)
                        end for
                    end if
                    wdId = 1
                    if dayObj.weekday <> invalid then wdId = SafeInt(dayObj.weekday.id, 1)
                    days.Push({ weekdayId: wdId, items: dayItems })
                end for
            end if
        end if
        m.top.result = { action: act, ok: res.ok, days: days, error: res.error }
        return
    end if

    if act = "search" then
        payload = FormatJson({
            keyword: m.top.query
            sort: "match"
            filter: { type: [2] }
        })
        res = DoHttpRequest("https://api.bgm.tv/v0/search/subjects?limit=24&offset=0", "POST", payload, headers, 12000)
        items = []
        if res.ok then
            parsed = ParseJson(res.text)
            if parsed <> invalid and parsed.data <> invalid then
                for each raw in parsed.data
                    n = NormalizeBgmSubject(raw)
                    if n <> invalid then items.Push(n)
                end for
            end if
        end if
        m.top.result = { action: act, ok: res.ok, items: items, error: res.error }
        return
    end if

    if act = "subject" then
        sid = m.top.subjectId.ToStr()
        subRes = DoHttpRequest("https://api.bgm.tv/v0/subjects/" + sid, "GET", "", headers, 12000)
        epRes = DoHttpRequest("https://api.bgm.tv/v0/episodes?subject_id=" + sid + "&type=0&limit=100&offset=0", "GET", "", headers, 12000)
        subjectObj = invalid
        if subRes.ok then
            subjectObj = NormalizeBgmSubject(ParseJson(subRes.text))
        end if
        eps = []
        if epRes.ok then
            epParsed = ParseJson(epRes.text)
            if epParsed <> invalid and epParsed.data <> invalid then
                for each ep in epParsed.data
                    epTitle = SafeStr(ep.name_cn, "")
                    if epTitle = "" then epTitle = SafeStr(ep.name, "EP " + SafeStr(ep.sort, ""))
                    eps.Push({
                        id: SafeInt(ep.id, 0)
                        sort: SafeInt(ep.sort, eps.Count() + 1)
                        title: epTitle
                        airdate: SafeStr(ep.airdate, "")
                        duration: SafeStr(ep.duration, "")
                        desc: SafeStr(ep.desc, "")
                    })
                end for
            end if
        end if
        m.top.result = { action: act, ok: subRes.ok, subject: subjectObj, episodes: eps, error: subRes.error }
        return
    end if

    if act = "collections" then
        if token = "" then
            m.top.result = { action: act, ok: false, items: [], error: "No token" }
            return
        end if
        meRes = DoHttpRequest("https://api.bgm.tv/v0/me", "GET", "", headers, 8000)
        items = []
        if meRes.ok then
            meParsed = ParseJson(meRes.text)
            uname = SafeStr(meParsed.username, "")
            if uname <> "" then
                colRes = DoHttpRequest("https://api.bgm.tv/v0/users/" + UrlEncodeStr(uname) + "/collections?subject_type=2&type=3&limit=30", "GET", "", headers, 12000)
                if colRes.ok then
                    colParsed = ParseJson(colRes.text)
                    if colParsed <> invalid and colParsed.data <> invalid then
                        for each row in colParsed.data
                            if row.subject <> invalid then
                                n = NormalizeBgmSubject(row.subject)
                                if n <> invalid then items.Push(n)
                            end if
                        end for
                    end if
                end if
            end if
        end if
        m.top.result = { action: act, ok: meRes.ok, items: items, error: meRes.error }
        return
    end if

    if act = "updateCollection" and token <> "" then
        sid = m.top.subjectId.ToStr()
        body = FormatJson({ type: m.top.collectionType })
        res = DoHttpRequest("https://api.bgm.tv/v0/users/-/collections/" + sid, "POST", body, headers, 10000)
        m.top.result = { action: act, ok: res.ok, error: res.error }
        return
    end if

    if act = "updateEpisode" and token <> "" and m.top.episodeId > 0 then
        eid = m.top.episodeId.ToStr()
        body = FormatJson({ type: 2 })
        res = DoHttpRequest("https://api.bgm.tv/v0/users/-/collections/-/episodes/" + eid, "PUT", body, headers, 10000)
        m.top.result = { action: act, ok: res.ok, error: res.error }
        return
    end if

    m.top.result = { action: act, ok: false, error: "Unsupported action or missing token" }
end sub
