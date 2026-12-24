from pathlib import Path
import hashlib
import json

ROOT = Path(__file__).resolve().parent
VERSION = '1.0.0-rc6'
MODULES = [('Core', 'core'), ('Scope', 'scope'), ('Steering', 'steering'), ('Drivetrain', 'drivetrain'), ('Camera', 'camera'),
           ('Vehicle', 'vehicle'), ('Nameplates', 'nameplates'), ('Visuals', 'visuals'), ('UI', 'ui')]

def build():
    header = f'''-- Vexed Birmingham Vehicle Simulator hub v{VERSION}
-- Only the current Birmingham universe and place; no automatic execution installation.
if game.PlaceId ~= 136884392693398 or game.GameId ~= 10780119387 then
    warn("[VEXED BVS] This build is for Birmingham Vehicle Simulator only.")
    return
end
'''
    source = header
    for symbol, filename in MODULES:
        source += f'\nlocal {symbol} = (function()\n' + (ROOT / 'src' / f'{filename}.luau').read_text() + '\nend)()\n'
    source += '\n' + (ROOT / 'src' / 'runtime.luau').read_text()
    output = ROOT.parent / f'bvs-hub-v{VERSION}.lua'
    output.write_text(source)
    auto_source = f'''-- Vexed Birmingham bootstrap v1 (owned autoexec file).
-- Self-contained hub v{VERSION}; Birmingham only; no join-time download.
if not game:IsLoaded() then game.Loaded:Wait() end
''' + source
    auto_output = ROOT.parent / f'bvs-autoexec-v{VERSION}.lua'
    auto_output.write_text(auto_source)
    manifest = {'version': VERSION, 'place': 136884392693398, 'universe': 10780119387,
                'sha256': hashlib.sha256(source.encode()).hexdigest(), 'bytes': len(source.encode()),
                'autoexec_sha256': hashlib.sha256(auto_source.encode()).hexdigest(),
                'autoexec_bytes': len(auto_source.encode())}
    (ROOT / 'build-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print(f'{output.name}: {manifest["bytes"]} bytes; SHA256 {manifest["sha256"]}')
    return output

if __name__ == '__main__':
    build()

