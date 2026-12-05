from pathlib import Path
import argparse,subprocess,tempfile
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);args=p.parse_args()
root=Path(__file__).resolve().parents[1]
def literal(text):
    assert ']================]' not in text
    return '[================['+text+']================]'
prefix='local fixture=assert(loadstring('+literal((root/'tests/mock.luau').read_text())+'))()\n'
bundle=(root.parent/'ink-game-hub-v3.2.1.lua').read_text()
sources={x.stem:x.read_text() for x in (root/'src').glob('*.luau')}
prefix+='local BUNDLE='+literal(bundle)+'\n'
prefix+='local LEGACY_BUNDLE='+literal((root.parent/'ink-game-hub-v3.1.0.lua').read_text())+'\n'
prefix+='local PREVIOUS_BUNDLE='+literal((root.parent/'ink-game-hub-v3.1.1.lua').read_text())+'\n'
prefix+='local LEGACY_CHECKS='+literal((root.parent/'ink-game-hub-v2/src/checks.luau').read_text())+'\n'
prefix+='local LEGACY_NAV='+literal((root.parent/'ink-game-hub-v2/src/navigation.luau').read_text())+'\n'
prefix+='local AUTOEXEC='+literal((root.parent/'ink-game-autoexec-v1.lua').read_text())+'\n'
prefix+='local SOURCES={'+','.join('['+repr(k)+']='+literal(v) for k,v in sources.items())+'}\n'
tests=[x for x in sorted((root/'tests').glob('*.luau')) if x.name!='mock.luau']
with tempfile.TemporaryDirectory(prefix='ink-v3-tests-') as directory:
    for test in tests:
        path=Path(directory)/test.name
        path.write_text(prefix+test.read_text())
        subprocess.run([args.luau,str(path)],check=True,timeout=45)
