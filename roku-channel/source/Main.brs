' Izuko Roku Entry Point (Sharp TX-LJ222K)
' Handles initial launch deep links and live roInput deep-link commands.

sub Main(args as Object)
    screen = CreateObject("roSGScreen")
    m.port = CreateObject("roMessagePort")
    screen.SetMessagePort(m.port)

    scene = screen.CreateScene("MainScene")
    screen.Show()

    input = CreateObject("roInput")
    input.SetMessagePort(m.port)

    if args <> invalid and Type(args) = "roAssociativeArray" and args.Count() > 0 then
        scene.launchArgs = args
    end if

    while true
        msg = wait(0, m.port)
        msgType = Type(msg)

        if msgType = "roSGScreenEvent" then
            if msg.IsScreenClosed() then
                return
            end if
        else if msgType = "roInputEvent" then
            if msg.IsInput() then
                info = msg.GetInfo()
                if info <> invalid then
                    scene.deepLink = info
                end if
            end if
        end if
    end while
end sub
