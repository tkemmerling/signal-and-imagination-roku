' SceneGraph boundaries are simulated. The runner appends the actual scene routines.
sub Main()
    ResetScene()
    if Scenario("CASE_ID")
        print "PASS"
    else
        print "FAIL"
    end if
end sub

function Scenario(id as String) as Boolean
    if id = "SG-01" then return m.pinGate.started and m.requests = 0 and m.reads = 0
    if id = "SG-02"
        OnPinUnlocked()
        return m.reads = 0 and m.requests = 0 and not m.home.visible
    end if
    if id = "SG-03"
        for each key in ["options", "OK", "play", "right"]
            if OnKeyEvent(key, true) then return false
        end for
        OnStarTimeout()
        return m.requests = 0 and m.searchDialog = invalid and not m.player.visible
    end if

    m.pinGate.unlocked = true
    if id = "SG-05" then m.config = ""
    OnPinUnlocked()
    if id = "SG-04"
        return m.reads = 1 and m.requests = 1 and IsRequest("movies", "", "") and m.home.focused
    end if
    if id = "SG-05"
        return m.requests = 0 and m.ui.status.text = "Movie library configuration missing."
    end if
    if id = "SG-49"
        Deliver(Page([], "", ["Movies"]))
        if not OnKeyEvent("OK", true) or not IsRequest("movies", "", "") then return false
        Deliver(Failure("movies"))
        if not OnKeyEvent("back", true) or not m.loaded then return false
        return OnKeyEvent("OK", true) and IsRequest("movies", "", "") and m.requests = 3
    end if
    if id = "SG-07"
        Deliver(Page([], "", []))
        if not m.loaded or m.active <> invalid or m.catalog.Count() <> 0 then return false
        return m.home.focused and OnKeyEvent("up", true) and m.nav = -2
    end if
    if id = "SG-08" or id = "SG-09"
        Deliver(Page([m.a], "cursor", ["Movies"]))
        if not IsRequest("movies", "cursor", "") then return false
        if id = "SG-09"
            return not m.loaded and m.catalog.Count() = 0 and m.renders = 0 and m.incoming.Count() = 1
        end if
        Deliver(Page([m.b], "", invalid))
        return m.catalog.Count() = 2 and m.catalog[0].key = m.a.key and m.catalog[1].key = m.b.key and m.renders = 1
    end if
    if id = "SG-24"
        Deliver(Failure("movies"))
        if not RetryOffered() or m.pending <> invalid then return false
        return OnKeyEvent("OK", true) and m.requests = 2 and IsRequest("movies", "", "")
    end if
    if Left(id, 5) = "SG-26"
        data = {movies:[m.a], next:""}
        if id = "SG-26a" then data.Delete("movies")
        if id = "SG-26b" then data.movies = "invalid"
        if id = "SG-26c" then data.Delete("next")
        Deliver({operation:"movies", message:"", data:data})
        return not m.loaded and m.pending = invalid and m.ui.notice.visible and m.requests = 1
    end if

    if id = "SG-31"
        m.a.tmdb = {id:"1", title:"Alpha", runtime:90, genres:["Demo"], vote_average:7.5, flow:2}
        Deliver(Page([m.a], "first", ["Movies"]))
        if m.collections.Count() <> 0 then return false
        Deliver(Page([m.b], "", invalid))
        return OriginalCatalog() and m.collections[0] = "Movies" and m.active.tmdb.title = "Alpha"
    end if
    if id = "SG-32"
        Deliver(Page([m.a], "loop", ["Movies"]))
        Deliver(Page([m.b], "loop", invalid))
        return RetryOffered() and m.requests = 2 and m.pending = invalid and not m.loaded
    end if
    if id = "SG-33"
        if ValidPage([]) or ValidPage({movies:[{}], next:""}) then return false
        if ValidPage({movies:[m.a], next:7}) or ValidPage({movies:[], next:"", collections:[5]}) then return false
        m.a.tmdb = {id:"1", title:"Alpha", cast:[{}]}
        Deliver(Page([m.a], "", ["Movies"]))
        return m.ui.status.text = "Invalid library response. Press OK to retry. Back to cancel." and not m.loaded
    end if
    if id = "SG-34"
        if ValidStream({url:"http://fixture.invalid/x", format:"mp4"}) then return false
        if ValidStream({url:"https://", format:"mp4"}) then return false
        if ValidStream({url:"https://fixture.invalid/x", format:"unknown"}) then return false
        if ValidStream({url:[], format:"mp4"}) then return false
        return ValidStream({url:"https://fixture.invalid/x?example=1", format:"mkv"})
    end if
    initial = m.pending
    m.home.focused = false
    Deliver(Page([m.a, m.b], "", ["Movies"]))
    if id = "SG-06"
        return m.loaded and m.renders = 1 and m.catalog.Count() = 2 and m.home.focused and m.pending = invalid and initial.detached
    end if
    if Left(id, 4) = "SG-4" then return RefreshScenario(id)
    if id = "SG-35" or id = "SG-36"
        m.age.seconds = 3000
        SetTitleSearch("")
        Deliver(Page([m.b], "more", ["Replacement"]))
        if id = "SG-35"
            if not OnKeyEvent("back", true) then return false
            return OriginalCatalog() and m.pending = invalid and m.requests = 3 and m.incoming.Count() = 0 and m.collections[0] = "Movies"
        end if
        Deliver(Failure("movies"))
        if not OnKeyEvent("OK", true) or not IsRequest("movies", "", "") then return false
        Deliver(Page([m.b], "", ["Movies"]))
        return m.loaded and m.catalog.Count() = 1 and m.catalog[0].key = m.b.key and m.requests = 4 and m.home.focused
    end if
    if id = "SG-37"
        SetTitleSearch("Beta")
        m.home.focused = false
        Deliver({operation:"movies", message:"https://fixture.invalid/private"})
        if m.ui.status.text <> "Search failed. Press OK to retry. Back to cancel." or not m.home.focused then return false
        if not OnKeyEvent("back", true) then return false
        return m.requests = 2 and m.retryAction = invalid and not m.ui.notice.visible and OriginalCatalog()
    end if
    if id = "SG-38" or id = "SG-39" then return PlaybackScenario(id)
    if id = "SG-10"
        m.age.seconds = 3000
        SetTitleSearch("")
        Deliver(Page([m.b], "more", ["Replacement"]))
        Deliver(Failure("movies"))
        return OriginalCatalog() and m.collections.Count() = 1 and m.collections[0] = "Movies"
    end if
    if id = "SG-11" or id = "SG-12"
        m.age.seconds = 2999
        if id = "SG-12" then m.age.seconds = 3000
        SetTitleSearch("")
        if id = "SG-11" then return m.requests = 1 and m.renders = 2 and m.pending = invalid
        return m.requests = 2 and IsRequest("movies", "", "")
    end if
    if id = "SG-13"
        OnApiResult(ResultEvent(initial, Failure("movies")))
        return OriginalCatalog() and not m.ui.notice.visible and m.pending = invalid
    end if
    if id = "SG-18"
        OnApiResult(ResultEvent(initial, Page([], "", [])))
        return OriginalCatalog() and m.renders = 1 and m.requests = 1
    end if
    if id = "SG-25"
        m.age.seconds = 3000
        SetTitleSearch("")
        Deliver(Failure("movies"))
        if not OriginalCatalog() or not RetryOffered() then return false
        handled = OnKeyEvent("OK", true)
        return handled and IsRequest("movies", "", "") and not m.ui.details.visible
    end if
    if Left(id, 5) = "SG-27" or id = "SG-28" or id = "SG-29" or id = "SG-30"
        return PlaybackScenario(id)
    end if
    return SearchScenario(id)
end function

function RefreshScenario(id as String) as Boolean
    CurrentShelf().pos = 1
    RenderHome()
    m.age.seconds = 4500
    SetTitleSearch("")
    if not IsRequest("movies", "", "") then return false

    if id <> "SG-41"
        Deliver(Failure("movies"))
        if not RetryOffered() then return false
        if id = "SG-48"
            m.age.seconds = 4600
            if not OnKeyEvent("back", true) then return false
            m.age.seconds = 4659
            return OnKeyEvent("up", true) and m.nav = -2 and m.pending = invalid and m.requests = 2
        end if
        if id = "SG-43"
            if not OnKeyEvent("OK", true) or not IsRequest("movies", "", "") then return false
            Deliver(Page([m.a, m.b], "", ["Movies"]))
            if m.age.seconds <> 0 then return false
            m.age.seconds = 2999
            if not OnKeyEvent("up", true) or m.pending <> invalid then return false
            m.age.seconds = 3000
            return OnKeyEvent("down", true) and IsRequest("movies", "", "") and m.requests = 4
        end if
    end if

    if not OnKeyEvent("back", true) or m.pending <> invalid or m.requests <> 2 then return false
    if id = "SG-40" or id = "SG-41"
        if not OnKeyEvent("up", true) then return false
        return m.nav = -2 and m.active.key = m.b.key and m.requests = 2 and m.pending = invalid and m.home.focused
    end if
    m.age.seconds = 4559
    if id = "SG-42"
        if not OnKeyEvent("left", true) or m.pending <> invalid or m.active.key <> m.a.key then return false
        m.age.seconds = 4560
        return OnKeyEvent("right", true) and m.requests = 3 and IsRequest("movies", "", "")
    end if
    if id = "SG-44"
        SetTitleSearch("Alpha")
        if not IsRequest("movies", "", "Alpha") then return false
        Deliver(Page([m.a], "", invalid))
        if not OnKeyEvent("back", true) then return false
        return m.query = "" and m.requests = 3 and m.pending = invalid and m.active.key = m.b.key
    end if
    if id = "SG-45"
        ReturnToMovies("Choose a movie to play.")
        return m.home.focused and m.active.key = m.b.key and m.requests = 2 and m.pending = invalid
    end if
    if id = "SG-46"
        SetTitleSearch("Beta")
        Deliver(Failure("movies"))
        if not OnKeyEvent("OK", true) or not IsRequest("movies", "", "Beta") then return false
        Deliver(Page([m.b], "", invalid))
        m.age.seconds = 4560
        return OnKeyEvent("back", true) and IsRequest("movies", "", "")
    end if
    if id = "SG-47"
        m.age.seconds = 4560
        if not OnKeyEvent("up", true) or not IsRequest("movies", "", "") then return false
        Deliver(Failure("movies"))
        if not OnKeyEvent("back", true) then return false
        m.age.seconds = 4619
        return OnKeyEvent("up", true) and m.pending = invalid and m.nav = -2 and m.requests = 3
    end if
    return false
end function

function SearchScenario(id as String) as Boolean
    if id = "SG-21"
        CurrentShelf().pos = 1
        RenderHome()
        m.home.focused = false
        OpenSearchDialog()
        CompleteTitleSearch(1)
        OnSearchClosed()
        return m.searchDialog = invalid and m.home.focused and CurrentShelf().pos = 1 and m.active.key = m.b.key and m.requests = 1
    end if
    OpenSearchDialog()
    m.searchDialog.text = "Beta"
    CompleteTitleSearch(0)
    OnSearchClosed()
    if not IsRequest("movies", "", "Beta") then return false
    first = m.pending
    if id = "SG-14" or id = "SG-15"
        SetTitleSearch("Alpha")
        second = m.pending
        m.home.focused = false
        stale = Page([m.b], "", invalid)
        if id = "SG-15" then stale = Failure("movies")
        OnApiResult(ResultEvent(first, stale))
        if not IsRequest("movies", "", "Alpha") then return false
        if second.detached or m.home.focused or m.renders <> 1 or m.ui.status.text <> "Searching titles..." then return false
        Deliver(Page([m.a], "", invalid))
        return m.home.focused and m.results.items.Count() = 1 and m.active.key = m.a.key
    end if
    if id = "SG-16" or id = "SG-17"
        if not OnKeyEvent("back", true) then return false
        if id = "SG-16" then return first.detached and first.control = "stop" and m.pending = invalid and m.query = ""
        renders = m.renders
        OnApiResult(ResultEvent(first, Page([], "", [])))
        return m.renders = renders and m.pending = invalid and OriginalCatalog() and m.query = ""
    end if
    if id = "SG-20"
        Deliver(Page([], "", invalid))
        return m.active = invalid and m.results.items.Count() = 0 and m.home.focused and OriginalCatalog()
    end if
    if id = "SG-23"
        Deliver(Failure("movies"))
        if not OriginalCatalog() or not RetryOffered() then return false
        handled = OnKeyEvent("OK", true)
        return handled and IsRequest("movies", "", "Beta")
    end if
    Deliver(Page([m.b], "", invalid))
    if id = "SG-19"
        return m.query = "Beta" and m.results.items.Count() = 1 and m.active.key = m.b.key and OriginalCatalog() and m.home.focused
    end if
    if id = "SG-22"
        return OnKeyEvent("back", true) and m.query = "" and m.active.key = m.a.key and m.requests = 2 and OriginalCatalog()
    end if
    return false
end function

function PlaybackScenario(id as String) as Boolean
    m.resumeEntries = [{key:m.a.key, position:18}, {key:m.b.key, position:41}]
    m.home.focused = false
    ' Two versions share a display title but have independent checkpoints.
    m.a.tmdb = {id:1, title:"Fixture"}
    m.b.tmdb = m.a.tmdb
    shelf = NewShelf("Movies", [m.a, m.b])
    if shelf.items.Count() <> 1 or shelf.items[0].versions.Count() <> 2 then return false
    OpenMovie(shelf.items[0].versions[1])
    choice = 0
    if id = "SG-29" then choice = 2
    OnResumeButton({GetData:EventData, payload:choice})
    OnResumeClosed()
    if id = "SG-29"
        return m.requests = 1 and not m.player.visible and m.home.focused and FindPlaybackPosition(m.b.key) = 41 and FindPlaybackPosition(m.a.key) = 18
    end if
    if not IsRequest("play", m.b.key, "") then return false
    if id = "SG-38" or id = "SG-39"
        m.home.focused = false
        Deliver({operation:"play", message:"", data:{url:"", format:"mp4"}})
        if m.ui.status.text <> "Video could not be opened. Press OK to retry. Back to cancel." or not m.home.focused then return false
        if id = "SG-39"
            if not OnKeyEvent("back", true) then return false
            return m.requests = 2 and not m.player.visible and m.retryAction = invalid and FindPlaybackPosition(m.b.key) = 41
        end if
        if not OnKeyEvent("OK", true) or not IsRequest("play", m.b.key, "") then return false
        Deliver({operation:"play", message:"", data:{url:"https://fixture.invalid/fresh", format:"mp4"}})
        return m.requests = 3 and m.player.content.playStart = 41 and m.player.content.url = "https://fixture.invalid/fresh"
    end if
    if id = "SG-28"
        Deliver(Failure("play"))
        return m.pending = invalid and not m.player.visible and m.home.focused and m.selectedMovie.key = m.b.key and m.startPosition = 41 and m.requests = 2
    end if
    data = {url:"https://fixture.invalid/stream", format:"mp4"}
    if id = "SG-27a" then data.Delete("url")
    if id = "SG-27b" then data.Delete("format")
    Deliver({operation:"play", message:"", data:data})
    if id <> "SG-30" then return not m.player.visible and m.ui.notice.visible and m.pending = invalid
    content = m.player.content
    return m.player.focused and m.player.control = "play" and content.url = data.url and content.streamFormat = data.format and content.title = m.b.title and content.playStart = 41
end function

function OriginalCatalog() as Boolean
    return m.loaded and m.catalog.Count() = 2 and m.catalog[0].key = m.a.key and m.catalog[1].key = m.b.key
end function

function RetryOffered() as Boolean
    return m.ui.notice.visible and Instr(1, m.ui.status.text, "Press OK to retry.") > 0
end function

function IsRequest(operation as String, value as String, query as String) as Boolean
    if m.pending = invalid then return false
    req = m.pending.request
    return m.pending.control = "run" and m.pending.observer = "OnApiResult" and req.operation = operation and req.value = value and req.query = query
end function

function Page(files as Object, cursor as String, names as Dynamic) as Object
    return {operation:"movies", message:"", data:{movies:files, next:cursor, collections:names}}
end function

function Failure(operation as String) as Object
    return {operation:operation, message:"Synthetic failure."}
end function

sub Deliver(payload as Object)
    OnApiResult(ResultEvent(m.pending, payload))
end sub

function ResultEvent(node as Object, payload as Object) as Object
    return {node:node, payload:payload, GetRoSGNode:EventNode, GetData:EventData}
end function

function EventNode() as Object
    return m.node
end function

function EventData() as Dynamic
    return m.payload
end function

' Methods called on an associative array use that array as m.
function SameTask(other as Object) as Boolean
    return m.serial = other.serial
end function

sub Observe(field as String, callback as String)
    m.observer = callback
end sub

sub Detach(field as String)
    if field = "result" then m.detached = true
end sub

sub Focus(enabled as Boolean)
    m.focused = enabled
end sub

sub StartGate(method as String)
    m.started = (method = "StartPinEntry")
end sub

function Lookup(name as String) as Object
    return m.nodes[name]
end function

function FakeNode(kind as String) as Object
    node = {ObserveField:Observe, UnobserveField:Detach, detached:false}
    if kind = "MovieApiTask"
        m.requests += 1
        node.serial = m.requests
        node.IsSameNode = SameTask
    end if
    return node
end function

function FixtureConfig() as String
    m.reads += 1
    return m.config
end function

sub ResetScene()
    m.a = {title:"Alpha", key:"a.mp4", collection:"Movies"}
    m.b = {title:"Beta", key:"b.mp4", collection:"Movies"}
    m.requests = 0
    m.reads = 0
    m.renders = 0
    m.device = invalid
    m.results = invalid
    m.active = invalid
    m.config = FormatJson({endpoint:"https://fixture.invalid", token:"fixture", metadata:"off"})
    gate = {unlocked:false, visible:true, started:false, ObserveField:Observe, CallFunc:StartGate}
    player = {visible:false, ObserveField:Observe, SetFocus:Focus, focused:false}
    m.top = {FindNode:Lookup, SetFocus:Focus, nodes:{pinGate:gate, player:player, starTimer:{ObserveField:Observe}}}
    Init()
end sub

sub InitHome()
    m.home = {visible:false, focused:false, SetFocus:Focus}
    m.ui = {notice:{}, status:{}, details:{visible:false}, about:{visible:false}, settings:{visible:false}}
    m.age = {seconds:0, TotalSeconds:AgeSeconds, Mark:MarkAge}
    m.synopsisScroll = {}
    m.catalog = []
    m.collections = []
    m.rows = []
    m.turnDirection = 0
    m.query = ""
end sub

function AgeSeconds() as Integer
    return m.seconds
end function

sub MarkAge()
    m.seconds = 0
end sub

sub LoadPlaybackProgress()
    m.resumeEntries = []
end sub

sub LoadVideoRatings()
    m.ratings = []
end sub

sub SetDetails(visible as Boolean)
    m.ui.details.visible = visible
end sub

' No pixels are rendered. Resolve the selected item from the production shelf.
sub RenderHome()
    m.renders += 1
    shelf = CurrentShelf()
    m.active = invalid
    if shelf.items.Count() > 0
        item = shelf.items[shelf.pos]
        m.active = item.versions[item.choice]
    end if
end sub
