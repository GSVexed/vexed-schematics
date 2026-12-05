from pathlib import Path
r=Path(__file__).resolve().parent
source='-- Vexed Birmingham collector v1.0.0; read-only game capture; no in-game decompilation.\n'
source+='if not game:IsLoaded() then game.Loaded:Wait() end\nif game.GameId~=10780119387 then return end\n'
source+='local Core=(function()\n'+(r/'core.luau').read_text()+'\nend)()\n'+(r/'runtime.luau').read_text()
(r.parent/'bvs-collector-v1.0.0.lua').write_text(source.rstrip()+'\n')
