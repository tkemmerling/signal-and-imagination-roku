' History is loaded only after unlock. Absence and unreadable data are distinct.
function HistoryBeforeSetup() as String
    playback = OpenHistorySection("PrivateChannelPlayback")
    ratings = OpenHistorySection("PrivateChannelRatings")
    if playback = invalid or ratings = invalid then return "REG101"
    if playback.Exists("recent") or playback.Exists("watched") or ratings.Exists("votes") then return "REG112"
    return ""
end function

function StorageMessage(code as String) as String
    messages = {
        REG101: "Storage is unavailable. Reopen the channel."
        REG102: "Playback history could not be read. Progress saving is paused."
        REG103: "Watched history could not be read. Watched updates are paused."
        REG104: "Ratings could not be read. Rating changes are paused."
        REG105: "Saved settings use an unsupported format. Updates are paused."
        REG106: "Progress could not be saved. Check available storage."
        REG107: "Watched status could not be saved. Reopen the channel."
        REG108: "Your rating could not be saved. Reopen the channel."
        REG109: "Saved changes could not be verified. Reopen the channel."
        REG110: "Device storage is running low."
        REG111: "Storage is full. Some changes cannot be saved."
        REG112: "Existing settings were found without PIN information. Setup is paused."
    }
    return code + "  " + messages[code]
end function

sub StorageWarning(code as String)
    if m.storageSeen.DoesExist(code) then return
    m.storageSeen[code] = true
    m.storageQueue.Push(code)
    if m.storageQueue.Count() = 1 then ShowStorageWarning()
end sub

function RegistrySeconds(value as Dynamic) as Boolean
    kind = LCase(Type(value))
    if kind <> "integer" and kind <> "longinteger" and kind <> "roint" and kind <> "rointeger" and kind <> "rolonginteger" then return false
    return value >= 5 and value <= 2147483647
end function

function HistoryFormat(slot as String, items as Dynamic) as String
    if Type(items) = "roAssociativeArray" then return "Unsupported"
    if Type(items) <> "roArray" then return "Corrupt"
    seen = {}
    seen.SetModeCaseSensitive()
    if slot = "votes" then pattern = CreateObject("roRegex", "^[+-][0-9a-fA-F]{24}$", "")
    for each item in items
        if slot = "recent"
            if Type(item) <> "roAssociativeArray" then return "Corrupt"
            if GetInterface(item.title, "ifString") = invalid then return "Corrupt"
            if not RegistrySeconds(item.position) then return "Corrupt"
            fields = 3
            if item.DoesExist("duration")
                if not RegistrySeconds(item.duration) then return "Corrupt"
                if item.position >= item.duration then return "Corrupt"
                fields = 4
            end if
            if item.Count() <> fields then return "Unsupported"
            identity = item.key
        else
            identity = item
        end if
        if GetInterface(identity, "ifString") = invalid then return "Corrupt"
        if Len(identity) = 0 then return "Corrupt"
        if slot = "votes"
            if Len(identity) <> 25 or not pattern.IsMatch(identity) then return "Corrupt"
            identity = LCase(Mid(identity,2))
        end if
        if seen.DoesExist(identity) then return "Corrupt"
        seen.AddReplace(identity, true)
    end for
    return "Ready"
end function

function ReadHistory(section as Dynamic, slot as String, failure as String) as Object
    record = {status:"Unavailable", raw:""}
    m.storageRecords[slot] = record
    if section = invalid
        StorageWarning("REG101")
    else if not section.Exists(slot)
        record.status = "Missing"
    else
        raw = section.Read(slot)
        record.status = "Corrupt"
        if GetInterface(raw, "ifString") <> invalid
            if raw <> ""
                items = ParseJson(raw)
                record.status = HistoryFormat(slot, items)
                if record.status = "Ready"
                    record.raw = raw
                    return items
                end if
            end if
        end if
        if record.status = "Unsupported" then failure = "REG105"
        StorageWarning(failure)
    end if
    return []
end function

function HistoryMatches(section as Object, slot as String, raw as String) as Boolean
    if not section.Exists(slot) then return raw = ""
    if raw = "" then return false
    actual = section.Read(slot)
    if GetInterface(actual, "ifString") = invalid then return false
    return actual = raw
end function

function SuspendHistory(changes as Object) as Boolean
    for each slot in changes
        m.storageRecords[slot].status = "Unverified"
    end for
    StorageWarning("REG109")
    return false
end function

' Compare serialized size only as a growth heuristic. Flush and read-back
' remain mandatory even when free space is unknown or the data shrinks.
function SaveHistory(section as Dynamic, changes as Object, failure as String, attempt = invalid as Dynamic) as Boolean
    if section = invalid or m.flushUncertain then return false
    growth = 0
    encoded = {}
    for each slot in changes
        record = m.storageRecords[slot]
        if record.status <> "Ready" and record.status <> "Missing" then return false
        if HistoryFormat(slot, changes[slot]) <> "Ready"
            StorageWarning(failure)
            return false
        end if
        raw = FormatJson(changes[slot])
        if raw = ""
            StorageWarning(failure)
            return false
        end if
        encoded[slot] = raw
        growth += Len(raw) - Len(record.raw)
        if not HistoryMatches(section, slot, record.raw) then return SuspendHistory(changes)
    end for
    space = RegistrySpace()
    if space >= 0 and space <= 4096
        if space = 0
            StorageWarning("REG111")
        else
            StorageWarning("REG110")
        end if
        if space <= 1024 and growth > 0
            if attempt <> invalid then attempt.capacityBlocked = true
            ' Only progress lacks separate feedback when capacity blocks a save.
            if failure = "REG106" then StorageWarning(failure)
            return false
        end if
    end if
    if encoded.Count() = 1
        name = encoded.Keys()[0]
        accepted = section.Write(name, encoded[name])
    else
        accepted = section.WriteMulti(encoded)
    end if
    if not accepted
        StorageWarning(failure)
        return false
    end if
    if not section.Flush()
        ' A later flush could commit pending writes, even from another save.
        m.flushUncertain = true
        return SuspendHistory(changes)
    end if
    for each slot in encoded
        if not HistoryMatches(section, slot, encoded[slot]) then return SuspendHistory(changes)
    end for
    for each slot in encoded
        m.storageRecords[slot] = {status:"Ready", raw:encoded[slot]}
    end for
    return true
end function

sub ShowStorageWarning()
    timer = StorageNode("storageTimer")
    if m.storageTimerObserved = invalid
        timer.ObserveField("fire", "NextStorageWarning")
        m.storageTimerObserved = true
    end if
    StorageNode("storageText").text = StorageMessage(m.storageQueue[0])
    StorageNode("storageBanner").visible = not m.player.visible
    timer.control = "start"
end sub

sub NextStorageWarning()
    banner = StorageNode("storageBanner")
    if banner.visible and not m.player.visible then m.storageQueue.Shift()
    banner.visible = false
    if m.storageQueue.Count() > 0 then ShowStorageWarning()
end sub

' Device adapters. Offline harnesses replace only this section.
function OpenHistorySection(name as String) as Dynamic
    return CreateObject("roRegistrySection", name)
end function

function RegistrySpace() as Integer
    registry = CreateObject("roRegistry")
    if registry = invalid then return -1
    return registry.GetSpaceAvailable()
end function

function StorageNode(id as String) as Object
    return m.top.FindNode(id)
end function
