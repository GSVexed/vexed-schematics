-- Vexed Ink v4.0.2 SAFE autoexec (owned Ink-only bootstrap).
-- Self-contained startup; feature bundle is optional and downloaded only on activation.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
-- Vexed Ink v4 SAFE core; zero gameplay work until activation.
-- Vexed Ink v4 lightweight SAFE core. No RunService listeners, world indexes or simulated input at startup.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local VERSION="4.0.2"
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
 visualLimit=8,fearTarget=5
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
local gui,window,content,summary,button,modeText,tabButtons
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
  modeText.Text="INK v4 / "..state.mode
  modeText.TextColor3=state.mode=="SAFE" and C.mint or state.mode=="ACTIVE" and C.orange or C.muted
 end
 if button then button.Text=state.engine and "UNLOAD GAMEPLAY HELPERS" or state.busy and "CANCEL LOADING" or "ACTIVATE HELPERS" end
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
local entries={
 Assist={
  {"qte","Fight QTE","Match native button timing"},
  {"cookie","Auto Cookie","Trace native cookie outline"},
  {"breathing","Breathing","Backup fear management"},
  {"tug","Tug of War","React to native checks"},
  {"recovery","Recovery","Lunchbox timing assistance"},
  {"balance","Rope Balance","Correct native balance prompts"},
  {"pentathlon","Pentathlon","Gonggi / Stone / Top / Jegi"},
  {"ddakjiGuide","Ddakji Guide","Power meter guidance · aim remains manual"},
  {"jump","Rope Jump","Experimental prediction; default OFF"},
  {"redlight","Red Light Brake","Stop movement on signal; default OFF"}
 },
 World={
  {"overlays","World Overlays","Master outlines and labels switch"},
  {"players","Player ESP","Outline-only; OFF / OUTLINES / NAMES",3},
  {"glass","Glass Bridge","Evidence-based tiles; OFF / OUTLINES / TAGS",3},
  {"glassGuide","Next Glass Tile","Highlight next verified panel"},
  {"mingle","Mingle","Room-count guidance"},
  {"hns","Hide & Seek","Key, door and exit information"},
  {"hnsFocus","HNS Target Focus","ALL / THREATS",2},
  {"guards","Guard ESP","Disabled by default"},
  {"threats","Threat Awareness","Nearby enemies and cooldowns"}
 },
 System={
  {"zoom","Extended Zoom","OFF unless explicitly enabled"},
  {"fovEnabled","Custom FOV","OFF unless explicitly enabled"},
  {"antiidle","Anti-AFK","Input-owned idle action; default OFF"},
  {"roleColours","Role Colours","Hider/hunter outline colours"},
  {"hnsNames","HNS Name Tags","Minimal names"},
  {"objectNames","Object Labels","Doors and exits"},
 }
}
local activeTab="Assist"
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
local function applyPreset(mode)
 if mode=="Minimal" then
  for _,key in ipairs({"qte","cookie","breathing","tug","recovery","balance","pentathlon","jump","redlight","overlays","zoom","fovEnabled","antiidle","threats"}) do config[key]=false end
  config.players=0 config.glass=0
 elseif mode=="Balanced" then
  config.qte=true config.cookie=true config.breathing=true config.tug=true config.recovery=true
  config.balance=true config.pentathlon=true config.ddakjiGuide=true
  config.jump=false config.redlight=false config.overlays=false config.players=0 config.glass=0
  config.zoom=false config.fovEnabled=false config.antiidle=false
 end
 env.VEXED_INK_V4_PREFS=table.clone(config)
end
local function drawTab(name)
 if not content then return end
 activeTab=name
 for _,con in ipairs(rowConnections) do pcall(function() con:Disconnect() end) end
 rowConnections={}
 for _,child in ipairs(content:GetChildren()) do
  if child:IsA("Frame") or child:IsA("TextButton") then child:Destroy() end
 end
 local chosen=entries[name] or {}
 if name=="Diagnostics" then
  local info=snapshot()
  local rows={
   {"STATUS",info.mode.." · "..info.message},
   {"ENGINE",info.loaded and "Gameplay module active" or "SAFE · No gameplay module loaded"},
   {"CURRENT ROUND",info.gameplay and tostring(info.gameplay.round) or "Not monitored in SAFE mode"},
   {"FRAME COST",info.gameplay and tostring(math.floor((info.gameplay.maxFrameMs or 0)*10+0.5)/10).." ms worst" or "No frame callback"},
   {"SCHEDULER",info.gameplay and tostring(info.gameplay.ticks or 0).." ticks" or "Inactive"},
   {"INPUT STATUS",info.gameplay and tostring(info.gameplay.input or "Normal") or "No injected input"},
  }
  local function addButton(txt,fn,index)
   local b=new("TextButton",content,{Text=txt,LayoutOrder=index,Size=UDim2.new(1,-10,0,32),
    BackgroundColor3=C.surface,TextColor3=C.white,Font=Enum.Font.GothamMedium,
    TextSize=11,BorderSizePixel=0,AutoButtonColor=false})
   corners(b,6)
   rowConnections[#rowConnections+1]=b.MouseButton1Click:Connect(fn)
  end
  for i,pair in ipairs(rows) do
   local f=new("Frame",content,{LayoutOrder=i,Size=UDim2.new(1,-10,0,43),BackgroundColor3=C.panel,BorderSizePixel=0})
   corners(f,6)
   label(f,pair[1],{11,5},{388,14},9,C.muted)
   label(f,pair[2],{11,21},{389,17},11,C.white)
  end
  addButton("REFRESH SESSION STATUS",function() drawTab("Diagnostics") end,50)
  addButton("COPY DIAGNOSTICS · ON DEMAND",function()
   local fn=env.setclipboard or setclipboard
   if type(fn)=="function" then
    local ok,body=pcall(function()return game:GetService("HttpService"):JSONEncode(snapshot()) end)
    if ok and type(body)=="string" and #body<8192 then pcall(fn,body) end
   end
  end,51)
  addButton("APPLY BALANCED ASSISTS PRESET",function() applyPreset("Balanced");drawTab("Diagnostics") end,52)
  addButton("APPLY MINIMAL PERFORMANCE PRESET",function() applyPreset("Minimal");drawTab("Diagnostics") end,53)
  addButton("UNLOAD GAMEPLAY NOW",function() state.disable();drawTab("Diagnostics") end,54)
 else
 for index,item in ipairs(chosen) do
  local key,title,description,options=item[1],item[2],item[3],item[4]
  local frame=new("Frame",content,{Name=key,Size=UDim2.new(1,-10,0,62),
   LayoutOrder=index,BackgroundColor3=C.panel,BorderSizePixel=0})
  corners(frame,8)
  label(frame,title,{12,8},{208,19},12,C.white)
  label(frame,description,{12,30},{260,17},10,C.muted)
  local t=new("TextButton",frame,{Size=UDim2.fromOffset(82,26),
   Position=UDim2.new(1,-94,0,18),BackgroundColor3=C.surface,BorderSizePixel=0,
   Font=Enum.Font.GothamMedium,TextSize=10,TextColor3=C.mint,AutoButtonColor=false})
  corners(t,6)
  local function update()
   local value=config[key]
   if options==3 then t.Text=({"OFF","OUTLINE","+NAMES"})[(value or 0)+1]
   elseif options==2 then t.Text=({"ALL","THREATS"})[(value or 0)+1]
   else t.Text=value and "ON" or "OFF" end
   t.BackgroundColor3=(value==true or type(value)=="number" and value>0) and C.surface or C.base
  end
  rowConnections[#rowConnections+1]=t.MouseButton1Click:Connect(function()
   if options then config[key]=(config[key]+1)%options else config[key]=not config[key] end
   if (key=="players" or key=="glass" or key=="mingle" or key=="hns") and
     (config[key]==true or type(config[key])=="number" and config[key]>0) then
    config.overlays=true
   end
   env.VEXED_INK_V4_PREFS=table.clone(config)
   update()
  end)
  update()
 end
 end
 for tab,control in pairs(tabButtons or {}) do
  control.BackgroundColor3=(tab==name) and C.mint or C.surface
  control.TextColor3=(tab==name) and C.base or C.white
 end
end
local function buildUI()
 if gui then return end
 local parent=player:FindFirstChildOfClass("PlayerGui")
 if not parent then return end
 gui=new("ScreenGui",parent,{Name="VexedInkV4Safe",ResetOnSpawn=false,
  IgnoreGuiInset=true,DisplayOrder=124,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
 window=new("Frame",gui,{Name="Window",Active=true,Size=UDim2.fromOffset(455,555),
  Position=UDim2.fromOffset(44,105),BackgroundColor3=C.base,BorderSizePixel=0})
 corners(window,14)
 new("UIStroke",window,{Color=C.stroke,Thickness=1})
 local accent=new("Frame",window,{Name="Accent",Size=UDim2.fromOffset(66,2),Position=UDim2.fromOffset(20,70),
    BackgroundColor3=C.mint,BorderSizePixel=0})
 corners(accent,1)
 local viewport=(game:GetService("Workspace").CurrentCamera and game:GetService("Workspace").CurrentCamera.ViewportSize) or Vector2.new(1920,1080)
 local scale=math.min(1,math.max(0.6,math.min((viewport.X-28)/455,(viewport.Y-28)/555)))
 new("UIScale",window,{Scale=scale})
 local dragging=false
 local pointerStart,positionStart
 on(window.InputBegan,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 and window.Visible then
   local top=window.AbsolutePosition.Y
   if event.Position.Y>=top and event.Position.Y<=top+64*scale then
    dragging=true
    pointerStart=event.Position
    positionStart=window.Position
   end
  end
 end)
 on(Input.InputChanged,function(event)
  if not dragging or event.UserInputType~=Enum.UserInputType.MouseMovement then return end
  local diff=event.Position-pointerStart
  local v=(game:GetService("Workspace").CurrentCamera and game:GetService("Workspace").CurrentCamera.ViewportSize) or viewport
  local x=math.clamp(positionStart.X.Offset+diff.X,0,math.max(0,v.X-455*scale))
  local y=math.clamp(positionStart.Y.Offset+diff.Y,0,math.max(0,v.Y-555*scale))
  window.Position=UDim2.fromOffset(x,y)
 end)
 on(Input.InputEnded,function(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
 end)
 label(window,"VEXED / INK",{20,15},{260,18},12,C.mint).Font=Enum.Font.GothamBold
 label(window,"Survival toolkit · stable by design",{20,37},{390,24},17,C.white).Font=Enum.Font.GothamMedium
 local close=new("TextButton",window,{Text="×",Position=UDim2.fromOffset(414,12),
  Size=UDim2.fromOffset(27,25),TextSize=21,TextColor3=C.muted,BackgroundTransparency=1})
 on(close.MouseButton1Click,function() state.setMenu(false) end)
 modeText=label(window,"INK v4 / SAFE",{20,78},{350,21},12,C.mint)
 summary=label(window,"No gameplay code loaded",{20,101},{415,26},11,C.muted)
 button=new("TextButton",window,{Text="ACTIVATE HELPERS",Size=UDim2.fromOffset(415,37),
  Position=UDim2.fromOffset(20,135),BackgroundColor3=C.mint,TextColor3=C.base,
  Font=Enum.Font.GothamBold,TextSize=12,BorderSizePixel=0,AutoButtonColor=false})
 corners(button,8)
 on(button.MouseButton1Click,function()
  if state.busy then state.disable() return end
  if state.engine then state.disable() else state.enable() end
 end)
 tabButtons={}
 for i,tab in ipairs({"Assist","World","System","Diagnostics"}) do
  local b=new("TextButton",window,{Text=tab,Size=UDim2.fromOffset(97,30),
   Position=UDim2.fromOffset(20+(i-1)*104,188),BackgroundColor3=C.surface,
   TextColor3=C.white,Font=Enum.Font.GothamMedium,TextSize=11,BorderSizePixel=0,
   AutoButtonColor=false})
  corners(b,6)
  tabButtons[tab]=b
  on(b.MouseButton1Click,function() drawTab(tab) end)
 end
 content=new("ScrollingFrame",window,{Name="Settings",Position=UDim2.fromOffset(20,231),
  Size=UDim2.fromOffset(415,279),BackgroundTransparency=1,BorderSizePixel=0,
  ScrollBarThickness=3,ScrollBarImageColor3=C.stroke,AutomaticCanvasSize=Enum.AutomaticSize.Y,
  CanvasSize=UDim2.fromOffset(0,0)})
 new("UIListLayout",content,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
 label(window,"RIGHT CTRL · MENU     END · UNLOAD",{20,520},{390,21},10,C.muted)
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
 if gui then gui:Destroy() gui=nil end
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
