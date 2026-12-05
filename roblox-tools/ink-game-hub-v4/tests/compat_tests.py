"""Compatibility-check upgraded v4 adapters against the extensive old per-game fixtures.

Does not execute the old hub. Uses current v4 modules with mock Roblox services.
"""
from pathlib import Path
import argparse,subprocess,tempfile
p=argparse.ArgumentParser()
p.add_argument("--luau",required=True)
args=p.parse_args()
root=Path(__file__).resolve().parents[1]
old=root.parent/"ink-game-hub-v3"/"tests"
def literal(s):
    assert "]================]" not in s
    return "[================["+s+"]================]"
fixture=(old/"mock.luau").read_text(encoding="utf-8")
sources={f.stem:f.read_text(encoding="utf-8") for f in (root/"src").glob("*.luau")}
prefix="local fixture=assert(loadstring("+literal(fixture)+"))()\n"
prefix+="local SOURCES={"+",".join("["+repr(k)+"]="+literal(v) for k,v in sorted(sources.items()))+"}\n"
files=["checks","cookie","glass","input","navigation","pentathlon","qte","visuals"]
with tempfile.TemporaryDirectory(prefix="ink-v4-compat-") as work:
    for name in files:
        output=Path(work)/(name+".luau")
        output.write_text(prefix+(old/(name+".luau")).read_text(encoding="utf-8"),encoding="utf-8")
        print("INK_V4_COMPAT_START",name,flush=True)
        subprocess.run([args.luau,str(output)],check=True,timeout=45)
        print("INK_V4_COMPAT_PASS",name,flush=True)
print("INK_V4_COMPAT_ALL=8_OF_8",flush=True)
