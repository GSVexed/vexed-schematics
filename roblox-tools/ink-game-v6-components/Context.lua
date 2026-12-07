-- Vexed Ink V6 module Context / 6.3.2.
if game.GameId~=7008097940 then return end
return function(deps)
local U=deps.U
local Logic=deps.Logic
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local QTE=deps.QTE
local Cookie=deps.Cookie
local Checks=deps.Checks
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
local Context={}
Context.__index=Context
local ALIAS={SkySquidGames="SkySquidGame",RedLightGreenLightHalloween="RedLightGreenLight",
    RedLightGreenLightChristmas="RedLightGreenLight",GlassSteppingStones="GlassBridge",
    HideNSeek="HideAndSeek",HideAndSeekHalloween="HideAndSeek"}
function Context.new(world,rep,players,player,http)
    return setmetatable({world=world,rep=rep,players=players,player=player,http=http,roster={},rosterRaw=nil},Context)
end
function Context:poll(allowCached)
    local clock=os.clock()
    if self.serverAnchor then self.serverNow=self.serverAnchor+clock-self.serverClock end
    if allowCached and self.lastPoll and clock-self.lastPoll<1/30 then return self end
    self.lastPoll=clock
    local values=U.find(self.world,"Values")
    local current=U.find(values,"CurrentGame")
    self.rawRound=tostring(current and current.Value or "")
    self.round=ALIAS[self.rawRound] or self.rawRound
    self.started=U.get(U.find(values,"GameStarted"),"Value")==true
    self.hardcore=U.get(U.find(values,"HardcoreMode"),"Value")==true
    self.pg=self.player:FindFirstChildOfClass("PlayerGui")
    self.character=self.player.Character
    self.humanoid=self.character and self.character:FindFirstChildOfClass("Humanoid")
    self.root=U.find(self.character,"HumanoidRootPart")
    self.alive=self.humanoid~=nil and self.humanoid.Health>0 and not U.find(self.character,"Dead") and self.player:GetAttribute("IsDead")~=true
    self.guard=self.player:GetAttribute("IsGuard")==true
    self.hider=self.player:GetAttribute("IsHider")==true
    self.hunter=self.player:GetAttribute("IsHunter")==true
    self.timeLeft=self.world:GetAttribute("CurrentGameTime")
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
    local recovery=U.find(self.pg,"LunchboxRecoveryCheck")
    if not recovery or not U.visible(recovery,self.pg) then
        self.serverAnchor=nil self.serverNow=nil self.serverClock=nil
    elseif not self.serverClock or clock-self.serverClock>=0.5 then
        local ok,now=pcall(function() return self.world:GetServerTimeNow() end)
        self.serverAnchor=ok and now or nil self.serverNow=self.serverAnchor self.serverClock=clock
    end
    return self
end
-- Centralized lobby recognition: Ink may use "Lobby" as a real round label.
-- The live match flag is authoritative for gating high-frequency assistance.
function Context:isLobby()
    return self.started~=true or self.round=="" or self.round=="Lobby"
end
function Context:living(person)
    local character=person.Character
    local hum=character and character:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health>0 and not U.find(character,"Dead") and person:GetAttribute("IsDead")~=true
end
function Context:contestant(person)
    return self:living(person) and person:GetAttribute("IsGuard")~=true and (not self.rosterKnown or self.roster[person.Name]==true)
end
function Context:people()
    if not self.peopleAt or os.clock()-self.peopleAt>=0.25 then self.peopleList=self.players:GetPlayers() self.peopleAt=os.clock() end
    return self.peopleList
end
function Context:count()
    local n=0 for _,person in ipairs(self:people()) do if self:contestant(person) then n+=1 end end return n
end
return Context
end
