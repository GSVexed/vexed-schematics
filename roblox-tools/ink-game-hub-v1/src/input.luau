local Sender={}
Sender.__index=Sender
local VK={Q=81,E=69,R=82,F=70,G=71,A=65,D=68,Space=32}
local CONTROLLER={ButtonX=true,ButtonY=true,ButtonA=true,ButtonB=true}
function Sender.new(env,input,gameObject)
    local ok,manager=pcall(function() return gameObject:GetService("VirtualInputManager") end)
    return setmetatable({env=env,input=input,game=gameObject,manager=ok and manager or nil,held={},alive=true,count=0},Sender)
end
function Sender:release(name)
    local backend=self.held[name]
    if not backend then return end
    self.held[name]=nil
    if backend=="virtual" then
        pcall(function() self.manager:SendKeyEvent(false,Enum.KeyCode[name],false,self.game) end)
    else
        pcall(self.env.keyrelease or keyrelease,VK[name])
    end
end
function Sender:pulse(name)
    if not self.alive or not (VK[name] or CONTROLLER[name]) or self.held[name] or self.input:GetFocusedTextBox() then return false end
    local key=Enum.KeyCode[name]
    if self.input:IsKeyDown(key) then return false end
    local ok=false
    if self.manager then ok=pcall(function() self.manager:SendKeyEvent(true,key,false,self.game) end) end
    if ok then self.held[name]="virtual"
    else
        local down,up=self.env.keypress or keypress,self.env.keyrelease or keyrelease
        if VK[name] and type(down)=="function" and type(up)=="function" then
            ok=pcall(down,VK[name])
            if ok then self.held[name]="native" end
        end
    end
    if not ok then self.lastError="Keyboard input is unavailable" return false end
    self.lastError=nil
    self.count=self.count+1
    task.delay(0.035,function() self:release(name) end)
    return true
end
function Sender:Destroy()
    self.alive=false
    local keys={}
    for name in pairs(self.held) do keys[#keys+1]=name end
    for _,name in ipairs(keys) do self:release(name) end
end
return Sender
