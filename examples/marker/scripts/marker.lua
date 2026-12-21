local id = "example.marker"

function ExampleMarker(action)
    if action == "sound" then
        return IncludeScript("@buzz-port/audio", id, "effect", "bell")
    end
    if action == "hide" then
        return IncludeScript("@buzz-port/scene", id, "hide")
    end
    if not IncludeScript("@buzz-port/scene", id, "begin") then return false end
    IncludeScript("@buzz-port/scene", id, "sprite", 1, 0, -180, 2)
    return IncludeScript("@buzz-port/scene", id, "show")
end
