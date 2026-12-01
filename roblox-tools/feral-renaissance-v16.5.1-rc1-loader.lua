-- FERAL Renaissance 16.5.1-rc1: immutable source and desktop hold input.
-- Cleanup release; live gameplay outcomes require an in-game check.
local version="16.5.1-rc1"
local expected=624070
local digest="b0d5a0a5107208d425f2260aaa71b94c959a0a5102a8ddba09323a7a8670968d"
local fingerprint="dd8e8f840254401310fcb6b52ff0aa27622d2c9116d0a1f1edace4b862ce4bde"
local raw="https://raw.githubusercontent.com/GSVexed/vexed-schematics/76bcd6026c02cbc86b6118102a66f4da6d0d56b3/"
local function fetch(path,size)
    local ok,source=pcall(function()return game:HttpGet(raw..path)end)
    return ok and type(source)=="string" and #source==size and source or nil
end
local source=fetch("roblox-tools/feral-renaissance-v16.5.1-rc1.lua",expected)
if not source then
    local sizes={93000,93000,93000,93000,93000,93000,66070}
    local parts={}
    for i,n in ipairs(sizes) do
        parts[i]=fetch("roblox-tools/renaissance-v16/chunks/16.5.1-rc1/part-"..string.format("%02d",i)..".lua",n)
        if not parts[i] then error("FERAL "..version..": missing pinned source part "..i,0) end
    end
    source=table.concat(parts)
end
if #source~=expected or not source:find("-- FERAL Project Renaissance "..version.." |",1,true)
    or not source:find('M.release = {version="'..version..'"',1,true)
    or not source:find('sourceFingerprint="'..fingerprint..'"',1,true) then
    error("FERAL "..version..": pinned source integrity failed",0)
end
local hash=type(crypt)=="table" and crypt.hash
if type(hash)=="function" then
    local ok,value=pcall(hash,source,"sha256")
    if ok and type(value)=="string" and #value==64 and value:lower()~=digest then
        error("FERAL "..version..": SHA-256 mismatch",0)
    end
end
local run,why=loadstring(source)
if not run then error("FERAL "..version..": compile failed: "..tostring(why),0) end
local env=type(getgenv)=="function" and getgenv() or _G
local experiment=type(env)=="table" and env.FERAL_ELDER_EXPERIMENT_V1
if type(experiment)=="table" and type(experiment.stop)=="function" then pcall(function()experiment:stop()end) end
return run({leftHoldBridge=true})
