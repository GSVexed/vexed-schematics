from pathlib import Path
import argparse,subprocess,tempfile
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);args=p.parse_args()
r=Path(__file__).resolve().parents[1]
def lit(s):
    assert ']============]' not in s
    return '[============['+s+']============]'
mock=(r.parent/'ink-game-hub-v3/tests/mock.luau').read_text().replace('CharacterAdded=true,DescendantAdded=true','CharacterAdded=true,PlayerAdded=true,DescendantAdded=true')
mock=mock.replace('JobId="fixture-job"','JobId="fixture-job",PlaceId=136884392693398,PlaceVersion=42')
mock=mock.replace('    function methods:FireServer()', '    function methods:Invoke(...) return self.OnInvoke(...) end\n    function methods:FireServer()')
prefix='local fixture=assert(loadstring('+lit(mock)+'))()\n'
prefix+='local BUNDLE='+lit((r.parent/'bvs-collector-v1.0.0.lua').read_text())+'\n'
prefix+='local LOADER='+lit((r.parent/'bvs-collector.lua').read_text())+'\n'
prefix+='local CORE='+lit((r/'core.luau').read_text())+'\n'
with tempfile.TemporaryDirectory(prefix='bvs-collector-') as directory:
    for test in sorted((r/'tests').glob('*.luau')):
        path=Path(directory)/test.name;path.write_text(prefix+test.read_text())
        subprocess.run([args.luau,str(path)],check=True,timeout=45)
