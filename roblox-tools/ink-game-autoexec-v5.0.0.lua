-- Vexed Ink v5.0.0 AUTO autoexec (owned Ink-only bootstrap).
-- Small staged modules, durable per-feature preferences, no ACTIVATE.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
-- Vexed Ink V5 automatic lightweight UI and supervisor.
-- Vexed Ink v4 lightweight SAFE core. No RunService listeners, world indexes or simulated input at startup.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="5.0.0"
local env=type(getgenv)=="function" and getgenv() or _G
local priorHub=env.VEXED_INK_V4
if type(priorHub)=="table" and priorHub.alive and type(priorHub.shutdown)=="function" then
 pcall(priorHub.shutdown)
end
local existing=env.VEXED_INK_V5
if type(existing)=="table" and existing.alive and existing.version==VERSION and existing.job==game.JobId then return existing end
if type(existing)=="table" and existing.alive and type(existing.shutdown)=="function" then
 pcall(existing.shutdown)
end
local legacy=env.VEXED_INK_HUB
if type(legacy)=="table" and legacy.running then
 warn("[VEXED INK] A previous hub is still active. Unload it or fully restart Roblox before loading the new hub.")
 return
end
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local player=Players.LocalPlayer
if not player then warn("[VEXED INK V4] Missing player");return end
local config={
 qte=true,cookie=true,breathing=true,tug=true,recovery=true,balance=true,pentathlon=true,ddakjiGuide=true,
 jump=false,redlight=false,players=0,glass=0,mingle=true,hns=true,roleColours=true,
 hnsNames=true,hnsFocus=0,guards=false,objectNames=true,threats=true,distance=700,
 zoom=false,fovEnabled=false,fov=85,antiidle=false,overlays=false,glassGuide=true,
 visualLimit=8,fearTarget=5,hud=true,autoRun=true
}
local prior=env.VEXED_INK_V5_PREFS or env.VEXED_INK_V4_PREFS
if type(prior)=="table" then
 for k,v in pairs(config) do
  if type(prior[k])==type(v) and (type(v)~="number" or prior[k]==prior[k]) then config[k]=prior[k] end
 end
end
-- Reject stale, corrupt or extreme preferences before any UI or gameplay work.
-- Numbers from an old client must never be allowed to break native properties.
local function limit(key,minValue,maxValue,integer)
 local value=config[key]
 if type(value)~="number" or value~=value or value==math.huge or value==-math.huge then
  value=minValue
 end
 value=math.clamp(value,minValue,maxValue)
 config[key]=integer and math.floor(value+0.5) or value
end
limit("players",0,2,true)
limit("glass",0,2,true)
limit("hnsFocus",0,1,true)
limit("fov",60,110,false)
limit("distance",100,2000,false)
limit("visualLimit",4,24,true)
limit("fearTarget",2,20,false)
-- Configuration is kept in memory only while the current Roblox client is alive.
local state={version=VERSION,job=game.JobId,alive=true,mode="SAFE",message="No gameplay code loaded",settings=config,
 running=true,engine=nil,menuOpen=false,busy=false,loadGeneration=0}
env.VEXED_INK_V5=state
local gui,window,content,summary,button,modeText,tabButtons,hud,statusHud
local open=false
local userToggledMenu=false
local connections={}
local rowConnections={}
local rememberedMouseIcon
-- The supervisor stages separate small verified components; no 100 KB package URL.
local function on(signal,fn)
 local c=signal:Connect(fn)
 connections[#connections+1]=c
 return c
end
local function new(class,parent,props)
 local o=Instance.new(class)
 for key,value in pairs(props or {}) do o[key]=value end
 o.Parent=parent
 return o
end
local C={
 base=Color3.fromRGB(17,21,24),panel=Color3.fromRGB(25,32,35),
 surface=Color3.fromRGB(34,42,45),stroke=Color3.fromRGB(58,73,72),
 mint=Color3.fromRGB(152,230,196),muted=Color3.fromRGB(145,166,168),
 white=Color3.fromRGB(236,243,239),orange=Color3.fromRGB(239,177,123)}
local function corners(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r)}) end
local function label(parent,txt,pos,size,textSize,color)
 return new("TextLabel",parent,{Text=txt,Position=UDim2.fromOffset(pos[1],pos[2]),
  Size=UDim2.fromOffset(size[1],size[2]),BackgroundTransparency=1,
  TextColor3=color or C.white,Font=Enum.Font.Gotham,TextSize=textSize or 12,
  TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
end
local function disable()
 if not state.engine then state.mode="SAFE" state.message="Gameplay code not loaded" return end
 local engine=state.engine
 state.engine=nil
 pcall(function() engine:stop() end)
 state.mode="SAFE" state.message="All gameplay helpers unloaded"
end
function state.publish(mode,message)
 if not state.alive then return end
 state.mode=tostring(mode or state.mode):upper()
 state.message=tostring(message or state.message):sub(1,160)
 if summary then summary.Text=state.message end
 if modeText then
  modeText.Text="INK DEFINITIVE  /  "..state.mode
  modeText.TextColor3=state.mode=="SAFE" and C.mint or state.mode=="ACTIVE" and C.orange or C.muted
 end
 if button then
  button.Text=config.autoRun and "AUTO ON  ·  PAUSE ALL HELPERS" or "AUTO OFF  ·  RESUME HELPERS"
  button.BackgroundColor3=config.autoRun and C.mint or C.orange
 end
 if hud then hud.Visible=(not state.menuOpen) and config.hud and state.engine~=nil and state.engine.running==true end
 if statusHud then statusHud.Text=state.message end
end
function state.disable()
 config.autoRun=false
 disable()
 state.publish("paused","Automatic helpers paused · saved switches preserved")
 if type(state.savePreferences)=="function" then state.savePreferences() end
end
function state.enable()
 if not state.alive then return false end
 config.autoRun=true
 state.publish("armed","Automatic helpers enabled · no button press needed in matches")
 if type(state.savePreferences)=="function" then state.savePreferences() end
 return true
end
local entries={
 Assist={
  {"qte","Fight / QTE","Native button-ring timing"},
  {"cookie","Dalgona Tracing","Follow observed cookie points"},
  {"breathing","Fear Recovery","Breathe with native fear bar"},
  {"tug","Tug of War","Native circle / rhythm checks"},
  {"recovery","Lunchbox Recovery","Read actual recovery timing"},
  {"balance","Jump Rope Balance","Steady the native prompt"},
  {"pentathlon","Pentathlon","Gonggi · Stone · Top · Jegi"},
  {"ddakjiGuide","Ddakji Coach","Power-meter guidance; manual aim"},
  {"jump","Auto Jump","Experimental rope timing · OFF"},
  {"redlight","Red Light Brake","Experimental input lock · OFF"}
 },
 World={
  {"overlays","World Outlines","Master outline visibility"},
  {"players","Player Outlines","OFF / OUTLINE / + NAME",3},
  {"glass","Glass Bridge Evidence","OFF / OUTLINE / + LABEL",3},
  {"glassGuide","Next Glass Panel","Use replicated evidence only"},
  {"mingle","Mingle Guidance","Current occupancy estimates"},
  {"hns","Hide & Seek Intel","Live doors · keys · exits"},
  {"hnsFocus","Role Target Filter","ALL / OPPOSING",2},
  {"guards","Guard Outlines","Optional guard targets"},
  {"threats","Threat Awareness","Nearby threats and cooldowns"}
 },
 System={
  {"hud","Compact Match HUD","Visible only while helpers active"},
  {"zoom","Extended Camera Zoom","Opt-in · native camera preserved"},
  {"fovEnabled","Custom Field of View","Only in normal third person"},
  {"antiidle","Idle Protection","No held-input idle automation"},
  {"roleColours","HNS Role Colours","Contrast hunters and hiders"},
  {"hnsNames","HNS Minimal Names","Only nearby role identifiers"},
  {"objectNames","Objective Labels","Show native door / exit labels"}
 }
}
local tuning={
 {"distance","Overlay distance",100,2000,100," studs"},
 {"visualLimit","Maximum player outlines",4,24,2," players"},
 {"fearTarget","Fear breathing trigger",2,20,1,"%"},
 {"fov","Custom FOV angle",60,110,5,"°"}
}
local activeTab="Overview"
local function snapshot()
 local info={version=VERSION,mode=state.mode,message=state.message,loaded=state.engine~=nil,
  menuOpen=state.menuOpen,clock=os.clock(),settings={}}
 for key,value in pairs(config) do if type(value)=="boolean" or type(value)=="number" then info.settings[key]=value end end
 if state.engine and state.engine.running and type(state.engine.diagnostics)=="function" then
  local ok,result=pcall(function() return state.engine:diagnostics() end)
  if ok and type(result)=="table" then info.gameplay=result end
 end
 return info
end
function state.diagnostics() return snapshot() end
local function rememberSettings()
 env.VEXED_INK_V5_PREFS=table.clone(config)
 if type(state.savePreferences)=="function" then state.savePreferences() end
end
local function applyPreset(mode)
 if mode=="Minimal" then
  for _,key in ipairs({"qte","cookie","breathing","tug","recovery","balance","pentathlon","jump",
   "redlight","overlays","zoom","fovEnabled","antiidle","threats","hns","mingle","ddakjiGuide"}) do config[key]=false end
  config.players=0 config.glass=0
 elseif mode=="Balanced" or mode=="Full" then
  for _,key in ipairs({"qte","cookie","breathing","tug","recovery","balance","pentathlon",
   "ddakjiGuide","mingle","hns","roleColours","hnsNames","objectNames","threats","glassGuide"}) do config[key]=true end
  config.jump=false config.redlight=false config.antiidle=false
  config.zoom=false config.fovEnabled=false config.guards=false config.hnsFocus=0
  config.overlays=mode=="Full"
  config.players=mode=="Full" and 1 or 0
  config.glass=mode=="Full" and 1 or 0
  config.visualLimit=8
 end
 rememberSettings()
end
local function miniBadge(parent,textValue,x,y,w,c)
 local pill=new("Frame",parent,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,24),
  BackgroundColor3=C.surface,BorderSizePixel=0})
 corners(pill,7)
 label(pill,textValue,{9,3},{w-17,19},10,c or C.mint).Font=Enum.Font.GothamBold
 return pill
end
local function sectionCard(index,title,description)
 local card=new("Frame",content,{Name="Card"..index,LayoutOrder=index,Size=UDim2.fromOffset(258,74),
   BackgroundColor3=C.panel,BorderSizePixel=0})
 corners(card,10)
 new("UIStroke",card,{Color=C.stroke,Thickness=0.7,Transparency=0.47})
 label(card,title,{12,9},{148,20},12,C.white).Font=Enum.Font.GothamBold
 label(card,description,{12,35},{232,21},10,C.muted)
 return card
end
local function dashboardButton(textValue,order,fn)
 local b=new("TextButton",content,{LayoutOrder=order,Name="Action"..order,Size=UDim2.fromOffset(258,74),
  Text=textValue,Font=Enum.Font.GothamBold,TextSize=11,TextColor3=C.white,
  BackgroundColor3=C.surface,BorderSizePixel=0,AutoButtonColor=true})
 corners(b,10)
 new("UIStroke",b,{Color=C.stroke,Thickness=1,Transparency=0.48})
 rowConnections[#rowConnections+1]=b.MouseButton1Click:Connect(fn)
 return b
end
local function drawTab(name)
 if not content then return end
 activeTab=name
 for _,con in ipairs(rowConnections) do pcall(function() con:Disconnect() end) end
 rowConnections={}
 for _,child in ipairs(content:GetChildren()) do
  if child:IsA("GuiObject") then child:Destroy() end
 end
 if name=="Overview" or name=="Diagnostics" then
  local info=snapshot()
  local engine=info.gameplay or {}
  local q=engine.qte or {}
  local ck=engine.checks or {}
  local nav=engine.navigation or {}
  local world=engine.world or {}
  local data
  if name=="Overview" then
   data={
    {"SESSION",info.mode.."  /  "..(config.autoRun and "Automatic ON" or "Automatic paused")},
    {"ROUND",tostring(engine.round or (state.ready and "Waiting for live round" or "Preparing components"))},
    {"FRAME GUARD",info.loaded and (math.floor((engine.maxCycleMs or 0)*10+0.5)/10).."ms peak scheduler" or "No gameplay calls in lobby"},
    {"QTE PROGRESS",info.loaded and (tostring(q.detected or 0).." assisted · "..tostring(q.passes or 0).." local passes") or "Awaiting activation"},
    {"DALGONA",info.loaded and (engine.cookie and engine.cookie.status or "Waiting") or "Native cookie assistant OFF"},
    {"WORLD INDEX",info.loaded and (tostring(world.hnsIndex or 0).." doors · "..tostring(world.glassIndex or 0).." panels") or "Idle when no round"}
   }
  else
   local errors=0
   for _,value in pairs(engine.errors or {}) do if type(value)=="number" then errors+=value end end
   data={
    {"MODE",info.mode.." · "..(info.loaded and "Helpers live" or "SAFE only")},
    {"CURRENT ROUND",tostring(engine.round or "Not monitored in SAFE")},
    {"FRAME PEAK",tostring(math.floor((engine.maxFrameMs or 0)+0.5)).." ms · max observed"},
    {"SCHEDULER",tostring(engine.ticks or 0).." ticks · "..tostring(engine.slowCycles or 0).." slow"},
    {"INPUT",tostring(engine.input or "No simulated input")},
    {"ERRORS",tostring(errors).." guarded faults"},
    {"FIGHT QTE",tostring(q.status or "Not active")},
    {"DALGONA",tostring(engine.cookie and engine.cookie.status or "Not active")},
    {"TUG OF WAR",tostring(ck.tug or "Not active")},
    {"PENTATHLON",tostring(ck.pentathlon or "Not active")},
    {"MINGLE",tostring(nav.mingle or "Not active")},
    {"HIDE & SEEK",tostring(nav.hns or "Not active")},
    {"GLASS BRIDGE",tostring(engine.glass and engine.glass.status or "Not active")},
    {"ACTIVE OUTLINES",tostring(world.playerLimit or 0).." max"},
    {"AUTOMATIC",config.autoRun and "ON · watching round state" or "OFF · manual pause"},
    {"COMPONENTS",tostring(state.loadedParts or 0).."/13 staged"},
    {"PREFERENCES",tostring(state.saveStatus or "Checking disk")},
    {"PREVIOUS FREEZE",tostring(state.freezeReport or "No recorded incident")},
    {"LAST RECORDED ERROR",tostring(state.freezeLastError or "None")},
    {"CURRENT SECTION",tostring(state.liveAdapter or "None")},
    {"TRACE SAVING",tostring(state.traceStorage or "Checking storage")},
    {"RECOVERY",state.priorInterrupted and "Previous interruption noted · auto still ON" or "Automatic startup enabled"}
   }
  end
  for i,pair in ipairs(data) do sectionCard(i,pair[1],pair[2]) end
  if name=="Overview" then
   dashboardButton("BALANCED · ASSISTS ONLY",60,function() applyPreset("Balanced");drawTab("Overview") end)
   dashboardButton("FULL · OUTLINE HUD",61,function() applyPreset("Full");drawTab("Overview") end)
   dashboardButton("MINIMUM · ZERO ASSISTS",62,function() applyPreset("Minimal");drawTab("Overview") end)
   dashboardButton("SHOW LIVE DIAGNOSTICS",63,function() drawTab("Diagnostics") end)
  else
   dashboardButton("REFRESH SESSION STATUS",70,function() drawTab("Diagnostics") end)
   dashboardButton("COPY DIAGNOSTICS · ON DEMAND",71,function()
    local fn=env.setclipboard or setclipboard
    if type(fn)=="function" then
     local ok,body=pcall(function()return game:GetService("HttpService"):JSONEncode(state.diagnostics()) end)
     if ok and type(body)=="string" and #body<8192 then pcall(fn,body) end
    end
   end)
   dashboardButton("APPLY BALANCED ASSISTS PRESET",72,function() applyPreset("Balanced");drawTab("Diagnostics") end)
   dashboardButton("APPLY MINIMAL PERFORMANCE PRESET",73,function() applyPreset("Minimal");drawTab("Diagnostics") end)
   dashboardButton("PAUSE / RESUME ALL HELPERS",74,function()
    if config.autoRun then state.disable() else state.enable() end
    drawTab("Diagnostics")
   end)
  end
 elseif name=="Tuning" then
  for i,spec in ipairs(tuning) do
   local key,title,lower,upper,step,suffix=unpack(spec)
   local card=sectionCard(i,title,"")
   local minus=new("TextButton",card,{Text="−",Position=UDim2.fromOffset(12,40),
    Size=UDim2.fromOffset(28,24),BackgroundColor3=C.surface,TextColor3=C.white,
    Font=Enum.Font.GothamBold,TextSize=17,BorderSizePixel=0})
   corners(minus,6)
   local number=label(card,"",{49,42},{150,22},12,C.mint)
   number.Font=Enum.Font.GothamBold
   local plus=new("TextButton",card,{Text="+",Position=UDim2.fromOffset(212,40),
    Size=UDim2.fromOffset(28,24),BackgroundColor3=C.surface,TextColor3=C.white,
    Font=Enum.Font.GothamBold,TextSize=17,BorderSizePixel=0})
   corners(plus,6)
   local function update() number.Text=tostring(config[key])..suffix end
   rowConnections[#rowConnections+1]=minus.MouseButton1Click:Connect(function()
    config[key]=math.clamp(config[key]-step,lower,upper) rememberSettings() update()
   end)
   rowConnections[#rowConnections+1]=plus.MouseButton1Click:Connect(function()
    config[key]=math.clamp(config[key]+step,lower,upper) rememberSettings() update()
   end)
   update()
  end
  sectionCard(20,"PERFORMANCE BUDGET","Only bounded nearby objects are rendered")
  sectionCard(21,"CAMERA SAFETY","Custom settings restore on disable")
 else
  for index,item in ipairs(entries[name] or {}) do
   local key,title,description,options=item[1],item[2],item[3],item[4]
   local card=sectionCard(index,title,description)
   local switch=new("TextButton",card,{Position=UDim2.fromOffset(163,9),
    Size=UDim2.fromOffset(81,27),BackgroundColor3=C.surface,BorderSizePixel=0,
    Font=Enum.Font.GothamBold,TextSize=10,TextColor3=C.mint,AutoButtonColor=false})
   corners(switch,7)
   local function refresh()
    local value=config[key]
    if options==3 then switch.Text=({"OFF","OUTLINE","+NAMES"})[(value or 0)+1]
    elseif options==2 then switch.Text=({"ALL","TARGETS"})[(value or 0)+1]
    else switch.Text=value and "ON" or "OFF" end
    local onValue=value==true or type(value)=="number" and value>0
    switch.BackgroundColor3=onValue and C.mint or C.surface
    switch.TextColor3=onValue and C.base or C.muted
   end
   rowConnections[#rowConnections+1]=switch.MouseButton1Click:Connect(function()
    if options then config[key]=(config[key]+1)%options else config[key]=not config[key] end
    if (key=="players" or key=="glass") and type(config[key])=="number" and config[key]>0 then config.overlays=true end
    rememberSettings() refresh()
    if hud then hud.Visible=not state.menuOpen and config.hud and state.engine~=nil end
   end)
   refresh()
  end
 end
 for tab,control in pairs(tabButtons or {}) do
  local current=tab==name
  control.BackgroundColor3=current and C.surface or C.panel
  control.TextColor3=current and C.mint or C.muted
 end
end
local function buildUI()
 if gui then return end
 local parent=player:FindFirstChildOfClass("PlayerGui")
 if not parent then return end
 gui=new("ScreenGui",parent,{Name="VexedInkV4Safe",ResetOnSpawn=false,
  IgnoreGuiInset=true,DisplayOrder=124,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
 local W,H=770,646
 local camera=game:GetService("Workspace").CurrentCamera
 local viewport=(camera and camera.ViewportSize) or Vector2.new(1920,1080)
 local scale=math.clamp(math.min((viewport.X-26)/W,(viewport.Y-26)/H),0.52,1)
 window=new("Frame",gui,{Name="Window",Active=true,Size=UDim2.fromOffset(W,H),
  Position=UDim2.fromOffset(math.max(8,(viewport.X-W*scale)/2),math.max(8,(viewport.Y-H*scale)/2)),
  BackgroundColor3=C.base,BorderSizePixel=0})
 corners(window,15)
 new("UIStroke",window,{Color=C.stroke,Thickness=1})
 new("UIScale",window,{Scale=scale})
 local sidebar=new("Frame",window,{Name="Navigation",Size=UDim2.fromOffset(179,H),
  BackgroundColor3=C.panel,BorderSizePixel=0})
 corners(sidebar,15)
 new("Frame",window,{Name="SidebarDivider",Position=UDim2.fromOffset(178,1),
  Size=UDim2.fromOffset(1,H-2),BackgroundColor3=C.stroke,BorderSizePixel=0})
 local accent=new("Frame",sidebar,{Name="Accent",Position=UDim2.fromOffset(17,22),
  Size=UDim2.fromOffset(38,4),BackgroundColor3=C.mint,BorderSizePixel=0})
 corners(accent,2)
 label(sidebar,"VEXED",{17,39},{143,24},23,C.white).Font=Enum.Font.GothamBold
 label(sidebar,"INK / DEFINITIVE",{18,67},{147,21},11,C.mint).Font=Enum.Font.GothamBold
 label(sidebar,"SURVIVAL SYSTEM",{17,101},{150,15},10,C.muted)
 label(sidebar,"BUILD "..VERSION,{17,117},{145,15},9,C.mint)
 tabButtons={}
 local names={"Overview","Assist","World","System","Tuning","Diagnostics"}
 local display={Overview="OVERVIEW",Assist="ASSISTS",World="WORLD INTEL",
  System="SYSTEM",Tuning="TUNING",Diagnostics="DIAGNOSTICS"}
 for i,tab in ipairs(names) do
  local b=new("TextButton",window,{Name="Tab"..tab,Text=display[tab],
   Position=UDim2.fromOffset(13,136+(i-1)*49),Size=UDim2.fromOffset(152,39),
   BackgroundColor3=C.panel,BorderSizePixel=0,TextXAlignment=Enum.TextXAlignment.Left,
   TextColor3=C.muted,Font=Enum.Font.GothamBold,TextSize=11,AutoButtonColor=false})
  corners(b,8)
  local pad=new("UIPadding",b,{PaddingLeft=UDim.new(0,13)})
  tabButtons[tab]=b
  on(b.MouseButton1Click,function() drawTab(tab) end)
 end
 label(sidebar,"INPUT SAFE",{18,524},{147,19},11,C.mint).Font=Enum.Font.GothamBold
 label(sidebar,"No gameplay input in SAFE",{18,545},{150,40},10,C.muted)
 label(sidebar,"RIGHT CTRL   /   MENU",{18,594},{150,18},10,C.white).Font=Enum.Font.GothamBold
 label(sidebar,"END   /   UNLOAD ALL",{18,613},{150,18},10,C.muted)
 local mainLeft=202
 label(window,"SURVIVAL CONTROL CENTER",{mainLeft,20},{520,27},22,C.white).Font=Enum.Font.GothamBold
 label(window,"Always-on controls · saved preferences · staged low-load engine",{mainLeft,51},{536,21},11,C.muted)
 miniBadge(window,"CLIENT-SIDE / OPT-IN",mainLeft,85,182,C.mint)
 modeText=label(window,"SAFE",{mainLeft+195,88},{340,22},12,C.mint)
 summary=label(window,"No gameplay code loaded",{mainLeft,116},{534,21},11,C.muted)
 button=new("TextButton",window,{Name="MasterGameplay",Text="AUTO ON · PAUSE ALL HELPERS",Position=UDim2.fromOffset(mainLeft,147),
  Size=UDim2.fromOffset(534,40),BackgroundColor3=C.mint,TextColor3=C.base,
  Font=Enum.Font.GothamBold,TextSize=13,BorderSizePixel=0,AutoButtonColor=false})
 corners(button,9)
 on(button.MouseButton1Click,function()
  if config.autoRun then state.disable() else state.enable() end
 end)
 label(window,"MODULE CONTROLS  /  SELECT A SECTION",{mainLeft,197},{520,22},10,C.muted).Font=Enum.Font.GothamBold
 content=new("ScrollingFrame",window,{Name="Settings",Position=UDim2.fromOffset(mainLeft,224),
  Size=UDim2.fromOffset(538,364),BackgroundTransparency=1,BorderSizePixel=0,
  ScrollBarThickness=3,ScrollBarImageColor3=C.stroke,
  AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.fromOffset(0,0)})
 new("UIGridLayout",content,{SortOrder=Enum.SortOrder.LayoutOrder,
  CellSize=UDim2.fromOffset(258,74),CellPadding=UDim2.fromOffset(9,9)})
 label(window,"AUTO STARTS IN ROUNDS · LOBBY STAYS LIGHTWEIGHT · NO GUARANTEED WINS",{mainLeft,604},{528,17},10,C.muted)
 local close=new("TextButton",window,{Name="Close",Text="×",Position=UDim2.fromOffset(728,16),
  Size=UDim2.fromOffset(28,29),Font=Enum.Font.GothamBold,TextSize=23,
  TextColor3=C.muted,BackgroundTransparency=1})
 on(close.MouseButton1Click,function() state.setMenu(false) end)
 -- One-time drag connections, not a render/update loop.
 local dragging=false
 local origin,initial
 on(window.InputBegan,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 and window.Visible
   and event.Position.Y<=window.AbsolutePosition.Y+76*scale then
   dragging=true origin=event.Position initial=window.Position
  end
 end)
 on(Input.InputChanged,function(event)
  if not dragging or event.UserInputType~=Enum.UserInputType.MouseMovement then return end
  local delta=event.Position-origin
  window.Position=UDim2.fromOffset(
   math.clamp(initial.X.Offset+delta.X,4,math.max(4,viewport.X-W*scale-4)),
   math.clamp(initial.Y.Offset+delta.Y,4,math.max(4,viewport.Y-H*scale-4)))
 end)
 on(Input.InputEnded,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
 end)
 hud=new("Frame",gui,{Name="MatchHUD",AnchorPoint=Vector2.new(0,1),
  Position=UDim2.new(0,18,1,-18),Size=UDim2.fromOffset(370,51),
  BackgroundColor3=C.base,BackgroundTransparency=0.1,BorderSizePixel=0,Visible=false})
 corners(hud,10)
 new("UIStroke",hud,{Color=C.stroke,Thickness=1})
 local htag=label(hud,"VEXED INK  /  ACTIVE",{10,7},{340,17},11,C.mint)
 htag.Font=Enum.Font.GothamBold
 statusHud=label(hud,"Waiting for current round",{10,27},{344,17},10,C.muted)
 drawTab(activeTab)
 state.publish(state.mode,state.message)
end
function state.setMenu(value)
 if not state.alive then return end
 if value then buildUI() end
 if value and state.engine and type(state.engine.pauseInput)=="function" then
  pcall(function() state.engine:pauseInput() end)
 end
 open=value
 state.menuOpen=value
 if window then window.Visible=value end
 if hud then hud.Visible=(not value) and config.hud and state.engine~=nil and state.engine.running==true end
 if value then
  if rememberedMouseIcon==nil then rememberedMouseIcon=Input.MouseIconEnabled end
  Input.MouseIconEnabled=true
 elseif rememberedMouseIcon~=nil then
  Input.MouseIconEnabled=rememberedMouseIcon
  rememberedMouseIcon=nil
 end
end
function state.shutdown()
 if not state.alive then return end
 if state.stopAuto then pcall(state.stopAuto) end
 disable()
 state.setMenu(false)
 state.alive=false
 for _,con in ipairs(rowConnections) do pcall(function() con:Disconnect() end) end
 rowConnections={}
 for _,con in ipairs(connections) do pcall(function() con:Disconnect() end) end
 connections={}
 if gui then gui:Destroy() gui=nil hud=nil statusHud=nil end
 if env.VEXED_INK_V5==state then env.VEXED_INK_V5=nil end
end
on(Input.InputBegan,function(event,processed)
 if not state.alive or processed or Input:GetFocusedTextBox() then return end
 if event.KeyCode==Enum.KeyCode.RightControl then
  userToggledMenu=true
  state.setMenu(not open)
 elseif event.KeyCode==Enum.KeyCode.End then state.shutdown() end
end)
-- Show the menu at join as previous hubs did. Only lightweight UI is created;
-- the feature engine remains completely unloaded until the user clicks ACTIVATE.
-- Do this once, after PlayerGui becomes ready: no frame polling or world scanning.
task.defer(function()
 if not state.alive or userToggledMenu then return end
 local parent=player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui",8)
 if not parent or not state.alive or userToggledMenu then return end
 local ok,err=pcall(function() state.setMenu(true) end)
 if not ok then
  state.menuOpen=false
  open=false
  warn("[VEXED INK V4] Menu startup failed: "..tostring(err):sub(1,120))
 end
end)
print("[VEXED INK V5] Menu ready · automatic supervisor stages small modules and preserves user settings.")
-- V5_CONTROLLER_FOLLOWS
-- VEXED / INK 5 automatic supervisor. Imported at the end of SAFE UI source.
-- One slow Heartbeat monitor and bounded staggered module loading. No all-at-once
-- compilation or gameplay input in the lobby. No user ACTIVATE action.
local VERSION_COMPONENT="5.0.0"
local SETTINGS_PATH="VEXED_INK_SETTINGS_V5.json"
local SAFETY_PATH="VEXED_INK_V5_LAST_START.flag"
local TRACE_PATH="VEXED_INK_V5_TRACE.txt"
local FAULT_PATH="VEXED_INK_V5_LAST_FAULT.txt"
-- No RunService hook is created by the always-on supervisor.
local Http=game:GetService("HttpService")
local World=game:GetService("Workspace")
local moduleCommit="d07c53212c014710b7602ae91169e143c7e86c49"
local moduleRoot="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..moduleCommit.."/roblox-tools/ink-game-v5-components/"
local loadNames={"U","Logic","Index","Sender","Context","QTE","Cookie","Checks","Assists","Navigation","Glass","Visuals","Engine"}
local modules={}
local moduleIndex=0
local revision=0
local restoreStatus="Not checked"
local latestStatus="Settings in memory"
local generation=0
local autoAttempts=0
local lastPoll=-20
local matched=false
local roundName=""
local runCon=nil -- unused; timers self-cancel at shutdown
local stageFails=0
state.loadedParts=0
state.ready=false
state.saveStatus="Not checked"
state.recoveryBlock=false
state.moduleError=nil
state.autoStarted=false
state.freezeReport="No recorded incident"
state.freezeLastError="None"
state.freezeTrace=nil
state.freezePrevious=nil
state.freezeSuspect=nil
state.traceStorage="Not checked"
state.liveAdapter="None"
local function storageFunction(name)
 local fn=env[name]
 if type(fn)~="function" then fn=_G[name] end
 return type(fn)=="function" and fn or nil
end
local function writeSmall(path,value)
 local write=storageFunction("writefile")
 if not write or type(value)~="string" or #value>4096 then return false end
 local ok=pcall(write,path,value)
 return ok
end
local function readSmall(path)
 local read=storageFunction("readfile")
 if not read then return nil,"Executor has no readfile" end
 local ok,value=pcall(read,path)
 if not ok or type(value)~="string" then return nil,"No stored file yet" end
 if #value>4096 then return nil,"Stored file oversized" end
 return value,nil
end
-- Crash-surviving local breadcrumbs. The ring only records section
-- transitions, not every frame. "Entered but not completed" is a clue,
-- never proof that a specific function froze the game.
local traceRows={}
local traceLast=-100
local adapterWritten=nil
local function safePart(value,maxLength)
 return tostring(value or "unknown"):gsub("[^%w_%-]","_"):sub(1,maxLength or 38)
end
local function parseRow(line)
 if type(line)~="string" then return nil end
 local phase,section,step,round,time=line:match("^INK5|([%w_%-]+)|([%w_%-]+)|([%w_%-]+)|([%w_%-]+)|(%d+)$")
 if not phase or (phase~="enter" and phase~="ok" and phase~="error") or
   #section>40 or #step>40 or #round>40 or #time>11 then return nil end
 return {phase=phase,section=section,step=step,round=round,time=tonumber(time)}
end
local function restoreTrace()
 local raw=readSmall(TRACE_PATH)
 if not raw then
  state.traceStorage="No earlier trace"
  return
 end
 local lines={}
 for line in raw:gmatch("[^\r\n]+") do
  local row=parseRow(line)
  if row then lines[#lines+1]=row end
 end
 local prev=lines[#lines]
 state.freezePrevious=prev
 if prev then
  if prev.phase=="enter" or prev.phase=="error" then
   local kind=prev.phase=="error" and "Recorded error" or "Unfinished operation"
   state.freezeSuspect=prev.section
   state.freezeReport=kind..": "..prev.section.." / "..prev.step.." ("..prev.round..")"
   writeSmall(FAULT_PATH,raw)
  else
   state.freezeReport="Last operation completed: "..prev.section.." / "..prev.step
  end
 end
end
local function checkpoint(section,step,phase,round)
 local item={phase=phase,section=safePart(section,40),step=safePart(step,40),
  round=safePart(round or roundName,40),time=os.time()}
 local row=("INK5|%s|%s|%s|%s|%d"):format(item.phase,item.section,item.step,item.round,item.time)
 traceRows[#traceRows+1]=row
 while #traceRows>18 do table.remove(traceRows,1) end
 state.freezeTrace=item
 local journal=table.concat(traceRows,"\n")
 local saved=writeSmall(TRACE_PATH,journal)
 state.traceStorage=saved and "Local trace saved" or "File API unavailable · session only"
 if phase=="error" then
  state.freezeLastError="Recorded "..item.section.." / "..item.step
  state.freezeReport="Raised error: "..item.section.." / "..item.step
  state.freezeSuspect=item.section
  -- Keep the evidence even if later components load successfully.
  writeSmall(FAULT_PATH,journal)
 end
 return saved
end
local function adapterEnter(name)
 local normalized=safePart(name,30)
 state.liveAdapter=normalized
 local now=os.clock()
 -- Max one sampled operation each three seconds. The expensive disk path
 -- never runs on each Heartbeat.
 if now-traceLast>=3 then
  traceLast=now
  adapterWritten=normalized
  checkpoint("Adapter_"..normalized,"callback","enter",roundName)
 end
end
local function adapterExit(name,ok,elapsed)
 local normalized=safePart(name,30)
 if not ok then
  state.freezeLastError="Adapter "..normalized.." raised an error"
  checkpoint("Adapter_"..normalized,"callback","error",roundName)
 elseif adapterWritten==normalized then
  adapterWritten=nil
  checkpoint("Adapter_"..normalized,"callback","ok",roundName)
 end
end
state.faultRecorder={enter=adapterEnter,leave=adapterExit,
 checkpoint=function(section,step,phase,round)
  return checkpoint(section,step,phase,round or roundName)
 end}
restoreTrace()

local function validateSaved(saved)
 if type(saved)~="table" or saved.schema~="VEXED_INK_PREFS_V5" or type(saved.settings)~="table" then return false end
 local edited=false
 for key,value in pairs(config) do
  local proposed=saved.settings[key]
  if type(proposed)==type(value) and (type(value)~="number" or (proposed==proposed and proposed>-math.huge and proposed<math.huge)) then
   config[key]=proposed edited=true
  end
 end
 -- Never trust unbounded numbers or NaN from an executor settings file.
 limit("players",0,2,true) limit("glass",0,2,true) limit("hnsFocus",0,1,true)
 limit("fov",60,110,false) limit("distance",100,2000,false)
 limit("visualLimit",4,24,true) limit("fearTarget",2,20,false)
 return edited
end
local function restoreSaved()
 local raw,issue=readSmall(SETTINGS_PATH)
 if not raw then
  state.saveStatus=issue or "Using defaults"
  return
 end
 local ok,value=pcall(function() return Http:JSONDecode(raw) end)
 if ok and validateSaved(value) then
  env.VEXED_INK_V5_PREFS=table.clone(config)
  state.saveStatus="Restored from local file"
  if content then drawTab(activeTab) end
 else state.saveStatus="Invalid saved file · defaults retained" end
end
function state.savePreferences()
 if not state.alive then return end
 revision+=1
 env.VEXED_INK_V5_PREFS=table.clone(config)
 local current=revision
 state.saveStatus="Saving preferences"
 task.delay(0.6,function()
  if not state.alive or current~=revision then return end
  local settings={}
  for k,v in pairs(config) do if type(v)=="boolean" or type(v)=="number" then settings[k]=v end end
  local ok,encoded=pcall(function() return Http:JSONEncode({schema="VEXED_INK_PREFS_V5",settings=settings}) end)
  if ok and type(encoded)=="string" and #encoded<=4096 and writeSmall(SETTINGS_PATH,encoded) then
   state.saveStatus="Saved for the next join"
  else state.saveStatus="Save API unavailable · session memory only" end
 end)
end
local oldSnapshot=state.diagnostics
function state.diagnostics()
 local data=oldSnapshot()
 data.auto={enabled=config.autoRun==true,ready=state.ready,loaded=state.loadedParts,
  total=#loadNames,staging=state.moduleError or (state.ready and "Ready" or "Preparing"),
  lastRound=roundName,save=state.saveStatus,blocked=state.recoveryBlock,
  trace=state.freezeTrace,previous=state.freezePrevious,
  suspect=state.freezeSuspect,report=state.freezeReport,
  lastError=state.freezeLastError,storage=state.traceStorage,
  liveAdapter=state.liveAdapter}
 return data
end
local function clearEngine()
 if not state.engine then return end
 local running=state.engine
 state.engine=nil
 pcall(function() running:stop() end)
 -- Intentional unload was not a crash: allow automatic startup next join.
 writeSmall(SAFETY_PATH,"ok")
 checkpoint("Engine","stop","ok",roundName)
 state.autoStarted=false
end
function state.stopAuto()
 generation+=1
 clearEngine()
 if runCon then pcall(function() runCon:Disconnect() end) runCon=nil end
end
local function nativeRound()
 local values=World:FindFirstChild("Values")
 local active=values and values:FindFirstChild("GameStarted")
 local stage=values and values:FindFirstChild("CurrentGame")
 local raw=stage and stage.Value
 local aliases={SkySquidGames="SkySquidGame",HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek",
  RedLightGreenLightHalloween="RedLightGreenLight",RedLightGreenLightChristmas="RedLightGreenLight",
  GlassSteppingStones="GlassBridge"}
 local normalized=type(raw)=="string" and (aliases[raw] or raw) or ""
 return active and active.Value==true and normalized~="" and normalized~="Lobby", normalized
end
local function beginEngine()
 if not state.alive or not config.autoRun or state.recoveryBlock or not state.ready or state.engine or not matched then return end
 if autoAttempts>=3 then state.moduleError="Retry limit reached · stay in SAFE";return end
 autoAttempts+=1
 local token=generation
 -- A pending crash marker lets the *next* launch fall back to safe mode if Roblox
 -- dies or freezes immediately after starting the optional engine.
 writeSmall(SAFETY_PATH,"pending")
 checkpoint("Engine","start","enter",roundName)
 state.publish("starting","Starting lightweight round assists · monitored")
 task.defer(function()
  if not state.alive or token~=generation or state.engine or not config.autoRun or not matched then return end
  local ok,instance=pcall(modules.Engine.start,state)
  if not ok or type(instance)~="table" or not instance.running then
   state.moduleError="Native gameplay startup failed"
   state.freezeLastError="Engine initialization raised an error"
   checkpoint("Engine","start","error",roundName)
   state.publish("armed","Engine failed to start · protection retained")
   writeSmall(SAFETY_PATH,"ok")
   return
  end
  if not state.alive or token~=generation or not matched then
   if type(instance.stop)=="function" then pcall(function() instance:stop() end) end
   return
  end
  state.engine=instance
  checkpoint("Engine","start","ok",roundName)
  state.autoStarted=true
  state.publish("active","Automatic helpers running · controls follow saved switches")
  task.delay(12,function()
   if state.alive and state.engine==instance and instance.running then
    writeSmall(SAFETY_PATH,"ok")
   end
  end)
 end)
end
local function monitor(dt)
 if not state.alive then return end
 local now=os.clock()
 if now-lastPoll<0.55 then return end
 lastPoll=now
 local ok,playing,round=pcall(nativeRound)
 if not ok then return end
 matched=playing==true
 if round~=roundName then
  roundName=round
  autoAttempts=0
 end
 if state.engine and not state.engine.running then
  if state.engine.emergency then
   -- Do not silently alter saved switches. Stop retrying in this session
   -- after a watchdog to avoid repeated hangs; the next join starts normally.
   autoAttempts=3
   state.moduleError="Gameplay watchdog stopped the engine · see Diagnostics"
   state.freezeLastError="Engine watchdog detected repeated stalls"
   checkpoint("Engine","watchdog","error",roundName)
   state.publish("recovering",state.moduleError)
  end
  state.engine=nil
 end
 if not matched then
  if state.engine then clearEngine() end
  if not state.ready then
   state.publish("preparing","Auto enabled · preparing modules quietly in lobby")
  elseif config.autoRun then
   state.publish("armed","Auto enabled · waiting for the next round")
  end
  return
 end
 if not config.autoRun then
  if state.engine then clearEngine() end
  return
 end
 if state.ready and not state.engine then beginEngine() end
end
local function loadPart()
 if not state.alive then return end
 -- If the user has paused everything, or a previous startup froze, do not
 -- download or compile any components in the lobby.
 if not config.autoRun then
  task.delay(2,loadPart)
  return
 end
 local nextIndex=moduleIndex+1
 local symbol=loadNames[nextIndex]
 if not symbol then
  state.ready=true
  state.moduleError=nil
  state.publish("armed","Automatic assists ready · selected helpers run during rounds")
  if content then drawTab(activeTab) end
  return
 end
 local url=moduleRoot..symbol..".lua"
 -- Every source is compiled independently, rather than executing 100 KB in one
 -- scheduler slice. A bad/missing component never starts the gameplay engine.
 checkpoint("Module_"..symbol,"download","enter","Lobby")
 local fetched,body=pcall(function() return game:HttpGet(url) end)
 if not fetched or type(body)~="string" or #body<100 or #body>32000
   or not body:find("-- Vexed Ink V5 module",1,true) then
  checkpoint("Module_"..symbol,"download","error","Lobby")
  stageFails+=1
  if stageFails<=2 then
   state.moduleError="Retrying "..symbol.." component"
   task.delay(3*stageFails,loadPart)
  else
   state.moduleError="Unable to load "..symbol.." · safe recovery"
   state.publish("armed",state.moduleError)
  end
  return
 end
 checkpoint("Module_"..symbol,"download","ok","Lobby")
 checkpoint("Module_"..symbol,"compile","enter","Lobby")
 local ok,chunk=pcall(loadstring,body)
 if not ok or type(chunk)~="function" then
  state.moduleError="Component compilation failed · "..symbol
  checkpoint("Module_"..symbol,"compile","error","Lobby")
  state.publish("armed",state.moduleError) return
 end
 checkpoint("Module_"..symbol,"compile","ok","Lobby")
 checkpoint("Module_"..symbol,"initialize","enter","Lobby")
 local valid,factory=pcall(chunk)
 if not valid or type(factory)~="function" then
  state.moduleError="Component export rejected · "..symbol
  checkpoint("Module_"..symbol,"initialize","error","Lobby")
  state.publish("armed",state.moduleError) return
 end
 local loaded,module=pcall(factory,modules)
 if not loaded or type(module)~="table" then
  state.moduleError="Component validation failed · "..symbol
  checkpoint("Module_"..symbol,"initialize","error","Lobby")
  state.publish("armed",state.moduleError) return
 end
 checkpoint("Module_"..symbol,"initialize","ok","Lobby")
 modules[symbol]=module
 moduleIndex=nextIndex
 state.loadedParts=moduleIndex
 stageFails=0
 if symbol~="Engine" then state.publish("preparing","Preparing "..moduleIndex.."/"..#loadNames.." optional components")
 else state.publish("armed","All optional components ready automatically") end
 task.delay(0.28,loadPart)
end
local function checkCrashMarker()
 local marker=readSmall(SAFETY_PATH)
 if marker=="pending" then
  -- Keep the evidence; a previous interrupted startup is NOT an instruction
  -- to permanently disable saved features. Start again in monitored stages.
  state.priorInterrupted=true
  state.publish("preparing","Previous interrupted startup recorded · auto mode preserved")
 end
end
local previousEnable=state.enable
state.enable=function()
 if not state.alive then return false end
 state.recoveryBlock=false
 writeSmall(SAFETY_PATH,"ok")
 return previousEnable()
end
local previousDisable=state.disable
state.disable=function()
 if not state.alive then return end
 -- Release first while the owned engine object is still available, so a
 -- deliberate pause clears the crash sentinel rather than mimicking a hang.
 clearEngine()
 previousDisable()
end
-- No update loop from SAFE UI alone; one low-cadence supervisor owns staging and
-- native-round detection, and it stops as part of End/unload.
restoreSaved()
checkCrashMarker()
-- No RunService/render connection exists until a real match starts.
-- A slow self-scheduling timer checks only the native round values.
local function pollAgain()
 if not state.alive then return end
 monitor(0.55)
 task.delay(0.6,pollAgain)
end
task.delay(0.6,pollAgain)
task.delay(2.2,loadPart)
state.publish("preparing",
 state.priorInterrupted and "Last interrupted section recorded · auto mode preserved"
 or "Auto ON · preparing optional components")
return state
