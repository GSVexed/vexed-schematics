local Bootstrap={}
Bootstrap.template=[====[
-- Vexed Violence District bootstrap v2 (owned autoexec file).
-- rc.50: immutable source, SHA-256 checked before execution, VD universe only.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId ~= 6739698191 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local release={ref="@COMMIT@",sha256="@HASH@",version="2.0.0-rc.50"}
local old=env.VEXED_VD_BOOT
local initialJob=game.JobId
local known={
    ["2.0.0-rc.44"]={ref="1748f8cb3fc931e7e05ee5c192d5041a965ce93d",sha256="51c14f1be49be1149a04ee88ebfb66eee93eb6a91f541a539de463f28943b3b1",bytes=516277},
    ["2.0.0-rc.45"]={ref="07cf3359d142f665b491bfcc474950ce8834464d",sha256="076c7e4ecd5489fda98bf43b2fb1ecc7373f17cb1cc79d77bf5bb89f785188ea",bytes=535110},
    ["2.0.0-rc.46"]={ref="3e65a3a49d63b450aea04b08019974176812efca",sha256="7547e0fa034a0943beb7eae33058efc9fade584d35cad910c73827e8ba92330c",bytes=546852},
    ["2.0.0-rc.47"]={ref="216290c97f7fc05213be21ae8d4dcb065281c96d",sha256="9dcea2a4b314efd358ee1330addc741bfa4826586026014a29885c8e9b04adb0",bytes=557754},
    ["2.0.0-rc.48"]={ref="aae2e1c5359bd4d16585feb4b913aff7cef9f7c4",sha256="714a026b8fa863c8e515c8576fd0b64d57c346ece83ab73def977ee5b8b45060",bytes=559939},
    ["2.0.0-rc.49"]={ref="85f2212fc9e7cfcbe7867c94931ace6939a90a09",sha256="9ad575641c33415e4e84f8fb01db8e417ccb8321ff99533ca0aaf9f580c3d989",bytes=571331}
}
if type(old)=="table" and old.job==initialJob and old.unloaded then return end
if type(old)=="table" and old.job==initialJob and old.loading then
    local deadline=os.clock()+10
    repeat
        task.wait(.1) old=env.VEXED_VD_BOOT
    until type(old)~="table" or old.job~=initialJob or not old.loading or os.clock()>=deadline
    if type(old)=="table" and old.job==initialJob and (old.loading or old.unloaded) then return end
end
local previous,previousMeta,previousPin
if type(old)=="table" and old.job==initialJob and old.hub and old.hub.active then
    local candidate=old.hub
    local pin=known[candidate.version]
    if not pin then return end -- Same/newer/unknown active hubs are never replaced.
    local meta=env.VEXED_VD_RELEASE
    if type(meta)~="table" or meta.version~=candidate.version or meta.ref~=pin.ref or meta.sha256~=pin.sha256 then return end
    previous,previousMeta,previousPin=candidate,meta,pin
end
local state={job=initialJob,loading=true,unloaded=false,hub=previous}
env.VEXED_VD_BOOT=state
local sha256=(function()
-- SHA-256, FIPS 180-4. Used once before executing a pinned download.
local function sha256(message)
    local b=bit32
    local band,bxor,bnot,rrotate,rshift=b.band,b.bxor,b.bnot,b.rrotate,b.rshift
    local K={
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
    local h={0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19}
    local function word(n)
        return string.char(band(rshift(n,24),255),band(rshift(n,16),255),band(rshift(n,8),255),band(n,255))
    end
    local length=#message
    local padded=message..string.char(128)..string.rep(string.char(0),(55-length)%64)
        ..word(math.floor(length/536870912))..word((length*8)%4294967296)
    local w=table.create(64,0)
    for offset=1,#padded,64 do
        if offset%16384==1 then task.wait() end
        for i=1,16 do
            local p=offset+(i-1)*4
            local a,c,d,e=string.byte(padded,p,p+3)
            w[i]=a*16777216+c*65536+d*256+e
        end
        for i=17,64 do
            local x,y=w[i-15],w[i-2]
            local s0=bxor(rrotate(x,7),rrotate(x,18),rshift(x,3))
            local s1=bxor(rrotate(y,17),rrotate(y,19),rshift(y,10))
            w[i]=(w[i-16]+s0+w[i-7]+s1)%4294967296
        end
        local a,c,d,e,f,g,j,k=h[1],h[2],h[3],h[4],h[5],h[6],h[7],h[8]
        for i=1,64 do
            local s1=bxor(rrotate(f,6),rrotate(f,11),rrotate(f,25))
            local choice=bxor(band(f,g),band(bnot(f),j))
            local t1=(k+s1+choice+K[i]+w[i])%4294967296
            local s0=bxor(rrotate(a,2),rrotate(a,13),rrotate(a,22))
            local majority=bxor(band(a,c),band(a,d),band(c,d))
            local t2=(s0+majority)%4294967296
            k,j,g,f,e,d,c,a=j,g,f,(e+t1)%4294967296,d,c,a,(t1+t2)%4294967296
        end
        local v={a,c,d,e,f,g,j,k}
        for i=1,8 do h[i]=(h[i]+v[i])%4294967296 end
    end
    local out=table.create(8)
    for i=1,8 do out[i]=string.format("%08x",h[i]) end
    return table.concat(out)
end
return sha256

end)()
local UpgradeGuard=(function()
local Guard={}
function Guard.ready(hub,player,now)
    if type(hub)~="table" or not hub.active or not player then return false,"HUB_CHANGED" end
    if hub.cfg and hub.cfg.menuVisible then return false,"MENU_OPEN" end
    if hub.inputBlocked then return false,"INPUT_BLOCKED" end
    if hub.actionOwner and hub.actionOwner.untilAt>now then return false,"OWNED_ACTION" end
    if hub.inputs and next(hub.inputs.slots or {}) then return false,"GENERATED_INPUT" end
    local rush=hub.shieldCharge and hub.shieldCharge.rush
    if rush and not rush.ended then return false,"SHIELD_RUSH" end
    local pending=hub.shieldCharge and hub.shieldCharge.pending
    if pending and not pending.ended then return false,"SHIELD_PENDING" end
    -- A confirmed lobby has no match action to interrupt. It is safe to replace
    -- the hub there while Roblox is unfocused or the next character is absent.
    local round=true
    if type(hub.roundActive)=="function" then
        local ok,value=pcall(hub.roundActive,hub)
        if not ok or type(value)~="boolean" then return false,"ROUND_UNKNOWN" end
        round=value
    end
    if not round then return true,"IDLE_LOBBY" end
    if type(hub.isFocused)=="function" and not hub:isFocused() then return false,"FOCUS_LOST" end
    local character=player.Character
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local root=character and character:FindFirstChild("HumanoidRootPart")
    if not character or not humanoid or humanoid.Health<=0 or not root or root.Anchored then return false,"CHARACTER_BUSY" end
    if player:GetAttribute("IsDead") or player:GetAttribute("HasEscaped") then return false,"CHARACTER_ENDED" end
    for _,name in ipairs({"IsCarried","IsHooked","IsDowned","Dying","Trapped","Rooted","IsStunned","overridelookscript"}) do
        if character:GetAttribute(name)==true then return false,"NATIVE_ACTION" end
    end
    if character:HasTag("doing action") or player:GetAttribute("TofAimZoom")==true then return false,"NATIVE_ACTION" end
    if root:FindFirstChild("RushVelocity") then return false,"SHIELD_RUSH" end
    local controller=hub.assist and hub.assist.controller
    if controller then
        for _,key in ipairs({"isVaulting","isSlideingPallet","isDroppingPallet","isHitAnimating","isKnocked","isHealingActive"}) do
            if controller[key]==true then return false,"NATIVE_CONTROLLER_BUSY" end
        end
    end
    local challenge=hub.assist and hub.assist.challenge
    if challenge and type(challenge.at)=="number" and now-challenge.at<15 then return false,"SKILL_CHECK" end
    if hub.assist and hub.assist.flashPart then return false,"ITEM_IN_USE" end
    local context=character:FindFirstChild("CheckInterractable")
    if context then
        for _,name in ipairs({"isVaulting","isSliding","isDroppingPallet","isRepairing","isHealing","isUnhooking","isExiting"}) do
            if context:GetAttribute(name)==true then return false,"NATIVE_CONTEXT_BUSY" end
        end
    end
    local pg=player:FindFirstChildOfClass("PlayerGui")
    local prompt=pg and pg:FindFirstChild("SkillCheckPromptGui")
    local check=prompt and prompt:FindFirstChild("Check")
    if check and check.Visible then return false,"SKILL_CHECK" end
    return true,"IDLE_MATCH"
end
return Guard
end)()
for attempt=1,3 do
    if state.unloaded then break end
    local ok,body=pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..release.ref.."/roblox-tools/violence-district-hub-v2.0.0-rc.50.lua")
    end)
    if ok and type(body)=="string" and #body<=1048576 then
        if sha256(body)~=release.sha256 then
            warn("[VD HUB] Integrity check failed; downloaded code was not executed.") break
        end
        if not body:sub(1,64):find("Violence District Hub 2.0.0-rc.50",1,true) then
            warn("[VD HUB] Unexpected release identity; code was not executed.") break
        end
        local chunk,err=loadstring(body,"VexedVD-rc50")
        if not chunk then warn("[VD HUB] Release did not compile: "..tostring(err)) break end
        local rollback
        if previous then
            local read,prior=pcall(function()
                return game:HttpGet("https://raw.githubusercontent.com/GSVexed/vexed-schematics/"..previousMeta.ref.."/roblox-tools/violence-district-hub-v"..previousMeta.version..".lua")
            end)
            if not read or type(prior)~="string" or #prior~=previousPin.bytes or sha256(prior)~=previousMeta.sha256 then
                warn("[VD HUB] Previous release could not be verified; the running hub was retained.") break
            end
            rollback=loadstring(prior,"VexedVD-prior-verified")
            if not rollback then break end
            local deadline=os.clock()+90
            repeat
                if game.JobId~=initialJob or env.VEXED_VD_HUB~=previous or not previous.active or old.unloaded then break end
                if UpgradeGuard.ready(previous,game:GetService("Players").LocalPlayer,os.clock()) then break end
                task.wait(.15)
            until os.clock()>=deadline
            if game.JobId~=initialJob or env.VEXED_VD_HUB~=previous or not previous.active or old.unloaded
                or not UpgradeGuard.ready(previous,game:GetService("Players").LocalPlayer,os.clock()) then
                if old.unloaded then state.unloaded=true end
                warn("[VD HUB] New release waits for an idle join; the current hub was retained.") break
            end
            local saved,result=pcall(previous.save,previous)
            if not saved or result~=true then break end
            if not UpgradeGuard.ready(previous,game:GetService("Players").LocalPlayer,os.clock()) then break end
        end
        env.VEXED_VD_RELEASE=release
        local ran,result=pcall(chunk)
        if ran and type(result)=="table" and result.active and result.version==release.version then state.hub=result
        elseif previous and rollback then
            local partial=env.VEXED_VD_HUB
            if type(partial)=="table" and partial~=previous and type(partial.Destroy)=="function" then pcall(partial.Destroy,partial,"reexecute") end
            env.VEXED_VD_RELEASE=previousMeta
            local restored,prior=pcall(rollback)
            if restored and type(prior)=="table" and prior.active and prior.version==previousMeta.version then state.hub=prior
            else warn("[VD HUB] Upgrade and prior-release recovery were unconfirmed.") end
        else warn("[VD HUB] Startup failed; a verified prior release remains available.") end
        break
    end
    if attempt<3 then task.wait(attempt) end
end
state.loading=false
]====]
function Bootstrap.make(release)
    if type(release)~="table" or type(release.ref)~="string" or #release.ref~=40
        or not release.ref:match("^[0-9a-f]+$") or type(release.sha256)~="string"
        or #release.sha256~=64 or not release.sha256:match("^[0-9a-f]+$")
        or release.version~="2.0.0-rc.50" then return nil end
    return (Bootstrap.template:gsub("@COMMIT@",release.ref):gsub("@HASH@",release.sha256))
end
return Bootstrap
