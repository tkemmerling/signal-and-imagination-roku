' Only the registry, clock, PIN digest and UI are substitutes.
sub Main()
    m.settings = TestStore()
    m.status = {}
    m.top = {unlocked:false}
    m.record = {salt:"test", hash:"test-match", failures:0, blockedUntil:0}
    m.now = 100
    for i = 1 to 5
        CheckPin("miss")
        if m.top.unlocked then print "FAIL incorrect PIN"
    end for
    stored = ParseJson(m.settings.state)
    if stored.blockedUntil <> 160 then print "FAIL saved lockout"
    m.record = stored
    m.now = 159
    CheckPin("match")
    if m.top.unlocked then print "FAIL lockout"
    m.now = 160
    CheckPin("match")
    if not m.top.unlocked or ParseJson(m.settings.state).blockedUntil <> 0 then print "FAIL unlock"

    m.resumeEntries = [{key:"alternate",title:"Demo",position:21}]
    m.watchedMovies = {}
    m.progressSettings = TestStore()
    m.player = {visible:true,state:"playing",position:4,duration:120}
    m.selectedMovie = {key:"main",title:"Demo"}
    m.lastSavedPosition = invalid
    m.checkpointTimer = {Mark:ResetTimer,TotalMilliseconds:Elapsed}
    OnPlaybackPosition()
    if FindPlaybackPosition("main") <> 0 then print "FAIL early save"
    m.player.position = 5
    OnPlaybackPosition()
    m.player.position = 8
    OnPlaybackPosition()
    if FindPlaybackPosition("main") <> 5 then print "FAIL throttling"
    m.player.state = "paused"
    OnPlayerState()
    m.resumeEntries = ParseJson(m.progressSettings.recent)
    if FindPlaybackPosition("main") <> 8 or m.watchedMovies.Count() <> 0 then print "FAIL pause"
    m.player.state = "finished"
    OnPlayerState()
    m.resumeEntries = ParseJson(m.progressSettings.recent)
    if FindPlaybackPosition("main") <> 0 or FindPlaybackPosition("alternate") <> 21 then print "FAIL version"
    watched = ParseJson(m.progressSettings.watched)
    if watched.Count() <> 1 or watched[0] <> "main" then print "FAIL watched"

    CheckCheckpoints()
    m.active = m.selectedMovie
    m.ratingStore = TestStore()
    m.ratingIds = {main:"a",alternate:"b"}
    m.ratings = ["-b"]
    if not SaveRating("+") then print "FAIL save rating"
    votes = ParseJson(m.ratingStore.votes)
    if RatingFor(votes,"a") <> "+" or RatingFor(votes,"b") <> "-" then print "FAIL stored ratings"
    print "complete"
end sub

sub CheckCheckpoints()
    m.progressSettings = TestStore()
    m.resumeEntries = [{key:"alternate",title:"Demo",position:21}]
    m.selectedMovie = {key:"main",title:"Demo"}
    m.player = {visible:true,state:"playing",position:0,duration:120}
    m.lastSavedPosition = invalid
    m.checkpointTimer = {Mark:ResetTimer,TotalMilliseconds:Elapsed,elapsed:0}
    store = m.progressSettings

    for tick = 1 to 19
        m.player.position = tick
        m.checkpointTimer.elapsed += 1000
        OnPlaybackPosition()
        if tick < 5 and store.writes <> 0 then print "FAIL before five seconds"
        if tick >= 5 and store.writes <> 1 then print "FAIL one-second callbacks"
    end for
    m.player.position = 20
    m.checkpointTimer.elapsed = 14999
    OnPlaybackPosition()
    if store.writes <> 1 or FindPlaybackPosition("main") <> 5 then print "FAIL early checkpoint"
    m.checkpointTimer.elapsed = 15000
    OnPlaybackPosition()
    if store.writes <> 2 or FindPlaybackPosition("main") <> 20 then print "FAIL checkpoint boundary"

    m.player.position = 43.222
    m.player.state = "paused"
    OnPlayerState()
    OnPlayerState()
    if store.writes <> 3 or FindPlaybackPosition("main") <> 43 then print "FAIL pause or duplicate"
    m.player.state = "playing"
    m.player.position = 18.349
    m.pinGate = {unlocked:true}
    m.starPending = false
    if not OnKeyEvent("back", true) then print "FAIL unhandled Back"
    if m.player.control <> "stop" or m.player.visible then print "FAIL Back did not stop"
    m.resumeEntries = ParseJson(store.recent)
    if store.flushes <> 4 or FindPlaybackPosition("main") <> 18 then print "FAIL backward seek and Back"
    if FindPlaybackPosition("alternate") <> 21 then print "FAIL sibling progress"

    m.player.visible = true
    m.player.position = 30
    m.checkpointTimer.elapsed = 15000
    store.failWrite = true
    OnPlaybackPosition()
    if store.writes <> 5 or store.flushes <> 4 then print "FAIL write rejection"
    if m.lastSavedPosition <> 18 or FindPlaybackPosition("main") <> 18 then print "FAIL rejected write published"
    store.failWrite = false
    store.failFlush = true
    OnPlaybackPosition()
    if store.writes <> 6 or store.flushes <> 5 then print "FAIL flush rejection"
    if m.lastSavedPosition <> 18 or FindPlaybackPosition("main") <> 18 then print "FAIL rejected flush published"
    store.failFlush = false
    OnPlaybackPosition()
    if store.writes <> 7 or store.flushes <> 6 or FindPlaybackPosition("main") <> 30 then print "FAIL retry"
end sub

function TestStore() as Object
    return {Write:StoreOne,WriteMulti:StoreMany,Flush:FlushStore,
        writes:0,flushes:0,failWrite:false,failFlush:false}
end function

function StoreOne(key as String, value as String) as Boolean
    m.writes += 1
    if m.failWrite then return false
    m[key] = value
    return true
end function

function StoreMany(values as Object) as Boolean
    m.Append(values)
    return true
end function

function FlushStore() as Boolean
    m.flushes += 1
    return not m.failFlush
end function

function HashPin(salt as String, pin as String) as String
    return salt + "-" + pin
end function

function NowInSeconds() as Integer
    return m.now
end function

sub ResetTimer()
    m.elapsed = 0
end sub

function Elapsed() as Integer
    return m.elapsed
end function

sub ReturnToMovies(message as String)
    m.player.visible = false
end sub
