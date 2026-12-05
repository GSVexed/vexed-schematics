-- Reproduce the old retry storm through the actual menu drag and frame callbacks.
local function drag(k,h)
    local window=h.ui.gui:FindFirstChild("Window")
    local header
    for _,child in ipairs(window:GetChildren()) do if child.props.Active then header=child break end end
    assert(header,"Menu header unavailable")
    header.InputBegan:Fire({UserInputType=k.enum.UserInputType.MouseButton1,Position=k.vector(50,50)})
    k.services.UserInputService.InputChanged:Fire({UserInputType=k.enum.UserInputType.MouseMovement,Position=k.vector(180,100)})
    k.services.UserInputService.InputEnded:Fire({UserInputType=k.enum.UserInputType.MouseButton1})
end
local function button(h,title)
    local settings=h.ui.gui.Window:FindFirstChild("Settings")
    for _,child in ipairs(settings:GetChildren()) do if child.props.Text==title then return child end end
    error("Missing utility: "..title)
end
local old=fixture()
local oldAttempts=0
old.env.writefile=function() oldAttempts+=1 error("Simulated unavailable writer") end
local previous=old:load(PREVIOUS_BUNDLE)
drag(old,previous)
for _=1,240 do old:frame(1/60) end
assert(oldAttempts>100,"Previous bundle no longer reproduces the per-frame write retry")
previous.unload()
print("PASS: previous release reproduces "..oldAttempts.." failed preference writes in four seconds after one drag.")

local k=fixture()
local attempts,allowWrites,save=0,false,nil
k.env.writefile=function(name,bytes)
    attempts+=1
    if not allowWrites then error("Simulated unavailable writer") end
    save.MouseButton1Click:Fire()
    k.files[name]=bytes
end
local h=k:load(BUNDLE)
local originalX=h.settings.uiX
drag(k,h)
assert(h.settings.uiX~=originalX,"Manual persistence delayed the actual setting change")
for _=1,600 do k:frame(1/60) end
assert(attempts==0,"Changing preferences caused automatic file I/O")
save=button(h,"Save preferences (lobby)")
save.MouseButton1Click:Fire()
assert(attempts==1 and h.preferencesSaved==false,"Manual save did not report failure")
for _=1,10 do save.MouseButton1Click:Fire() end
for _=1,600 do k:frame(1/60) end
assert(attempts==1,"A failed manual save retried without a fresh eligible click")
k.round.Value="Dalgona" k.services.Workspace.Values.GameStarted.Value=true
for _=1,60 do k:frame(1/60) end
save.MouseButton1Click:Fire()
k.player.OnTeleport:Fire(k.enum.TeleportState.Started)
k.round.Value="" k.services.Workspace.Values.GameStarted.Value=false
for _=1,2400 do k:frame(1/60) end
assert(attempts==1,"Round, teleport or lobby return performed an automatic write")
-- Explicit retry remains available, with no overlapping native calls.
allowWrites=true
save.MouseButton1Click:Fire()
assert(attempts==2 and h.preferencesSaved==true)
assert(k.files["VEXED_INK_SETTINGS_v3.json"] and h.preferencesStatus=="Preferences saved","Successful manual save did not persist")
save.MouseButton1Click:Fire()
assert(attempts==2,"Unchanged preferences were written again")
h.unload()
assert(attempts==2,"Unload performed disk output")
assert(#k.warnings==0,table.concat(k.warnings," | "))
print("PASS: zero automatic writes after edits, failed saves, match transitions, teleport and unload; bounded explicit lobby retry; immediate changes and manual persistence retained.")
