"""Run tiered Ink v6.1.2 isolation smoke test against pinned v6.1 modules."""
from pathlib import Path
import argparse, subprocess, tempfile
parser=argparse.ArgumentParser()
parser.add_argument("--luau",required=True)
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
tools=root.parent
mock=(tools/"ink-game-hub-v3/tests/mock.luau").read_text(encoding="utf-8")
auto=(tools/"ink-game-autoexec-v6.1.2.lua").read_text(encoding="utf-8")
sources={p.stem:p.read_text(encoding="utf-8") for p in (tools/"ink-game-v6-components").glob("*.lua")}
assert len(sources)==14
def literal(t):
    assert "]================]" not in t
    return "[================["+t+"]================]"
prefix="local fixture=assert(loadstring("+literal(mock)+"))()\n"
prefix+="local AUTOEXEC="+literal(auto)+"\n"
prefix+="local SOURCES={\n"
for name,src in sorted(sources.items()):
    prefix+="  ["+repr(name)+"]="+literal(src)+",\n"
prefix+="}\n"
with tempfile.TemporaryDirectory(prefix="ink-tiered-") as folder:
    for name in ("tiered_isolation",):
        p=Path(folder)/(name+".luau")
        p.write_text(prefix+(root/"tests"/(name+".luau")).read_text(encoding="utf-8"),encoding="utf-8")
        subprocess.run([args.luau,str(p)],check=True,timeout=45)
print("INK_TIERED_ISOLATION=PASS_UI_CORE_ASSISTS_WORLD_RLGL_FULL")
