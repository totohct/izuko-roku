sub init()
    m.top.functionName = "execute"
end sub

sub execute()
    res = DoHttpRequest(m.top.url, m.top.method, m.top.body, m.top.headers, m.top.timeoutMs)
    m.top.response = res
end sub
