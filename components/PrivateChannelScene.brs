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
    m.retryAction = invalid
    m.searchDialog = invalid
    m.resumeDialog = invalid
    m.loaded = false
    m.refreshDeferredUntil = invalid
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

sub SetTitleSearch(query as String, forceLoad = false as Boolean)
    SetDetails(false)
    m.nav = -1
    m.query = query
    if query = "" and m.loaded and not forceLoad and not LibraryRefreshDue()
        Notify("")
        RenderHome()
        return
    end if
    DiscardPages()
    if query = ""
        Notify("Loading your library...")
    else
        Notify("Searching titles...")
    end if
    StartRequest("movies", "")
end sub

sub StartRequest(operation as String, value as String)
    m.retryAction = invalid
    m.pending = CreateObject("roSGNode", "MovieApiTask")
    m.pending.request = { endpoint: m.device.endpoint, token: m.device.token, metadata: m.device.metadata, operation: operation, value: value, query: m.query, collection: "" }
    m.pending.ObserveField("result", "OnApiResult")
    m.pending.control = "run"
end sub

sub OnApiResult(event as Object)
    if m.pending = invalid then return
    if not event.GetRoSGNode().IsSameNode(m.pending) then return
    operation = m.pending.request.operation
    result = event.GetData()
    m.pending.UnobserveField("result")
    m.pending = invalid
    if not SuccessfulReply(result, operation)
        OfferRetry(operation, false)
        return
    end if
    if operation = "play"
        if not ValidStream(result.data)
            OfferRetry(operation, true)
            return
        end if
        Notify("")
        PlayMovie(result.data.url, result.data.format)
        return
    end if
    if not ValidPage(result.data)
        OfferRetry(operation, true)
        return
    end if
    cursor = result.data["next"]
    if cursor <> ""
        if m.pageCursors.DoesExist(cursor)
            OfferRetry(operation, true)
            return
        end if
        m.pageCursors[cursor] = true
    end if
    m.incoming.Append(result.data.movies)
    if result.data.collections <> invalid and m.query = "" then m.incomingCollections = result.data.collections
    if cursor <> ""
        StartRequest("movies", cursor)
        return
    end if
    if m.query = ""
        m.catalog = m.incoming
        m.collections = m.incomingCollections
        m.loaded = true
        m.age.Mark()
        m.refreshDeferredUntil = invalid
        BuildShelves()
    else
        m.results = NewShelf("Search   /   " + m.query, m.incoming)
    end if
    DiscardPages()
    Notify("")
    RenderHome()
    m.home.SetFocus(true)
    print "Signal and Imagination home ready."
end sub

sub DiscardPages()
    m.incoming = []
    m.incomingCollections = []
    m.pageCursors = {}
    m.pageCursors.SetModeCaseSensitive()
end sub

function SuccessfulReply(result as Dynamic, operation as String) as Boolean
    if Type(result) <> "roAssociativeArray" then return false
    if not ApiString(result.operation) or not ApiString(result.message) then return false
    return result.operation = operation and result.message = ""
end function

function ApiString(value as Dynamic) as Boolean
    return Type(value) = "String" or Type(value) = "roString"
end function

function StringList(values as Dynamic) as Boolean
    if Type(values) <> "roArray" then return false
    for each value in values
        if not ApiString(value) then return false
    end for
    return true
end function

function ValidPage(data as Dynamic) as Boolean
    if Type(data) <> "roAssociativeArray" then return false
    if not data.DoesExist("next") then return false
    if not ApiString(data["next"]) or Type(data.movies) <> "roArray" then return false
    if data.collections <> invalid and not StringList(data.collections) then return false
    for each movie in data.movies
        if Type(movie) <> "roAssociativeArray" then return false
        if not ApiString(movie.key) or not ApiString(movie.title) or not ApiString(movie.collection) then return false
        if movie.key.Trim() = "" then return false
        if movie.tmdb <> invalid and not ValidMovieMetadata(movie.tmdb) then return false
    end for
    return true
end function

function ValidMovieMetadata(meta as Dynamic) as Boolean
    if Type(meta) <> "roAssociativeArray" then return false
    if not ApiString(meta.id) or not ApiString(meta.title) then return false
    for each field in ["overview", "release_date", "us_rating", "poster", "backdrop"]
        if meta[field] <> invalid and not ApiString(meta[field]) then return false
    end for
    for each field in ["genres", "cast", "directors"]
        if meta[field] <> invalid and not StringList(meta[field]) then return false
    end for
    for each field in ["runtime", "vote_count", "vote_average", "flow"]
        if meta[field] <> invalid
            kind = LCase(Type(meta[field]))
            if Left(kind, 2) = "ro" then kind = Mid(kind, 3)
            if kind <> "int" and kind <> "integer" and kind <> "longinteger" and kind <> "float" and kind <> "double" then return false
        end if
    end for
    return true
end function

function ValidStream(data as Dynamic) as Boolean
    if Type(data) <> "roAssociativeArray" then return false
    if not ApiString(data.url) or not ApiString(data.format) then return false
    if data.format <> "mp4" and data.format <> "mkv" then return false
    pattern = CreateObject("roRegex", "^https://[a-z0-9][a-z0-9.-]*(:[0-9]+)?([/?][^\s]*)?$", "i")
    return pattern.IsMatch(data.url)
end function

' Keep retry context local. Never echo response bodies or reuse a playback URL.
sub OfferRetry(operation as String, malformed as Boolean)
    if operation = "play"
        m.retryAction = {operation:operation, movie:m.selectedMovie, position:m.startPosition}
        message = "Video could not be opened."
    else
        m.retryAction = {operation:operation, query:m.query}
        message = "Library unavailable."
        if m.loaded and m.query = ""
            DeferLibraryRefresh()
            message = "Library refresh failed."
        end if
        if m.query <> "" then message = "Search failed."
        if malformed then message = "Invalid library response."
        DiscardPages()
        m.query = ""
        if m.loaded then RenderHome()
    end if
    Notify(message + " Press OK to retry. Back to cancel.")
    m.home.SetFocus(true)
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
    if LibraryRefreshDue()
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

' The deadline uses the age of the last complete catalog. Never mark stale data fresh.
sub DeferLibraryRefresh()
    m.refreshDeferredUntil = m.age.TotalSeconds() + 60
end sub

function LibraryRefreshDue() as Boolean
    age = m.age.TotalSeconds()
    if age < 3000 then return false
    if m.refreshDeferredUntil = invalid then return true
    return age >= m.refreshDeferredUntil
end function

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
    if m.retryAction <> invalid
        if key <> "OK" and key <> "back" then return true
        action = m.retryAction
        m.retryAction = invalid
        Notify("")
        if key = "back"
            if action.operation = "movies" and action.query = "" and m.loaded then DeferLibraryRefresh()
            return m.loaded
        end if
        if action.operation = "play"
            m.selectedMovie = action.movie
            RequestPlayback(action.position)
        else
            SetTitleSearch(action.query, true)
        end if
        return true
    end if
    if m.pending <> invalid
        if key = "back"
            operation = m.pending.request.operation
            m.pending.UnobserveField("result")
            m.pending.control = "stop"
            m.pending = invalid
            Notify("")
            if operation = "movies"
                if m.loaded and m.query = "" then DeferLibraryRefresh()
                DiscardPages()
                m.query = ""
                if not m.loaded then return false
                RenderHome()
            end if
            m.home.SetFocus(true)
        end if
        return true
    end if
    ' A rating press manages its own notice, including held OK events.
    if key <> "OK" or not m.ui.details.visible or m.detailAction = 0 then Notify("")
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
                SetTitleSearch("", true)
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
    if LibraryRefreshDue() and m.query = ""
        SetTitleSearch("")
    else
        RenderHome()
    end if
    return true
end function
