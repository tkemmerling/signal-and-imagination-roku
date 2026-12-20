sub StartPinEntry()
    m.pad = m.top.FindNode("pinPad")
    m.prompt = m.top.FindNode("pinPrompt")
    m.progress = m.top.FindNode("pinProgress")
    m.status = m.top.FindNode("pinStatus")
    m.settings = CreateObject("roRegistrySection", "PrivateChannelPin")
    m.firstPin = ""
    m.progress.text = "_ _ _ _ _ _"

    if m.settings.Exists("state")
        m.record = ParseJson(m.settings.Read("state"))
        if not HasValidPinRecord(m.record)
            m.prompt.text = "Signal and Imagination is locked."
            m.status.text = "The PIN settings could not be read."
            return
        end if
        m.prompt.text = "Enter your six-digit PIN."
        if PinEntryBlocked() then m.status.text = "Too many attempts. Wait a minute, then try again."
        print "Signal and Imagination PIN unlock required."
    else
        m.record = invalid
        m.prompt.text = "Choose a six-digit PIN."
        print "Signal and Imagination PIN setup required."
    end if

    m.pad.ObserveField("pin", "OnPinChanged")
    m.pad.SetFocus(true)
end sub

function HasValidPinRecord(record as Dynamic) as Boolean
    if Type(record) <> "roAssociativeArray" then return false
    if GetInterface(record.salt, "ifString") = invalid or GetInterface(record.hash, "ifString") = invalid then return false
    return Len(record.salt) = 36 and Len(record.hash) = 64 and record.failures <> invalid and record.blockedUntil <> invalid
end function

sub OnPinChanged()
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

    deviceInfo = CreateObject("roDeviceInfo")
    salt = deviceInfo.GetRandomUUID()
    hash = HashPin(salt, pin)
    if Len(salt) <> 36 or Len(hash) <> 64
        m.prompt.text = "Choose a six-digit PIN."
        m.status.text = "Could not set the PIN. Try again."
        return
    end if
    record = { salt: salt, hash: hash, failures: 0, blockedUntil: 0 }
    if not StorePinRecord(record)
        m.prompt.text = "Choose a six-digit PIN."
        m.status.text = "Could not save the PIN. Try again."
        return
    end if
    m.record = record
    m.top.unlocked = true
end sub

sub CheckPin(pin as String)
    if PinEntryBlocked()
        m.status.text = "Too many attempts. Wait a minute, then try again."
        return
    end if

    if HashPin(m.record.salt, pin) = m.record.hash
        if m.record.failures > 0 or m.record.blockedUntil > 0
            m.record.failures = 0
            m.record.blockedUntil = 0
            if not StorePinRecord(m.record)
                m.status.text = "Could not update the PIN settings. Reopen the channel to try again."
                return
            end if
        end if
        m.top.unlocked = true
        return
    end if

    m.record.failures += 1
    m.status.text = "Incorrect PIN. Try again."
    if m.record.failures >= 5
        m.record.failures = 0
        m.record.blockedUntil = NowInSeconds() + 60
        m.status.text = "Too many attempts. Wait a minute, then try again."
    end if
    if not StorePinRecord(m.record)
        m.status.text = "Could not update the PIN settings. Reopen the channel to try again."
    end if
end sub

function StorePinRecord(record as Object) as Boolean
    if not m.settings.Write("state", FormatJson(record)) then return false
    return m.settings.Flush()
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
