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

    m.active = m.selectedMovie
    m.ratingStore = TestStore()
    m.ratingIds = {main:"a",alternate:"b"}
    m.ratings = ["-b"]
    if not SaveRating("+") then print "FAIL save rating"
    votes = ParseJson(m.ratingStore.votes)
    if RatingFor(votes,"a") <> "+" or RatingFor(votes,"b") <> "-" then print "FAIL stored ratings"
    print "complete"
end sub

function TestStore() as Object
    return {Write:StoreOne,WriteMulti:StoreMany,Flush:FlushStore}
end function

function StoreOne(key as String, value as String) as Boolean
    m[key] = value
    return true
end function

function StoreMany(values as Object) as Boolean
    m.Append(values)
    return true
end function

function FlushStore() as Boolean
    return true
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
