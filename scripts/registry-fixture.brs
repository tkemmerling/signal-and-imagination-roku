' Simulated durable values live on the store. Pending writes are discarded on restart.
sub ResetRegistry()
    m.playbackStore = TestStore()
    m.voteStore = TestStore()
    m.space = 8192
    m.storageTimerObserved = invalid
    m.nodes = {storageText:{},storageBanner:{visible:false},storageTimer:{ObserveField:ObserveStorage, observers:0}}
end sub

sub SeedPlayback(entries as Object)
    ResetRegistry()
    m.playbackStore.recent = FormatJson(entries)
    LoadPlaybackProgress()
end sub

function OpenHistorySection(name as String) as Dynamic
    if name = "PrivateChannelPlayback" then return m.playbackStore
    if name = "PrivateChannelRatings" then return m.voteStore
    return invalid
end function

function RegistrySpace() as Integer
    return m.space
end function

function StorageNode(id as String) as Object
    return m.nodes[id]
end function

sub ObserveStorage(field as String, callback as String)
    if field = "fire" and callback = "NextStorageWarning" then m.observers += 1
end sub

function TestStore() as Object
    return {Write:StoreOne,WriteMulti:StoreMany,Flush:FlushStore,Exists:StoreExists,Read:StoreRead,
        writes:0,flushes:0,reads:0,failWrite:false,failFlush:false,pending:{},fault:"",target:"recent"}
end function

function StoreExists(key as String) as Boolean
    if m.flushes > 0 and key = m.target and m.fault = "missing" then return false
    return m.DoesExist(key)
end function

function StoreRead(key as String) as String
    m.reads += 1
    if m.flushes > 0 and key = m.target
        if m.fault = "stale" then return "[]"
        if m.fault = "corrupt" then return "null"
    end if
    return m[key]
end function

function StoreOne(key as String, value as String) as Boolean
    m.writes += 1
    if m.failWrite then return false
    m.pending[key] = value
    return true
end function

function StoreMany(values as Object) as Boolean
    m.writes += 1
    if m.failWrite then return false
    m.pending.Append(values)
    return true
end function

function FlushStore() as Boolean
    m.flushes += 1
    if m.failFlush then return false
    m.Append(m.pending)
    m.pending = {}
    return true
end function
