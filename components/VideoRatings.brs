' Store compact identifiers for exact, case-sensitive object keys. TMDB IDs
' group files for browsing only. Newest changes come first.
sub LoadVideoRatings()
    m.ratingStore = OpenHistorySection("PrivateChannelRatings")
    m.ratings = ReadHistory(m.ratingStore, "votes", "REG104")
    m.ratingIds = {}
    m.ratingIds.SetModeCaseSensitive()
    m.favoritesDirty = false
end sub

function VideoRatingId(movieKey as String) as String
    if m.ratingIds.DoesExist(movieKey) then return m.ratingIds[movieKey]
    digest = CreateObject("roEVPDigest")
    if digest.Setup("sha256") <> 0 then return ""
    data = CreateObject("roByteArray")
    data.FromAsciiString(movieKey)
    id = Left(digest.Process(data), 24)
    m.ratingIds[movieKey] = id
    return id
end function

function RatingFor(votes as Object, id as String) as String
    for each vote in votes
        if LCase(Mid(vote,2)) = LCase(id) then return Left(vote,1)
    end for
    return ""
end function

function ToggleRating(votes as Object, id as String, value as String) as Object
    updated = []
    if RatingFor(votes,id) <> value then updated.Push(value + id)
    for each vote in votes
        if LCase(Mid(vote,2)) <> LCase(id) then updated.Push(vote)
    end for
    return updated
end function

function LikedVideos(votes as Object, byKey as Object) as Object
    liked = []
    for each vote in votes
        if Left(vote,1) = "+"
            id = Mid(vote,2)
            if byKey.DoesExist(id) then liked.Push(byKey[id])
        end if
    end for
    return liked
end function

function FavoritesShelf() as Object
    byKey = {}
    if m.ratings.Count() > 0
        for each movie in m.catalog
            byKey[VideoRatingId(movie.key)] = movie
        end for
    end if
    shelf = NewShelf("Favorites", LikedVideos(m.ratings,byKey))
    shelf.isFavorites = true
    return shelf
end function

' Delay replacing the shelf until details close. The current file must
' remain playable and reversible even after its last Like is removed.
sub RefreshFavorites()
    old = m.rows[m.favoritesIndex]
    fresh = FavoritesShelf()
    if old.letter > 0 and fresh.buckets[old.letter].Count() > 0 then FilterShelf(fresh,old.letter)
    if old.pos < fresh.items.Count()
        fresh.pos = old.pos
    else if fresh.items.Count() > 0
        fresh.pos = fresh.items.Count()-1
    end if
    m.rows[m.favoritesIndex] = fresh
    m.favoritesDirty = false
end sub

function RatingFailureMessage(attempt as Object) as String
    if m.flushUncertain then return "Saving is paused. Reopen the channel."
    status = m.storageRecords.votes.status
    if status = "Unavailable" then return "Storage is unavailable. Reopen the channel."
    if status = "Corrupt" then return "Ratings could not be read. Rating changes are paused."
    if status = "Unsupported" then return "Saved ratings use an unsupported format. Changes are paused."
    if status = "Unverified" then return "Rating changes could not be verified. Reopen the channel."
    if attempt.capacityBlocked = true then return "There is not enough storage to save this rating."
    if attempt.submitted = true then return "Your rating could not be saved. Reopen the channel."
    return "Your rating could not be saved."
end function

function SaveRating(value as String, attempt = invalid as Dynamic) as Boolean
    id = VideoRatingId(m.active.key)
    if id = "" or m.ratingStore = invalid then return false
    updated = ToggleRating(m.ratings,id,value)
    if attempt <> invalid then attempt.submitted = true
    if not SaveHistory(m.ratingStore, {votes:updated}, "REG108", attempt) then return false
    m.ratings = updated
    m.favoritesDirty = true
    return true
end function

sub PaintPosterRating(card as Object, item as Object)
    badge = card.FindNode("voteBadge")
    value = ""
    if m.ratings.Count() > 0
        file = item.versions[item.choice]
        value = RatingFor(m.ratings, VideoRatingId(file.key))
    end if
    badge.visible = value <> ""
    if not badge.visible then return
    ' Center the thumb in the reflection below the 225px frame edge.
    badge.translation = [62,230]
    badge.uri = "pkg:/images/thumb-up-badge.png"
    if value = "-" then badge.uri = "pkg:/images/thumb-down-badge.png"
end sub

sub PaintRatings()
    current = RatingFor(m.ratings, VideoRatingId(m.active.key))
    offset = m.ui.playButton.width + 16
    m.ui.ratings.translation = [offset,0]
    m.ui.voteHint.visible = m.ui.file.text <> "" and m.detailAction = 0
    m.ui.watched.translation = [offset + 164,0]
    m.ui.playButton.color = "0xCBD6E4FF"
    if m.detailAction = 0 then m.ui.playButton.color = "0x78F4D0FF"
    PaintThumb(m.ui.likeIcon, "up", current = "+", m.detailAction = 1)
    PaintThumb(m.ui.dislikeIcon, "down", current = "-", m.detailAction = 2)
end sub

sub PaintThumb(icon as Object, direction as String, chosen as Boolean, focused as Boolean)
    style = "plain"
    if chosen then style = "rated"
    uri = "pkg:/images/thumb-" + direction + "-" + style + ".png"
    if icon.uri <> uri then icon.uri = uri
    icon.scale = [1,1]
    if focused then icon.scale = [1.5,1.5]
end sub

function HandleRatingKey(key as String) as Boolean
    if key = "down" and m.detailAction = 0
        m.detailAction = 1
    else if key = "right"
        if m.detailAction = 0 and m.ui.file.text <> "" then return false
        if m.detailAction < 2 then m.detailAction += 1
    else if m.detailAction = 0
        return false
    else if key = "left"
        m.detailAction -= 1
    else if key = "up"
        m.detailAction = 0
    else if key = "OK"
        if m.ratingHeld then return true
        m.ratingHeld = true
        value = "+"
        if m.detailAction = 2 then value = "-"
        ' A warning may have been shown earlier for a different operation.
        attempt = {}
        if SaveRating(value, attempt)
            if m.ui.status.text = m.ratingNotice then Notify("")
            m.ratingNotice = invalid
        else
            m.ratingNotice = RatingFailureMessage(attempt)
            Notify(m.ratingNotice)
        end if
    else
        return false
    end if
    PaintRatings()
    return true
end function
