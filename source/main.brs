sub Main()
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)
    screen.CreateScene("PrivateChannelScene")
    screen.Show()

    while true
        event = Wait(0, port)
        if Type(event) = "roSGScreenEvent" and event.IsScreenClosed()
            return
        end if
    end while
end sub
