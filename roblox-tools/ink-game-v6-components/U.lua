-- Vexed Ink V6 module U / 6.3.1.
if game.GameId~=7008097940 then return end
return function(deps)
local Logic=deps.Logic
local Runtime=deps.Runtime
local Index=deps.Index
local Sender=deps.Sender
local Context=deps.Context
local QTE=deps.QTE
local Cookie=deps.Cookie
local Checks=deps.Checks
local Assists=deps.Assists
local Navigation=deps.Navigation
local Glass=deps.Glass
local Visuals=deps.Visuals
local Engine=deps.Engine
local U={}
function U.get(object,key)
    if not object then return nil end
    local ok,value=pcall(function() return object[key] end)
    if ok then return value end
    return nil
end
function U.find(object,name,recursive)
    return object and object:FindFirstChild(name,recursive==true) or nil
end
function U.path(object,...)
    for _,name in ipairs({...}) do object=U.find(object,name) if not object then return nil end end
    return object
end
function U.visible(object,root)
    if not object or not object.Parent then return false end
    local node=object
    while node and node~=root do
        if node:IsA("GuiObject") and not node.Visible then return false end
        if node:IsA("LayerCollector") and not node.Enabled then return false end
        if node:IsA("CanvasGroup") and node.GroupTransparency>=0.99 then return false end
        node=node.Parent
    end
    return node==root
end
function U.weak() return setmetatable({}, {__mode="k"}) end
function U.finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
function U.children(root) return root and root:GetChildren() or {} end
function U.descendants(root,limit)
    local out,queue,cursor={},{root},1
    while queue[cursor] and #out<(limit or 4096) do
        local object=queue[cursor] cursor+=1
        for _,child in ipairs(object:GetChildren()) do
            out[#out+1]=child queue[#queue+1]=child
            if #out>=(limit or 4096) then break end
        end
    end
    return out
end
function U.part(object)
    if not object then return nil end
    if object:IsA("BasePart") then return object end
    return U.get(object,"PrimaryPart") or object:FindFirstChildWhichIsA("BasePart",true)
end
function U.number(text)
    if type(text)=="number" then return text end
    return type(text)=="string" and tonumber(text:match("%-?%d+%.?%d*")) or nil
end
function U.guiX(object)
    local pos,size=U.get(object,"AbsolutePosition"),U.get(object,"AbsoluteSize")
    return pos and size and pos.X+size.X/2 or nil
end
function U.key(text)
    if type(text)~="string" then return nil end
    local clean=text:gsub("<.->",""):upper()
    local token=clean:match("^%s*([A-Z0-9]+)%s*$") or clean:match("^%s*PRESS%s+%[?([A-Z0-9]+)%]?%s*!?%s*$") or clean:match("^%s*%[([A-Z0-9]+)%]%s*$")
    local alias=({["1"]="One",["2"]="Two",["3"]="Three",["4"]="Four",SPACE="Space",SPACEBAR="Space",
        BUTTONX="ButtonX",BUTTONY="ButtonY",BUTTONB="ButtonB",BUTTONA="ButtonA"})[token]
    if alias then return alias end
    return ({Q=true,E=true,R=true,F=true,G=true,A=true,D=true,W=true,S=true,X=true,Y=true,B=true})[token] and token or nil
end
function U.set(object,key,value)
    if object[key]~=value then object[key]=value return true end
    return false
end
return U
end
