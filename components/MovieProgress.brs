sub LoadPlaybackProgress()
    m.flushUncertain = false
    m.storageRecords = {}
    m.storageSeen = {}
    m.storageQueue = []
    m.progressSettings = OpenHistorySection("PrivateChannelPlayback")
    m.resumeEntries = ReadHistory(m.progressSettings, "recent", "REG102")
    m.watchedMovies = {}
    m.watchedMovies.SetModeCaseSensitive()
    watchedKeys = ReadHistory(m.progressSettings, "watched", "REG103")
    for each movieKey in watchedKeys
        m.watchedMovies.AddReplace(movieKey, true)
    end for
end sub

function FindPlaybackPosition(movieKey as String) as Integer
    for each entry in m.resumeEntries
        if entry.key = movieKey then return entry.position
    end for
    return 0
end function

sub OnPlaybackPosition()
    SavePlaybackPosition(false)
end sub

sub SavePlaybackPosition(force as Boolean)
    if not m.player.visible then return
    state = m.player.state
    if state <> "playing" and state <> "paused" then return
    if m.player.position = invalid then return

    position = Int(m.player.position)
    if position < 5 or position = m.lastSavedPosition then return
    if m.player.duration > 0 and position >= m.player.duration then return
    if not force and m.lastSavedPosition <> invalid and m.checkpointTimer.TotalMilliseconds() < 15000 then return

    if UpdatePlaybackProgress(m.selectedMovie, position)
        m.lastSavedPosition = position
        m.checkpointTimer.Mark()
        print "Movie progress saved at "; position; " seconds."
    end if
end sub

function UpdatePlaybackProgress(movie as Object, position as Integer) as Boolean
    entry = { key: movie.key, title: movie.title, position: position }
    if m.player.duration > 0 then entry.duration = Int(m.player.duration)
    entries = [entry]
    entries.Append(OtherResumeEntries(movie.key))
    if not SaveHistory(m.progressSettings, {recent:entries}, "REG106") then return false
    m.resumeEntries = entries
    return true
end function

function OtherResumeEntries(movieKey as String) as Object
    entries = []
    for each entry in m.resumeEntries
        if entry.key <> movieKey then entries.Push(entry)
    end for
    return entries
end function

function MarkMovieWatched(movieKey as String) as Boolean
    entries = OtherResumeEntries(movieKey)
    alreadyWatched = m.watchedMovies.DoesExist(movieKey)
    if alreadyWatched and entries.Count() = m.resumeEntries.Count() then return true

    watchedKeys = m.watchedMovies.Keys()
    if not alreadyWatched then watchedKeys.Push(movieKey)
    changes = {recent:entries, watched:watchedKeys}
    if not SaveHistory(m.progressSettings, changes, "REG107") then return false

    m.resumeEntries = entries
    m.watchedMovies.AddReplace(movieKey, true)
    print "Movie marked watched."
    return true
end function

function PlaybackTimeLabel(position as Integer) as String
    hours = Int(position / 3600)
    minutes = Int(position / 60) mod 60
    seconds = position mod 60
    secondText = seconds.ToStr()
    if seconds < 10 then secondText = "0" + secondText
    minuteText = minutes.ToStr()
    if hours = 0 then return minuteText + ":" + secondText
    if minutes < 10 then minuteText = "0" + minuteText
    return hours.ToStr() + ":" + minuteText + ":" + secondText
end function
