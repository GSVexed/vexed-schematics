-- VEXED / Walls collector bootstrap v2.0.0
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=10771328092 then
    warn("[VEXED WALLS] Wrong experience; collector not started.")
    return
end
local player=game:GetService("Players").LocalPlayer
local pg=player and player:FindFirstChildOfClass("PlayerGui")
local existing=pg and pg:FindFirstChild("VexedWallsBridge")
if existing then
    assert(existing:GetAttribute("Owner")=="VEXED_WALLS_BRIDGE_V1","Foreign Walls collector bridge refused")
    local control=existing:FindFirstChild("Control")
    if control and control:IsA("BindableFunction") then
        local ok,status=pcall(function() return control:Invoke("status") end)
        if ok and type(status)=="table" and status.running then return status end
    end
end
local capture=loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/0c0b2f13e73e0257cfcbc35c198375721a0bb36a/roblox-tools/walls/walls-thorough-collector-v2.0.0.lua"))()
local p=game:GetService("Players").LocalPlayer
local gui=p and p:FindFirstChildOfClass("PlayerGui")
assert(type(capture)=="table" and capture.running and gui,"Walls collector did not start")
local bridge=gui:FindFirstChild("VexedWallsBridge")
if bridge then
    assert(bridge:GetAttribute("Owner")=="VEXED_WALLS_BRIDGE_V1","Foreign Walls bridge refused")
    bridge:Destroy()
end
bridge=Instance.new("ScreenGui")
bridge.Name="VexedWallsBridge"
bridge.ResetOnSpawn=false
bridge.Enabled=false
bridge:SetAttribute("Owner","VEXED_WALLS_BRIDGE_V1")
bridge:SetAttribute("Session",capture.session)
bridge.Parent=gui
local control=Instance.new("BindableFunction")
control.Name="Control"
control.Parent=bridge
control.OnInvoke=function(op,session,n,saved)
    if op=="ack" and session==capture.session then return capture.Acknowledge(session,n,saved) end
    if op=="stop" then capture.Stop("manual") return true end
    if op=="status" then
        return {
            schema="WALLS_RUNNING_RECEIPT_V1",session=capture.session,version=capture.version,
            running=capture.running,collecting=capture.collecting,phase=capture.phase,
            latest=capture.ledger.sequence,saved=capture.ledger.acknowledged,bytes=capture.ledger.bytes,
            coverage=capture.coverage,status=capture.status
        }
    end
    return false
end
return capture
