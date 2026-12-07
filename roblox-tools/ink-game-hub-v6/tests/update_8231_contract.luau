-- Model the exact classes and missing lobby-only instance observed in revision8231.
-- This verifies compatibility with those observations, not every updated game mechanic.
local k=fixture()
function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
local rep=k.services.ReplicatedStorage
local unreliable=rep.Remotes.EffectsUnreliable
unreliable.ClassName="UnreliableRemoteEvent"
local effects=k.object("Folder","Effects",rep)
local images=k.object("Folder","Images",effects)
local lights=k.object("Folder","TrafficLights",images)
local red=k.object("ImageLabel","RedLight",lights,{Image="rbxassetid://fixture_red"})
local green=k.object("ImageLabel","GreenLight",lights,{Image="rbxassetid://fixture_green"})
local h=k:load(AUTOEXEC)
h.settings.redlight=true
for _=1,52 do k:frame(.35) end
assert(h.ready and not h.engine and k.humanoid.WalkSpeed==16,
 "The absence of a lobby traffic indicator activated gameplay or broke staging")
h.setMenu(false)
k.round.Value="RedLightGreenLightChristmas"
k.services.Workspace.Values.GameStarted.Value=true
for _=1,15 do k:frame(.08) end
local engine=assert(h.engine)
assert(engine.round=="RedLightGreenLight" and engine:diagnostics().adapters.assists)
-- An UnreliableRemoteEvent is a valid effect source even without a GUI indicator.
unreliable.OnClientEvent:Fire({EffectName="TrafficLight",RedLight=true})
for _=1,8 do k:frame(.05) end
assert(k.humanoid.WalkSpeed==0,"UnreliableRemoteEvent did not deliver red feedback")
unreliable.OnClientEvent:Fire({EffectName="TrafficLight",GreenLight=true})
for _=1,8 do k:frame(.05) end
assert(k.humanoid.WalkSpeed==16,"Unreliable green feedback did not restore speed")
-- The round may stream its indicator after activation; the image fallback must recover.
local impact=k.pg:FindFirstChild("ImpactFrames")
local indicator=k.object("ImageLabel","TrafficLightEmpty",impact,{Image=red.Image})
for _=1,8 do k:frame(.05) end
assert(k.humanoid.WalkSpeed==0,"A late native indicator was never discovered")
indicator.Image=green.Image
for _=1,8 do k:frame(.05) end
assert(k.humanoid.WalkSpeed==16,"Native image green transition did not restore movement")
h.shutdown()
for _=1,10 do k:frame(.1) end
assert(not engine.running and k.humanoid.WalkSpeed==16 and next(k.bound)==nil)
for _,s in ipairs({rep.Remotes.Effects.OnClientEvent,unreliable.OnClientEvent}) do
 for _,c in ipairs(s.handlers) do assert(not c.Connected,"Update-contract listener survived unload") end
end
print("PASS: revision8231 contracts accept unreliable effects, Christmas aliases and late indicators without lobby gameplay")
