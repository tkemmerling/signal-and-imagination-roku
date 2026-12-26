' Exercise the real resume choices, playback requests and state transitions.
sub Main()
    m.selectedMovie = {key:"a.mp4", title:"Fixture"}
    m.resumeEntries = [{key:"b.mp4", title:"Fixture", position:21}, {key:"a.mp4", title:"Fixture", position:12}]
    SeedPlayback(m.resumeEntries)
    m.watchedMovies = {}
    m.checkpointTimer = {Mark:ResetTimer, TotalMilliseconds:Elapsed}
    m.player = {visible:true, state:"playing", position:30, duration:120, errorCode:403}
    m.lastSavedPosition = invalid
    m.requests = 0
    m.returns = 0

    ' URL-10 and URL-11. A stale link must not replace a fresh play request.
    m.player.content = {url:"expired-fixture"}
    m.resumePosition = FindPlaybackPosition(m.selectedMovie.key)
    m.resumeDialog = {}
    OnResumeButton({GetData:ChooseResume})
    if m.requests <> 1 or m.requestKey <> "a.mp4" or m.startPosition <> 12 then print "FAIL URL-10"
    m.resumeDialog = {}
    OnResumeButton({GetData:ChooseRestart})
    if m.requests <> 2 or m.requestKey <> "a.mp4" or m.startPosition <> 0 then print "FAIL URL-11"

    ' URL-12. Fail eight seconds after the last eligible checkpoint.
    OnPlaybackPosition()
    m.checkpointTimer.elapsed = 8000
    m.player.position = 38
    OnPlaybackPosition()
    FailPlayback()
    m.resumeEntries = ParseJson(m.progressSettings.recent)
    if FindPlaybackPosition("a.mp4") <> 30 or m.returns <> 1 then print "FAIL URL-12"

    ' URL-13. A failure on another version must preserve both records.
    m.selectedMovie = {key:"b.mp4", title:"Fixture"}
    FailPlayback()
    if FindPlaybackPosition("a.mp4") <> 30 or FindPlaybackPosition("b.mp4") <> 21 then print "FAIL URL-13"
    if m.watchedMovies.Count() <> 0 then print "FAIL URL-13 watched"

    ' URL-14. Only explicit user retries request another link.
    for attempt = 1 to 3
        RequestPlayback(FindPlaybackPosition(m.selectedMovie.key))
        FailPlayback()
        if m.requests <> 2 + attempt or m.returns <> 2 + attempt then print "FAIL URL-14"
        if m.requestKey <> "b.mp4" or m.startPosition <> 21 or m.player.visible then print "FAIL URL-14 state"
    end for

    ' URL-16. An error must not count as completion.
    if m.progressSettings.watched <> invalid or m.watchedMovies.Count() <> 0 then print "FAIL URL-16 error"
    m.player.visible = true
    m.player.state = "finished"
    OnPlayerState()
    m.resumeEntries = ParseJson(m.progressSettings.recent)
    watched = ParseJson(m.progressSettings.watched)
    if watched.Count() <> 1 or watched[0] <> "b.mp4" then print "FAIL URL-16 watched"
    if FindPlaybackPosition("a.mp4") <> 30 or FindPlaybackPosition("b.mp4") <> 0 then print "FAIL URL-16 resume"
    print "complete"
end sub

sub FailPlayback()
    m.player.visible = true
    m.player.state = "error"
    OnPlayerState()
end sub

function ChooseResume() as Integer
    return 0
end function

function ChooseRestart() as Integer
    return 1
end function

function MovieName(movie as Object) as String
    return movie.title
end function

sub Notify(message as String)
end sub

sub StartRequest(operation as String, value as String)
    if operation <> "play" then print "FAIL request type"
    m.requests = m.requests + 1
    m.requestKey = value
end sub

sub ReturnToMovies(message as String)
    m.returns = m.returns + 1
    m.player.visible = false
end sub
