-- Vexed Ink v4.1.0 SAFE autoexec (owned Ink-only bootstrap).
-- Self-contained startup; feature bundle is optional and downloaded only on activation.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
-- Vexed Ink v4 SAFE core; zero gameplay work until activation.
-- Vexed Ink v4 lightweight SAFE core. No RunService listeners, world indexes or simulated input at startup.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="4.1.0"
local env=type(getgenv)=="function" and getgenv() or _G
local existing=env.VEXED_INK_V4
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
 visualLimit=8,fearTarget=5,hud=true
}
local prior=env.VEXED_INK_V4_PREFS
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
env.VEXED_INK_V4=state
local gui,window,content,summary,button,modeText,tabButtons,hud,statusHud
local open=false
local userToggledMenu=false
local connections={}
local rowConnections={}
local rememberedMouseIcon
local FEATURE_URL="https://raw.githubusercontent.com/GSVexed/vexed-schematics/c9cebe6e804623eb76d408d99f101a4ad25c6b9d/roblox-tools/ink-game-hub-v4-features.lua"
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
  button.Text=state.engine and "UNLOAD GAMEPLAY HELPERS" or state.busy and "CANCEL LOADING" or "ACTIVATE HELPERS"
  button.BackgroundColor3=state.engine and C.orange or C.mint
 end
 if hud then hud.Visible=(not state.menuOpen) and config.hud and state.engine~=nil and state.engine.running==true end
 if statusHud then statusHud.Text=state.message end
end
function state.disable()
 state.loadGeneration+=1
 state.busy=false
 disable()
 state.publish("safe",state.message)
end
function state.enable()
 if not state.alive or state.busy or (state.engine and state.engine.running) then return false end
 state.loadGeneration+=1
 local token=state.loadGeneration
 state.busy=true
 state.publish("loading","Downloading optional gameplay code after explicit activation")
 task.spawn(function()
  if not state.alive or token~=state.loadGeneration then return end
  local ok,source=pcall(function() return game:HttpGet(FEATURE_URL) end)
  if not state.alive or token~=state.loadGeneration then return end
  if not ok or type(source)~="string" or #source<50000 or #source>180000
    or not source:find("-- Vexed Ink v4 feature package",1,true) then
   state.busy=false state.publish("safe","Feature package unavailable · SAFE mode retained") return
  end
  local compiledOk,chunk=pcall(loadstring,source)
  if not compiledOk or type(chunk)~="function" then
   state.busy=false state.publish("safe","Feature package compilation failed · SAFE mode retained") return
  end
  local compiled,plugin=pcall(chunk)
  if not compiled or type(plugin)~="table" or type(plugin.start)~="function" then
   state.busy=false state.publish("safe","Feature package rejected · SAFE mode retained") return
  end
  if not state.alive or token~=state.loadGeneration then return end
  local started,engine=pcall(plugin.start,state)
  state.busy=false
  if started and type(engine)=="table" and engine.running and state.alive and token==state.loadGeneration then
   state.engine=engine
   state.publish("active","Gameplay modules running with adaptive budgets")
  else
   if started and type(engine)=="table" and type(engine.stop)=="function" then pcall(function()engine:stop()end) end
   state.publish("safe","Gameplay activation failed · SAFE mode retained")
  end
 end)
 return true
end

-- Vexed / Ink flagship cockpit. All UI is created once and no render loop is
-- attached in SAFE mode. The settings panel updates only on user interaction.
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
local function rememberSettings() env.VEXED_INK_V4_PREFS=table.clone(config) end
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
 label(card,title,{12,9},{228,20},12,C.white).Font=Enum.Font.GothamBold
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
    {"SESSION",info.mode.."  /  "..(info.loaded and "Active helpers" or "SAFE standby")},
    {"ROUND",tostring(engine.round or "No round monitoring in SAFE mode")},
    {"FRAME GUARD",info.loaded and (math.floor((engine.maxCycleMs or 0)*10+0.5)/10).."ms peak scheduler" or "Zero gameplay callbacks"},
    {"QTE PROGRESS",info.loaded and (tostring(q.detected or 0).." assisted · "..tostring(q.passes or 0).." local passes") or "Awaiting activation"},
    {"DALGONA",info.loaded and (engine.cookie and engine.cookie.status or "Waiting") or "Native cookie assistant OFF"},
    {"WORLD INDEX",info.loaded and (tostring(world.hnsIndex or 0).." doors · "..tostring(world.glassIndex or 0).." panels") or "No world indexing"}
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
    {"ACTIVE OUTLINES",tostring(world.playerLimit or 0).." max"}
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
     local ok,body=pcall(function()return game:GetService("HttpService"):JSONEncode(snapshot()) end)
     if ok and type(body)=="string" and #body<8192 then pcall(fn,body) end
    end
   end)
   dashboardButton("APPLY BALANCED ASSISTS PRESET",72,function() applyPreset("Balanced");drawTab("Diagnostics") end)
   dashboardButton("APPLY MINIMAL PERFORMANCE PRESET",73,function() applyPreset("Minimal");drawTab("Diagnostics") end)
   dashboardButton("UNLOAD GAMEPLAY NOW",74,function() state.disable();drawTab("Diagnostics") end)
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
    if (key=="mingle" or key=="hns") and config[key] then
     -- The guide works with overlays OFF; rendering remains a separate switch.
    end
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
 label(sidebar,"SURVIVAL SYSTEM",{17,101},{150,17},10,C.muted)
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
 label(window,"Round-aware automation · native evidence · hard stop protection",{mainLeft,51},{536,21},11,C.muted)
 miniBadge(window,"CLIENT-SIDE / OPT-IN",mainLeft,85,182,C.mint)
 modeText=label(window,"SAFE",{mainLeft+195,88},{340,22},12,C.mint)
 summary=label(window,"No gameplay code loaded",{mainLeft,116},{534,21},11,C.muted)
 button=new("TextButton",window,{Name="MasterGameplay",Text="ACTIVATE HELPERS",Position=UDim2.fromOffset(mainLeft,147),
  Size=UDim2.fromOffset(534,40),BackgroundColor3=C.mint,TextColor3=C.base,
  Font=Enum.Font.GothamBold,TextSize=13,BorderSizePixel=0,AutoButtonColor=false})
 corners(button,9)
 on(button.MouseButton1Click,function()
  if state.busy then state.disable() return end
  if state.engine then state.disable() else state.enable() end
 end)
 label(window,"MODULE CONTROLS  /  SELECT A SECTION",{mainLeft,197},{520,22},10,C.muted).Font=Enum.Font.GothamBold
 content=new("ScrollingFrame",window,{Name="Settings",Position=UDim2.fromOffset(mainLeft,224),
  Size=UDim2.fromOffset(538,364),BackgroundTransparency=1,BorderSizePixel=0,
  ScrollBarThickness=3,ScrollBarImageColor3=C.stroke,
  AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.fromOffset(0,0)})
 new("UIGridLayout",content,{SortOrder=Enum.SortOrder.LayoutOrder,
  CellSize=UDim2.fromOffset(258,74),CellPadding=UDim2.fromOffset(9,9)})
 label(window,"SAFE ≠ GUARANTEED RESULTS   /   SERVER ACCEPTANCE NOT ASSUMED",{mainLeft,604},{528,17},10,C.muted)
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
 state.disable()
 state.setMenu(false)
 state.alive=false
 for _,con in ipairs(rowConnections) do pcall(function() con:Disconnect() end) end
 rowConnections={}
 for _,con in ipairs(connections) do pcall(function() con:Disconnect() end) end
 connections={}
 if gui then gui:Destroy() gui=nil hud=nil statusHud=nil end
 if env.VEXED_INK_V4==state then env.VEXED_INK_V4=nil end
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
print("[VEXED INK V4] SAFE core active. Menu opens on join, Right Ctrl toggles. Gameplay helpers remain OFF.")
return state
