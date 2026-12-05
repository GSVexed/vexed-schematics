-- Birmingham collector bootstrap v1.0.1; passive capture with cross-environment save receipts.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=10780119387 then return end
local player=game:GetService("Players").LocalPlayer
local gui=player and player:FindFirstChildOfClass("PlayerGui")
local existing=gui and gui:FindFirstChild("VexedBVSBridge")
if existing then
    assert(existing:GetAttribute("Owner")=="VEXED_BVS_BRIDGE_V1","Foreign collector bridge refused")
    local control=existing:FindFirstChild("Control")
    if control and control:IsA("BindableFunction") then
        local ok,status=pcall(function() return control:Invoke("status") end)
        if ok and type(status)=="table" and status.running then return status end
    end
end
local capture=loadstring(game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/90c5a58dbb4b5eddbeb18c892138dc1b18aa279e/roblox-tools/bvs-collector-v1.0.0.lua"))()
local p=game:GetService("Players").LocalPlayer
local pg=p and p:FindFirstChildOfClass("PlayerGui")
assert(type(capture)=="table" and capture.running and pg,"Collector did not start")
local b=pg:FindFirstChild("VexedBVSBridge")
if b then assert(b:GetAttribute("Owner")=="VEXED_BVS_BRIDGE_V1","Foreign bridge refused") b:Destroy() end
b=Instance.new("ScreenGui") b.Name="VexedBVSBridge" b.ResetOnSpawn=false b.Enabled=false
b:SetAttribute("Owner","VEXED_BVS_BRIDGE_V1") b:SetAttribute("Session",capture.session) b.Parent=pg
local c=Instance.new("BindableFunction") c.Name="Control" c.Parent=b
c.OnInvoke=function(op,session,n,saved)
 if op=="ack" and session==capture.session then return capture.Acknowledge(session,n,saved) end
 if op=="stop" then capture.Stop("manual") return true end
 if op=="status" then return {schema="BVS_RUNNING_RECEIPT_V1",session=capture.session,version=capture.version,running=capture.running,collecting=capture.collecting,
 latest=capture.ledger.sequence,saved=capture.ledger.acknowledged,bytes=capture.ledger.bytes,coverage=capture.coverage} end
 return false
end
return capture
