"""Execute the shipped Ink v5 autoexec and each streamed component in Luau."""
from pathlib import Path
import argparse, subprocess, tempfile
parser=argparse.ArgumentParser()
parser.add_argument("--luau",required=True)
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
tools=root.parent
mock=(tools/"ink-game-hub-v3/tests/mock.luau").read_text(encoding="utf-8")
auto=(tools/"ink-game-autoexec-v5.1.0.lua").read_text(encoding="utf-8")
components={p.stem:p.read_text(encoding="utf-8") for p in (tools/"ink-game-v5-components").glob("*.lua")}
assert len(components)==13
def literal(s):
    assert "]================]" not in s
    return "[================["+s+"]================]"
prefix="local fixture=assert(loadstring("+literal(mock)+"))()\n"
prefix+="local AUTOEXEC="+literal(auto)+"\n"
prefix+="local SOURCES={\n"
for name,src in sorted(components.items()):
    prefix+="  ["+repr(name)+"]="+literal(src)+",\n"
prefix+="}\n"
with tempfile.TemporaryDirectory(prefix="ink-v5-") as work:
    for test in sorted((root/"tests").glob("*.luau")):
        path=Path(work)/test.name
        path.write_text(prefix+test.read_text(encoding="utf-8"),encoding="utf-8")
        subprocess.run([args.luau,str(path)],check=True,timeout=45)
print("INK_V5_TESTS=PASS_"+str(len(list((root/"tests").glob("*.luau")))))
