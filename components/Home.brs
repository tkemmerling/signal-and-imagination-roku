sub InitHome()
    m.ui = {}
    for each name in ["home","summaryFacts","detailTitle","detailOverview","hero","settings","title","facts","overview","shelves","rowName","rail","turn","letters","letterFocus","collectionFocus","empty","details","director","cast","file","play","about","notice","status","delay","rating","score","genres","directorRow","castRow","progressTrack","progressFill","playButton","playIcon","watched"]
        m.ui[name] = m.top.FindNode(name)
    end for
    m.home = m.ui.home
    m.ui.playRow = m.top.FindNode("playRow")
    for each name in ["ratings","likeIcon","dislikeIcon","voteHint"]
        m.ui[name] = m.top.FindNode(name)
    end for
    m.ui.detailShade = m.top.FindNode("detailShade")
    m.backdropLevels = ParseJson(ReadAsciiFile("pkg:/config/backdrop-levels.json"))
    m.synopsisScroll = m.top.FindNode("synopsisScroll")
    m.bandLayer = m.top.FindNode("synopsisBands")
    m.bands = []
    m.ui.hero.ObserveField("loadStatus", "OnArtworkState")
    m.ui.delay.ObserveField("fire", "LoadBackdrop")
    m.alphabet = ["All", "#"]
    for code = 65 to 90
        m.alphabet.Push(Chr(code))
    end for
    m.letters = []
    for i = 0 to 27
        label = m.ui.letters.CreateChild("Label")
        label.text = m.alphabet[i]
        label.font = "font:SmallBoldSystemFont"
        label.horizAlign = "center"
        label.height = 42
        label.vertAlign = "center"
        label.width = 40
        label.translation = [34 + 40 * i, 0]
        if i = 0
            label.width = 74
            label.translation = [0,0]
        end if
        m.letters.Push(label)
    end for
    m.cards = CreateObject("roArray", 9, true)
    m.moves = CreateObject("roArray", 9, true)
    ' Draw the foreground last, retaining left-to-right slot indices.
    for each i in [0,8,1,7,2,6,3,5,4]
        card = m.ui.rail.CreateChild("MovieCard")
        card.id = "jacket" + i.ToStr()
        card.scaleRotateCenter = [74,111]
        card.visible = false
        if i = 4 then card.FindNode("cover").ObserveField("loadStatus", "OnArtworkState")
        m.cards[i] = card
        moves = {}
        for each field in ["translation","scale","opacity"]
            kind = "FloatFieldInterpolator"
            if field = "translation" or field = "scale" then kind = "Vector2DFieldInterpolator"
            interp = m.ui.turn.CreateChild(kind)
            interp.fieldToInterp = card.id + "." + field
            interp.key = [0.0,0.2,0.4,0.6,0.8,1.0]
            moves[field] = interp
        end for
        m.moves[i] = moves
    end for
    ' Slot 5 is the center. Slots 0 and 10 are the off-screen entry points.
    m.poses = []
    xs = [-75,144,253,369,491,640,789,911,1027,1136,1355]
    widths = [0.73,0.84,0.90,0.94,0.98,1.34]
    heights = [0.78,0.86,0.92,0.98,1.04,1.34]
    fades = [0.0,0.74,0.84,0.92,1.0,1.0]
    for i = 0 to 10
        n = 5 - Abs(5 - i)
        m.poses.Push({translation: [xs[i] - 74, 178 + (5 - n) * 4], scale: [widths[n],heights[n]], opacity: fades[n]})
    end for
    m.motion = 0
    m.turnDirection = 0
    m.queuedSteps = 0
    m.fastTurn = false
    m.top.FindNode("turnClock").ObserveField("opacity", "OnTurnTick")
    m.ui.turn.ObserveField("state", "OnTurnState")
    m.catalog = []
    m.collections = []
    m.rows = []
    m.rowIndex = 0
    m.nav = -1
    m.query = ""
    m.active = invalid
    m.age = CreateObject("roTimespan")
end sub

sub OnArtworkState(event as Object)
    state = event.GetData()
    if state = "ready" or state = "failed" then print "Artwork "; state
end sub

sub Notify(message as String)
    m.ui.status.text = message
    m.ui.notice.visible = message <> ""
end sub

function NewShelf(name as String, files as Object) as Object
    ' Keep catalog entries intact. A shelf owns its own version choices.
    items = []
    byId = {}
    for each file in files
        identity = "file:" + file.key
        if file.tmdb <> invalid then identity = "tmdb:" + file.tmdb.id.ToStr()
        if not byId.DoesExist(identity)
            item = {versions: [], choice: 0}
            item.Append(file)
            byId[identity] = item
            items.Push(item)
        end if
        byId[identity].versions.Push(file)
    end for
    buckets = [items]
    for i = 1 to 27
        buckets.Push([])
    end for
    for each movie in items
        ChooseRecentVersion(movie)
        initial = UCase(Left(MovieName(movie).Trim(), 1))
        idx = 1
        if initial >= "A" and initial <= "Z" then idx = Asc(initial) - 63
        buckets[idx].Push(movie)
    end for
    return { name: name, items: items, pos: 0, buckets: buckets, letter: 0, allPos: 0 }
end function

sub ChooseRecentVersion(item as Object)
    if item.versions.Count() < 2 then return
    for each entry in m.resumeEntries
        for i = 0 to item.versions.Count() - 1
            if item.versions[i].key = entry.key
                item.choice = i
                return
            end if
        end for
    end for
end sub

sub ShowVersion(item as Object)
    m.active = item.versions[item.choice]
    ShowMovieInfo(m.active)
    if item.versions.Count() > 1
        m.ui.file.text = "<   Version " + (item.choice + 1).ToStr() + " / " + item.versions.Count().ToStr() + "   >     " + m.active.title
    end if
    if m.ui.details.visible then PaintRatings()
end sub

sub FilterShelf(shelf as Object, idx as Integer)
    if shelf.letter = 0 then shelf.allPos = shelf.pos
    shelf.letter = idx
    shelf.items = shelf.buckets[idx]
    shelf.pos = 0
    if idx = 0 and shelf.allPos < shelf.items.Count() then shelf.pos = shelf.allPos
end sub

sub BuildShelves()
    oldName = ""
    oldPositions = {}
    if m.rows.Count() > 0
        oldName = m.rows[m.rowIndex].name
        for each shelf in m.rows
            oldPositions[shelf.name] = shelf
        end for
    end if
    library = {}
    library.SetModeCaseSensitive()
    sections = {}
    for each name in m.collections
        sections[name] = []
    end for
    for each movie in m.catalog
        library[movie.key] = movie
        name = movie.collection
        if name = "" then name = "Other videos"
        if not sections.DoesExist(name) then sections[name] = []
        sections[name].Push(movie)
    end for
    recent = []
    for each entry in m.resumeEntries
        if library.DoesExist(entry.key) then recent.Push(library[entry.key])
    end for
    m.rows = []
    if recent.Count() > 0 then m.rows.Push(NewShelf("Continue Watching", recent))
    if sections.DoesExist("Movies") then m.rows.Push(NewShelf("Movies", sections["Movies"]))
    m.favoritesIndex = m.rows.Count()
    m.rows.Push(FavoritesShelf())
    m.favoritesDirty = false
    for each name in sections
        if name <> "Movies" then m.rows.Push(NewShelf(name, sections[name]))
    end for
    if recent.Count() = 0 then m.rows.Push(NewShelf("Continue Watching", recent))
    m.rowIndex = 0
    for i = 0 to m.rows.Count() - 1
        shelf = m.rows[i]
        if shelf.name = oldName and shelf.items.Count() > 0 then m.rowIndex = i
        if oldPositions.DoesExist(shelf.name) and shelf.name <> "Continue Watching" and i <> m.favoritesIndex
            old = oldPositions[shelf.name]
            FilterShelf(shelf, old.letter)
            shelf.allPos = old.allPos
            if old.pos < shelf.items.Count() then shelf.pos = old.pos
        end if
    end for
end sub

function CurrentShelf() as Object
    if m.query <> "" then return m.results
    return m.rows[m.rowIndex]
end function

function MovieName(movie as Object) as String
    if movie.tmdb <> invalid then return movie.tmdb.title
    return movie.title
end function

function MovieStatus(movie as Object) as String
    watched = false
    for each file in movie.versions
        ' An in-progress version takes precedence over a watched alternate.
        if FindPlaybackPosition(file.key) > 0 then return ""
        if m.watchedMovies.DoesExist(file.key) then watched = true
    end for
    if watched then return "Watched"
    return ""
end function

' Keep the same loaded Poster and its interpolators as a movie changes slots.
sub ShiftCards(direction as Integer, total as Integer)
    cards = []
    moves = []
    for i = 0 to 8
        source = (i + direction + 9) mod 9
        if total = 2
            source = i
            if i = 3 or i = 4 then source = 7 - i
        end if
        cards.Push(m.cards[source])
        moves.Push(m.moves[source])
    end for
    ordered = []
    for each i in [0,8,1,7,2,6,3,5,4]
        ordered.Push(cards[i])
    end for
    m.ui.rail.RemoveChildrenIndex(9, 0)
    m.ui.rail.AppendChildren(ordered)
    m.cards = cards
    m.moves = moves
end sub

function EasedValues(a as Dynamic, b as Dynamic, vector as Boolean) as Object
    values = []
    for each t in [0.0,0.104,0.352,0.648,0.896,1.0]
        if vector
            values.Push([a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t])
        else
            values.Push(a+(b-a)*t)
        end if
    end for
    return values
end function

sub SetAngle(slot as Integer, angle as Integer)
    if not m.animated[slot] then return
    card = m.cards[slot]
    panel = 7 + angle
    card.FindNode("cover").translation = [-148 * (panel mod 5), -269 * Int(panel / 5)]
    card.FindNode("badge").translation = [0, -4 * Abs(angle)]
end sub

sub TurnFrame(stepNumber as Integer)
    if stepNumber = m.lastFrame then return
    m.lastFrame = stepNumber
    SetAngle(4, m.incomingSide * (7 - stepNumber))
    SetAngle(4 - m.turnDirection, -m.turnDirection * stepNumber)
    focused = stepNumber = 7 and m.nav = -1
    m.cards[4].FindNode("frame").visible = focused
    m.cards[4].FindNode("underline").visible = focused
end sub

sub OnTurnTick(event as Object)
    if m.turnDirection = 0 then return
    t = event.GetData()
    TurnFrame(Int(7 * t * t * (3 - 2 * t) + 0.5))
end sub

sub FinishTurn()
    m.queuedSteps = 0
    if m.turnDirection = 0 then return
    TurnFrame(7)
    m.turnDirection = 0
    m.ui.turn.control = "finish"
end sub

sub OnTurnState(event as Object)
    if event.GetData() <> "stopped" or m.turnDirection = 0 then return
    if m.ui.turn.state <> "stopped" then return
    TurnFrame(7)
    m.turnDirection = 0
    if m.queuedSteps = 0 then return
    shelf = CurrentShelf()
    m.motion = Sgn(m.queuedSteps)
    m.queuedSteps -= m.motion
    shelf.pos = (shelf.pos + m.motion + shelf.items.Count()) mod shelf.items.Count()
    m.fastTurn = true
    RenderHome()
end sub

sub PaintCarousel(shelf as Object)
    total = shelf.items.Count()
    if m.motion <> 0
        if total = 2 then m.motion = 1
        m.incomingSide = m.motion
        if total = 2 then m.incomingSide = -1
        ShiftCards(m.motion, total)
    end if
    m.animated = []
    for i = 0 to 8
        card = m.cards[i]
        idx = shelf.pos + i - 4
        if total > 0
            ' For a short group, keep each title on screen only once.
            firstSlot = 4 - Int(total / 2)
            if total >= 9 or (i >= firstSlot and i < firstSlot + total)
                idx = (idx + total * 5) mod total
            else
                idx = -1
            end if
        end if
        card.visible = idx >= 0 and idx < total
        cover = card.FindNode("cover")
        url = ""
        m.animated.Push(false)
        if card.visible
            movie = shelf.items[idx]
            card.FindNode("fallback").text = MovieName(movie)
            PaintPosterRating(card, movie)
            atlas = false
            if movie.tmdb <> invalid
                if movie.tmdb.poster <> invalid then url = movie.tmdb.poster
                atlas = movie.tmdb.flow = 2
            end if
            if atlas
                m.animated[i] = true
                cover.width = 740
                cover.height = 807
                SetAngle(i, 7 * Sgn(i - 4))
            else
                cover.translation = [0,0]
                cover.width = 148
                cover.height = 222
            end if
            badge = MovieStatus(movie)
            badgeNode = card.FindNode("badge")
            badgeNode.visible = badge <> ""
            badgeNode.translation = [0,0]
            if atlas and i <> 4 then badgeNode.translation = [0,-28]
            card.FindNode("state").text = badge
            card.FindNode("frame").visible = i = 4 and m.nav = -1
            card.FindNode("underline").visible = i = 4 and m.nav = -1
        end if
        if cover.uri <> url
            cover.uri = url
        end if
        target = m.poses[i + 1]
        origin = m.poses[i + 1 + m.motion]
        if total = 2 and i = 4 then origin = m.poses[4]
        if m.motion <> 0 and total > 1
            for each field in m.moves[i]
                m.moves[i][field].keyValue = EasedValues(origin[field], target[field], field <> "opacity")
            end for
        else
            card.translation = target.translation
            card.scale = target.scale
            card.opacity = target.opacity
        end if
    end for
    if m.motion <> 0 and total > 1
        m.turnDirection = m.motion
        m.lastFrame = -1
        TurnFrame(0)
        m.ui.turn.duration = 0.28
        if m.fastTurn then m.ui.turn.duration = 0.15
        if Abs(m.queuedSteps) > 1 then m.ui.turn.duration = 0.10
        m.ui.turn.control = "start"
    end if
    m.fastTurn = false
    m.motion = 0
end sub

sub RenderHome()
    shelf = CurrentShelf()
    total = shelf.items.Count()
    m.ui.rowName.text = shelf.name
    if m.nav = 2 then m.ui.rowName.text = "<   " + shelf.name + "   >"
    m.ui.collectionFocus.visible = m.nav = 2
    m.ui.rowName.color = "0x91F5D9FF"
    if m.nav = 2 then m.ui.rowName.color = "0x090F19FF"
    m.ui.empty.text = ""
    for i = 0 to 27
        label = m.letters[i]
        label.color = "0xE2EAF5FF"
        if shelf.buckets[i].Count() = 0 then label.color = "0x68788FFF"
        if i = shelf.letter
            m.ui.letterFocus.translation = [62 + label.translation[0],76]
            m.ui.letterFocus.width = label.width
            m.ui.letterFocus.color = "0x214D50FF"
            label.color = "0x91F5D9FF"
            if m.nav = -2
                m.ui.letterFocus.color = "0x78F4D0FF"
                label.color = "0x090F19FF"
            end if
        end if
    end for
    PaintCarousel(shelf)
    m.ui.delay.control = "stop"
    m.active = invalid
    m.ui.facts.text = ""
    m.ui.summaryFacts.text = ""
    if total = 0
        m.synopsisScroll.control = "stop"
        m.bandLayer.visible = false
        m.ui.overview.text = ""
        m.ui.detailOverview.text = ""
        m.ui.hero.uri = ""
        m.ui.title.text = shelf.name
        m.ui.empty.text = "This collection is empty."
        if shelf.name = "Continue Watching" then m.ui.empty.text = "Start a movie to see it here."
        if shelf.isFavorites = true then m.ui.empty.text = "Select thumbs up on a video's details page to add it to Favorites."
        if m.query <> "" then m.ui.empty.text = "No matches. Press * to search again."
        if shelf.letter > 0 then m.ui.empty.text = "No titles in this group. Choose another letter or All."
        return
    end if
    ShowVersion(shelf.items[shelf.pos])
    m.ui.delay.control = "start"
end sub

sub LoadBackdrop()
    url = ""
    if m.active <> invalid
        if m.active.tmdb <> invalid
            if m.active.tmdb.backdrop <> invalid then url = m.active.tmdb.backdrop
        end if
    end if
    if m.ui.hero.uri <> url then m.ui.hero.uri = url
    m.ui.detailShade.opacity = DetailShadeOpacity(url, m.backdropLevels)
end sub

sub ShowMovieInfo(movie as Object)
    meta = movie.tmdb
    m.ui.title.text = MovieName(movie)
    m.ui.file.text = ""
    m.ui.summaryFacts.text = ""
    m.ui.cast.text = ""
    m.ui.director.text = ""
    m.ui.genres.text = ""
    m.ui.rating.visible = false
    m.ui.facts.translation = [64,145]
    synopsis = "No synopsis available."
    facts = []
    duration = 0
    if meta <> invalid
        if meta.release_date <> invalid then facts.Push(Left(meta.release_date,4))
        if meta.us_rating <> invalid then facts.Push(meta.us_rating)
        if meta.runtime <> invalid
            if meta.runtime > 0
                duration = meta.runtime * 60
                facts.Push(meta.runtime.ToStr() + " min")
            end if
        end if
        m.ui.summaryFacts.text = facts.Join("   ·   ")
        if duration > 0 then facts[facts.Count()-1] = DetailRuntime(meta.runtime)
        if meta.genres <> invalid then m.ui.genres.text = meta.genres.Join("   ·   ")
        if meta.overview <> invalid and meta.overview <> "" then synopsis = meta.overview
        if meta.directors <> invalid then m.ui.director.text = meta.directors.Join(", ")
        if meta.cast <> invalid then m.ui.cast.text = meta.cast.Join(", ")
        if meta.vote_count <> invalid and meta.vote_average <> invalid
            if meta.vote_count > 0
                m.ui.rating.visible = true
                m.ui.score.text = (Int(meta.vote_average * 10 + 0.5) / 10).ToStr() + "/10"
                m.ui.facts.translation = [200,145]
            end if
        end if
    end if
    m.ui.directorRow.visible = m.ui.director.text <> ""
    m.ui.castRow.visible = m.ui.cast.text <> ""
    m.ui.detailTitle.text = m.ui.title.text
    if m.ui.overview.text <> synopsis or m.synopsisKey <> movie.key
        m.synopsisKey = movie.key
        m.ui.overview.text = synopsis
        m.ui.detailOverview.text = synopsis
        ResetSynopsis()
    end if
    resolution = CreateObject("roRegex", "(2160p|1080p|720p|480p|4K)", "i").Match(movie.title)
    if resolution.Count() > 0 then facts.Unshift(resolution[0])
    m.ui.facts.text = facts.Join("   ·   ")
    SetDetailPlayback(movie.key, duration)
end sub

function DetailShadeOpacity(url as String, levels as Dynamic) as Float
    if url = "" or levels = invalid then return 1.0
    ' Signed query strings change with every catalog refresh.
    path = url.Split("?")[0]
    parts = path.Split("/")
    sample = levels[parts[parts.Count()-1]]
    if sample = invalid then return 1.0
    ' Lighten the gradient on dark scenes. Protect bright patches behind
    ' the text using the 95th percentile and the gradient's typical alpha.
    opacity = 0.48 + sample[0] / 285.0
    if opacity >= 1.0 then return 1.0
    if sample[1] > 77
        minimum = (1.0 - 77.0 / sample[1]) / 0.87
        if opacity < minimum then opacity = minimum
    end if
    return opacity
end function

function DetailRuntime(minutes as Integer) as String
    if minutes < 60 then return minutes.ToStr() + "m"
    hours = Int(minutes / 60).ToStr() + "h"
    if minutes mod 60 = 0 then return hours
    return hours + " " + (minutes mod 60).ToStr() + "m"
end function

sub SetDetailPlayback(movieKey as String, duration as Integer)
    m.ui.progressTrack.visible = false
    m.ui.watched.visible = m.watchedMovies.DoesExist(movieKey)
    m.ui.playButton.width = 196
    m.ui.playIcon.translation = [54,16]
    m.ui.play.translation = [88,0]
    m.ui.play.text = "Play"
    for each entry in m.resumeEntries
        if entry.key = movieKey
            m.ui.playButton.width = 320
            m.ui.playIcon.translation = [22,16]
            m.ui.play.translation = [56,0]
            m.ui.play.text = "Resume at " + PlaybackTimeLabel(entry.position)
            ' Older checkpoints only have a position. Use catalog runtime when available.
            if entry.duration <> invalid
                if entry.duration > 0 then duration = entry.duration
            end if
            if duration > 0
                pixels = Int(320.0 * entry.position / duration)
                if pixels < 2 then pixels = 2
                if pixels > 319 then pixels = 319
                m.ui.progressFill.width = pixels
                m.ui.progressTrack.visible = true
            end if
            return
        end if
    end for
end sub

sub PositionCredits(synopsisHeight as Integer)
    ' Up to two lines leave room for three cast lines and the version selector.
    lift = 0
    if synopsisHeight <= 80 then lift = 60
    m.ui.playRow.translation = [64,592-lift]
    m.ui.progressTrack.translation = [64,572-lift]
    m.ui.file.translation = [64,519]
    if lift > 0 then m.ui.file.translation = [64,467]
    ' Close up short descriptions while reserving the entire viewport during scrolling.
    if synopsisHeight < 80 then synopsisHeight = 80
    if synopsisHeight > 128 then synopsisHeight = 128
    rowY = 224 + synopsisHeight + 17
    m.ui.directorRow.translation = [64,rowY]
    if m.ui.directorRow.visible then rowY += 40
    m.ui.castRow.translation = [64,rowY]
end sub

' Fixed clipping keeps the gradient aligned with the viewport on scaled displays.
' Eight two-pixel strips on each edge surround a fully opaque 96-pixel center.
sub InitSynopsisBands()
    levels = [0.01,0.08,0.23,0.40,0.60,0.77,0.92,0.99,1.0]
    y = 0
    for i = 0 to 16
        h = 2
        if i = 8 then h = 96
        clip = m.bandLayer.CreateChild("Group")
        clip.clippingRect = [0,y,1088,h]
        y += h
        node = clip.CreateChild("Label")
        node.id = "synopsisStrip" + i.ToStr()
        node.font = "font:SmallSystemFont"
        node.color = "0xE0E6F0FF"
        node.wrap = true
        node.vertAlign = "top"
        path = m.synopsisScroll.CreateChild("Vector2DFieldInterpolator")
        path.fieldToInterp = node.id + ".translation"
        fade = m.synopsisScroll.CreateChild("FloatFieldInterpolator")
        fade.fieldToInterp = node.id + ".opacity"
        m.bands.Push({node:node, path:path, fade:fade, alpha:levels[8-Abs(8-i)]})
    end for
end sub

sub ResetSynopsis()
    m.synopsisScroll.control = "stop"
    m.bandLayer.visible = false
    label = m.ui.overview
    if m.ui.details.visible then label = m.ui.detailOverview
    label.visible = true
    label.translation = [0,0]
    if label.text = "" then return
    ' Measure actual wrapping with the Roku font, including explicit line breaks.
    height = label.LocalBoundingRect().height
    if m.ui.details.visible then PositionCredits(height)
    travel = height - 128
    if travel <= 0
        if not m.ui.details.visible then label.translation = [0, Int(-travel / 2)]
        return
    end if
    ' Hold the first and last lines still, then repeat at ten pixels per second.
    seconds = 5.0 + travel / 10.0 + 6.0
    if m.bands.Count() = 0 then InitSynopsisBands()
    label.visible = false
    m.bandLayer.translation = label.GetParent().translation
    moveKeys = [0.0, 5.0 / seconds, 1.0 - 6.0 / seconds, 1.0]
    fadeKeys = [0.0,4.25/seconds,5.0/seconds,1.0-6.0/seconds,1.0-5.25/seconds,1.0]
    for each band in m.bands
        band.node.width = label.width
        band.node.horizAlign = label.horizAlign
        band.node.text = label.text
        band.node.translation = [0,0]
        band.node.opacity = 1.0
        band.path.key = moveKeys
        band.path.keyValue = [[0,0],[0,0],[0,-travel],[0,-travel]]
        band.fade.key = fadeKeys
        band.fade.keyValue = [1.0,1.0,band.alpha,band.alpha,1.0,1.0]
    end for
    m.bandLayer.visible = true
    m.synopsisScroll.duration = seconds
    m.synopsisScroll.control = "start"
end sub

sub SetDetails(show as Boolean)
    if show
        m.detailAction = 0
        PaintRatings()
        m.ui.delay.control = "stop"
        LoadBackdrop()
    else if m.favoritesDirty = true
        RefreshFavorites()
    end if
    m.ui.details.visible = show
    m.ui.shelves.visible = not show
    ResetSynopsis()
end sub
