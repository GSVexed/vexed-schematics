from pathlib import Path
root=Path(__file__).resolve().parent
version='3.0.1'
names=[('U','util'),('Logic','logic'),('Index','index'),('Performance','performance'),('Glass','glass'),('Telemetry','telemetry'),('Sender','input'),('Context','context'),('QTE','qte'),
       ('Cookie','cookie'),('Checks','checks'),('Assists','assists'),('Navigation','navigation'),('Visuals','visuals'),('Discovery','discovery'),('UI','ui')]
core='\n'.join('local '+name+'=(function()\n'+(root/'src'/f'{file}.luau').read_text()+'\nend)()' for name,file in names)
core+='\n'+(root/'src/runtime.luau').read_text()
assert ']========]' not in core
output=root.parent/f'ink-game-hub-v{version}.lua'
output.write_text('''-- Vexed Ink hub v'''+version+'''
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local env=type(getgenv)=="function" and getgenv() or _G
local core=[========[
'''+core+'''
]========]
local write=env.writefile or writefile
if type(write)=="function" then
    local ok=pcall(write,"VEXED_INK_HUB_CODE_v'''+version+'''.lua",core)
    if ok then pcall(write,"VEXED_INK_HUB_STATE_v'''+version+'''.txt","running") end
end
return loadstring(core)()
''')
print(output)
