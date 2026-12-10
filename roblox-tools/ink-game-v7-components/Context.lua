-- Vexed Ink Core 7 module Context / 7.0.0.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Scope=deps.Scope
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local QTE=deps.QTE
local Cookie=deps.Cookie
local Tug=deps.Tug
local Jump=deps.Jump
local Glass=deps.Glass
local HNS=deps.HNS
local Visuals=deps.Visuals
local Engine=deps.Engine
local Context={}
Context.__index=Context
local ALIAS={SkySquidGames="SkySquidGame",RedLightGreenLightHalloween="RedLightGreenLight",RedLightGreenLightChristmas="RedLightGreenLight",
    GlassSteppingStones="GlassBridge",HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek",HideAndSeekChristmas="HideAndSeek"}
function Context.new(world,players,player,http)
    return setmetatable({world=world,players=players,player=player,http=http,roster={},rosterRaw=nil},Context)
end
function Context:poll()
    local values=U.find(self.world,"Values")
    local current=U.find(values,"CurrentGame")
    self.rawRound=tostring(current and current.Value or "")
    self.round=ALIAS[self.rawRound] or self.rawRound
    self.started=U.get(U.find(values,"GameStarted"),"Value")==true
    self.pg=self.player:FindFirstChildOfClass("PlayerGui")
    self.character=self.player.Character
    self.humanoid=self.character and self.character:FindFirstChildOfClass("Humanoid")
    self.root=U.find(self.character,"HumanoidRootPart")
    self.alive=self.humanoid~=nil and self.humanoid.Health>0 and not U.find(self.character,"Dead") and self.player:GetAttribute("IsDead")~=true
    self.guard=self.player:GetAttribute("IsGuard")==true
    self.hider=self.player:GetAttribute("IsHider")==true
    self.hunter=self.player:GetAttribute("IsHunter")==true
    local raw=U.get(U.find(values,"CurrentPlayersAliveTBL"),"Value")
    if raw~=self.rosterRaw then
        self.rosterRaw=raw self.roster={} self.rosterKnown=false
        if type(raw)=="string" then
            local ok,list=pcall(function() return self.http:JSONDecode(raw) end)
            if ok and type(list)=="table" then
                self.rosterKnown=true
                for _,name in pairs(list) do if type(name)=="string" then self.roster[name]=true end end
            end
        end
    end
    self.participant=not self.guard and (not self.rosterKnown or self.roster[self.player.Name]==true)
    return self
end
function Context:isMatch() return self.started==true and self.round~="" and self.round~="Lobby" end
function Context:living(person)
    local character=person.Character
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    return humanoid and humanoid.Health>0 and not U.find(character,"Dead") and person:GetAttribute("IsDead")~=true
end
function Context:contestant(person)
    return self:living(person) and person:GetAttribute("IsGuard")~=true and (not self.rosterKnown or self.roster[person.Name]==true)
end
function Context:people()
    if not self.peopleAt or os.clock()-self.peopleAt>=0.3 then self.peopleList=self.players:GetPlayers() self.peopleAt=os.clock() end
    return self.peopleList or {}
end
return Context
end
