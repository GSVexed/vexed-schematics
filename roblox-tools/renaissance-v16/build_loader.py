#!/usr/bin/env python3
"""Generate a release loader pinned to an immutable, already-built source commit."""
import argparse
import hashlib
import json
import re
from build import ROOT, DEST, VERSION


def generate(source_ref):
    if not re.fullmatch(r"[0-9a-f]{40}", source_ref):
        raise ValueError("source-ref must be a complete lowercase Git commit SHA")
    manifest = json.loads((ROOT / "manifest.json").read_text())
    raw = DEST.read_bytes()
    if (manifest["version"] != VERSION or len(raw) != manifest["bundle_bytes"]
            or hashlib.sha256(raw).hexdigest() != manifest["bundle_sha256"]):
        raise ValueError("Bundle and manifest differ; run build.py before generating the loader")
    parts = [(ROOT.parent.parent / part["path"]).read_bytes() for part in manifest["chunks"]]
    if b"".join(parts) != raw:
        raise ValueError("Release chunks do not reconstruct the bundle")
    for part, contents in zip(manifest["chunks"], parts):
        if len(contents) != part["bytes"] or hashlib.sha256(contents).hexdigest() != part["sha256"]:
            raise ValueError("Release chunk does not match its manifest: " + part["path"])
    template = '''-- FERAL Renaissance @VERSION@: immutable source and desktop hold input.
-- Cleanup release; live gameplay outcomes require an in-game check.
local version="@VERSION@"
local expected=@BYTES@
local digest="@DIGEST@"
local fingerprint="@FINGERPRINT@"
local raw="https://raw.githubusercontent.com/GSVexed/vexed-schematics/@SOURCE_REF@/"
local function fetch(path,size)
    local ok,source=pcall(function()return game:HttpGet(raw..path)end)
    return ok and type(source)=="string" and #source==size and source or nil
end
local source=fetch("roblox-tools/feral-renaissance-v@VERSION@.lua",expected)
if not source then
    local sizes={@SIZES@}
    local parts={}
    for i,n in ipairs(sizes) do
        parts[i]=fetch("roblox-tools/renaissance-v16/chunks/@VERSION@/part-"..string.format("%02d",i)..".lua",n)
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
'''
    values = {"VERSION": VERSION, "BYTES": str(len(raw)),
              "DIGEST": manifest["bundle_sha256"],
              "FINGERPRINT": manifest["source_fingerprint"],
              "SOURCE_REF": source_ref,
              "SIZES": ",".join(str(part["bytes"]) for part in manifest["chunks"])}
    for name, value in values.items():
        template = template.replace("@" + name + "@", value)
    path = ROOT.parent / f"feral-renaissance-v{VERSION}-loader.lua"
    path.write_text(template)
    return path


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-ref", required=True)
    args = parser.parse_args()
    result = generate(args.source_ref)
    print(json.dumps({"version": VERSION, "source_ref": args.source_ref,
                      "loader": str(result.relative_to(ROOT.parent.parent))}))
