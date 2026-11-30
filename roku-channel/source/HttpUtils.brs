' Shared HTTP helper for BrightScript Task nodes

function DoHttpRequest(url as String, method = "GET" as String, body = "" as String, headers = invalid as Dynamic, timeoutMs = 10000 as Integer) as Object
    xfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.EnableEncodings(true)
    xfer.SetUrl(url)

    if headers <> invalid and Type(headers) = "roAssociativeArray" then
        for each key in headers
            xfer.AddHeader(key, headers[key])
        end for
    end if

    upperMethod = UCase(method)
    started = false
    if upperMethod = "POST" then
        started = xfer.AsyncPostFromString(body)
    else if upperMethod = "DELETE" or upperMethod = "PUT" then
        xfer.SetRequest(upperMethod)
        if body <> "" then
            started = xfer.AsyncPostFromString(body)
        else
            started = xfer.AsyncGetToString()
        end if
    else
        started = xfer.AsyncGetToString()
    end if

    if not started then
        return { ok: false, status: 0, text: "", error: "Failed to start request" }
    end if

    msg = wait(timeoutMs, port)
    if Type(msg) = "roUrlEvent" then
        code = msg.GetResponseCode()
        txt = msg.GetString()
        if txt = invalid then txt = ""
        ok = (code >= 200 and code < 300)
        return { ok: ok, status: code, text: txt, error: msg.GetFailureReason() }
    end if

    xfer.AsyncCancel()
    return { ok: false, status: 0, text: "", error: "Request timed out" }
end function
