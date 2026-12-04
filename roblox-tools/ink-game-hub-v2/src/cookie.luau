-- Trace native remaining outline geometry through mouse input. No fake completion.
local Cookie={}
Cookie.__index=Cookie
function Cookie.new(world,rep,guiService,sender,telemetry)
    return setmetatable({world=world,rep=rep,guiService=guiService,sender=sender,telemetry=telemetry,
        lastScan=-10,outline=nil,target=nil,lastDone=0,status="Waiting for cookie",completed=0},Cookie)
end
function Cookie:stop(reason)
    self.sender:releaseOwner("cookie")
    self.target=nil self.settle=nil self.holding=false
    if reason then self.status=reason end
end
function Cookie:fear(context)
    local bar=U.path(context.pg,"DalgonaUI","Breathing","CrackProgressBar")
    local text=U.get(U.find(bar,"ChanceShadow"),"Text")
    return U.number(text) or (U.get(U.path(bar,"Holder","Fill"),"Size") and bar.Holder.Fill.Size.X.Scale*100) or 0
end
function Cookie:discover(context)
    if os.clock()-self.lastScan<0.7 then return end
    self.lastScan=os.clock()
    local effects=U.find(self.world,"Effects")
    local best,score
    for _,model in ipairs(U.children(effects)) do
        if not model:IsA("Model") and not model:IsA("Folder") then continue end
        if model.Name:sub(-7)~="Outline" then continue end
        local n=0 for _,p in ipairs(model:GetChildren()) do if p:IsA("BasePart") and not p:GetAttribute("Done") then n+=1 end end
        if n>0 then
            local p=model:FindFirstChildWhichIsA("BasePart")
            local distance=p and context.root and (p.Position-context.root.Position).Magnitude or math.huge
            if distance<12 and (not score or distance<score) then best,score=model,distance end
        end
    end
    if best and best~=self.outline then
        self:stop() self.outline=best self.initial=#best:GetChildren() self.seenComplete=false self.lastDone=os.clock() self.stalls=0 self.blockedCount=nil
        self.telemetry:record("cookie","outline_found",{shape=best.Name,parts=self.initial})
    end
end
function Cookie:step(context,enabled,menuOpen,qteBusy)
    if not enabled then self:stop("Off") self.stalls=0 self.blockedCount=nil return end
    if context.round~="Dalgona" or not context.alive or context.guard then self:stop("Waiting for Dalgona") self.outline=nil return end
    if menuOpen then self:stop("Close menu to trace · Right Shift") return end
    if qteBusy then self:stop("Paused for duel") return end
    local playing=U.find(context.player,"PlayingDalgonaCurrently") or context.character and context.character:GetAttribute("HasDalgonaFolders")
    local camera=self.world.CurrentCamera
    if not playing or not camera or camera.CameraType~=Enum.CameraType.Scriptable then self:stop("Waiting for active cookie") return end
    self:discover(context)
    local outline=self.outline
    if not outline or not outline.Parent then self:stop("Reading cookie geometry") return end
    local remaining={}
    for _,p in ipairs(outline:GetChildren()) do if p:IsA("BasePart") and not p:GetAttribute("Done") then remaining[#remaining+1]=p end end
    if self.blockedCount then
        if #remaining<self.blockedCount then self.blockedCount=nil self.stalls=0
        else self:stop("Trace paused · native progress needs checking") return end
    end
    if #remaining==0 then
        self:stop("Trace complete · awaiting game result")
        if not self.seenComplete then self.seenComplete=true self.completed+=1 self.telemetry:record("cookie","native_outline_completed",{shape=outline.Name}) end
        return
    end
    if self:fear(context)>=18 then self:stop("Breathing before continuing") return end
    if not self.target or self.target.Parent~=outline or self.target:GetAttribute("Done") then
        if self.target then self.lastDone=os.clock() self.stalls=0 end
        self:stop()
        local mouse=self.sender.input:GetMouseLocation()
        local best,distance
        for _,p in ipairs(remaining) do
            local v,onScreen=camera:WorldToScreenPoint(p.Position)
            if onScreen and v.Z>0 then
                local d=(Vector2.new(v.X,v.Y)-mouse).Magnitude
                if not distance or d<distance then best,distance=p,d end
            end
        end
        self.target=best self.targetSince=os.clock()
        if not best then self.status="Cookie outside camera view" return end
    end
    local target=self.target
    local worldPoint=target.CFrame:PointToWorldSpace(Vector3.new(0,target.Size.Y/2,0))
    local pixel,onScreen=camera:WorldToScreenPoint(worldPoint)
    if not onScreen or pixel.Z<=0 then self:stop("Waiting for cookie camera") return end
    -- Native obj.Mouse subtracts GuiInset before ScreenPointToRay. Undo that offset.
    local inset=self.guiService:GetGuiInset()
    local x,y=pixel.X+inset.X,pixel.Y+inset.Y
    local viewport=camera.ViewportSize
    if x<2 or x>viewport.X-2 or y<2 or y>viewport.Y-2 then self:stop("Cookie point outside viewport") return end
    self.sender:reserve("cookie",{"Mouse1"},80,os.clock()+0.12)
    if not self.sender:move("cookie",x,y) then self:stop("Pointer input unavailable") return end
    if not self.settle then self.settle=os.clock() return end
    if os.clock()-self.settle<0.035 then return end
    if os.clock()-self.targetSince>0.65 then
        self.stalls=(self.stalls or 0)+1
        if self.stalls>=3 then self.blockedCount=#remaining end
        self:stop("Trace stalled · waiting for native progress")
        self.retryAt=os.clock()+0.5
        self.telemetry:record("cookie","point_stalled",{remaining=#remaining})
        return
    end
    if self.retryAt and os.clock()<self.retryAt then return end
    if self.sender:down("cookie","Mouse1",0.12) then
        self.holding=true self.status=("Tracing %s · %d left"):format(outline.Name:gsub("Outline$",""),#remaining)
    end
end
function Cookie:Destroy() self:stop() self.outline=nil end
return Cookie
