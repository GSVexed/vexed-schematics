from pathlib import Path
import argparse,subprocess,tempfile
p=argparse.ArgumentParser();p.add_argument('--luau',required=True);args=p.parse_args()
root=Path(__file__).resolve().parents[1]
source=(root/'src/engine.luau').read_text()
bundle=(root.parent/'ink-game-hub-v1.0.0.lua').read_text()
assert ']====]' not in source
code='local SOURCE=[====['+source+']====]\n'+(root/'tests/engine.luau').read_text()
with tempfile.TemporaryDirectory(prefix='ink-hub-tests-') as directory:
    f=Path(directory)/'test.luau';f.write_text(code)
    subprocess.run([args.luau,str(f)],check=True,timeout=30)
    code='local SOURCE=[============['+bundle+']============]\n'+(root/'tests/runtime.luau').read_text()
    f.write_text(code)
    subprocess.run([args.luau,str(f)],check=True,timeout=30)
    qte=(root/'src/qte.luau').read_text()
    code='local QTE_SOURCE=[====['+qte+']====]\nlocal ENGINE_SOURCE=[====['+source+']====]\n'+(root/'tests/qte_integration.luau').read_text()
    f.write_text(code)
    subprocess.run([args.luau,str(f)],check=True,timeout=30)
    code='local INPUT_SOURCE=[====['+(root/'src/input.luau').read_text()+']====]\n'+(root/'tests/input.luau').read_text()
    f.write_text(code)
    subprocess.run([args.luau,str(f)],check=True,timeout=30)
    bundle=(root.parent/'ink-game-hub-v1.0.0.lua').read_text()
    code='local SOURCE=[============['+bundle+']============]\nlocal fn=assert(loadstring(SOURCE))\nlocal e={game={GameId=1,IsLoaded=function() return true end}}\nsetmetatable(e,{__index=getfenv()})\nsetfenv(fn,e)\nassert(fn()==nil)\nprint("PASS: complete hub returns without initializing in another game.")'
    f.write_text(code)
    subprocess.run([args.luau,str(f)],check=True,timeout=30)
