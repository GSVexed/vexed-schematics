local k=fixture()
k.env.U=k:load(SOURCES.util) k.env.Index=k:load(SOURCES.index) k.env.Logic=k:load(SOURCES.logic)
local Context=k:load(SOURCES.context) local Visuals=k:load(SOURCES.visuals)
local hunter=k.object("Player","HunterName",k.services.Players) hunter.attributes.IsHunter=true
hunter.Character=k.object("Model","HunterCharacter",k.services.Workspace)
local hum=k.object("Humanoid","Humanoid",hunter.Character,{Health=100,MaxHealth=100})
k.object("Part","HumanoidRootPart",hunter.Character,{Position=k.vector(10,0,0)})
local ally=k.object("Player","AllyName",k.services.Players) ally.attributes.IsHider=true
ally.Character=k.object("Model","AllyCharacter",k.services.Workspace)
k.object("Humanoid","Humanoid",ally.Character,{Health=100,MaxHealth=100})
k.object("Part","HumanoidRootPart",ally.Character,{Position=k.vector(12,0,0)})
k.players={k.player,hunter,ally} k.player.attributes.IsHider=true k.round.Value="HideAndSeek"
local ctx=Context.new(k.services.Workspace,k.services.ReplicatedStorage,k.services.Players,k.player,k.services.HttpService):poll()
local v=Visuals.new(k.services.Workspace)
local config={players=1,hnsNames=true,hnsFocus=1,roleColours=true,guards=false,distance=700,glass=0,objectNames=true}
v:update(ctx,config,{mingle={},hns={}})
assert(v.records[hunter.Character] and not v.records[ally.Character],"Hider threat filter was wrong")
local row=v.records[hunter.Character]
assert(row.highlight.FillTransparency==1 and row.tag.Enabled and row.label.Text=="HunterName","HNS did not use outline-only visuals and a simple name")
config.hnsNames=false v:update(ctx,config,{mingle={},hns={}})
assert(not row.tag.Enabled,"Name-tag preference was ignored")
config.hnsNames=true hum.Health=0 v:update(ctx,config,{mingle={},hns={}})
assert(not v.records[hunter.Character] and row.highlight.props.destroyed,"Dead target aura survived")
v:Destroy()
print("PASS: HNS role/threat filtering, simple per-round names, outline-only fill, tag toggle and dead-target cleanup.")
