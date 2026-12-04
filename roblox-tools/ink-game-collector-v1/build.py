"""Build the dependency-free, versioned Ink Game collector."""
from pathlib import Path
root=Path(__file__).resolve().parent
modules=[]
for name in ('serializer','writer'):
    modules.append('local '+name.title()+' = (function()\n'+(root/'src'/f'{name}.luau').read_text()+'\nend)()\n')
out=root.parent/'ink-game-collector-v1.0.0.lua'
core='\n'.join(modules)+(root/'src/runtime.luau').read_text()
assert ']========]' not in core
out.write_text('''-- Ink Game background collector v1.0.0
-- Self-contained: local bytecode recording and local teleport continuation.
-- Generated; edit ink-game-collector-v1/src.
if game.GameId ~= 7008097940 then return end
local e = type(getgenv)=="function" and getgenv() or _G
if type(e.VEXED_INK_CAPTURE)=="table" and e.VEXED_INK_CAPTURE.running then return e.VEXED_INK_CAPTURE end
local core = [========[
'''+core+'''
]========]
local write = type(e.writefile)=="function" and e.writefile or writefile
if type(write)=="function" then
    local ok = pcall(write,"INK_COLLECTOR_CODE_v1.0.0.lua",core)
    if not ok then warn("[INK CAPTURE] Could not save local teleport bootstrap") end
end
return loadstring(core)()
''')
print(out)
