sub Main()
    m.cards = []
    m.moves = []
    m.animated = []
    for i = 0 to 8
        m.cards.Push({ident:i,cover:{},badge:{},frame:{},underline:{},FindNode:findMock})
        m.moves.Push(i)
        m.animated.Push(true)
    end for
    m.ui = {rail:{RemoveChildrenIndex:removeMock,AppendChildren:appendMock},turn:{state:"stopped"},about:{visible:false},details:{visible:false}}
    m.ui.settings = {visible:false}
    m.starTimer = {control:"stop"}
    m.starClock = {TotalMilliseconds:zeroSeconds,Mark:mockMark}
    m.starPending = false
    m.searchCount = 0
    m.pinGate = {unlocked:true}
    m.player = {visible:false}
    m.device = {}
    m.nav = -1
    m.loaded = true
    m.queuedSteps = 0
    m.incomingSide = 1
    m.turnDirection = 1
    m.lastFrame = -1
    m.shelf = {pos:0,items:[1,2,3,4]}
    for each key in ["right","right","right","left"]
        handled = OnKeyEvent(key,true)
    end for
    if m.queuedSteps <> 2 then print "FAIL queue"
    OnTurnState({GetData:stoppedMock})
    if m.shelf.pos <> 1 or m.queuedSteps <> 1 then print "FAIL advancement"
    OnTurnState({GetData:stoppedMock})
    if m.shelf.pos <> 2 or m.queuedSteps <> 0 then print "FAIL drained"
    for each direction in [1,-1]
        ShiftCards(direction, 9)
        m.incomingSide = direction
        m.turnDirection = direction
        m.lastFrame = -1
        for stepNum = 0 to 7
            TurnFrame(stepNum)
            p = m.cards[4].cover.translation
            panel = Abs(p[0])/148 + (Abs(p[1])/269)*5
            if panel <> 7+direction*(7-stepNum) then print "FAIL panel"
        end for
    end for
    for i=0 to 8
        if m.cards[i].ident <> i then print "FAIL rotation"
    end for
    ShiftCards(1, 2)
    if m.cards[3].ident <> 4 or m.cards[4].ident <> 3 then print "FAIL pair"
    for each direction in [1,-1]
        m.turnDirection = direction
        m.incomingSide = direction
        m.lastFrame = -1
        for frame = 0 to 16
            event = {value:frame/16.0,GetData:mockTime}
            OnTurnTick(event)
        end for
        if m.lastFrame <> 7 then print "FAIL final frame"
    end for
    m.turnDirection = 0
    m.motion = 0
    m.nav = -1
    m.query = ""
    m.rowIndex = 0
    m.rows = [m.shelf,m.shelf]
    m.age = {TotalSeconds:zeroSeconds}
    selected = m.shelf.pos
    OnKeyEvent("down",true)
    if m.nav <> -1 or m.shelf.pos <> selected then print "FAIL hidden footer focus"
    for i = 1 to 2
        OnKeyEvent("options",true)
        OnKeyEvent("options",false)
    end for
    if not m.ui.settings.visible or m.ui.about.visible then print "FAIL settings"
    OnKeyEvent("OK",true)
    if not m.ui.about.visible then print "FAIL credits"
    OnKeyEvent("back",true)
    if m.ui.about.visible or not m.ui.settings.visible then print "FAIL credits back"
    OnKeyEvent("back",true)
    if m.ui.settings.visible then print "FAIL settings back"
    if m.nav <> -1 or m.shelf.pos <> selected then print "FAIL return to poster"
    OnKeyEvent("up",true)
    if m.nav <> -2 then print "FAIL alphabet focus"
    OnKeyEvent("up",true)
    if m.nav <> 2 then print "FAIL collection focus"
    for each key in ["right","OK"]
        OnKeyEvent(key,true)
    end for
    if m.nav <> -1 or m.rowIndex <> 1 then print "FAIL collection change"
    m.query = "test"
    OnKeyEvent("down",true)
    if m.nav <> -1 then print "FAIL results footer focus"
    OnKeyEvent("options",true)
    OnKeyEvent("options",true)
    if not m.starPending or m.ui.settings.visible or m.searchCount <> 0 then print "FAIL held star"
    OnKeyEvent("options",false)
    OnStarTimeout()
    if m.searchCount <> 1 or m.starPending then print "FAIL single star"
    OnKeyEvent("options",true)
    OnKeyEvent("options",false)
    OnKeyEvent("options",true)
    OnKeyEvent("options",false)
    OnStarTimeout()
    if not m.ui.settings.visible or m.starTimer.control <> "stop" or m.searchCount <> 1 then print "FAIL double star"
    OnKeyEvent("back",true)
    if m.nav <> -1 or m.ui.settings.visible then print "FAIL shortcut back"
    OnKeyEvent("options",true)
    OnKeyEvent("options",false)
    OnKeyEvent("down",true)
    OnStarTimeout()
    if m.searchCount <> 1 or m.nav <> -1 then print "FAIL canceled search"
    m.player.visible = true
    if OnKeyEvent("options",true) or m.starPending then print "FAIL playback star"
    TestDetails()
    TestRatings()
    print "complete"
end sub

sub TestRatings()
    library = {a:{key:"A"}, b:{key:"B"}}
    votes = ToggleRating([], "a", "+")
    votes = ToggleRating(votes, "b", "+")
    liked = LikedVideos(votes,library)
    if liked.Count() <> 2 or liked[0].key <> "B" then print "FAIL favorite order"
    votes = ToggleRating(votes, "a", "-")
    if RatingFor(votes,"a") <> "-" or LikedVideos(votes,library).Count() <> 1 then print "FAIL dislike replaces like"
    votes = ToggleRating(votes, "a", "-")
    if RatingFor(votes,"a") <> "" then print "FAIL clear dislike"
    votes = ToggleRating(votes, "b", "+")
    if votes.Count() <> 0 then print "FAIL remove last favorite"
    if LikedVideos(["+gone","-b"], library).Count() <> 0 then print "FAIL missing favorite"
    m.ui = {file:{text:"version"},ratings:{},voteHint:{},playButton:{width:196},watched:{},likeIcon:{uri:""},dislikeIcon:{uri:""}}
    m.detailAction = 0
    m.active = {key:"video"}
    m.ratingIds = {video:"a",alternate:"b",other:"c"}
    m.ratings = ["+a","-b"]
    card = {voteBadge:{},FindNode:findMock}
    item = {versions:[m.active,{key:"alternate"},{key:"other"}],choice:0}
    PaintPosterRating(card,item)
    if not card.voteBadge.visible or card.voteBadge.uri <> "pkg:/images/thumb-up-badge.png" then print "FAIL up badge"
    if card.voteBadge.translation[0] <> 62 or card.voteBadge.translation[1] <> 230 then print "FAIL up placement"
    item.choice = 1
    PaintPosterRating(card,item)
    if card.voteBadge.uri <> "pkg:/images/thumb-down-badge.png" or card.voteBadge.translation[0] <> 62 or card.voteBadge.translation[1] <> 230 then print "FAIL down placement"
    item.choice = 2
    PaintPosterRating(card,item)
    if card.voteBadge.visible then print "FAIL recycled badge"
    if HandleRatingKey("right") then print "FAIL blocked version"
    if not HandleRatingKey("down") or m.detailAction <> 1 then print "FAIL focus Like"
    if m.ui.likeIcon.uri <> "pkg:/images/thumb-up-rated.png" or m.ui.likeIcon.scale[0] <> 1.5 or m.ui.dislikeIcon.scale[0] <> 1 then print "FAIL Like display"
    m.active = item.versions[1]
    if not HandleRatingKey("right") or m.detailAction <> 2 then print "FAIL focus Dislike"
    if m.ui.dislikeIcon.uri <> "pkg:/images/thumb-down-rated.png" or m.ui.likeIcon.uri <> "pkg:/images/thumb-up-plain.png" then print "FAIL Dislike display"
    if not HandleRatingKey("up") or m.detailAction <> 0 then print "FAIL return to Play"
    if m.ui.likeIcon.scale[0] <> 1 or m.ui.dislikeIcon.scale[0] <> 1 then print "FAIL stale vote focus"
    if HandleRatingKey("OK") then print "FAIL blocked playback"
end sub

sub TestDetails()
    levels = { "dim.jpg":[29,224], "bright.jpg":[215,251], "flat.jpg":[29,60] }
    darkOpacity = DetailShadeOpacity("https://example.invalid/images/dim.jpg?v=1", levels)
    if darkOpacity < 0.74 or darkOpacity > 0.77 then print "FAIL highlight protection"
    if DetailShadeOpacity("flat.jpg", levels) >= darkOpacity then print "FAIL dark scene"
    if DetailShadeOpacity("bright.jpg", levels) <> 1.0 then print "FAIL bright scene"
    if DetailShadeOpacity("new.jpg", levels) <> 1.0 or DetailShadeOpacity("", invalid) <> 1.0 then print "FAIL missing brightness"
    m.ui = {directorRow:{visible:true},castRow:{},playRow:{},progressTrack:{},file:{}}
    PositionCredits(64)
    if m.ui.playRow.translation[1] <> 532 or m.ui.progressTrack.translation[1] <> 512 then print "FAIL short play row"
    if m.ui.file.translation[1] < m.ui.castRow.translation[1]+96 or m.ui.file.translation[1]+36 > 512 then print "FAIL version spacing"
    if m.ui.directorRow.translation[1] <> 321 or m.ui.castRow.translation[1] <> 361 then print "FAIL short synopsis"
    PositionCredits(96)
    if m.ui.playRow.translation[1] <> 592 or m.ui.progressTrack.translation[1] <> 572 or m.ui.file.translation[1] <> 519 then print "FAIL normal play row"
    if m.ui.directorRow.translation[1] <> 337 then print "FAIL three lines"
    PositionCredits(256)
    if m.ui.playRow.translation[1] <> 592 then print "FAIL scrolling play row"
    if m.ui.directorRow.translation[1] <> 369 or m.ui.castRow.translation[1] <> 409 then print "FAIL scrolling credits"
    m.ui.directorRow.visible = false
    PositionCredits(128)
    if m.ui.castRow.translation[1] <> 369 then print "FAIL missing director"
    if PlaybackTimeLabel(3723) <> "1:02:03" then print "FAIL hour timestamp"
    if DetailRuntime(107) <> "1h 47m" or DetailRuntime(60) <> "1h" or DetailRuntime(42) <> "42m" then print "FAIL runtime"
    m.ui = {progressTrack:{},progressFill:{},watched:{},playButton:{},playIcon:{},play:{}}
    m.watchedMovies = {finished:true}
    m.resumeEntries = [{key:"cut",position:60,duration:240},{key:"legacy",position:5}]
    if MovieStatus({versions:[{key:"cut"}]}) <> "" then print "FAIL poster time"
    if MovieStatus({versions:[{key:"finished"}]}) <> "Watched" then print "FAIL watched poster"
    if MovieStatus({versions:[{key:"finished"},{key:"cut"}]}) <> "" then print "FAIL in-progress alternate"
    SetDetailPlayback("cut",120)
    if m.ui.play.text <> "Resume at 1:00" or not m.ui.progressTrack.visible or m.ui.progressFill.width <> 80 then print "FAIL file duration"
    SetDetailPlayback("legacy",6000)
    if m.ui.progressFill.width <> 2 then print "FAIL short progress"
    SetDetailPlayback("legacy",0)
    if m.ui.progressTrack.visible or m.ui.play.text <> "Resume at 0:05" then print "FAIL unknown duration"
    SetDetailPlayback("finished",120)
    if not m.ui.watched.visible or m.ui.progressTrack.visible or m.ui.play.text <> "Play" then print "FAIL watched"
    SetDetailPlayback("other",120)
    if m.ui.watched.visible or m.ui.progressTrack.visible or m.ui.playButton.width <> 196 then print "FAIL stale version"
end sub
sub OpenSearchDialog()
    m.searchCount += 1
end sub
function zeroSeconds()
    return 0
end function
sub mockMark()
end sub
function findMock(name)
    return m[name]
end function
sub removeMock(n,i)
end sub
sub appendMock(cards)
end sub
function stoppedMock()
    return "stopped"
end function
sub Notify(message)
end sub
function CurrentShelf()
    return m.shelf
end function
sub RenderHome()
    m.turnDirection = m.motion
end sub
function mockTime()
    return m.value
end function
