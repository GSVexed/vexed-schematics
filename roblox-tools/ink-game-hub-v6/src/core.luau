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
