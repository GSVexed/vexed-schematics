-- Vexed Ink v6.3.2 PLAYABLE autoexec (owned Ink-only bootstrap).
-- Small staged modules, durable per-feature preferences, no ACTIVATE.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
-- Vexed Ink V6 automatic UI and isolated runtime supervisor.
-- Vexed Ink v4 lightweight SAFE core. No RunService listeners, world indexes or simulated input at startup.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="6.3.2"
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
 visualLimit=8,fearTarget=5,hud=true,autoRun=true,uiScale=0.76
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
limit("uiScale",0.62,1.08,false)
-- Configuration is kept in memory only while the current Roblox client is alive.
local state={version=VERSION,job=game.JobId,alive=true,mode="SAFE",message="No gameplay code loaded",settings=config,
 running=true,engine=nil,menuOpen=false,busy=false,loadGeneration=0}
env.VEXED_INK_V5=state
local gui,window,content,summary,button,modeText,tabButtons,hud,statusHud
local open=false
local userToggledMenu=false
local connections={}
local uiConnections={}
local rowConnections={}
local rememberedMouseIcon
-- The supervisor stages separate small verified components; no 100 KB package URL.
local function on(signal,fn)
 local c=signal:Connect(fn)
 connections[#connections+1]=c
 return c
end
local function onUI(signal,fn)
 local c=signal:Connect(fn)
 uiConnections[#uiConnections+1]=c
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
  modeText.Text=state.mode.."  ·  "..tostring(state.loadedParts or 0).."/14 READY"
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
 {"fov","Custom FOV angle",60,110,5,"°"},
 {"uiScale","Menu size",0.62,1.08,0.08,"x"}
}
local activeTab="Quick"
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

-- One compact screen. The main view shows frequent controls, while every
-- existing switch, numeric setting and diagnostic remains one click away.
-- No RenderStepped/UI polling, and never start gameplay from a UI redraw.
local expanded={Assist=true,World=false,System=false,Tuning=false,Diagnostics=false}
local searchText=""
local viewButton,searchBox
local drawTab
local quickKeys={"qte","cookie","breathing","pentathlon","players","glass"}
local groups={
 {"Assist","MINIGAMES","All round assists"},
 {"World","ESP & WORLD","Players, bridge, Mingle and Hide & Seek"},
 {"System","EXTRAS","Camera, HUD, colours and idle"},
 {"Tuning","TUNING","Range, FOV and limits"},
 {"Diagnostics","DIAGNOSTICS","Crash report and technical status"},
}
local function featureFor(key)
 for _,group in ipairs({"Assist","World","System"}) do
  for _,entry in ipairs(entries[group]) do
   if entry[1]==key then return entry end
  end
 end
 return nil
end
local function styleFrame(o,r,outline)
 corners(o,r)
 if outline then
  new("UIStroke",o,{Color=C.stroke,Thickness=0.8,Transparency=0.35})
 end
 return o
end
local function makeButton(parent,name,textValue,x,y,w,h,background,color,fontSize)
 local b=new("TextButton",parent,{Name=name,Text=textValue,
  Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
  TextColor3=color or C.white,BackgroundColor3=background or C.surface,
  BorderSizePixel=0,Font=Enum.Font.GothamBold,TextSize=fontSize or 11,
  AutoButtonColor=false})
 corners(b,8)
 return b
end
local function applySwitch(key,options)
 if options then config[key]=((config[key] or 0)+1)%options
 else config[key]=not config[key] end
 if (key=="players" or key=="glass") and type(config[key])=="number"
  and config[key]>0 then config.overlays=true end
 rememberSettings()
end
local function diagnosticsRows()
 local d=state.diagnostics()
 local e=d.gameplay or {}
 local q=e.qte or {}
 local nav=e.navigation or {}
 local checks=e.checks or {}
 local auto=d.auto or {}
 local world=e.world or {}
 local adapterCount=0
 for _ in pairs(e.adapters or {}) do adapterCount+=1 end
 local errors=0
 for _,v in pairs(e.errors or {}) do if type(v)=="number" then errors+=v end end
 local slowest="None"
 local worst=0
 for name,profile in pairs(e.adapterProfile or {}) do
  if type(profile)=="table" and type(profile.maxMs)=="number" and profile.maxMs>worst then
   worst=profile.maxMs
   slowest=("%s · %.1fms peak"):format(name,worst)
  end
 end
 return {
  {"Current state",d.mode or "SAFE"},
  {"Current round",e.round or (state.ready and "Waiting for round" or "Preparing")},
  {"Staged modules",tostring(state.loadedParts or 0).." / 14"},
  {"Round adapters",tostring(adapterCount).." active"..(e.adapterPending and " · preparing one" or "")},
  {"Auto mode",config.autoRun and "ON" or "PAUSED"},
  {"Settings saved",tostring(state.saveStatus or "Waiting")},
  {"Freeze evidence",tostring(state.freezeReport or "No incident")},
  {"Last error",tostring(state.freezeLastError or "None")},
  {"Executing helper",tostring(e.activeAdapter or "idle")},
  {"Trace storage",tostring(state.traceStorage or "Not checked")},
  {"Activity recorder",state.incidentProducer and
   (tostring(state.incidentProducer.status).." · "..tostring(state.incidentProducer.reason or "1 Hz")..
    " · "..tostring(state.incidentProducer.journal)) or "Starting"},
  {"Last trace section",tostring(state.freezeSuspect or "None")},
  {"Frame peak",tostring(math.floor((e.maxFrameMs or 0)+0.5)).." ms"},
  {"Scheduler",tostring(e.ticks or 0).." ticks · "..tostring(e.slowCycles or 0).." slow"},
  {"Worker recovery",tostring(e.runtime and e.runtime.skipped or 0).." overlaps suppressed · "..
   tostring(e.runtime and e.runtime.stalls or 0).." waits"},
  {"Owned input",tostring(e.input or "None")},
  {"Guarded errors",tostring(errors)},
  {"Slowest section",slowest},
  {"Last adapter error",tostring(e.lastAdapterFailure or "None")},
  {"Fighting / QTE",tostring(q.status or "Waiting")},
  {"Dalgona",tostring(e.cookie and e.cookie.status or "Waiting")},
  {"Tug of War",tostring(checks.tug or "Waiting")},
  {"Pentathlon",tostring(checks.pentathlon or "Waiting")},
  {"Mingle",tostring(nav.mingle or "Waiting")},
  {"Hide & Seek",tostring(nav.hns or "Waiting")},
  {"Glass Bridge",tostring(e.glass and e.glass.status or "Waiting")},
  {"Player outlines",tostring(world.playerLimit or 0).." limit"},
  {"Recovery",state.priorInterrupted and "Prior interruption recorded" or "Ready"},
 }
end
local function copyDiagnostics()
 local fn=env.setclipboard or setclipboard
 if type(fn)~="function" then return end
 local ok,encoded=pcall(function()
  return game:GetService("HttpService"):JSONEncode(state.diagnostics())
 end)
 if ok and type(encoded)=="string" and #encoded<8192 then pcall(fn,encoded) end
end
drawTab=function(name)
 if not content then return end
 activeTab=name or activeTab
 if viewButton then
  viewButton.Text=activeTab=="Quick" and "ALL FEATURES  ›" or "‹  QUICK VIEW"
 end
 if searchBox then searchBox.Visible=activeTab~="Quick" end
 local previousY=content.CanvasPosition and content.CanvasPosition.Y or 0
 for _,conn in ipairs(rowConnections) do pcall(function() conn:Disconnect() end) end
 rowConnections={}
 for _,child in ipairs(content:GetChildren()) do
  if child:IsA("GuiObject") then child:Destroy() end
 end
 local order=0
 local function add(nameValue,height,background)
  order+=1
  return new("Frame",content,{Name=nameValue,LayoutOrder=order,
   Size=UDim2.new(1,-9,0,height),BackgroundColor3=background or C.panel,
   BorderSizePixel=0})
 end
 local function addHeader(textValue)
  local frame=add("Header"..order,24,C.base)
  label(frame,textValue,{5,4},{490,16},10,C.muted).Font=Enum.Font.GothamBold
  return frame
 end
 local function addFeature(entry,quick)
  local key,title,description,options=entry[1],entry[2],entry[3],entry[4]
  local row=add((quick and "Quick" or "Feature")..key,40,C.panel)
  styleFrame(row,9,false)
  label(row,title,{12,4},{355,17},11,C.white).Font=Enum.Font.GothamBold
  label(row,description,{12,22},{355,14},10,C.muted)
  local switch=makeButton(row,"Toggle","",414,6,89,27,C.surface,C.mint,10)
  local function refresh()
   local v=config[key]
   local enabled=v==true or (type(v)=="number" and v>0)
   if options==3 then switch.Text=({"OFF","OUTLINE","+ NAME"})[(v or 0)+1]
   elseif options==2 then switch.Text=({"ALL","TARGETS"})[(v or 0)+1]
   else switch.Text=v and "ON" or "OFF" end
   switch.BackgroundColor3=enabled and C.mint or C.surface
   switch.TextColor3=enabled and C.base or C.muted
  end
  rowConnections[#rowConnections+1]=switch.MouseButton1Click:Connect(function()
   applySwitch(key,options)
   refresh()
   if hud then hud.Visible=not state.menuOpen and config.hud
    and state.engine~=nil and state.engine.running==true end
  end)
  refresh()
  return row
 end
 local function addTuning(spec)
  local key,title,low,high,step,suffix=unpack(spec)
  local frame=add("Tune"..key,44,C.panel)
  styleFrame(frame,8,false)
  label(frame,title,{12,11},{253,20},11,C.white).Font=Enum.Font.GothamBold
  local value=label(frame,"",{338,11},{95,20},11,C.mint)
  value.Font=Enum.Font.GothamBold
  local minus=makeButton(frame,"Decrease","−",290,7,35,29,C.surface,C.white,17)
  local plus=makeButton(frame,"Increase","+",463,7,36,29,C.surface,C.white,16)
  local function refresh() value.Text=tostring(config[key])..suffix end
  rowConnections[#rowConnections+1]=minus.MouseButton1Click:Connect(function()
   config[key]=math.clamp(config[key]-step,low,high)
   if key=="uiScale" and state.applyUIScale then state.applyUIScale(config[key],false) end
   rememberSettings() refresh()
  end)
  rowConnections[#rowConnections+1]=plus.MouseButton1Click:Connect(function()
   config[key]=math.clamp(config[key]+step,low,high)
   if key=="uiScale" and state.applyUIScale then state.applyUIScale(config[key],false) end
   rememberSettings() refresh()
  end)
  refresh()
 end
 local function addDiagnostic(nameValue,value)
  local frame=add("Metric"..order,34,C.panel)
  corners(frame,7)
  label(frame,nameValue,{12,8},{145,20},10,C.muted)
  label(frame,tostring(value):sub(1,115),{167,8},{330,20},10,C.white)
 end
 local function addAction(nameValue,textValue,fn)
  order+=1
  local buttonRow=new("TextButton",content,{Name=nameValue,
   LayoutOrder=order,Size=UDim2.new(1,-9,0,32),
   Text=textValue,Font=Enum.Font.GothamBold,TextSize=11,
   TextColor3=C.white,BackgroundColor3=C.surface,BorderSizePixel=0,
   AutoButtonColor=false})
  corners(buttonRow,8)
  rowConnections[#rowConnections+1]=buttonRow.MouseButton1Click:Connect(fn)
 end
 if activeTab=="Quick" then
  addHeader("YOUR MAIN CONTROLS")
  for _,key in ipairs(quickKeys) do
   local entry=featureFor(key)
   if entry then addFeature(entry,true) end
  end
  addAction("QuickMore","MORE SETTINGS  ·  ALL 26 FEATURES + TUNING",function()
   activeTab="All"
   searchText=""
   if searchBox then searchBox.Text="" end
   if content then content.CanvasPosition=Vector2.new(0,0) end
   drawTab("All")
  end)
 else
  local query=string.lower(searchText):gsub("^%s+",""):gsub("%s+$","")
  for _,group in ipairs(groups) do
   local key,title,description=group[1],group[2],group[3]
   local matched={}
   if key=="Tuning" then
    for _,spec in ipairs(tuning) do
     if query=="" or string.find(string.lower(spec[2].." "..spec[1]),query,1,true)
      then matched[#matched+1]=spec end
    end
   elseif key=="Diagnostics" then
    for _,pair in ipairs(diagnosticsRows()) do
     if query=="" or string.find(string.lower(pair[1].." "..tostring(pair[2])),query,1,true)
      then matched[#matched+1]=pair end
    end
   else
    for _,entry in ipairs(entries[key]) do
     if query=="" or string.find(string.lower(entry[1].." "..entry[2].." "..entry[3]),query,1,true)
      then matched[#matched+1]=entry end
    end
   end
   if #matched>0 then
    local display=(if query~="" then "−  "
     else expanded[key] and "−  " or "+  ")..title.."  ("..#matched..")"
    order+=1
    local header=new("TextButton",content,{
     Name="Group"..key,LayoutOrder=order,
     Size=UDim2.new(1,-9,0,38),Text=display,
     BackgroundColor3=C.surface,TextColor3=C.white,
     Font=Enum.Font.GothamBold,TextSize=12,
     TextXAlignment=Enum.TextXAlignment.Left,BorderSizePixel=0,AutoButtonColor=false})
    corners(header,9)
    new("UIPadding",header,{PaddingLeft=UDim.new(0,13)})
    rowConnections[#rowConnections+1]=header.MouseButton1Click:Connect(function()
     if query~="" then
      searchText=""
      if searchBox then searchBox.Text="" end
     end
     local openNow=not expanded[key]
     for _,g in ipairs(groups) do expanded[g[1]]=false end
     expanded[key]=openNow
     drawTab("All")
    end)
    if expanded[key] or query~="" then
     if key=="Tuning" then
      for _,spec in ipairs(matched) do addTuning(spec) end
     elseif key=="Diagnostics" then
      for _,pair in ipairs(matched) do addDiagnostic(pair[1],pair[2]) end
      if query=="" then
       addAction("CopyDiagnostics","COPY FULL DIAGNOSTICS",copyDiagnostics)
       addAction("RefreshDiagnostics","REFRESH STATUS",function() drawTab("All") end)
      end
     else
      for _,entry in ipairs(matched) do addFeature(entry,false) end
     end
    end
   end
  end
  if order==0 then addHeader("NO MATCHING SETTINGS") end
 end
 if content and activeTab=="All" then
  content.CanvasPosition=Vector2.new(0,math.max(0,previousY))
 end
end
local function buildUI()
 if gui then return end
 local parent=player:FindFirstChildOfClass("PlayerGui")
 if not parent then return end
 gui=new("ScreenGui",parent,{Name="VexedInkV4Safe",ResetOnSpawn=false,
  IgnoreGuiInset=true,DisplayOrder=124,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
 local W,H=570,594
 local camera=game:GetService("Workspace").CurrentCamera
 local viewport=(camera and camera.ViewportSize) or Vector2.new(1920,1080)
 local maxScreenScale=math.min((viewport.X-24)/W,(viewport.Y-24)/H)
 local scale=math.min(config.uiScale,maxScreenScale)
 scale=math.max(0.48,scale)
 window=new("Frame",gui,{Name="Window",Active=true,Size=UDim2.fromOffset(W,H),
  Position=UDim2.fromOffset(math.max(7,(viewport.X-W*scale)/2),
   math.max(7,(viewport.Y-H*scale)/2)),
  BackgroundColor3=C.base,BorderSizePixel=0})
 styleFrame(window,13,true)
 local actualScale=new("UIScale",window,{Scale=scale})
 local sizePercent
 local function setSize(requested,persist)
  local liveCamera=game:GetService("Workspace").CurrentCamera
  viewport=(liveCamera and liveCamera.ViewportSize) or viewport
  local old=scale
  config.uiScale=math.clamp(math.floor(requested*100+0.5)/100,0.62,1.08)
  local maxAvailable=math.min((viewport.X-24)/W,(viewport.Y-24)/H)
  scale=math.max(0.48,math.min(config.uiScale,maxAvailable))
  actualScale.Scale=scale
  local x=window.Position.X.Offset+(W*(old-scale))/2
  local y=window.Position.Y.Offset+(H*(old-scale))/2
  window.Position=UDim2.fromOffset(
   math.clamp(x,4,math.max(4,viewport.X-W*scale-4)),
   math.clamp(y,4,math.max(4,viewport.Y-H*scale-4)))
  if sizePercent then sizePercent.Text=tostring(math.floor(config.uiScale*100+0.5)).."%" end
  if persist then rememberSettings() end
 end
 state.applyUIScale=setSize
 new("Frame",window,{Name="Accent",Position=UDim2.fromOffset(19,14),
  Size=UDim2.fromOffset(34,3),BackgroundColor3=C.mint,BorderSizePixel=0})
 label(window,"VEXED  /  INK",{18,24},{315,28},22,C.white).Font=Enum.Font.GothamBold
 label(window,"Auto mode · your settings stay saved",{18,54},{345,19},11,C.muted)
 local shrink=makeButton(window,"SizeDown","−",375,26,26,25,C.surface,C.white,16)
 sizePercent=label(window,"",{404,29},{49,20},11,C.mint)
 sizePercent.Font=Enum.Font.GothamBold
 local grow=makeButton(window,"SizeUp","+",456,26,26,25,C.surface,C.white,16)
 label(window,"v"..VERSION,{489,28},{61,21},10,C.muted).Font=Enum.Font.GothamBold
 onUI(shrink.MouseButton1Click,function() setSize(config.uiScale-0.08,true) end)
 onUI(grow.MouseButton1Click,function() setSize(config.uiScale+0.08,true) end)
 sizePercent.Text=tostring(math.floor(config.uiScale*100+0.5)).."%"
 local close=makeButton(window,"Close","×",526,54,24,24,C.surface,C.white,18)
 onUI(close.MouseButton1Click,function() state.setMenu(false) end)
 modeText=label(window,"STARTING",{19,76},{245,18},11,C.mint)
 modeText.Font=Enum.Font.GothamBold
 summary=label(window,"Preparing optional components",{255,76},{297,17},10,C.muted)
 summary.TextXAlignment=Enum.TextXAlignment.Right
 button=makeButton(window,"MasterGameplay","AUTO ON  ·  PAUSE ALL HELPERS",
  18,101,534,39,C.mint,C.base,12)
 onUI(button.MouseButton1Click,function()
  if config.autoRun then state.disable() else state.enable() end
 end)
 local presetNames={"Balanced","Full","Minimal"}
 for i,name in ipairs(presetNames) do
  local w=172
  local p=makeButton(window,"Preset"..name,name:upper(),
   18+(i-1)*181,151,w,33,C.surface,C.white,11)
  onUI(p.MouseButton1Click,function()
   applyPreset(name)
   drawTab(activeTab)
  end)
 end
 viewButton=makeButton(window,"ViewSwitch","ALL FEATURES  ›",
  18,195,168,29,C.surface,C.mint,11)
 onUI(viewButton.MouseButton1Click,function()
  if activeTab=="Quick" then
   activeTab="All"
   searchText=""
   if searchBox then searchBox.Text="" end
  else
   activeTab="Quick"
  end
  if content then content.CanvasPosition=Vector2.new(0,0) end
  drawTab(activeTab)
 end)
 searchBox=new("TextBox",window,{Name="SearchFeatures",
  Position=UDim2.fromOffset(195,195),Size=UDim2.fromOffset(357,29),
  Text="",PlaceholderText="Search every feature...",
  TextColor3=C.white,PlaceholderColor3=C.muted,
  BackgroundColor3=C.surface,Font=Enum.Font.Gotham,TextSize=12,
  TextXAlignment=Enum.TextXAlignment.Left,
  ClearTextOnFocus=false,BorderSizePixel=0,Visible=false})
 corners(searchBox,8)
 new("UIPadding",searchBox,{PaddingLeft=UDim.new(0,12)})
 local searchRevision=0
 onUI(searchBox:GetPropertyChangedSignal("Text"),function()
  if not state.alive or activeTab=="Quick" then return end
  searchText=tostring(searchBox.Text):sub(1,50)
  searchRevision+=1
  local token=searchRevision
  task.delay(0.12,function()
   if state.alive and token==searchRevision and activeTab=="All" then
    if content then content.CanvasPosition=Vector2.new(0,0) end
    drawTab("All")
   end
  end)
 end)
 content=new("ScrollingFrame",window,{Name="Settings",
  Position=UDim2.fromOffset(18,232),Size=UDim2.fromOffset(534,327),
  CanvasSize=UDim2.fromOffset(0,0),CanvasPosition=Vector2.new(0,0),
  AutomaticCanvasSize=Enum.AutomaticSize.Y,
  ScrollBarThickness=3,ScrollBarImageColor3=C.stroke,
  BackgroundTransparency=1,BorderSizePixel=0})
 new("UIListLayout",content,{SortOrder=Enum.SortOrder.LayoutOrder,
  Padding=UDim.new(0,3)})
 label(window,"RSHIFT / RCTRL  /  HIDE    •    END  /  UNLOAD",{19,570},{415,17},10,C.muted)
 hud=new("Frame",gui,{Name="MatchHUD",AnchorPoint=Vector2.new(0,1),
  Position=UDim2.new(0,18,1,-18),Size=UDim2.fromOffset(370,51),
  BackgroundColor3=C.base,BackgroundTransparency=0.1,
  BorderSizePixel=0,Visible=false})
 styleFrame(hud,10,true)
 local htag=label(hud,"VEXED INK  /  ACTIVE",{10,7},{340,17},11,C.mint)
 htag.Font=Enum.Font.GothamBold
 statusHud=label(hud,"Waiting for current round",{10,27},{344,17},10,C.muted)
 local grip=makeButton(window,"ResizeGrip","◢",523,564,28,24,C.surface,C.mint,17)
 local resizing=false
 local resizeOrigin,resizeInitial
 onUI(grip.InputBegan,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 then
   resizing=true
   resizeOrigin=event.Position
   resizeInitial=config.uiScale
  end
 end)
 local dragging=false
 local origin,initial
 onUI(window.InputBegan,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 and window.Visible
   and event.Position.Y<=window.AbsolutePosition.Y+71*scale then
   dragging=true origin=event.Position initial=window.Position
  end
 end)
 onUI(Input.InputChanged,function(event)
  if event.UserInputType~=Enum.UserInputType.MouseMovement then return end
  if resizing then
   local delta=event.Position-resizeOrigin
   setSize(resizeInitial+(delta.X/W+delta.Y/H)*0.55,false)
   return
  end
  if not dragging then return end
  local delta=event.Position-origin
  window.Position=UDim2.fromOffset(
   math.clamp(initial.X.Offset+delta.X,4,math.max(4,viewport.X-W*scale-4)),
   math.clamp(initial.Y.Offset+delta.Y,4,math.max(4,viewport.Y-H*scale-4)))
 end)
 onUI(Input.InputEnded,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 then
   dragging=false
   if resizing then resizing=false rememberSettings() end
  end
 end)
 drawTab("Quick")
 state.publish(state.mode,state.message)
end
function state.ensureUI()
 if not state.alive or not gui then return end
 local parent=player:FindFirstChildOfClass("PlayerGui")
 if not parent or gui.Parent==parent then return end
 for _,con in ipairs(uiConnections) do pcall(con.Disconnect,con) end
 for _,con in ipairs(rowConnections) do pcall(con.Disconnect,con) end
 uiConnections={} rowConnections={}
 pcall(gui.Destroy,gui)
 gui=nil window=nil content=nil hud=nil statusHud=nil
 summary=nil modeText=nil button=nil viewButton=nil searchBox=nil
 buildUI()
 if window then window.Visible=state.menuOpen end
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
 for _,con in ipairs(uiConnections) do pcall(function() con:Disconnect() end) end
 uiConnections={}
 for _,con in ipairs(connections) do pcall(function() con:Disconnect() end) end
 connections={}
 if gui then gui:Destroy() gui=nil hud=nil statusHud=nil end
 if env.VEXED_INK_V5==state then env.VEXED_INK_V5=nil end
end
on(Input.InputBegan,function(event,processed)
 if not state.alive or processed or Input:GetFocusedTextBox() then return end
 if event.KeyCode==Enum.KeyCode.RightControl or event.KeyCode==Enum.KeyCode.RightShift then
  userToggledMenu=true
  state.setMenu(not open)
 elseif event.KeyCode==Enum.KeyCode.End then state.shutdown() end
end)
-- Show the menu at join as previous hubs did. Only lightweight UI is created;
-- gameplay starts automatically in a live round and follows saved preferences.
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
pcall(print,"[VEXED INK V5] Menu ready · automatic supervisor stages small modules and preserves user settings.")
-- V5_CONTROLLER_FOLLOWS
-- VEXED / INK 5 automatic supervisor. Imported at the end of SAFE UI source.
-- One slow Heartbeat monitor and bounded staggered module loading. No all-at-once
-- compilation or gameplay input in the lobby. No user ACTIVATE action.
local VERSION_COMPONENT="6.3.2"
local SETTINGS_PATH="VEXED_INK_SETTINGS_V5.json"
local SAFETY_PATH="VEXED_INK_V5_LAST_START.flag"
local TRACE_PATH="VEXED_INK_V5_TRACE.txt"
local FAULT_PATH="VEXED_INK_V5_LAST_FAULT.txt"
-- No RunService hook is created by the always-on supervisor.
local Http=game:GetService("HttpService")
local World=game:GetService("Workspace")
local moduleCommit="c049078df6907ca270cd1964c27d3203dcf63c81"
local moduleRoot="https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..moduleCommit.."/roblox-tools/ink-game-v6-components/"
local loadNames={"U","Logic","Runtime","Index","Sender","Context","QTE","Cookie","Checks","Assists","Navigation","Glass","Visuals","Engine"}
local modules={}
local moduleIndex=0
local revision=0
local savedRevision=0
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
local storageBusy=false
local storageAfter=0
local function writeSmall(path,value)
 if storageBusy or os.clock()<storageAfter then return false end
 local write=storageFunction("writefile")
 if not write or type(value)~="string" or #value>4096 then return false end
 storageBusy=true
 local ok=pcall(write,path,value)
 storageBusy=false
 if not ok then storageAfter=os.clock()+2 end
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
local traceDirty=false
local pendingFault=nil
local adapterLast={}
local adapterWritten={}
local session="ink-"..tostring(os.time()).."-"..tostring(math.floor(os.clock()*1000))
local boundarySerial=0
local boundaries={}
local function emitFlightBoot(phase)
 local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,
  kind="boot",phase=phase or "startup"}
 local ok,encoded=pcall(function() return Http:JSONEncode(packet) end)
 if ok and type(encoded)=="string" and #encoded<=1024 then
  pcall(print,"[VEXED INK FLIGHT] "..encoded)
 end
end
local ENABLE_CONSOLE_TELEMETRY=false
if ENABLE_CONSOLE_TELEMETRY then emitFlightBoot("startup") end
local function playingNow()
 local values=World:FindFirstChild("Values")
 local started=values and values:FindFirstChild("GameStarted")
 local current=values and values:FindFirstChild("CurrentGame")
 return started and started.Value==true and current and current.Value~="" and current.Value~="Lobby"
end
local function externalBoundary(item)
 if not ENABLE_CONSOLE_TELEMETRY then return end
 local key=item.section.."/"..item.step
 local serial=boundaries[key]
 if item.phase=="enter" or not serial then boundarySerial+=1 serial=boundarySerial end
 boundaries[key]=item.phase=="enter" and serial or nil
 local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,
  kind="boundary",session=session,clock=os.clock(),at=os.time(),serial=serial,
  call=key,phase=item.phase=="enter" and "begin" or "end",ok=item.phase=="ok"}
 local ok,encoded=pcall(function() return Http:JSONEncode(packet) end)
 if ok and type(encoded)=="string" and #encoded<=2048 then
  pcall(print,"[VEXED INK FLIGHT] "..encoded)
 end
end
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
local traceFlushQueued=false
local function flushTrace(force)
 if not force and playingNow() then
  state.traceStorage="External recorder · session trace retained"
  return true
 end
 local saved=writeSmall(TRACE_PATH,table.concat(traceRows,"\n"))
 if pendingFault and writeSmall(FAULT_PATH,pendingFault) then pendingFault=nil end
 if saved then traceDirty=false end
 state.traceStorage=saved and "Local trace saved" or "File API unavailable · session only"
 return saved
end
local function checkpoint(section,step,phase,round)
 local item={phase=phase,section=safePart(section,40),step=safePart(step,40),
  round=safePart(round or roundName,40),time=os.time()}
 local row=("INK5|%s|%s|%s|%s|%d"):format(item.phase,item.section,item.step,item.round,item.time)
 traceRows[#traceRows+1]=row
 while #traceRows>18 do table.remove(traceRows,1) end
 traceDirty=true
 state.freezeTrace=item
 -- Persist "enter" before potentially risky work, or an actual error
 -- immediately. Batch normal completions into one delayed journal write:
 -- constructor startup used to perform >15 synchronous disk writes in one
 -- scheduler pass, which is unacceptable when investigating hard freezes.
 local saved=true
 if playingNow() then
  externalBoundary(item)
  state.traceStorage="External recorder · session trace retained"
 elseif phase=="ok" then
  if not traceFlushQueued then
   traceFlushQueued=true
   task.delay(0.3,function()
    traceFlushQueued=false
    if state.alive then flushTrace() end
   end)
  end
 else
  saved=flushTrace()
 end
 if phase=="error" then
  state.freezeLastError="Recorded "..item.section.." / "..item.step
  state.freezeReport="Raised error: "..item.section.." / "..item.step
  state.freezeSuspect=item.section
  pendingFault=table.concat(traceRows,"\n")
  if not playingNow() and writeSmall(FAULT_PATH,pendingFault) then pendingFault=nil end
 end
 return saved
end
local function adapterInterval(name)
 -- Deep recorder is intentionally bounded: context at 4 Hz and the active
 -- round helper at ~8 Hz. Native input calls are separately instrumented.
 if name=="context" then return 0.25 end
 if name=="feedback" then return 0.08 end
 if roundName=="RedLightGreenLight" then return name=="assists" and 0.12 or nil end
 if roundName=="Dalgona" then return name=="cookie" and 0.12 or nil end
 if roundName=="TugOfWar" or roundName=="Pentathlon" or roundName=="JumpRope" then
  return name=="checks" and 0.12 or name=="assists" and 0.18 or nil
 end
 if roundName=="GlassBridge" or roundName=="Mingle" or roundName=="HideAndSeek" then
  return (name=="world" or name=="visuals") and 0.18 or nil
 end
 return (name=="qte" or name=="assists") and 0.18 or nil
end
local function adapterEnter(name)
 local normalized=safePart(name,30)
 state.liveAdapter=normalized
 local interval=adapterInterval(normalized)
 if not interval then return end
 local now=os.clock()
 local prior=adapterLast[normalized] or -100
 if now-prior>=interval then
  adapterLast[normalized]=now
  adapterWritten[normalized]=true
  checkpoint("Adapter_"..normalized,"call","enter",roundName)
 end
end
local function adapterExit(name,ok,elapsed)
 local normalized=safePart(name,30)
 if not ok then
  state.freezeLastError="Adapter "..normalized.." raised an error"
  adapterWritten[normalized]=nil
  checkpoint("Adapter_"..normalized,"call","error",roundName)
 elseif adapterWritten[normalized] then
  adapterWritten[normalized]=nil
  checkpoint("Adapter_"..normalized,"call","ok",roundName)
 end
end
local nativeLast={}
state.faultRecorder={enter=adapterEnter,leave=adapterExit,
 nativeEnter=function(tag)
  local step=safePart(tag,40)
  local now=os.clock()
  if step:find("pointer",1,true) then
   local prior=nativeLast[step] or -100
   if now-prior<0.10 then return nil end
   nativeLast[step]=now
  end
  checkpoint("NativeInput",step,"enter",roundName)
  return step
 end,
 nativeLeave=function(step,ok)
  if step then checkpoint("NativeInput",step,ok and "ok" or "error",roundName) end
 end,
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
 limit("uiScale",0.62,1.08,false)
 return edited
end
local function restoreSaved()
 if type(env.VEXED_INK_V5_PREFS)=="table" then
  state.saveStatus="Restored from session memory"
  return
 end
 local raw,issue=readSmall(SETTINGS_PATH)
 if not raw then
  state.saveStatus=issue or "Using defaults"
  return
 end
 local ok,value=pcall(function() return Http:JSONDecode(raw) end)
 if ok and validateSaved(value) then
  env.VEXED_INK_V5_PREFS=table.clone(config)
  state.saveStatus="Restored from local file"
  if type(state.applyUIScale)=="function" then state.applyUIScale(config.uiScale,false) end
  if content then drawTab(activeTab) end
 else state.saveStatus="Invalid saved file · defaults retained" end
end
local function persistPreferences()
 local current=revision
 local settings={}
 for k,v in pairs(config) do if type(v)=="boolean" or type(v)=="number" then settings[k]=v end end
 local ok,encoded=pcall(function() return Http:JSONEncode({schema="VEXED_INK_PREFS_V5",settings=settings}) end)
 if ok and type(encoded)=="string" and #encoded<=4096 and writeSmall(SETTINGS_PATH,encoded) then
  if readSmall(SETTINGS_PATH)==encoded then
   savedRevision=current
   state.saveStatus="Saved for the next join"
   return true
  end
  state.saveStatus="Save not verified · session memory retained"
 else state.saveStatus="Save API unavailable · session memory only" end
 return false
end
function state.savePreferences()
 if not state.alive then return end
 revision+=1
 env.VEXED_INK_V5_PREFS=table.clone(config)
 local current=revision
 state.saveStatus="Saving preferences"
 task.delay(0.6,function()
  if not state.alive or current~=revision or current<=savedRevision then return end
  persistPreferences()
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
  liveAdapter=state.liveAdapter,producer=state.incidentProducer and table.clone(state.incidentProducer) or nil}
 return data
end
local function clearEngine()
 if not state.engine then return end
 local running=state.engine
 state.engine=nil
 pcall(function() running:stop() end)
 -- Intentional unload was not a crash: allow automatic startup next join.
 if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
 checkpoint("Engine","stop","ok",roundName)
 state.autoStarted=false
end
function state.stopAuto()
 generation+=1
 clearEngine()
 if revision>savedRevision then persistPreferences() end
 checkpoint("Supervisor","unload","ok",roundName)
 -- One last persisted summary on clean unload; no background timer needed.
 if #traceRows>0 then flushTrace(true) end
 writeSmall(SAFETY_PATH,"ok")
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
local startingEngine=false
local function beginEngine()
 if startingEngine then return end
 if not state.alive or not config.autoRun or state.recoveryBlock or not state.ready or state.engine or not matched then return end
 if autoAttempts>=3 then state.moduleError="Retry limit reached · stay in SAFE";return end
 autoAttempts+=1
 startingEngine=true
 local token=generation
 local startingRound=roundName
 local startingCharacter=player.Character
 local function current()
  local playing,currentRound=nativeRound()
  return state.alive and token==generation and config.autoRun and playing and currentRound==startingRound
   and player.Character==startingCharacter and not state.engine
 end
 -- A pending crash marker lets the *next* launch fall back to safe mode if Roblox
 -- dies or freezes immediately after starting the optional engine.
 checkpoint("Engine","start","enter",roundName)
 state.publish("starting","Starting lightweight round assists · monitored")
 task.defer(function()
  if not current() then
   startingEngine=false return
  end
  local ok,instance=pcall(modules.Engine.start,state,current)
  startingEngine=false
  if not current() then
   if ok and type(instance)=="table" and type(instance.stop)=="function" then
    pcall(function() instance:stop() end)
   end
   if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
   checkpoint("Engine","cancelled","ok",roundName)
   return
  end
  if not ok or type(instance)~="table" or not instance.running then
   state.moduleError="Native gameplay startup failed"
   state.freezeLastError="Engine initialization raised an error"
   checkpoint("Engine","start","error",roundName)
   state.publish("armed","Engine failed to start · protection retained")
   if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
   return
  end
  state.engine=instance
  checkpoint("Engine","start","ok",roundName)
  state.autoStarted=true
  state.publish("active","Automatic helpers running · controls follow saved switches")
 end)
end
local function monitor(dt)
 if not state.alive then return end
 if state.incidentProducer then state.incidentProducer.supervisorAt=os.clock() end
 if type(state.ensureUI)=="function" then pcall(state.ensureUI) end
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
  if traceDirty then flushTrace() end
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
local loadPart
local function retryPart(symbol,phase)
 checkpoint("Module_"..symbol,phase,"error","Lobby")
 stageFails+=1
 state.moduleError="Unable to "..phase.." "..symbol.." · retry "..stageFails
 state.publish("preparing",state.moduleError)
 if state.alive then task.delay(math.min(30,2^math.min(stageFails,5)),loadPart) end
end
loadPart=function()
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
 -- HTTP and executor compilation can yield. End/pause must take effect
 -- before an in-flight result can compile or initialize more code.
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not fetched or type(body)~="string" or #body<100 or #body>32000
   or not body:find("-- Vexed Ink V6 module",1,true) then
  retryPart(symbol,"download")
  return
 end
 checkpoint("Module_"..symbol,"download","ok","Lobby")
 checkpoint("Module_"..symbol,"compile","enter","Lobby")
 local ok,chunk=pcall(loadstring,body)
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not ok or type(chunk)~="function" then
  retryPart(symbol,"compile") return
 end
 checkpoint("Module_"..symbol,"compile","ok","Lobby")
 checkpoint("Module_"..symbol,"initialize","enter","Lobby")
 local valid,factory=pcall(chunk)
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not valid or type(factory)~="function" then
  retryPart(symbol,"initialize") return
 end
 local loaded,module=pcall(factory,modules)
 if not state.alive then return end
 if not config.autoRun then task.delay(0.6,loadPart) return end
 if not loaded or type(module)~="table" then
  retryPart(symbol,"initialize") return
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
 if not playingNow() then writeSmall(SAFETY_PATH,"ok") end
 return previousEnable()
end
local previousDisable=state.disable
state.disable=function()
 if not state.alive then return end
 generation+=1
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
-- One small independent telemetry task. Never run console/disk transport from
-- Heartbeat, event handlers, native input dispatch, or adapter constructors.
-- A stalled producer is explicit missing coverage, not a claimed culprit.
local pulseSequence=0
local pulseEnabled=true
local producer={status="starting",sequence=0,session=session,supervisorAt=os.clock(),journal="Not needed"}
state.incidentProducer=producer
local function stopProducer(reason)
 if not pulseEnabled then return end
 pulseEnabled=false
 producer.status="stopped"
 producer.reason=reason
 producer.stoppedAt=os.clock()
 state.incidentTelemetry="Transport stopped · "..reason
 -- Fault-only journal: one deferred write/readback for this producer, no retry,
 -- no frame/event/worker I/O, and no recurring filesystem heartbeat.
 local record={schema="VEXED_INK_PRODUCER_V1",version=VERSION_COMPONENT,moduleCommit=moduleCommit,
  session=session,at=os.time(),clock=os.clock(),sequence=pulseSequence,reason=reason,
  transportMs=producer.transportMs or 0,supervisorAt=producer.supervisorAt,
  coverage="producer_stop_only_not_freeze_cause"}
 producer.journal="Queued"
 task.defer(function()
  if env.VEXED_INK_V5 and env.VEXED_INK_V5~=state then producer.journal="Superseded" return end
  local ok,encoded=pcall(Http.JSONEncode,Http,record)
  local write=storageFunction("writefile")
  local read=storageFunction("readfile")
  if not ok or type(encoded)~="string" or #encoded>2048 or not write then
   producer.journal="Unavailable" return
  end
  local saved=pcall(write,"VEXED_INK_V6_PRODUCER.json",encoded)
  local checked,value=false,nil
  if saved and read then checked,value=pcall(read,"VEXED_INK_V6_PRODUCER.json") end
  producer.journal=saved and checked and value==encoded and "Bytes verified" or "Not verified"
 end)
end
local function incidentPulse()
 if not state.alive or not pulseEnabled then return end
 pulseSequence+=1
 producer.sequence=pulseSequence
 producer.status="sampling"
 producer.attemptAt=os.clock()
 local gameplay
 if state.engine and state.engine.running then
  local ok,value=pcall(state.engine.diagnostics,state.engine)
  if ok then gameplay=value else producer.diagnosticsErrors=(producer.diagnosticsErrors or 0)+1 end
 end
 -- Preserve both categories: a previous adapter error must not hide a later
 -- native failure (the private collector retains at most 1400 error characters).
 local faults={}
 local nativeFailure=gameplay and gameplay.lastNativeFailure or state.lastNativeFailure
 if nativeFailure then
  local f=nativeFailure
  faults[#faults+1]="Native "..f.call.." at "..string.format("%.3f",f.at).."s: "..f.error:sub(1,600)
 end
 local adapterFailure=gameplay and gameplay.lastAdapterError and
  {call=gameplay.lastAdapterFailure,error=gameplay.lastAdapterError,at=gameplay.lastAdapterFailureAt}
  or state.lastGameplayFailure
 if adapterFailure then
  faults[#faults+1]="Adapter "..tostring(adapterFailure.call).." at "..
   string.format("%.3f",adapterFailure.at or 0).."s: "..adapterFailure.error:sub(1,600)
 end
 local packet={schema="VEXED_INK_FLIGHT_V1",universe=7008097940,version=VERSION_COMPONENT,
  kind="pulse",session=session,clock=os.clock(),at=os.time(),sequence=pulseSequence,
  round=roundName,mode=state.mode,active=gameplay and gameplay.activeAdapter or "idle",trace=state.freezeTrace,
  worker=gameplay and gameplay.runtime or nil,adapters=gameplay and gameplay.adapters or {},
  error=#faults>0 and table.concat(faults," | "):sub(1,1400) or nil,
  producer={status="sampling",priorSentAt=producer.sentAt,priorTransportMs=producer.transportMs,
   supervisorAt=producer.supervisorAt,diagnosticsErrors=producer.diagnosticsErrors or 0},
  moduleCommit=moduleCommit,coverage="sampled_1Hz_not_instruction_trace"}
 local ok,encoded=pcall(Http.JSONEncode,Http,packet)
 if not ok then stopProducer("encode_failed") return end
 if type(encoded)~="string" or #encoded>4096 then stopProducer("packet_bound") return end
 producer.status="sending"
 local before=os.clock()
 local sent=pcall(print,"[VEXED INK FLIGHT] "..encoded)
 producer.transportMs=(os.clock()-before)*1000
 if not sent then stopProducer("console_failed") return end
 producer.sentAt=os.clock()
 if producer.transportMs>50 then stopProducer("console_slow") return end
 producer.status="waiting"
 if state.alive then task.delay(1,incidentPulse) end
end
state.incidentTelemetry="Independent sampled activity · 1 Hz"
task.delay(1,incidentPulse)
return state
