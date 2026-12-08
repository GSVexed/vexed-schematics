do
    local kit = fixture()
    kit.game.GameId, kit.game.PlaceId = 1, 1
    kit:load(AUTOEXEC)
    assert(not kit.gui:FindFirstChild("VexedBVSHub") and kit:connectionCount() == 0)
end
do
    local kit = fixture()
    kit.game.GameId, kit.game.PlaceId = 0, 0
    kit.loaded = false
    function kit.game:IsLoaded() return kit.loaded end
    function kit.game.Loaded:Wait()
        kit.loaded = true
        kit.game.GameId, kit.game.PlaceId = 10780119387, 136884392693398
    end
    kit:load(AUTOEXEC)
    local control = kit:control()
    assert(control:Invoke("status").running)
    local connections = kit:connectionCount()
    local separate = setmetatable({}, {__index = kit.env})
    local rerun = assert(loadstring(AUTOEXEC)); setfenv(rerun, separate); rerun()
    assert(kit:control() == control and kit:connectionCount() == connections)
    control:Invoke("unload"); assert(kit:connectionCount() == 0)
end
assert(not string.find(AUTOEXEC, "HttpGet(", 1, true), "Installed autoexec must work without a join-time download")
print("PASS autoexec: early loading, Birmingham-only isolation, no network dependency and duplicate prevention")
