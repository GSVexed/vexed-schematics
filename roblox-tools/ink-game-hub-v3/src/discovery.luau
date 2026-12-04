-- Small snapshots of already indexed, active controls. No whole-GUI traversal.
local Discovery={}
Discovery.__index=Discovery
function Discovery.new(telemetry) return setmetatable({telemetry=telemetry,last=-30},Discovery) end
function Discovery:step(context,checks,cookie)
    if not self.telemetry.enabled then return end
    if not ({TugOfWar=true,Pentathlon=true,Dalgona=true,JumpRope=true})[context.round] then self.queue=nil return end
    if self.round~=context.round then self.round=context.round self.last=-30 self.queue=nil end
    if not self.queue then
        if os.clock()-self.last<30 then return end
        self.last=os.clock() self.queue={} self.cursor=1 self.nodes={}
        for node in pairs(checks.index.items) do
            if #self.queue>=8 then break end
            if U.visible(node,context.pg) then self.queue[#self.queue+1]=node end
        end
        local recovery=U.find(context.pg,"LunchboxRecoveryCheck")
        if recovery and U.visible(recovery,context.pg) then self.queue[#self.queue+1]=recovery end
    end
    local started,work=os.clock(),0
    while self.queue[self.cursor] and work<12 and os.clock()-started<0.0003 and #self.nodes<40 do
        local node=self.queue[self.cursor] self.cursor+=1 work+=1
        if not node.Parent or node:IsA("TextBox") or not U.visible(node,context.pg) then continue end
        if node:IsA("GuiObject") then
            local pos,size=node.AbsolutePosition,node.AbsoluteSize
            local row={name=node.Name,class=node.ClassName,parent=node.Parent.Name,x=pos.X,y=pos.Y,w=size.X,h=size.Y}
            local rotation=U.get(node,"Rotation") if U.finite(rotation) then row.rotation=rotation end
            local text=U.get(node,"Text") if type(text)=="string" then row.text=text:sub(1,60) end
            self.nodes[#self.nodes+1]=row
        end
        if #self.queue<64 then for _,child in ipairs(node:GetChildren()) do
            if #self.queue>=64 then break end self.queue[#self.queue+1]=child
        end end
    end
    if not self.queue[self.cursor] or #self.nodes>=40 then
        if context.round=="Dalgona" and cookie.outline then
            self.nodes[#self.nodes+1]={name="CookieTrace",shape=cookie.outline.Name,points=cookie.index.count,status=cookie.status:sub(1,100)}
        end
        if #self.nodes>0 then self.telemetry:snapshot(context.round,self.nodes) end
        self.queue=nil
    end
end
return Discovery
