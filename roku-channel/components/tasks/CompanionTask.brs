sub init()
    m.top.functionName = "execute"
end sub

sub FlushPendingDownloads(targetBaseUrl as String)
    pending = RegReadJson("pendingDownloadsJson", [])
    if Type(pending) <> "roArray" or pending.Count() = 0 then return
    remaining = []
    for each item in pending
        res = DoHttpRequest(targetBaseUrl + "/api/downloads", "POST", FormatJson(item), { "Content-Type": "application/json" }, 3000)
        if not res.ok then
            remaining.Push(item)
        end if
    end for
    RegWriteJson("pendingDownloadsJson", remaining)
end sub

sub SyncPhoneIndexFromPeer(baseUrl as String)
    res = DoHttpRequest(baseUrl + "/api/downloads/index", "GET", "", invalid, 2000)
    if res.ok then
        parsed = ParseJson(res.text)
        if parsed <> invalid and parsed.items <> invalid and Type(parsed.items) = "roArray" then
            RegWriteJson("knownPhoneDownloadsJson", parsed.items)
        end if
    end if
end sub

sub execute()
    act = m.top.action
    pcUrl = NormalizeBaseUrl(m.top.pcUrl)
    phoneUrl = NormalizeBaseUrl(m.top.phoneUrl)
    p = m.top.payload
    if p = invalid then p = {}

    if act = "health" then
        pcOk = false
        pcSr = false
        pcEncoder = ""
        phoneOk = false

        if pcUrl <> "" then
            r = DoHttpRequest(pcUrl + "/api/health", "GET", "", invalid, 1800)
            if r.ok then
                pcOk = true
                info = ParseJson(r.text)
                if info <> invalid and info.capabilities <> invalid then
                    if info.capabilities.superRes = true then pcSr = true
                    pcEncoder = SafeStr(info.capabilities.gpuEncoder, "")
                end if
                FlushPendingDownloads(pcUrl)
            end if
        end if

        if phoneUrl <> "" then
            r2 = DoHttpRequest(phoneUrl + "/api/health", "GET", "", invalid, 1800)
            if r2.ok then
                phoneOk = true
                SyncPhoneIndexFromPeer(phoneUrl)
                if not pcOk then FlushPendingDownloads(phoneUrl)
            end if
        end if

        m.top.result = {
            action: act
            ok: true
            pcOnline: pcOk
            pcSuperRes: pcSr
            pcEncoder: pcEncoder
            phoneOnline: phoneOk
        }
        return
    end if

    if act = "listDownloads" then
        all = []
        if pcUrl <> "" then
            r = DoHttpRequest(pcUrl + "/api/downloads", "GET", "", invalid, 2500)
            if r.ok then
                arr = ParseJson(r.text)
                if Type(arr) = "roArray" then
                    for each d in arr
                        if d <> invalid then
                            d.peerHost = pcUrl
                            d.peerRole = "pc"
                            all.Push(d)
                        end if
                    end for
                end if
            end if
        end if
        if phoneUrl <> "" then
            r2 = DoHttpRequest(phoneUrl + "/api/downloads", "GET", "", invalid, 2500)
            if r2.ok then
                arr2 = ParseJson(r2.text)
                if Type(arr2) = "roArray" then
                    SyncPhoneIndexFromPeer(phoneUrl)
                    for each d in arr2
                        if d <> invalid then
                            d.peerHost = phoneUrl
                            d.peerRole = "phone"
                            all.Push(d)
                        end if
                    end for
                end if
            end if
        end if
        m.top.result = { action: act, ok: true, items: all }
        return
    end if

    if act = "queueDownload" then
        body = FormatJson(p)
        sent = false
        if pcUrl <> "" then
            r = DoHttpRequest(pcUrl + "/api/downloads", "POST", body, { "Content-Type": "application/json" }, 3500)
            if r.ok then sent = true
        end if
        if (not sent) and phoneUrl <> "" then
            r2 = DoHttpRequest(phoneUrl + "/api/downloads", "POST", body, { "Content-Type": "application/json" }, 3500)
            if r2.ok then sent = true
        end if
        if not sent then
            pending = RegReadJson("pendingDownloadsJson", [])
            if Type(pending) <> "roArray" then pending = []
            pending.Push(p)
            RegWriteJson("pendingDownloadsJson", pending)
        end if
        m.top.result = { action: act, ok: true, queuedOffline: (not sent) }
        return
    end if

    if act = "startSr" then
        if pcUrl = "" then
            m.top.result = { action: act, ok: false, error: "PC URL missing" }
            return
        end if
        r = DoHttpRequest(pcUrl + "/api/sr/start", "POST", FormatJson(p), { "Content-Type": "application/json" }, 25000)
        if r.ok then
            parsed = ParseJson(r.text)
            if parsed <> invalid and SafeStr(parsed.hlsUrl, "") <> "" then
                m.top.result = {
                    action: act
                    ok: true
                    sessionId: SafeStr(parsed.sessionId, "")
                    hlsUrl: SafeStr(parsed.hlsUrl, "")
                    encoder: SafeStr(parsed.encoder, "")
                }
                return
            end if
        end if
        m.top.result = { action: act, ok: false, error: r.error }
        return
    end if

    if act = "heartbeatSr" then
        sid = SafeStr(p.sessionId, "")
        host = NormalizeBaseUrl(SafeStr(p.srHost, pcUrl))
        if host = "" or sid = "" then
            m.top.result = { action: act, ok: false }
            return
        end if
        r = DoHttpRequest(host + "/api/sr/heartbeat/" + sid, "POST", "{}", { "Content-Type": "application/json" }, 2500)
        parsed = invalid
        if r.ok then parsed = ParseJson(r.text)
        m.top.result = { action: act, ok: r.ok, data: parsed }
        return
    end if

    if act = "stopSr" then
        sid = SafeStr(p.sessionId, "")
        host = NormalizeBaseUrl(SafeStr(p.srHost, pcUrl))
        if host <> "" and sid <> "" then
            DoHttpRequest(host + "/api/sr/" + sid, "DELETE", "", invalid, 2000)
        end if
        m.top.result = { action: act, ok: true }
        return
    end if

    if act = "refreshSources" then
        syncUrl = NormalizeBaseUrl(SafeStr(p.syncUrl, ""))
        if syncUrl = "" and pcUrl <> "" then syncUrl = pcUrl + "/api/sources"
        if syncUrl = "" and phoneUrl <> "" then syncUrl = phoneUrl + "/api/sources"
        if syncUrl = "" then
            m.top.result = { action: act, ok: false, error: "No source sync URL" }
            return
        end if
        r = DoHttpRequest(syncUrl, "GET", "", { "Accept": "application/json" }, 8000)
        if r.ok then
            parsed = ParseJson(r.text)
            if Type(parsed) = "roArray" then
                RegWriteJson("sourcesJson", parsed)
                m.top.result = { action: act, ok: true, count: parsed.Count() }
                return
            else if parsed <> invalid and Type(parsed.sources) = "roArray" then
                RegWriteJson("sourcesJson", parsed.sources)
                m.top.result = { action: act, ok: true, count: parsed.sources.Count() }
                return
            end if
        end if
        m.top.result = { action: act, ok: false, error: r.error }
        return
    end if

    if act = "discoverPc" then
        sock = CreateObject("roDatagramSocket")
        port = CreateObject("roMessagePort")
        if sock = invalid then
            m.top.result = { action: act, ok: false, pcUrl: "" }
            return
        end if
        sock.SetMessagePort(port)
        sock.SetBroadcast(true)
        bindAddr = CreateObject("roSocketAddress")
        bindAddr.SetAddress("0.0.0.0:0")
        sock.SetAddress(bindAddr)
        sendAddr = CreateObject("roSocketAddress")
        sendAddr.SetAddress("255.255.255.255:19801")
        sock.SetSendToAddress(sendAddr)
        sock.NotifyReadable(true)
        sock.SendStr("IZUKO_DISCOVER_V1")

        foundPc = ""
        foundSr = false
        foundPhone = ""
        deadline = 2500
        while deadline > 0
            msg = wait(400, port)
            if Type(msg) = "roSocketEvent" then
                if sock.IsReadable() then
                    raw = sock.ReceiveStr(2048)
                    fromAddr = sock.GetReceivedFromAddress()
                    parsed = ParseJson(raw)
                    if parsed <> invalid and SafeStr(parsed.magic, "") = "IZUKO_PEER_V1" and fromAddr <> invalid then
                        senderIp = fromAddr.GetHostName()
                        if senderIp = "" then senderIp = fromAddr.GetAddress()
                        colonIdx = Instr(1, senderIp, ":")
                        if colonIdx > 0 then senderIp = Left(senderIp, colonIdx - 1)
                        httpPort = SafeInt(parsed.httpPort, 19800)
                        if senderIp <> "" then
                            peerBase = "http://" + senderIp + ":" + httpPort.ToStr()
                            if SafeStr(parsed.role, "") = "pc" then
                                foundPc = peerBase
                                foundSr = (parsed.superRes = true)
                                exit while
                            else if SafeStr(parsed.role, "") = "phone" then
                                foundPhone = peerBase
                            end if
                        end if
                    end if
                end if
            else
                deadline = deadline - 400
            end if
        end while
        sock.Close()
        m.top.result = {
            action: act
            ok: (foundPc <> "" or foundPhone <> "")
            pcUrl: foundPc
            pcSuperRes: foundSr
            phoneUrl: foundPhone
        }
        return
    end if

    if act = "searchSources" then
        host = pcUrl
        if host = "" then host = phoneUrl
        kw = SafeStr(p.keyword, "")
        orig = SafeStr(p.originalTitle, "")
        matches = []
        if host <> "" and kw <> "" then
            ping = DoHttpRequest(host + "/api/health", "GET", "", invalid, 1200)
            if ping.ok then
                body = FormatJson({ keyword: kw })
                r = DoHttpRequest(host + "/api/sources/search-grouped", "POST", body, { "Content-Type": "application/json" }, 12000)
                if not r.ok and orig <> "" and orig <> kw then
                    r = DoHttpRequest(host + "/api/sources/search-grouped", "POST", FormatJson({ keyword: orig }), { "Content-Type": "application/json" }, 12000)
                end if
                if r.ok then
                    groups = ParseJson(r.text)
                    if Type(groups) = "roArray" and groups.Count() = 0 and orig <> "" and orig <> kw then
                        r2 = DoHttpRequest(host + "/api/sources/search-grouped", "POST", FormatJson({ keyword: orig }), { "Content-Type": "application/json" }, 12000)
                        if r2.ok then groups = ParseJson(r2.text)
                    end if
                    if Type(groups) = "roArray" then
                        for each g in groups
                            if g <> invalid and Type(g.items) = "roArray" then
                                for each it in g.items
                                    if it <> invalid and Type(it.roads) = "roArray" then
                                        for each rd in it.roads
                                            if rd <> invalid then
                                                epCount = 0
                                                epRefs = []
                                                if Type(rd.episodes) = "roArray" then
                                                    epCount = rd.episodes.Count()
                                                    for each ep in rd.episodes
                                                        if ep <> invalid then
                                                            epRefs.Push({
                                                                episodeNumber: SafeInt(ep.episodeNumber, 1)
                                                                rawRef: SafeStr(ep.rawRef, "")
                                                            })
                                                        end if
                                                    end for
                                                end if
                                                aTitle = SafeStr(it.animeTitle, kw)
                                                matches.Push({
                                                    sourceId: SafeStr(g.sourceId, "")
                                                    sourceName: SafeStr(g.sourceName, "Source")
                                                    sourceKind: SafeStr(g.sourceKind, "")
                                                    title: aTitle
                                                    animeTitle: aTitle
                                                    roadName: SafeStr(rd.roadName, "Line")
                                                    epCount: epCount
                                                    episodes: epRefs
                                                })
                                            end if
                                        end for
                                    end if
                                end for
                            end if
                        end for
                    end if
                end if
            end if
        end if

        ' Always append standalone Roku anime sources so Matched Sources populate with no PC
        if kw <> "" or orig <> "" then
            standaloneMatches = StandaloneSearchSources(kw, orig)
            for each sm in standaloneMatches
                matches.Push(sm)
            end for
        end if

        m.top.result = { action: act, ok: true, matches: matches }
        return
    end if

    m.top.result = { action: act, ok: false, error: "Unknown action" }
end sub
