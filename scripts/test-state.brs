' Only the registry, clock, PIN digest and UI are substitutes.
sub Main()
    ResetRegistry()
    CheckPinState()

    ' PIN-36. Exercise separate playback and ratings stores after PIN faults.
    m.resumeEntries = [{key:"alternate",title:"Demo",position:21}]
    m.watchedMovies = {}
    SeedPlayback(m.resumeEntries)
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
    LoadVideoRatings()
    m.ratingIds = {main:String(24,"a"),alternate:String(24,"b")}
    m.ratings = ["-" + m.ratingIds.alternate]
    if not SaveRating("+") then print "FAIL save rating"
    votes = ParseJson(m.ratingStore.votes)
    if RatingFor(votes,m.ratingIds.main) <> "+" or RatingFor(votes,m.ratingIds.alternate) <> "-" then print "FAIL stored ratings"
    if m.ratingStore.DoesExist("state") or m.progressSettings.DoesExist("state") then print "FAIL PIN-36"
    if m.pinStore.DoesExist("votes") or m.pinStore.DoesExist("recent") then print "FAIL PIN-36"
    CheckReplay()
    print "complete"
end sub

sub ReplayResult(id as String, passed as Boolean)
    if passed
        print "PASS RW-" + id
    else
        print "FAIL RW-" + id
    end if
end sub

sub CheckReplay()
    SeedPlayback([{key:"alternate",title:"Demo",position:45}])
    likedId = String(24,"a")
    otherId = String(24,"b")
    m.voteStore.votes = FormatJson(["+" + likedId,"-" + otherId])
    LoadVideoRatings()
    m.selectedMovie = {key:"main",title:"Demo"}
    singleVersion = {versions:[m.selectedMovie]}
    pair = {versions:[m.selectedMovie,{key:"alternate",title:"Demo"}]}
    m.player = {visible:true,state:"playing",position:12,duration:60}
    m.checkpointTimer = {Mark:ResetTimer,TotalMilliseconds:Elapsed,elapsed:0}
    m.lastSavedPosition = invalid
    ReplayResult("01", FindPlaybackPosition("main") = 0 and not m.watchedMovies.DoesExist("main"))
    OnPlaybackPosition()
    ReplayResult("02", FindPlaybackPosition("main") = 12 and not m.watchedMovies.DoesExist("main"))
    m.player.state = "finished"
    OnPlayerState()
    ReplayResult("03", MovieStatus(singleVersion) = "Watched")
    ReplayResult("04", FindPlaybackPosition("main") = 0)
    alternatePreserved = FindPlaybackPosition("alternate") = 45 and MovieStatus(pair) = ""

    m.player = {visible:true,state:"paused",position:22,duration:60}
    m.lastSavedPosition = invalid
    OnPlayerState()
    ReplayResult("05", FindPlaybackPosition("main") = 22)
    ReplayResult("06", m.watchedMovies.DoesExist("main"))
    m.ui = {progressTrack:{},progressFill:{},watched:{},playButton:{},playIcon:{},play:{}}
    SetDetailPlayback("main",60)
    ReplayResult("07", m.ui.watched.visible and m.ui.play.text = "Resume at 0:22" and m.ui.progressTrack.visible)
    ReplayResult("08", MovieStatus(singleVersion) = "" and MovieStatus(pair) = "")

    ' Reload while both records exist, before completing the replay.
    m.resumeEntries = []
    m.watchedMovies = {}
    LoadPlaybackProgress()
    reloaded = FindPlaybackPosition("main") = 22 and m.watchedMovies.DoesExist("main")
    m.player.state = "finished"
    OnPlayerState()
    LoadPlaybackProgress()
    ReplayResult("09", FindPlaybackPosition("main") = 0 and MovieStatus(singleVersion) = "Watched")
    ReplayResult("10", alternatePreserved and FindPlaybackPosition("alternate") = 45 and not m.watchedMovies.DoesExist("alternate"))
    LoadVideoRatings()
    byId = {}
    byId[likedId] = m.selectedMovie
    byId[otherId] = pair.versions[1]
    favorites = LikedVideos(m.ratings,byId)
    ratingsKept = RatingFor(m.ratings,likedId) = "+" and RatingFor(m.ratings,otherId) = "-"
    ReplayResult("11", ratingsKept and favorites.Count() = 1 and favorites[0].key = "main")
    ReplayResult("12", reloaded)
end sub

sub CheckCheckpoints()
    SeedPlayback([{key:"alternate",title:"Demo",position:21}])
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
    if store.writes <> 6 or store.flushes <> 5 then print "FAIL unsafe retry"
    store.pending = {}
    LoadPlaybackProgress()
    OnPlaybackPosition()
    if store.writes <> 7 or store.flushes <> 6 or FindPlaybackPosition("main") <> 30 then print "FAIL retry"
end sub

sub CheckPinState()
    ' The offline interpreter does not box these array elements like the TV.
    for each kind in ["Integer", "LongInteger", "roInt", "roInteger", "roLongInteger"]
        if not IsPinIntegerType(kind) then print "FAIL PIN-37"
    end for
    for each kind in ["Float", "roFloat", "Double", "roDouble", "String", "roString", "Boolean", "roBoolean", "Invalid", "roArray", "roAssociativeArray", "Other"]
        if IsPinIntegerType(kind) then print "FAIL PIN-38"
    end for
    for each field in ["failures", "blockedUntil"]
        for each value in [0.0, 0#, 1.5, -1, true, "0", invalid]
            probe = {salt:NewPinSalt(), hash:String(64, "b"), failures:0, blockedUntil:0}
            probe[field] = value
            if HasValidPinRecord(probe) then print "FAIL PIN-39"
        end for
    end for
    probe = {salt:NewPinSalt(), hash:String(64, "b"), failures:4, blockedUntil:2147483648&}
    if not HasValidPinRecord(probe) then print "FAIL PIN-40"
    probe.failures = 5
    if HasValidPinRecord(probe) then print "FAIL PIN-40"

    m.now = 100
    m.match = "012345"
    m.miss = "123456"
    good = {salt:NewPinSalt(), hash:HashPin(NewPinSalt(), m.match), failures:0, blockedUntil:0}
    saved = FormatJson(good)

    BootPin(invalid)
    if m.prompt.text <> "Choose a six-digit PIN." or not m.pad.focused then print "FAIL PIN-01"
    BootPin(saved)
    if m.prompt.text <> "Enter your six-digit PIN." or m.top.unlocked then print "FAIL PIN-02"
    BootPin(invalid, false)
    if not m.pinStopped or m.pad.focused or m.top.unlocked then print "FAIL PIN-03"
    if not RejectRecord("") then print "FAIL PIN-04"
    if not RejectRecord("{") then print "FAIL PIN-05"

    bad = ParseJson(saved)
    bad.salt = "short"
    if not RejectRecord(FormatJson(bad)) then print "FAIL PIN-06"
    bad = ParseJson(saved)
    bad.hash = "short"
    if not RejectRecord(FormatJson(bad)) then print "FAIL PIN-07"
    for each field in ["failures", "blockedUntil"]
        bad = ParseJson(saved)
        for each value in ["1", true, 1.5]
            bad[field] = value
            if not RejectRecord(FormatJson(bad)) then print "FAIL PIN-08"
        end for
        bad[field] = -1
        if not RejectRecord(FormatJson(bad)) then print "FAIL PIN-09"
        bad.Delete(field)
        if not RejectRecord(FormatJson(bad)) then print "FAIL PIN-10"
    end for

    BootPin(invalid)
    EnterDigits("012")
    if m.firstPin <> "" or m.settings.writes <> 0 or m.top.unlocked then print "FAIL PIN-11"
    EnterDigits(m.match)
    if m.prompt.text <> "Enter the same PIN again." or m.top.unlocked or m.settings.writes <> 0 then print "FAIL PIN-12"
    EnterDigits(m.miss)
    if m.firstPin <> "" or m.settings.writes <> 0 or m.top.unlocked then print "FAIL PIN-13"
    EnterDigits(m.match)
    EnterDigits(m.match)
    if not m.top.unlocked or m.settings.reads <> 1 or not HasValidPinRecord(ParseJson(m.settings.saved)) then print "FAIL PIN-14"
    enrolled = m.settings.saved
    BootPin(invalid)
    m.settings.mode = "flush"
    EnterDigits(m.match)
    EnterDigits(m.match)
    EnterDigits(m.match)
    if not m.pinStopped or m.record <> invalid or m.settings.saved <> invalid or m.top.unlocked or m.firstPin <> "" then print "FAIL PIN-15"

    BootPin(enrolled)
    EnterDigits(m.match)
    if not m.top.unlocked then print "FAIL PIN-16"
    BootPin(saved)
    EnterDigits(m.miss)
    if m.top.unlocked or ParseJson(m.settings.saved).failures <> 1 then print "FAIL PIN-17"
    oneMiss = m.settings.saved
    EnterDigits(m.match)
    if not m.top.unlocked or ParseJson(m.settings.saved).failures <> 0 then print "FAIL PIN-18"
    EnterDigits(m.miss)
    if m.settings.writes <> 2 or m.record.failures <> 0 then print "FAIL PIN-19"
    BootPin(saved)
    EnterDigits(m.match)
    if not m.top.unlocked or m.settings.writes <> 0 then print "FAIL PIN-20"

    BootPin(saved)
    for i = 1 to 4
        EnterDigits(m.miss)
        if m.top.unlocked or m.record.failures <> i or PinEntryBlocked() then print "FAIL PIN-21"
    end for
    fourMisses = m.settings.saved
    EnterDigits(m.miss)
    if m.top.unlocked or m.record.blockedUntil <> 160 or m.record.failures <> 0 then print "FAIL PIN-22"
    BootPin(m.settings.saved)
    if not PinEntryBlocked() or m.record.blockedUntil <> 160 then print "FAIL PIN-25"
    m.now = 159
    EnterDigits(m.match)
    if m.top.unlocked or m.settings.writes <> 0 then print "FAIL PIN-23"
    m.now = 160
    EnterDigits(m.match)
    if not m.top.unlocked or ParseJson(m.settings.saved).blockedUntil <> 0 then print "FAIL PIN-24"

    ' Correct PIN after one miss must not unlock on a failed reset or a later event.
    for each mode in ["write", "flush", "missing", "empty", "stale", "corrupt"]
        BootPin(oneMiss)
        m.settings.mode = mode
        EnterDigits(m.match)
        stopped = m.pinStopped and not m.top.unlocked and m.record.failures = 1
        if mode = "write" and (not stopped or m.settings.flushes <> 0 or m.settings.saved <> oneMiss) then print "FAIL PIN-26"
        if mode = "flush" and (not stopped or m.settings.flushes <> 1 or m.settings.saved <> oneMiss) then print "FAIL PIN-27"
        if mode = "missing" and (not stopped or m.settings.reads <> 1) then print "FAIL PIN-28"
        if mode = "empty" and (not stopped or m.settings.reads <> 2) then print "FAIL PIN-29"
        if mode = "stale" and (not stopped or m.settings.reads <> 2) then print "FAIL PIN-30"
        if mode = "corrupt" and (not stopped or m.settings.reads <> 2) then print "FAIL PIN-31"
        EnterDigits(m.match)
        if m.top.unlocked or m.settings.writes <> 1 or m.record.failures <> 1 then print "FAIL PIN-33"
    end for
    for each previous in [saved, fourMisses]
        BootPin(previous)
        m.settings.mode = "write"
        EnterDigits(m.miss)
        EnterDigits(m.match)
        if not m.pinStopped or m.top.unlocked or m.record.failures <> ParseJson(previous).failures then print "FAIL PIN-32"
        if m.record.blockedUntil <> 0 or m.settings.saved <> previous or m.settings.writes <> 1 then print "FAIL PIN-32"
    end for
    ' Locked input cannot reach the library. SG-01 through SG-04 cover catalog requests.
    m.pinGate = m.top
    m.starPending = false
    if OnKeyEvent("play", true) or OnKeyEvent("OK", true) then print "FAIL PIN-35"
end sub

function RejectRecord(saved as String) as Boolean
    BootPin(saved)
    EnterDigits(m.match)
    return m.pinStopped and not m.top.unlocked and not m.pad.focused and m.settings.writes = 0
end function

sub BootPin(saved as Dynamic, available = true as Boolean)
    m.top = {unlocked:false, FindNode:PinNode}
    m.record = invalid
    m.pinStore = invalid
    if available
        m.pinStore = {saved:saved, pending:invalid, mode:"ok", writes:0, flushes:0, reads:0,
            Exists:PinExists, Read:PinRead, Write:PinWrite, Flush:PinFlush}
    end if
    StartPinEntry()
end sub

function OpenPinSettings() as Dynamic
    return m.pinStore
end function

function PinExists(key as String) as Boolean
    return key = "state" and m.saved <> invalid and m.mode <> "missing"
end function

function PinRead(key as String) as String
    m.reads += 1
    if key <> "state" or m.mode = "empty" then return ""
    if m.mode = "corrupt" then return "{}"
    return m.saved
end function

function PinWrite(key as String, value as String) as Boolean
    m.writes += 1
    if key <> "state" or m.mode = "write" then return false
    m.pending = value
    return true
end function

function PinFlush() as Boolean
    m.flushes += 1
    if m.mode = "flush" then return false
    if m.mode <> "stale" then m.saved = m.pending
    m.pending = invalid
    return true
end function

function PinNode(id as String) as Object
    return {text:"", pin:"", focused:false, SetFocus:PinFocus, ObserveField:PinObserve}
end function

sub PinFocus(value as Boolean)
    m.focused = value
end sub

sub PinObserve(field as String, handler as String)
end sub

sub EnterDigits(value as String)
    m.pad.pin = value
    OnPinChanged()
end sub

function NewPinSalt() as String
    return String(36, "a")
end function

function HashPin(salt as String, pin as String) as String
    if salt = NewPinSalt() and pin = m.match then return String(64, "b")
    return String(64, "c")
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
