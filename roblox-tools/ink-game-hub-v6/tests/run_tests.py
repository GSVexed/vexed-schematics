"""Execute the shipped Ink v6.3 autoexec and each streamed component in Luau."""
from pathlib import Path
import argparse, subprocess, tempfile, os
parser=argparse.ArgumentParser()
parser.add_argument("--luau",required=True)
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
tools=root.parent
mock=(tools/"ink-game-hub-v3/tests/mock.luau").read_text(encoding="utf-8")
auto=(tools/"ink-game-autoexec-v6.3.2.lua").read_text(encoding="utf-8")
components={p.stem:p.read_text(encoding="utf-8") for p in (tools/"ink-game-v6-components").glob("*.lua")}
assert len(components)==14
def literal(s):
    assert "]================]" not in s
    return "[================["+s+"]================]"
prefix="local fixture=assert(loadstring("+literal(mock)+"))()\n"
prefix+="local RELEASE_VERSION=\"6.3.2\"\nlocal COMPONENTS_PIN=\""+root.joinpath("src/COMPONENTS_COMMIT").read_text().strip()+"\"\nlocal AUTOEXEC="+literal(auto)+"\n"
prefix+="local SOURCES={\n"
for name,src in sorted(components.items()):
    prefix+="  ["+repr(name)+"]="+literal(src)+",\n"
prefix+="}\n"
with tempfile.TemporaryDirectory(prefix="ink-v6-") as work:
    for test in sorted((root/"tests").glob("*.luau")):
        if test.name in ("tiered_isolation.luau","playable_release.luau"):
            continue
        path=Path(work)/test.name
        path.write_text(prefix+test.read_text(encoding="utf-8"),encoding="utf-8")
        try:
            subprocess.run([args.luau,str(path)],check=True,timeout=45)
        except subprocess.CalledProcessError:
            Path(os.environ.get("INK_TEST_FAILURE", "/tmp/ink-v6-failure.luau")).write_text(path.read_text())
            raise
print("INK_V6_TESTS=PASS_"+str(len([p for p in (root/"tests").glob("*.luau") if p.name not in ("tiered_isolation.luau","playable_release.luau")])))
