' Each case executes application routines against synthetic registry sections.
sub Main()
    Fresh()
    a = String(24,"a")
    b = String(24,"b")
    first = {key:"Clip",title:"PrivateFixture",position:18,duration:120}
    second = {key:"clip",title:"Sibling",position:41}
    p = m.playbackStore
    p.recent = FormatJson([first,second])
    p.watched = FormatJson(["Clip","clip"])
    m.voteStore.votes = FormatJson(["+"+a,"-"+b])
    Reload()
    Verify(1, FindPlaybackPosition("Clip") = 18)
    Verify(2, m.watchedMovies.Count() = 2 and m.watchedMovies.DoesExist("clip"))
    Verify(3, RatingFor(m.ratings,a) = "+" and RatingFor(m.ratings,b) = "-")
    p.recent = "[]"
    p.watched = "[]"
    m.voteStore.votes = "[]"
    Reload()
    Verify(4, m.storageRecords.recent.status = "Ready" and m.storageRecords.watched.status = "Ready" and m.storageRecords.votes.status = "Ready" and m.storageQueue.Count() = 0)
    p.recent = FormatJson([second])
    Reload()
    Verify(5, FindPlaybackPosition("clip") = 41)
    Verify(6, Preserved("recent", "{", "Corrupt"))
    Verify(7, Preserved("watched", "42", "Corrupt"))
    Verify(8, Preserved("recent", FormatJson([first,false]), "Corrupt"))
    Verify(9, Preserved("recent", FormatJson([first,{key:"Clip",title:"Other",position:22}]), "Corrupt"))
    Verify(10, Preserved("watched", FormatJson(["a","a"]), "Corrupt"))
    Verify(11, Preserved("votes", FormatJson(["+"+a,"-"+UCase(a)]), "Corrupt"))
    Verify(12, Preserved("votes", FormatJson(["+"+String(24,"x")]), "Corrupt"))
    Verify(13, Preserved("recent", FormatJson([{key:"x",title:"y",position:-1}]), "Corrupt"))
    Verify(14, Preserved("recent", FormatJson([{key:"x",title:"y",position:8,duration:8}]), "Corrupt"))
    Verify(15, Preserved("recent", FormatJson({version:2}), "Unsupported") and Preserved("recent", FormatJson([{key:"x",title:"y",position:8,extra:true}]), "Unsupported"))
    Fresh()
    p = m.playbackStore
    p.recent = FormatJson([second])
    Reload()
    Verify(16, SaveClip() and FindPlaybackPosition("clip") = 41 and m.resumeEntries.Count() = 2)

    Fresh()
    p = m.playbackStore
    p.failWrite = true
    Verify(17, not SaveClip() and p.flushes = 0 and m.resumeEntries.Count() = 0)
    Verify(18, not MarkMovieWatched("Clip") and p.flushes = 0 and m.watchedMovies.Count() = 0 and p.writes = 2)
    p.failWrite = false
    p.failFlush = true
    Verify(19, not SaveClip() and not SaveClip() and not SaveRating("+") and m.voteStore.writes = 0 and p.writes = 3 and m.storageRecords.recent.status = "Unverified")
    Verify(20, ReadFault("missing"))
    Verify(21, ReadFault("stale"))
    Verify(22, ReadFault("corrupt"))
    Fresh()
    p = m.playbackStore
    p.recent = FormatJson([first])
    p.target = "watched"
    p.fault = "stale"
    Reload()
    Verify(23, not MarkMovieWatched("Clip") and FindPlaybackPosition("Clip") = 18 and m.watchedMovies.Count() = 0 and not SaveClip() and p.writes = 1)
    m.voteStore.failFlush = true
    Verify(24, not SaveRating("+") and not SaveRating("+") and m.voteStore.writes = 1 and not m.favoritesDirty and m.ratings.Count() = 0)

    Fresh()
    m.space = 4097
    Verify(25, SaveClip() and m.nodes.storageTimer.observers = 0)
    m.space = 4096
    saved = SaveRating("+") and SaveRating("-")
    deferred = not m.nodes.storageBanner.visible and m.nodes.storageTimer.control = "start"
    m.player.visible = false
    NextStorageWarning()
    shown = m.nodes.storageBanner.visible and m.nodes.storageText.text = StorageMessage("REG110")
    NextStorageWarning()
    Verify(26, saved and deferred and shown and m.nodes.storageTimer.observers = 1 and m.storageQueue.Count() = 0 and not m.nodes.storageBanner.visible)
    Fresh()
    m.space = 1024
    Verify(27, not SaveClip() and m.playbackStore.writes = 0 and m.storageSeen.REG110)
    m.space = 0
    Verify(28, not SaveRating("+") and m.voteStore.writes = 0 and m.storageSeen.REG111)
    m.space = -1
    Verify(29, SaveRating("+") and m.voteStore.reads > 0)
    m.space = 0
    Verify(30, SaveRating("+") and m.voteStore.votes = "[]")
    countBefore = m.storageQueue.Count()
    Verify(31, not SaveClip() and not SaveClip() and m.storageQueue.Count() = countBefore)
    m.space = 8192
    restored = SaveClip() and m.playbackStore.writes = 1
    m.playbackStore.recent = "[]"
    Verify(32, restored and not SaveClip() and m.playbackStore.writes = 1 and m.storageRecords.recent.status = "Unverified")

    Fresh()
    p = m.playbackStore
    p.recent = FormatJson([first,second])
    p.watched = FormatJson(["other"])
    m.voteStore.votes = FormatJson(["+"+a])
    Reload()
    Verify(33, p.writes = 0 and m.voteStore.writes = 0 and FindPlaybackPosition("clip") = 41 and m.watchedMovies.DoesExist("other") and RatingFor(m.ratings,a) = "+")
    saved = SaveClip()
    RestartRegistry()
    Verify(34, saved and FindPlaybackPosition("Clip") = 30)
    staged = p.Write("recent","[]")
    RestartRegistry()
    Verify(35, staged and FindPlaybackPosition("Clip") = 30)
    p.failFlush = true
    accepted = MarkMovieWatched("Clip")
    RestartRegistry()
    Verify(36, not accepted and FindPlaybackPosition("Clip") = 30 and not m.watchedMovies.DoesExist("Clip"))
    p.fault = "missing"
    p.flushes = 0
    writes = p.writes
    accepted = UpdatePlaybackProgress(m.selectedMovie,45)
    oldPosition = FindPlaybackPosition("Clip")
    RestartRegistry()
    Verify(37, not accepted and oldPosition = 30 and FindPlaybackPosition("Clip") = 45 and p.writes = writes + 1)
    Verify(38, FindPlaybackPosition("clip") = 41 and FindPlaybackPosition("CLIP") = 0)
    guarded = true
    for each slot in ["recent","watched","votes"]
        ResetRegistry()
        store = m.playbackStore
        if slot = "votes" then store = m.voteStore
        store[slot] = "[]"
        BootPin(invalid)
        guarded = guarded and m.pinStopped and not m.pad.focused and m.pinStore.writes = 0 and store.reads = 0 and Left(m.status.text,6) = "REG112"
    end for
    m.voteStore = invalid
    BootPin(invalid)
    guarded = guarded and m.pinStopped and Left(m.status.text,6) = "REG101"
    ResetRegistry()
    BootPin(invalid)
    SetUpPin(String(6,"1"))
    m.voteStore.votes = "[]"
    SetUpPin(String(6,"1"))
    Verify(39, guarded and m.pinStopped and m.settings.writes = 0 and not m.top.unlocked)
    ResetRegistry()
    BootPin(invalid)
    Verify(40, not m.pinStopped and m.pad.focused and m.prompt.text = "Choose a six-digit PIN." and m.pinStore.writes = 0)

    Fresh()
    p = m.playbackStore
    m.player.position = 4
    OnPlaybackPosition()
    early = p.writes
    m.player.position = 5
    OnPlaybackPosition()
    Verify(41, early = 0 and p.writes = 1 and FindPlaybackPosition("Clip") = 5)
    m.player.position = 20
    m.checkpointTimer.elapsed = 14999
    OnPlaybackPosition()
    early = p.writes
    m.checkpointTimer.elapsed = 15000
    OnPlaybackPosition()
    Verify(42, early = 1 and p.writes = 2 and FindPlaybackPosition("Clip") = 20)
    m.player.position = 25
    m.player.state = "paused"
    OnPlayerState()
    pausedAt = FindPlaybackPosition("Clip")
    m.player.state = "playing"
    m.player.position = 28
    m.pinGate = {unlocked:true}
    m.starPending = false
    handled = OnKeyEvent("back",true)
    Verify(43, pausedAt = 25 and handled and FindPlaybackPosition("Clip") = 28 and m.watchedMovies.Count() = 0)
    p.recent = FormatJson([first,second])
    Reload()
    m.player.visible = true
    m.player.state = "finished"
    OnPlayerState()
    RestartRegistry()
    Verify(44, FindPlaybackPosition("Clip") = 0 and FindPlaybackPosition("clip") = 41 and m.watchedMovies.Count() = 1 and m.watchedMovies.DoesExist("Clip"))
    saved = SaveRating("+")
    m.active = second
    saved = SaveRating("-") and saved
    RestartRegistry()
    Verify(45, saved and RatingFor(m.ratings,a) = "+" and RatingFor(m.ratings,b) = "-")
    m.active = second
    saved = SaveRating("+")
    RestartRegistry()
    library = {}
    library[a] = first
    library[b] = second
    liked = LikedVideos(m.ratings,library)
    Verify(46, saved and liked.Count() = 2 and liked[0].key = "clip" and liked[1].key = "Clip")
    safe = true
    for n = 101 to 112
        code = "REG" + n.ToStr()
        message = StorageMessage(code)
        safe = safe and Left(message,6) = code and Instr(1,message,first.title) = 0 and Instr(1,message,a) = 0
    end for
    Verify(47, safe)
    Fresh()
    m.playbackStore.watched = "false"
    Reload()
    preservedWatch = SaveClip() and SaveRating("+") and not MarkMovieWatched("Clip") and m.playbackStore.watched = "false"
    m.voteStore = invalid
    Reload()
    Verify(48, preservedWatch and m.storageRecords.votes.status = "Unavailable" and SaveClip() and not SaveRating("-"))
    TestRatingNotices()
    TestCapacityWarnings()
    print "complete"
end sub

sub RatingScreen(raw = "" as String)
    Fresh()
    if raw <> "" then m.voteStore.votes = raw
    m.voteStore.target = "votes"
    Reload()
    m.player.visible = false
    m.device = {}
    m.pinGate = {unlocked:true}
    m.loaded = true
    m.turnDirection = 0
    m.starPending = false
    m.detailAction = 1
    m.ratingHeld = false
    m.ratingNotice = invalid
    m.ui = {details:{visible:true},about:{visible:false},settings:{visible:false},
        status:{text:""},notice:{visible:false},file:{text:"version"},ratings:{},voteHint:{},
        playButton:{width:196},watched:{},likeIcon:{uri:""},dislikeIcon:{uri:""}}
end sub

function PressVote() as String
    handled = OnKeyEvent("OK",true)
    released = OnKeyEvent("OK",false)
    if not handled or m.ratingHeld or m.ui.notice.visible <> (m.ui.status.text <> "") then return "Unexpected UI"
    return m.ui.status.text
end function

sub TestRatingNotices()
    id = String(24,"a")
    liked = FormatJson(["+" + id])
    disliked = FormatJson(["-" + id])
    paused = "Ratings could not be read. Rating changes are paused."
    rejected = "Your rating could not be saved. Reopen the channel."
    uncertain = "Rating changes could not be verified. Reopen the channel."
    capacity = "There is not enough storage to save this rating."

    RatingScreen()
    m.voteStore = invalid
    Reload()
    Verify(49, PressVote() = "Storage is unavailable. Reopen the channel." and m.storageSeen.REG101)
    RatingScreen("false")
    Verify(50, PressVote() = paused and m.voteStore.writes = 0 and m.storageSeen.REG104)
    RatingScreen("{}")
    Verify(51, PressVote() = "Saved ratings use an unsupported format. Changes are paused." and m.storageSeen.REG105)
    RatingScreen()
    m.voteStore.failWrite = true
    Verify(52, PressVote() = rejected and m.storageSeen.REG108 and m.voteStore.flushes = 0)
    RatingScreen()
    m.voteStore.failFlush = true
    blocked = "Saving is paused. Reopen the channel."
    Verify(53, PressVote() = blocked and PressVote() = blocked and m.voteStore.writes = 1 and m.flushUncertain)
    n = 54
    for each fault in ["stale","missing","corrupt"]
        RatingScreen()
        m.voteStore.fault = fault
        Verify(n, PressVote() = uncertain and m.storageSeen.REG109 and m.ratings.Count() = 0)
        n += 1
    end for
    RatingScreen()
    m.voteStore.votes = liked
    Verify(57, PressVote() = uncertain and m.voteStore.writes = 0)
    RatingScreen()
    m.space = 0
    Verify(58, PressVote() = capacity and m.voteStore.writes = 0 and m.storageSeen.REG111)
    m.space = 1024
    Verify(59, PressVote() = capacity and m.voteStore.writes = 0 and m.storageSeen.REG110)
    m.space = 4096
    Verify(60, PressVote() = "" and m.voteStore.votes = liked and m.storageSeen.REG110)
    m.space = 0
    Verify(61, PressVote() = "" and m.voteStore.votes = "[]")
    m.space = -1
    m.voteStore.failWrite = true
    Verify(62, PressVote() = rejected and m.storageSeen.REG111)
    m.ratingIds.AddReplace("Clip","")
    Verify(63, PressVote() = "Your rating could not be saved." and m.voteStore.writes = 3)

    RatingScreen()
    m.voteStore.failWrite = true
    prior = PressVote()
    m.voteStore.failWrite = false
    Verify(64, prior = rejected and PressVote() = "" and m.favoritesDirty)
    Notify("Other notice")
    Verify(65, PressVote() = "Other notice" and m.voteStore.votes = "[]")
    RatingScreen(disliked)
    m.voteStore.fault = "stale"
    Verify(66, PressVote() = uncertain and m.ui.dislikeIcon.uri = "pkg:/images/thumb-down-rated.png" and m.detailAction = 1)
    RatingScreen(liked)
    m.detailAction = 2
    m.voteStore.fault = "missing"
    Verify(67, PressVote() = uncertain and m.ui.likeIcon.uri = "pkg:/images/thumb-up-rated.png" and m.detailAction = 2)
    RatingScreen(liked)
    m.voteStore.fault = "corrupt"
    prior = PressVote()
    byKey = {}
    byKey[id] = m.active
    favorites = LikedVideos(m.ratings,byKey)
    Verify(68, prior = uncertain and not m.favoritesDirty and favorites.Count() = 1 and favorites[0].key = "Clip")
    Verify(69, PressVote() = uncertain and m.voteStore.writes = 1 and m.voteStore.flushes = 1)
    RatingScreen("false")
    Verify(70, PressVote() = paused and SaveClip() and FindPlaybackPosition("Clip") = 30)
    RatingScreen()
    m.voteStore.failWrite = true
    handled = OnKeyEvent("OK",true) and OnKeyEvent("OK",true)
    Verify(71, handled and m.voteStore.writes = 1 and m.ui.status.text = rejected)
    released = OnKeyEvent("OK",false)
    NextStorageWarning()
    message = PressVote()
    privateDataAbsent = Instr(1,message,id) = 0 and Instr(1,message,m.active.title) = 0
    suppressed = m.storageQueue.Count() = 0 and not m.nodes.storageBanner.visible
    Verify(72, message = rejected and m.voteStore.writes = 2 and suppressed and privateDataAbsent)
end sub

function WarningOrder(expected as Object) as Boolean
    if m.storageQueue.Count() <> expected.Count() then return false
    for i = 0 to expected.Count() - 1
        if m.storageQueue[i] <> expected[i] then return false
    end for
    return true
end function

sub TestCapacityWarnings()
    capacity = "There is not enough storage to save this rating."
    RatingScreen()
    m.space = 0
    Verify(73, PressVote() = capacity and m.voteStore.writes = 0 and m.voteStore.flushes = 0)
    Verify(74, WarningOrder(["REG111"]) and not m.storageSeen.DoesExist("REG108"))
    RatingScreen()
    m.space = 1
    Verify(75, PressVote() = capacity and WarningOrder(["REG110"]) and m.voteStore.writes = 0)
    RatingScreen()
    m.space = 1024
    Verify(76, PressVote() = capacity and WarningOrder(["REG110"]) and m.voteStore.writes = 0)
    m.space = 1025
    Verify(77, PressVote() = "" and m.voteStore.flushes = 1 and m.ratings.Count() = 1)
    ' A new vote must not displace the existing favorite.
    id = String(24,"b")
    prior = FormatJson(["+" + id])
    RatingScreen(prior)
    m.space = 0
    byKey = {}
    byKey[id] = {key:"clip"}
    blocked = PressVote() = capacity and not m.favoritesDirty and m.voteStore.votes = prior
    favorites = LikedVideos(m.ratings,byKey)
    Verify(78, blocked and FormatJson(m.ratings) = prior and favorites.Count() = 1 and favorites[0].key = "clip")

    Fresh()
    m.space = 0
    Verify(79, not MarkMovieWatched("Clip") and m.playbackStore.writes = 0 and m.watchedMovies.Count() = 0)
    Verify(80, WarningOrder(["REG111"]) and not m.storageSeen.DoesExist("REG107"))
    Fresh()
    m.space = 1024
    Verify(81, not MarkMovieWatched("Clip") and WarningOrder(["REG110"]) and m.playbackStore.writes = 0)
    ' Completing a different title grows history. Completing Clip removes its resume entry.
    Fresh()
    saved = SaveClip()
    prior = m.playbackStore.recent
    m.space = 0
    blocked = not MarkMovieWatched("Other") and m.playbackStore.writes = 1 and m.watchedMovies.Count() = 0
    Verify(82, saved and blocked and FindPlaybackPosition("Clip") = 30 and m.playbackStore.recent = prior)
    saved = MarkMovieWatched("Clip") and m.watchedMovies.DoesExist("Clip") and FindPlaybackPosition("Clip") = 0
    Verify(83, saved and m.playbackStore.recent = "[]" and m.playbackStore.flushes = 2)
    Fresh()
    m.playbackStore.failWrite = true
    Verify(84, not MarkMovieWatched("Clip") and WarningOrder(["REG107"]) and m.playbackStore.writes = 1)

    Fresh()
    m.space = 0
    Verify(85, not SaveClip() and WarningOrder(["REG111","REG106"]) and m.playbackStore.writes = 0)
    Fresh()
    m.space = 1024
    Verify(86, not SaveClip() and m.storageSeen.REG106 and m.playbackStore.writes = 0)
    Verify(87, WarningOrder(["REG110","REG106"]))
    NextStorageWarning()
    Verify(88, not m.nodes.storageBanner.visible and WarningOrder(["REG110","REG106"]))
    Verify(89, not SaveClip() and not SaveClip() and WarningOrder(["REG110","REG106"]))
    m.space = 4097
    Verify(90, SaveClip() and FindPlaybackPosition("Clip") = 30 and m.playbackStore.writes = 1)

    RatingScreen()
    m.voteStore.failWrite = true
    Verify(91, PressVote() = "Your rating could not be saved. Reopen the channel." and WarningOrder(["REG108"]))
    ' Drain the capacity notice before a real failure to catch premature deduplication.
    RatingScreen()
    m.space = 0
    blocked = PressVote() = capacity and not m.storageSeen.DoesExist("REG108")
    NextStorageWarning()
    m.space = 8192
    m.voteStore.failWrite = true
    Verify(92, blocked and not SaveRating("+") and m.voteStore.writes = 1 and WarningOrder(["REG108"]))
    Fresh()
    m.player.visible = false
    m.space = 1024
    blocked = not MarkMovieWatched("Clip") and not m.storageSeen.DoesExist("REG107")
    NextStorageWarning()
    m.space = 8192
    m.playbackStore.failWrite = true
    Verify(93, blocked and not MarkMovieWatched("Clip") and m.playbackStore.writes = 1 and WarningOrder(["REG107"]))
    RatingScreen()
    m.voteStore.fault = "stale"
    Verify(94, not SaveRating("+") and WarningOrder(["REG109"]) and m.storageRecords.votes.status = "Unverified")
    RatingScreen()
    m.space = -1
    m.voteStore.fault = "corrupt"
    Verify(95, not SaveRating("+") and m.voteStore.flushes = 1 and m.voteStore.reads > 0 and WarningOrder(["REG109"]))

    Fresh()
    m.space = 0
    safe = not SaveClip()
    m.player.visible = false
    for each code in ["REG111","REG106"]
        NextStorageWarning()
        message = m.nodes.storageText.text
        safe = safe and m.nodes.storageBanner.visible and message = StorageMessage(code)
        safe = safe and Instr(1,message,m.selectedMovie.key) = 0 and Instr(1,message,m.selectedMovie.title) = 0
    end for
    NextStorageWarning()
    Verify(96, safe and m.storageQueue.Count() = 0 and not m.nodes.storageBanner.visible)
end sub

sub Verify(number as Integer, passed as Boolean)
    result = "FAIL"
    if passed then result = "PASS"
    print result + " REG-" + Right("0"+number.ToStr(),2)
end sub

sub Fresh()
    ResetRegistry()
    m.selectedMovie = {key:"Clip",title:"PrivateFixture"}
    m.player = {visible:true,state:"playing",position:30,duration:120}
    m.lastSavedPosition = invalid
    m.checkpointTimer = {Mark:ResetTimer,TotalMilliseconds:Elapsed,elapsed:0}
    Reload()
end sub

sub Reload()
    LoadPlaybackProgress()
    LoadVideoRatings()
    m.active = m.selectedMovie
    m.ratingIds.AddReplace("Clip",String(24,"a"))
    m.ratingIds.AddReplace("clip",String(24,"b"))
end sub

sub RestartRegistry()
    for each store in [m.playbackStore,m.voteStore]
        store.pending = {}
        store.fault = ""
        store.failFlush = false
    end for
    Reload()
end sub

function SaveClip() as Boolean
    return UpdatePlaybackProgress(m.selectedMovie,30)
end function

function Preserved(slot as String, raw as String, expected as String) as Boolean
    Fresh()
    store = m.playbackStore
    if slot = "votes" then store = m.voteStore
    store[slot] = raw
    Reload()
    if slot = "votes"
        accepted = SaveRating("+")
    else if slot = "recent"
        accepted = SaveClip()
    else
        accepted = MarkMovieWatched("Clip")
    end if
    return not accepted and store.writes = 0 and store[slot] = raw and m.storageRecords[slot].status = expected
end function

function ReadFault(mode as String) as Boolean
    Fresh()
    m.playbackStore.fault = mode
    return not SaveClip() and m.resumeEntries.Count() = 0 and m.storageRecords.recent.status = "Unverified" and m.storageSeen.REG109
end function
