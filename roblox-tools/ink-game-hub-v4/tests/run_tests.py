from pathlib import Path
import argparse, subprocess, tempfile
parser=argparse.ArgumentParser()
parser.add_argument('--luau',required=True)
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
def literal(s):
    assert ']================]' not in s
    return '[================['+s+']================]'
fixture=(root.parent/'ink-game-hub-v3/tests/mock.luau').read_text(encoding='utf-8')
core=(root.parent/'ink-game-hub-v4.0.2.lua').read_text(encoding='utf-8')
features=(root.parent/'ink-game-hub-v4-features.lua').read_text(encoding='utf-8')
prefix='local fixture=assert(loadstring('+literal(fixture)+'))()\n'
prefix+='local CORE='+literal(core)+'\nlocal FEATURES='+literal(features)+'\n'
prefix+='local AUTOEXEC='+literal((root.parent/'ink-game-autoexec-v4.0.2-safe.lua').read_text(encoding='utf-8'))+'\n'
for name in ('util','logic','qte','index','checks','navigation'):
    prefix+='local SOURCE_'+name.upper()+'='+literal((root/'src'/(name+'.luau')).read_text(encoding='utf-8'))+'\n'
with tempfile.TemporaryDirectory(prefix='ink-v4-tests-') as work:
    for test in sorted((root/'tests').glob('*.luau')):
        path=Path(work)/test.name
        path.write_text(prefix+test.read_text(encoding='utf-8'),encoding='utf-8')
        subprocess.run([args.luau,str(path)],check=True,timeout=45)
