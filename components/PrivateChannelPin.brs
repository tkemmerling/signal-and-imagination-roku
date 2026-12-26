sub StartPinEntry()
    m.pad = m.top.FindNode("pinPad")
    m.prompt = m.top.FindNode("pinPrompt")
    m.progress = m.top.FindNode("pinProgress")
    m.status = m.top.FindNode("pinStatus")
    m.pinStopped = false
    m.settings = OpenPinSettings()
    m.firstPin = ""
    m.progress.text = "_ _ _ _ _ _"

    if m.settings = invalid
        StopPinEntry("PIN storage is unavailable. Reopen the channel.")
        return
    end if
    if m.settings.Exists("state")
        saved = m.settings.Read("state")
        m.record = invalid
        if saved <> "" then m.record = ParseJson(saved)
        if not HasValidPinRecord(m.record)
            StopPinEntry("PIN settings could not be read. Reopen the channel.")
            return
        end if
        m.prompt.text = "Enter your six-digit PIN."
        if PinEntryBlocked() then m.status.text = "Too many attempts. Wait a minute, then try again."
        print "Signal and Imagination PIN unlock required."
    else
        m.record = invalid
        issue = HistoryBeforeSetup()
        if issue <> ""
            StopPinEntry(StorageMessage(issue))
            return
        end if
        m.prompt.text = "Choose a six-digit PIN."
        print "Signal and Imagination PIN setup required."
    end if

    m.pad.ObserveField("pin", "OnPinChanged")
    m.pad.SetFocus(true)
end sub

function OpenPinSettings() as Dynamic
    return CreateObject("roRegistrySection", "PrivateChannelPin")
end function

sub StopPinEntry(message as String)
    m.pinStopped = true
    m.firstPin = ""
    m.prompt.text = "Signal and Imagination is locked."
    m.status.text = message
end sub

function HasValidPinRecord(record as Dynamic) as Boolean
    if Type(record) <> "roAssociativeArray" then return false
    if GetInterface(record.salt, "ifString") = invalid or GetInterface(record.hash, "ifString") = invalid then return false
    if Len(record.salt) <> 36 or Len(record.hash) <> 64 then return false
    for each counter in [record.failures, record.blockedUntil]
        if not IsPinIntegerType(Type(counter)) then return false
        if counter < 0 then return false
    end for
    return record.failures < 5
end function

' A Roku can report Integer fields as roInteger during array iteration.
function IsPinIntegerType(typeName as String) as Boolean
    kind = LCase(typeName)
    return kind = "integer" or kind = "longinteger" or kind = "roint" or kind = "rointeger" or kind = "rolonginteger"
end function

sub OnPinChanged()
    if m.pinStopped or m.top.unlocked then return
    pin = m.pad.pin
    digits = Len(pin)
    m.progress.text = Left("* * * * * * ", digits * 2) + Left("_ _ _ _ _ _", (6 - digits) * 2)
    if digits <> 6 then return

    m.pad.pin = ""
    if m.record = invalid
        SetUpPin(pin)
    else
        CheckPin(pin)
    end if
end sub

function NewPinSalt() as String
    deviceInfo = CreateObject("roDeviceInfo")
    return deviceInfo.GetRandomUUID()
end function

sub SetUpPin(pin as String)
    if m.firstPin = ""
        m.firstPin = pin
        m.prompt.text = "Enter the same PIN again."
        m.status.text = ""
        return
    end if

    matching = (pin = m.firstPin)
    m.firstPin = ""
    if not matching
        m.prompt.text = "Choose a six-digit PIN."
        m.status.text = "The PINs differed. Try again."
        return
    end if

    ' Recheck before committing setup in case storage changed during entry.
    issue = HistoryBeforeSetup()
    if m.settings.Exists("state") then issue = "REG109"
    if issue <> ""
        StopPinEntry(StorageMessage(issue))
        return
    end if
    salt = NewPinSalt()
    hash = HashPin(salt, pin)
    if Len(salt) <> 36 or Len(hash) <> 64
        m.prompt.text = "Choose a six-digit PIN."
        m.status.text = "Could not set the PIN. Try again."
        return
    end if
    record = { salt: salt, hash: hash, failures: 0, blockedUntil: 0 }
    if StorePinRecord(record) then m.top.unlocked = true
end sub

sub CheckPin(pin as String)
    if PinEntryBlocked()
        m.status.text = "Too many attempts. Wait a minute, then try again."
        return
    end if

    ' Keep the last verified record intact until the replacement reads back.
    candidate = {}
    candidate.Append(m.record)
    if HashPin(m.record.salt, pin) = m.record.hash
        if m.record.failures > 0 or m.record.blockedUntil > 0
            candidate.failures = 0
            candidate.blockedUntil = 0
            if not StorePinRecord(candidate) then return
        end if
        m.top.unlocked = true
        return
    end if

    candidate.failures += 1
    m.status.text = "Incorrect PIN. Try again."
    if candidate.failures >= 5
        candidate.failures = 0
        candidate.blockedUntil = NowInSeconds() + 60
        m.status.text = "Too many attempts. Wait a minute, then try again."
    end if
    StorePinRecord(candidate)
end sub

function StorePinRecord(record as Object) as Boolean
    saveError = "PIN settings could not be saved. Reopen the channel."
    if not HasValidPinRecord(record)
        StopPinEntry(saveError)
        return false
    end if
    encoded = FormatJson(record)
    if encoded = "" or not m.settings.Write("state", encoded)
        StopPinEntry(saveError)
        return false
    end if
    if not m.settings.Flush()
        StopPinEntry(saveError)
        return false
    end if

    ' Immediate verification cannot establish persistence across restarts.
    if m.settings.Exists("state")
        saved = m.settings.Read("state")
        if saved = encoded
            verified = ParseJson(saved)
            if HasValidPinRecord(verified)
                m.record = verified
                return true
            end if
        end if
    end if
    StopPinEntry("PIN settings could not be verified. Reopen the channel.")
    return false
end function

function HashPin(salt as String, pin as String) as String
    digest = CreateObject("roEVPDigest")
    if digest.Setup("sha256") <> 0 then return ""
    data = CreateObject("roByteArray")
    data.FromAsciiString(salt + ":" + pin)
    return digest.Process(data)
end function

function PinEntryBlocked() as Boolean
    return m.record.blockedUntil > NowInSeconds()
end function

function NowInSeconds() as LongInteger
    clock = CreateObject("roDateTime")
    return clock.AsSecondsLong()
end function
