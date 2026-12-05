from pathlib import Path
root=Path(__file__).resolve().parent
version='3.2.0'
names=[('U','util'),('Logic','logic'),('Index','index'),('Performance','performance'),('Glass','glass'),('Telemetry','telemetry'),('Recorder','recorder'),('Sender','input'),('Context','context'),('QTE','qte'),
       ('Cookie','cookie'),('Checks','checks'),('Assists','assists'),('Navigation','navigation'),('Visuals','visuals'),('Discovery','discovery'),('UI','ui')]
core='\n'.join('local '+name+'=(function()\n'+(root/'src'/f'{file}.luau').read_text()+'\nend)()' for name,file in names)
core+='\n'+(root/'src/runtime.luau').read_text()
output=root.parent/f'ink-game-hub-v{version}.lua'
header=f"""-- Vexed Ink hub v{version}; one compilation and no cached-core file writes.
if not game:IsLoaded() then game.Loaded:Wait() end
if game.GameId~=7008097940 then return end
local bootEnv=type(getgenv)=="function" and getgenv() or _G
local existing=bootEnv.VEXED_INK_HUB
if type(existing)=="table" and existing.running and existing.version=="{version}" then
    if existing.ui then existing.ui:SetOpen(true) end
    return existing
end
"""
output.write_text(header+core.rstrip()+'\n')
print(output)
