"""Build the self-contained Ink hub without executing captured game code."""
from pathlib import Path
root=Path(__file__).resolve().parent
names=[('Engine','engine'),('Sender','input'),('QTE','qte'),('Visuals','visuals'),('UI','ui')]
core='\n'.join('local '+name+'=(function()\n'+(root/'src'/f'{file}.luau').read_text()+'\nend)()' for name,file in names)
core+='\n'+(root/'src/runtime.luau').read_text()
assert ']========]' not in core
output=root.parent/'ink-game-hub-v1.0.0.lua'
output.write_text('''-- Vexed Ink hub v1.0.0
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local core=[========[
'''+core+'''
]========]
local write=env.writefile or writefile
if type(write)=="function" then
    local saved=pcall(write,"VEXED_INK_HUB_CODE_v1.0.0.lua",core)
    if saved then pcall(write,"VEXED_INK_HUB_STATE_v1.0.0.txt","running") end
end
return loadstring(core)()
''')
print(output)
