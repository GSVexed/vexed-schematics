-- Small active-minigame snapshots for later analysis. No text boxes or chat.
local Discovery={}
Discovery.__index=Discovery
function Discovery.new(telemetry) return setmetatable({telemetry=telemetry,last=-10,fingerprints={}},Discovery) end
function Discovery:step(context,checks,cookie)
    if os.clock()-self.last<3 or not self.telemetry.enabled then return end self.last=os.clock()
    if not ({TugOfWar=true,Pentathlon=true,Dalgona=true,JumpRope=true})[context.round] then return end
    local nodes,names={},{}
    for _,rootName in ipairs({"ImpactFrames","OtherUIHolder","LunchboxRecoveryCheck"}) do
        local root=U.find(context.pg,rootName)
        if not root then continue end
        for _,node in ipairs(U.descendants(root,2200)) do
            if #nodes>=80 then break end
            if not node:IsA("GuiObject") or node:IsA("TextBox") or not U.visible(node,context.pg) then continue end
            local name=node.Name:lower()
            local relevant=name:find("circle",1,true) or name:find("arrow",1,true) or name:find("needle",1,true)
                or name:find("target",1,true) or name:find("mover",1,true) or name:find("keybind",1,true)
                or name:find("check",1,true) or name:find("minigame",1,true) or name:find("mainbar",1,true)
                or name:find("success",1,true) or name:find("perfect",1,true) or name:find("hitarea",1,true) or name:find("inputkey",1,true)
                or name=="medium" or name=="small" or name=="large" or name=="indicator" or name=="textbutton"
            if not relevant then continue end
            local pos,size=node.AbsolutePosition,node.AbsoluteSize
            local row={name=node.Name,class=node.ClassName,parent=node.Parent and node.Parent.Name or "",x=pos.X,y=pos.Y,w=size.X,h=size.Y}
            local rotation=U.get(node,"Rotation") if U.finite(rotation) then row.rotation=rotation end
            local text=U.get(node,"Text") if type(text)=="string" then row.text=text:sub(1,60) end
            for _,key in ipairs({"StartsAt","StartedAt","GoalAngle"}) do local v=node:GetAttribute(key) if U.finite(v) then row[key]=v end end
            nodes[#nodes+1]=row names[#names+1]=row.parent.."/"..row.name..":"..row.class
        end
    end
    if context.round=="Dalgona" and cookie.outline and cookie.target then
        if #nodes>=80 then table.remove(nodes) end
        local p=cookie.target
        local pos=p.Position
        nodes[#nodes+1]={name="TraceTarget",shape=cookie.outline.Name,x=pos.X,y=pos.Y,z=pos.Z,mouseHeld=cookie.holding==true,
            sizeX=p.Size.X,sizeY=p.Size.Y,sizeZ=p.Size.Z,status=cookie.status:sub(1,100)}
        names[#names+1]=cookie.outline.Name
    end
    if #nodes==0 then return end
    local fingerprint=table.concat(names,"|")
    local old=self.fingerprints[context.round]
    if not old or old.fingerprint~=fingerprint or os.clock()-old.time>=30 then
        self.fingerprints[context.round]={fingerprint=fingerprint,time=os.clock()}
        self.telemetry:snapshot(context.round,nodes)
    end
end
return Discovery
