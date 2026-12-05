local k=fixture()
local safe=k:load(CORE)
local diag=safe.diagnostics()
assert(diag.mode=="SAFE" and diag.loaded==false and diag.settings.ddakjiGuide,"SAFE diagnostics not working")
local downloaded=0
function k.game:HttpGet() downloaded+=1 error("Cancelled load must not fetch") end
local queued
k.env.task.spawn=function(fn) queued=fn end
assert(safe.enable() and safe.busy and queued,"Plugin activation did not start cancellable request")
local pending=safe.loadGeneration
safe.disable()
assert(not safe.busy and safe.loadGeneration>pending and not safe.engine,"Cancelled load retained active state")
queued()
assert(downloaded==0 and safe.engine==nil and safe.mode=="SAFE",
    "Previously cancelled download continued loading after disable")
k.services.UserInputService.InputBegan:Fire({KeyCode=k.enum.KeyCode.RightShift},false)
local window=k.pg:FindFirstChild("VexedInkV4Safe"):FindFirstChild("Window")
assert(window,"Premium UI was not created")
local docsButton
for _,child in ipairs(window:GetChildren()) do
    if child:IsA("TextButton") and child.Text=="Diagnostics" then docsButton=child break end
end
assert(docsButton,"Diagnostics tab was not exposed")
docsButton.MouseButton1Click:Fire()
local settings=window:FindFirstChild("Settings")
assert(settings and #settings:GetChildren()>=10,"Diagnostics section did not render")
local minimal
for _,child in ipairs(settings:GetChildren()) do
    if child:IsA("TextButton") and child.Text=="APPLY MINIMAL PERFORMANCE PRESET" then minimal=child end
end
assert(minimal,"One-click minimum performance preset is missing")
minimal.MouseButton1Click:Fire()
assert(not safe.settings.qte and not safe.settings.pentathlon and
    not safe.settings.overlays and not safe.settings.antiidle,"Minimal preset did not turn off helpers")
safe.shutdown()
assert(not safe.alive and k.env.VEXED_INK_V4==nil)
print("PASS: cancellable plugin activation, lazy diagnostics UI, one-click minimal settings and leak-free shutdown.")
