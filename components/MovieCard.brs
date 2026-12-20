sub Init()
    m.cover = m.top.FindNode("cover")
    m.fallback = m.top.FindNode("fallback")
    m.cover.ObserveField("loadStatus", "UpdateFallback")
end sub

sub UpdateFallback()
    m.fallback.visible = m.cover.loadStatus <> "ready"
end sub
