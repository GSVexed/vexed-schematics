local k=fixture()
k.env.U=k:load(SOURCES.util)
local Telemetry=k:load(SOURCES.telemetry)
local Recorder=k:load(SOURCES.recorder)
local t=Telemetry.new(k.env,k.services.HttpService,"3.2.0")
local state={version="3.2.0",sessionId="ink-1-2",running=true,settings={diagnostics=true,zoom=true},preferencesRevision=0,activeFeatures={}}
local perf={current={fps=60,stalls=0},adapters={},lastFrame=0}
local r=Recorder.new(k.env,k.services.HttpService,state,t,perf)
for i=1,120 do t:record("qte","input_sent",{ratio=0.5}) end
assert(r:send(false))
local first=k.encodings[#k.encodings]
assert(#first.events==64 and first.sequence==64 and first.latestSequence==120)
k:advance(5);assert(r:send(false))
assert(k.encodings[#k.encodings].events[1].n==1,"Unacknowledged records were silently discarded")
assert(not r:ack("wrong",0,64,true))
assert(r:ack(state.sessionId,0,64,true))
k:advance(5);assert(r:send(false))
assert(#k.encodings[#k.encodings].events==56 and k.encodings[#k.encodings].events[1].n==65)
-- A failed output is contained and backed off; it cannot fall back to a file.
local emits=#k.encodings
k.env.print=function() error("Simulated unavailable console") end
k:advance(5);assert(not r:send(false));assert(not r.emitting)
for _=1,100 do assert(not r:send(false)) end
assert(#k.encodings==emits+1,"Failed transport spun continuously")
k.env.print=function() end;k:advance(31)
state.settings.diagnostics=false;t.enabled=false
assert(r:send(false));local quiet=k.encodings[#k.encodings]
assert(not quiet.diagnostics and #quiet.events==0 and next(quiet.metrics)==nil,"OFF leaked diagnostic events")
state.settings.diagnostics=true;t.enabled=true
k:advance(2);local row=r:beginBoundary("virtual:E:down")
k:advance(0.7);r:endBoundary(row,true)
local endPacket=k.encodings[#k.encodings]
assert(endPacket.kind=="boundary" and endPacket.durationMs>=699 and endPacket.phase=="end")
local n=#k.encodings
for _=1,100 do local sampled=r:beginBoundary("virtual:pointer");r:endBoundary(sampled,true) end
assert(#k.encodings<=n+2,"Boundary sampling created a per-input log storm")
assert(not next(k.files),"Recorder used native files")
print("PASS: bounded replay until acknowledgement, batch continuation, transport backoff, diagnostic OFF, slow native-call evidence and sampled boundary rate.")
