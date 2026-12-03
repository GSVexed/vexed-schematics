local checks=0
local function verify(ok,message) checks+=1 check(ok,message) end
local function noErrors(hub)
    local messages={}
    for key,value in pairs(hub.errorMessages) do messages[#messages+1]=key..': '..value end
    verify(next(hub.errors)==nil,'Runtime errors: '..table.concat(messages,'; '))
end
local F=fixture()
local hub=F:load()
verify(hub and hub.active,'complete bundle startup failed: '..json(hub and hub.errorMessages or {}))
verify(hub.version=='2.0.0-rc.33','running version')
verify(hub.evade==nil and hub.cfg.assist.adaptiveEvade==nil,'failed Q input module absent')
verify(not F.httpCount,'embedded helper modules must not download source')
verify(F.queueCount==1 and F.queued:find(SOURCE_HASH,1,true),'teleport uses immutable verified release')
F:step(.05) F:step(1.1) F:step(.05)
noErrors(hub)
for _,page in ipairs({'Overview','Visuals','Combat','Movement','Shield','Camera','Theme'}) do
    F:object("Page_"..page).Activated:Fire()
    F:step(.3)
    noErrors(hub)
end
hub.ui:setVisible(false)
local token=hub.inputs:acquire('skillCheck','Space')
verify(token~=nil,'broker acquisition in active focused round')
hub.ui:setVisible(true)
verify(next(hub.inputs.slots)==nil and not F.downKeys.Space,'opening menu releases key')
hub.ui:setVisible(false)
token=hub.inputs:acquire('abyssCrouch','LeftControl')
verify(token~=nil,'crouch acquisition')
F.focused=false F.services.UserInputService.WindowFocusReleased:Fire()
verify(next(hub.inputs.slots)==nil and not F.downKeys.LeftControl,'focus loss releases crouch')
F.focused=true F.services.UserInputService.WindowFocused:Fire()
F:step(.05)
local humanoid=F.character:FindFirstChildOfClass('Humanoid')
token=hub.inputs:acquire('skillCheck','Space')
verify(token~=nil,'pre-death key acquisition')
humanoid.Health=0 F:step(.05)
verify(not hub:roundActive() and next(hub.inputs.slots)==nil and not F.downKeys.Space,'health-zero releases before IsDead replication')
humanoid.Health=100 F:step(.05)
token=hub.inputs:acquire('parry','MouseButton2')
verify(token~=nil,'mouse broker')
F.player.CharacterRemoving:Fire(F.character)
verify(next(hub.inputs.slots)==nil and not F.downKeys.MouseButton2,'respawn releases mouse')
hub.cfg.camera.zoom=true hub.cfg.camera.fov=true
F:step(1.1)
verify(F.player.CameraMaxZoomDistance==hub.cfg.camera.zoomDistance,'zoom composition')
F.nativeOverride=true F:step(.05)
verify(F.camera.FieldOfView~=hub.cfg.camera.fovValue,'native aim FOV restored')
F.nativeOverride=false
hub.ui:setVisible(true)
F.focus=F.create('TextBox','NumericEditor',hub.ui.gui)
F.downKeys.MouseButton2=true
verify(not hub.cursor:cameraHold(),'editing numeric text does not capture RMB camera')
F.focus=nil F.downKeys.MouseButton2=false
hub.ui:setVisible(false)
F:step(.25)
noErrors(hub)
local stats=hub:GetReport()
verify(stats.performance.frameSamples>0 and stats.performance.modules.visuals,'bounded performance report')
local old=hub
local again=F:load()
verify(not old.active and again.active,'reexecution disposes old complete bundle')
F:step(.1) noErrors(again)
again:Destroy('integration-end') again:Destroy('idempotent')
F:assertClean()
for _,object in ipairs(F.created) do
    if object~=F.game then
        for _,value in pairs(object.values) do
            if type(value)=='table' and value.handlers then
                for _,connection in ipairs(value.handlers) do verify(not connection.Connected,'live signal after unload') end
            end
        end
    end
end
local L=fixture({lobby=true,freeCursor=true})
local lobby=L:load()
verify(lobby.active,'lobby startup')
L:step(1.1) L:step(.25)
verify(not lobby.assist.networkInstalled and not lobby.pallet.capable,'lobby leaves gameplay hooks dormant')
verify(lobby:canEnable({'assist','flashlight'},true),
    'Flashlight preference cannot be armed before native match modules initialise')
verify(not lobby.assist.networkInstalled,'Preconfiguration mounted unsafe lobby network hook')
verify(L.camera.FieldOfView==70 and L.player.CameraMaxZoomDistance==6,'lobby native camera')
L.character:SetAttribute('RoundScriptsActive',true)
L:step(1.1) L:step(1.1)
verify(lobby.pallet.capable and lobby.camera.ready,'round transition attaches native support')
lobby:Destroy() L:assertClean()
local Free=fixture({freeCursor=true})
local freeHub=Free:load()
freeHub.ui:setVisible(false) Free:step(.1)
verify(Free.services.UserInputService.MouseBehavior==enum.MouseBehavior.LockCenter,"hidden round cursor lock applied")
freeHub:Destroy() Free:assertClean()
verify(Free.services.UserInputService.MouseIconEnabled==true,"initial free cursor restored on unload")
local wrong=fixture({wrongGame=true})
verify(wrong:load()==nil and next(wrong.files)==nil and not wrong.queueCount,'full hub excludes other games')
local T=fixture()
local package=assert(T.env.loadstring(BOOTSTRAP))()
local launch=assert(T.env.loadstring(package.make(T.env.VEXED_VD_RELEASE)))
launch()
verify(T.httpCount==1 and T.env.VEXED_VD_HUB and T.env.VEXED_VD_HUB.active,'checksum-verified cold bootstrap')
launch() verify(T.httpCount==1,'single-flight duplicate autoexec')
T.env.VEXED_VD_HUB:Destroy() launch()
verify(T.httpCount==1,'explicit unload stays unloaded')
T:assertClean()
local corrupt=fixture()
local bad=assert(corrupt.env.loadstring(BOOTSTRAP))()
local identity=corrupt.env.VEXED_VD_RELEASE identity.sha256=string.rep('0',64)
assert(corrupt.env.loadstring(bad.make(identity)))()
verify(corrupt.httpCount==1 and corrupt.env.VEXED_VD_HUB==nil,'tampered payload fails before execution')
local U=fixture({wrongGame=true})
local upackage=assert(U.env.loadstring(BOOTSTRAP))()
assert(U.env.loadstring(upackage.make(U.env.VEXED_VD_RELEASE)))()
verify(not U.httpCount and not U.queueCount and next(U.files)==nil,'bootstrap excludes FERAL/Jailbreak before fetch')
print('VD_RC33_FULL_BUNDLE_INTEGRATION=PASS_'..checks)
