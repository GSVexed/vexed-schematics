local function json(v)
    local t=type(v)
    if t=="nil" then return "null" elseif t=="boolean" or t=="number" then return tostring(v)
    elseif t=="string" then return '"'..v:gsub('[%z\1-\31\\"]',function(c) return ({['"']='\\"',['\\']='\\\\',['\n']='\\n',['\r']='\\r',['\t']='\\t'})[c] or ('\\u%04x'):format(c:byte()) end)..'"'
    elseif t=="table" then
        local out={}
        if #v>0 then for i=1,#v do out[#out+1]=json(v[i]) end return '['..table.concat(out,',')..']' end
        for k,value in pairs(v) do out[#out+1]=json(tostring(k))..':'..json(value) end
        table.sort(out) return '{'..table.concat(out,',')..'}'
    end
    error("Unsupported JSON type")
end
local Core=assert(loadstring(CORE))()
assert(Core.base64("")=="" and Core.base64("abc")=="YWJj" and Core.base64("hello")=="aGVsbG8=" and Core.base64(string.char(0,0,255))=="AAD/")
local now,outputs=0,{}
local ledger=Core.new({JSONEncode=function(_,v) return json(v) end},function() return now end,function(s) outputs[#outputs+1]=s end)
local n=ledger:emit("instance",{id=1,name="test"})
assert(n==1 and ledger:send({schema="test"},true))
local first=outputs[1]
now=1;assert(ledger:send({schema="test"},false));assert(outputs[2]==first,"An unacknowledged row was not replayed")
assert(not ledger:ack(2) and ledger:ack(1) and ledger.bytes==0)
local finish=ledger:emit("instance",{id=2,value=string.rep("x",20000)})
assert(finish and finish>2 and ledger.rows[ledger.first].row.kind=="fragment","Large metadata was dropped instead of fragmented")
now=2;ledger:send({schema="test"},true)
assert(#outputs[#outputs]<=12000)
assert(ledger:ack(ledger.sequence))
for _=1,10000 do if not ledger:emit("sample",{value=string.rep("x",1000)}) then break end end
assert(ledger.bytes<ledger.maxBytes+2000 and ledger.dropped>0,"Transport did not apply bounded backpressure")
print("PASS: binary base64, ordered replay, durable acknowledgements, large-row fragmentation, packet bounds and memory backpressure.")

local wrong=fixture();local native=0
wrong.env.readfile=function() native+=1 error("forbidden") end
assert(wrong:load(BUNDLE)==nil and native==0,"Wrong-game guard touched native APIs")
local k=fixture();k.game.GameId=10780119387
k.services.HttpService.JSONEncode=function(_,v) return json(v) end
local reads,writes,decompiles,bytecodes=0,0,0,0
k.env.readfile=function() reads+=1 error("No executor file access") end
k.env.writefile=function() writes+=1 error("No executor file access") end
k.env.appendfile=k.env.writefile
k.env.decompile=function() decompiles+=1 error("No in-game decompilation") end
k.env.getscriptbytecode=function() bytecodes+=1 return string.char(6).."native-test-bytecode" end
k.object("ModuleScript","VehicleController",k.services.ReplicatedStorage)
local folder=k.object("Folder","Scene",k.services.Workspace)
for i=1,1200 do k.object("Part","Curb"..i,folder) end
local instanceWrites=0
local function spy(o)
    local mt=getmetatable(o);local prior=mt.__newindex
    mt.__newindex=function(a,b,c) instanceWrites+=1 return prior(a,b,c) end
    for _,child in ipairs(o:GetChildren()) do spy(child) end
end
spy(k.game)
local state=k:load(BUNDLE)
assert(state and state.running and state.collecting)
for _=1,600 do k:frame(1/60) end
assert(bytecodes==0,"Native bytecode export ran before the PC persisted its begin marker")
assert(state.coverage.nodes>1000 and state.coverage.lastScanWork<=48,"Broad discovery was absent or unbounded")
assert((k.renderTreeReads or 0)==0 and reads==0 and writes==0 and decompiles==0 and instanceWrites==0,"Read-only or render budget invariant failed")
for _=1,120 do state.Acknowledge(state.session,state.ledger.sequence,true) k:frame(1/60) end
assert(bytecodes==1 and state.coverage.bytecode==1,"Idle bytecode capture did not complete after acknowledgement")
-- Late GUI additions must inherit their chat/text-box exclusions.
local chat=k.object("Frame","Chat",k.pg)
k.object("TextLabel","Message",chat,{Text="SECRET_CHAT_TEXT"})
k.object("TextBox","UnrelatedInput",k.pg,{Text="SECRET_TYPED_TEXT"})
for _=1,120 do k:frame(1/60) end
for _,entry in pairs(state.ledger.rows) do assert(not entry.raw:find("SECRET_CHAT_TEXT",1,true) and not entry.raw:find("SECRET_TYPED_TEXT",1,true)) end
state.Stop()
state.Acknowledge(state.session,state.ledger.sequence,true);k:frame(1/60)
assert(not state.running and #state.connections==0)
assert(reads==0 and writes==0 and decompiles==0)
print("PASS: correct-game isolation, broad streaming inventory, zero gameplay/file writes, no render tree reads, acknowledged bytecode start, privacy exclusions and drain/stop cleanup.")

local drive=fixture();drive.game.GameId=10780119387;drive.services.HttpService.JSONEncode=function(_,v) return json(v) end
local count=0;drive.env.getscriptbytecode=function() count+=1 return string.char(6).."test" end
drive.object("ModuleScript","CarTune",drive.services.ReplicatedStorage)
local model=drive.object("Model","Car",drive.services.Workspace)
local seat=drive.object("VehicleSeat","DriveSeat",model,{AssemblyRootPart=drive.root,CFrame=drive.cf(0,0,0),ThrottleFloat=1,SteerFloat=0})
drive.humanoid.SeatPart=seat
local capture=drive:load(BUNDLE)
for _=1,1200 do capture.Acknowledge(capture.session,capture.ledger.sequence,true) drive:frame(1/60) end
assert(count==0,"Bytecode extraction ran while driving or sitting in a vehicle")
assert(capture.coverage.nodes>0 and capture.running)
capture.Stop();capture.Acknowledge(capture.session,capture.ledger.sequence,true);drive:frame(1/60)
print("PASS: vehicle/driver telemetry remains active while native script exports stay paused in a car.")

local boot=fixture();boot.game.GameId=10780119387;boot.services.HttpService.JSONEncode=function(_,v) return json(v) end
local fetches=0
boot.game.props.HttpGet=function(_,url) assert(url:find("90c5a58dbb4b5eddbeb18c892138dc1b18aa279e",1,true));fetches+=1 return BUNDLE end
local original=boot:load(LOADER);assert(original.running and fetches==1)
local bridge=boot.pg:FindFirstChild("VexedBVSBridge");local controller=bridge:FindFirstChild("Control")
assert(bridge.ResetOnSpawn==false and bridge:GetAttribute("Owner")=="VEXED_BVS_BRIDGE_V1")
boot.env.VEXED_BVS_CAPTURE=nil
local duplicate=boot:load(LOADER);assert(duplicate.running and fetches==1,"Separated executor environment started a duplicate collector")
assert(not controller:Invoke("ack","foreign",original.ledger.sequence,true))
assert(controller:Invoke("ack",original.session,original.ledger.sequence,true))
assert(controller:Invoke("status").saved==original.ledger.sequence)
assert(controller:Invoke("stop"));controller:Invoke("ack",original.session,original.ledger.sequence,true);boot:frame(1/60)
assert(not original.running)
print("PASS: bootstrap bridge survives environment separation, prevents duplicates, checks sessions, saves and stops without accessing files.")
