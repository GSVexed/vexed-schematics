-- Export the actual instances constructed by Ui.mount. This is a fixture tree,
-- not a Roblox screenshot; a renderer must disclose approximate font metrics.
local F=fixture()
local Config=assert(F.env.loadstring(CONFIG))()
local Scope=assert(F.env.loadstring(SCOPE))()
local Ui=assert(F.env.loadstring(UI))()
local hub={cfg=Config.defaults(),scope=Scope.new(),S={Players=F.services.Players,
    Workspace=F.services.Workspace,Input=F.services.UserInputService},
    player=F.player,active=true,version="2.0.0-rc.27",build="20261203-rc27.1",errors={},
    assist={capabilities={gun=true,flashFacing=true,haste=true,fastVault=true}},
    shieldCharge={status=function() return {requestedBurstSeconds=4,nativeBurstPatched=false,
        nativeReadyPatched=false,lastStopReason=nil,lifecycleState="idle"} end},
    shieldGuide={status=function() return {state="waiting",targetKind="none"} end},
    abyssCrouch={status=function() return {enabled=true,correctMorph=false,stats={crouched=0}} end}}
function hub:api() return nil end
function hub:roundActive() return true end
function hub:record() end
function hub:cover() end
function hub:get(keys) local v=self.cfg for _,k in ipairs(keys) do v=v[k] end return v end
function hub:set(keys,value,deferred)
    local v=self.cfg for i=1,#keys-1 do v=v[keys[i]] end v[keys[#keys]]=value
    self.cfg=Config.sanitize(self.cfg)
    if self.ui then self.ui:refresh() end
end
function hub:canEnable() return true end
function hub:save() return true end
function hub:Destroy() self.scope:destroy() end
hub.ui=Ui.mount(hub,Config)
local function color(c)
    if not c then return nil end
    return {r=c.R,g=c.G,b=c.B}
end
local function dims(d)
    return d and {xs=d.X.Scale,xo=d.X.Offset,ys=d.Y.Scale,yo=d.Y.Offset} or nil
end
local function export(o)
    local data={class=o.ClassName,name=o.Name,visible=o.Visible~=false,enabled=o.Enabled~=false,
        position=dims(o.Position),size=dims(o.Size),
        anchor={x=o.AnchorPoint and o.AnchorPoint.X or 0,y=o.AnchorPoint and o.AnchorPoint.Y or 0},
        background=color(o.BackgroundColor3),backgroundTransparency=o.BackgroundTransparency or 0,
        z=o.ZIndex or 1,clip=o.ClipsDescendants==true,children={}}
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
        data.text=o.Text data.textColor=color(o.TextColor3) data.textSize=o.TextSize or 14
        data.font=o.Font and o.Font.Name or "Gotham"
        data.align=o.TextXAlignment and o.TextXAlignment.Name or "Center"
        data.valign=o.TextYAlignment and o.TextYAlignment.Name or "Center"
        data.wrapped=o.TextWrapped==true
        data.truncate=o.TextTruncate and o.TextTruncate.Name or "None"
    end
    if o:IsA("ScrollingFrame") then
        data.canvas=dims(o.CanvasSize)
        data.scrollY=o.CanvasPosition and o.CanvasPosition.Y or 0
        data.scrollBar=o.ScrollBarThickness or 0
        data.scrollColor=color(o.ScrollBarImageColor3)
        data.clip=true
    end
    for _,c in ipairs(o:GetChildren()) do
        if c.ClassName=="UICorner" then data.corner=c.CornerRadius.Offset
        elseif c.ClassName=="UIStroke" then data.stroke={color=color(c.Color),alpha=c.Transparency or 0,width=c.Thickness or 1}
        elseif c.ClassName=="UIScale" then data.scale=c.Scale
        elseif c.ClassName=="UIGradient" then
            data.gradient={rotation=c.Rotation or 0,first=color(c.Color[1].Value),last=color(c.Color[#c.Color].Value)}
        elseif c:IsA("GuiObject") then data.children[#data.children+1]=export(c) end
    end
    return data
end
for _,view in ipairs({{w=1280,h=720,windowW=830,windowH=650},{w=1920,h=1080,windowW=1050,windowH=880}}) do
    F.camera.ViewportSize=vec(view.w,view.h,0,"Vector2")
    hub.cfg.size={w=view.windowW,h=view.windowH}
    hub.ui:fit()
    for _,page in ipairs({"Overview","Shield"}) do
        F:object("Page_"..page).Activated:Fire()
        local tree=export(hub.ui.gui)
        print("VD_UI_EXPORT="..json({name="rc27_fixture_"..page:lower().."_"..view.w.."x"..view.h,
            width=view.w,height=view.h,source="actual Ui.mount mock instances; approximate rendering; no live Roblox validation",tree=tree}))
    end
end
hub:Destroy()
