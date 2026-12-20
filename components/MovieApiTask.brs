sub Init()
    m.top.functionName = "FetchMovieApi"
end sub

sub FetchMovieApi()
    request = m.top.request
    result = { operation: request.operation, message: "Could not reach the movie library. Try again." }
    transfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    transfer.SetMessagePort(port)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.AddHeader("Authorization", "Bearer " + request.token)

    if request.operation = "movies"
        url = request.endpoint + "/movies"
        url = url + "?q=" + transfer.Escape(request.query)
        if request.metadata = "tmdb" then url = url + "&metadata=tmdb"
        if request.metadata = "owned" then url = url + "&metadata=owned"
        if request.collection <> "" then url = url + "&collection=" + transfer.Escape(request.collection)
        if request.value <> "" then url = url + "&cursor=" + transfer.Escape(request.value)
        transfer.SetUrl(url)
        started = transfer.AsyncGetToString()
    else
        transfer.SetUrl(request.endpoint + "/play")
        transfer.AddHeader("Content-Type", "application/json")
        started = transfer.AsyncPostFromString(FormatJson({ key: request.value }))
    end if

    if started
        event = Wait(15000, port)
        if Type(event) = "roUrlEvent"
            body = ParseJson(event.GetString())
            if event.GetResponseCode() = 200 and body <> invalid
                result.message = ""
                result.data = body
            else if body <> invalid and body.error <> invalid
                result.message = body.error
            end if
        else
            transfer.AsyncCancel()
        end if
    end if
    m.top.result = result
end sub
