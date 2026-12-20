sub Init()
    InitHome()
    m.ratingHeld = false
    m.starTimer = m.top.FindNode("starTimer")
    m.starClock = CreateObject("roTimespan")
    m.starTimer.ObserveField("fire", "OnStarTimeout")
    m.starPending = false
    m.starReleased = false
    m.pinGate = m.top.FindNode("pinGate")
    m.player = m.top.FindNode("player")
    m.player.ObserveField("state", "OnPlayerState")
    m.player.ObserveField("position", "OnPlaybackPosition")
    m.resumeEntries = []
    m.pending = invalid
    m.searchDialog = invalid
    m.resumeDialog = invalid
    m.loaded = false
    m.top.SetFocus(true)
    m.pinGate.ObserveField("unlocked", "OnPinUnlocked")
    m.pinGate.CallFunc("StartPinEntry")
end sub

sub OnPinUnlocked()
    if not m.pinGate.unlocked then return
    m.pinGate.visible = false
    m.home.visible = true
    m.home.SetFocus(true)
    LoadPlaybackProgress()
    LoadVideoRatings()
    m.device = ParseJson(ReadAsciiFile("pkg:/config/device.json"))
    if m.device = invalid
        Notify("Movie library configuration missing.")
        return
    end if
    if m.device.metadata = "tmdb"
        mark = m.top.FindNode("tmdbMark")
        mark.uri = "pkg:/images/tmdb.png"
        mark.visible = true
        notice = m.top.FindNode("tmdbNotice")
        notice.visible = true
    end if
    SetTitleSearch("")
end sub

sub SetTitleSearch(query as String)
    SetDetails(false)
    m.nav = -1
    m.query = query
    if query = "" and m.loaded and m.age.TotalSeconds() < 3000
        Notify("")
        RenderHome()
        return
    end if
    m.incoming = []
    if query = ""
        Notify("Loading your library...")
    else
        Notify("Searching titles...")
    end if
    StartRequest("movies", "")
end sub

sub StartRequest(operation as String, value as String)
    m.pending = CreateObject("roSGNode", "MovieApiTask")
    m.pending.request = { endpoint: m.device.endpoint, token: m.device.token, metadata: m.device.metadata, operation: operation, value: value, query: m.query, collection: "" }
    m.pending.ObserveField("result", "OnApiResult")
    m.pending.control = "run"
end sub

sub OnApiResult(event as Object)
    if m.pending = invalid then return
    if not event.GetRoSGNode().IsSameNode(m.pending) then return
    result = event.GetData()
    m.pending.UnobserveField("result")
    m.pending = invalid
    if result.message <> ""
        if result.operation = "movies"
            m.query = ""
            if m.loaded then RenderHome()
        end if
        Notify(result.message + "  Press OK to retry.")
        return
    end if
    if result.operation = "play"
        Notify("")
        PlayMovie(result.data.url, result.data.format)
        return
    end if
    m.incoming.Append(result.data.movies)
    if result.data.collections <> invalid and m.query = "" then m.collections = result.data.collections
    if result.data["next"] <> ""
        StartRequest("movies", result.data["next"])
        return
    end if
    if m.query = ""
        m.catalog = m.incoming
        m.loaded = true
        m.age.Mark()
        BuildShelves()
    else
        m.results = NewShelf("Search   /   " + m.query, m.incoming)
    end if
    m.incoming = []
    Notify("")
    RenderHome()
    m.home.SetFocus(true)
    print "Signal and Imagination home ready."
end sub

sub OpenSearchDialog()
    if m.searchDialog <> invalid or m.pending <> invalid or m.device = invalid then return

    m.searchDialog = CreateObject("roSGNode", "StandardKeyboardDialog")
    m.searchDialog.title = "Search by title"
    m.searchDialog.text = m.query
    m.searchDialog.buttons = ["Search", "Cancel"]
    m.searchDialog.ObserveField("buttonSelected", "OnSearchButton")
    m.searchDialog.ObserveField("wasClosed", "OnSearchClosed")
    m.top.dialog = m.searchDialog
end sub

sub OnSearchButton(event as Object)
    CompleteTitleSearch(event.GetData())
end sub

sub CompleteTitleSearch(button as Integer)
    if m.searchDialog = invalid then return

    query = m.searchDialog.text.Trim()
    m.searchDialog.close = true
    if button = 0 then SetTitleSearch(query)
end sub

sub OnSearchClosed()
    if m.searchDialog = invalid then return

    m.searchDialog.UnobserveField("wasClosed")
    m.searchDialog = invalid
    m.top.dialog = invalid
    m.home.SetFocus(true)
end sub

sub OpenMovie(movie as Object)
    m.selectedMovie = movie
    m.resumePosition = FindPlaybackPosition(movie.key)
    if m.resumePosition = 0
        RequestPlayback(0)
        return
    end if

    m.resumeDialog = CreateObject("roSGNode", "StandardMessageDialog")
    m.resumeDialog.title = movie.title
    m.resumeDialog.message = ["Resume from " + PlaybackTimeLabel(m.resumePosition) + "?"]
    m.resumeDialog.buttons = ["Resume", "Start over", "Cancel"]
    m.resumeDialog.ObserveField("buttonSelected", "OnResumeButton")
    m.resumeDialog.ObserveField("wasClosed", "OnResumeClosed")
    m.top.dialog = m.resumeDialog
end sub

sub OnResumeButton(event as Object)
    if m.resumeDialog = invalid then return

    choice = event.GetData()
    m.resumeDialog.close = true
    if choice = 0
        RequestPlayback(m.resumePosition)
    else if choice = 1
        RequestPlayback(0)
    end if
end sub

sub OnResumeClosed()
    if m.resumeDialog = invalid then return

    m.resumeDialog.UnobserveField("wasClosed")
    m.resumeDialog = invalid
    m.top.dialog = invalid
    if not m.player.visible then m.home.SetFocus(true)
end sub

sub RequestPlayback(position as Integer)
    m.startPosition = position
    Notify("Opening " + MovieName(m.selectedMovie) + "...")
    StartRequest("play", m.selectedMovie.key)
end sub

sub PlayMovie(url as String, streamFormat as String)
    content = CreateObject("roSGNode", "ContentNode")
    content.title = m.selectedMovie.title
    content.url = url
    content.streamFormat = streamFormat
    content.httpCertificatesFile = "common:/certs/ca-bundle.crt"
    content.playStart = m.startPosition
    m.lastSavedPosition = invalid
    m.checkpointTimer = CreateObject("roTimespan")
    m.player.content = content
    m.synopsisScroll.control = "stop"
    m.player.visible = true
    m.player.SetFocus(true)
    m.player.control = "play"
end sub

sub OnPlayerState()
    if m.player.state = "error"
        print "Movie playback error code: "; m.player.errorCode
        ReturnToMovies("Playback failed. Select the movie to try again.")
    else if m.player.state = "finished"
        if m.player.visible
            message = "Choose a movie to play."
            if not MarkMovieWatched(m.selectedMovie.key) then message = "Could not save the watched status."
            ReturnToMovies(message)
        end if
    else if m.player.state = "paused"
        SavePlaybackPosition(true)
    else if m.player.state = "playing"
        print "Movie playback started."
    end if
end sub

sub ReturnToMovies(message as String)
    m.player.visible = false
    m.player.content = invalid
    m.home.SetFocus(true)
    BuildShelves()
    SetDetails(false)
    if m.age.TotalSeconds() >= 3000
        SetTitleSearch(m.query)
    else
        RenderHome()
    end if
    if message <> "Choose a movie to play." then Notify(message)
end sub

sub OnStarTimeout()
    if not m.starPending then return
    m.starPending = false
    print "Star shortcut search at "; m.starClock.TotalMilliseconds()
    OpenSearchDialog()
end sub

function OnKeyEvent(key as String, pressed as Boolean) as Boolean
    if key = "OK" and not pressed then m.ratingHeld = false
    if key = "options" and m.pinGate.unlocked and not m.player.visible
        print "Star shortcut pressed "; pressed; " elapsed "; m.starClock.TotalMilliseconds()
    end if
    if m.starPending
        if key = "options"
            if not pressed
                m.starReleased = true
            else if m.starReleased
                m.starPending = false
                m.starTimer.control = "stop"
                print "Star shortcut settings"
                m.ui.settings.visible = true
            end if
            return true
        else if pressed
            ' A different action cancels the pending search.
            m.starPending = false
            m.starTimer.control = "stop"
        end if
    end if
    if not pressed or not m.pinGate.unlocked then return false
    if key = "back" and m.player.visible
        SavePlaybackPosition(true)
        m.player.control = "stop"
        ReturnToMovies("Choose a movie to play.")
        return true
    end if
    if m.player.visible or m.searchDialog <> invalid or m.resumeDialog <> invalid then return false
    if m.device = invalid then return false
    if m.pending <> invalid
        if key = "back"
            m.pending.UnobserveField("result")
            m.pending.control = "stop"
            m.pending = invalid
            Notify("")
            if not m.loaded then return false
            if not m.ui.details.visible then SetTitleSearch("")
        end if
        return true
    end if
    Notify("")
    if not m.loaded
        if key = "OK" then SetTitleSearch("")
        return key <> "back"
    end if
    if m.ui.about.visible
        if key = "back" or key = "OK" then m.ui.about.visible = false
        return true
    end if
    if m.ui.settings.visible
        if key = "back" then m.ui.settings.visible = false
        if key = "OK" then m.ui.about.visible = true
        return true
    end if
    if m.turnDirection <> 0
        if key = "left" or key = "right"
            if key = "left" then m.queuedSteps -= 1
            if key = "right" then m.queuedSteps += 1
            return true
        end if
        FinishTurn()
    end if
    if key = "options"
        m.starClock.Mark()
        m.starReleased = false
        m.starPending = true
        m.starTimer.control = "start"
        return true
    end if
    if m.ui.details.visible
        if HandleRatingKey(key) then return true
        if key = "left" or key = "right"
            shelf = CurrentShelf()
            item = shelf.items[shelf.pos]
            count = item.versions.Count()
            if count > 1
                change = 1
                if key = "left" then change = -1
                item.choice = (item.choice + count + change) mod count
                ShowVersion(item)
            end if
        end if
        if key = "back"
            SetDetails(false)
            RenderHome()
        end if
        if key = "OK" or key = "play" then OpenMovie(m.active)
        return true
    end if
    ' Focus: 2 collection, -2 letters, -1 covers.
    shelf = CurrentShelf()
    delta = 0
    if key = "left" then delta = -1
    if key = "right" then delta = 1
    if key = "fastforward" then delta = 7
    if key = "rewind" then delta = -7
    if m.nav = 2
        if delta <> 0 then m.rowIndex = (m.rowIndex + m.rows.Count() + Sgn(delta)) mod m.rows.Count()
        if key = "OK" then m.nav = -1
        if key = "down" or key = "back" then m.nav = -2
    else if m.nav = -2
        if delta <> 0
            FilterShelf(shelf, (shelf.letter + delta + 28) mod 28)
        else if key = "up"
            if m.query = "" then m.nav = 2
        else if key = "back"
            if shelf.letter <> 0 then FilterShelf(shelf, 0)
            m.nav = -1
        else if key = "down" or key = "OK"
            m.nav = -1
        end if
    else
        if key = "back"
            if shelf.letter <> 0
                FilterShelf(shelf, 0)
            else if m.query <> ""
                SetTitleSearch("")
                return true
            else
                return false
            end if
        else if key = "OK" or key = "play"
            if m.active <> invalid
                if key = "play"
                    OpenMovie(m.active)
                else
                    SetDetails(true)
                end if
            else if shelf.letter <> 0
                m.nav = -2
                RenderHome()
            else if m.query <> ""
                OpenSearchDialog()
            else if shelf.isFavorites = true
                m.nav = 2
                RenderHome()
            else
                m.loaded = false
                SetTitleSearch("")
            end if
            return true
        else if key = "up"
            m.nav = -2
        else if key = "down"
            return true
        else if delta <> 0
            total = shelf.items.Count()
            if total > 1
                shelf.pos = (shelf.pos + delta + total * 7) mod total
                if Abs(delta) = 1 then m.motion = delta
            end if
        else
            return false
        end if
    end if
    if m.age.TotalSeconds() >= 3000 and m.query = ""
        SetTitleSearch("")
    else
        RenderHome()
    end if
    return true
end function
