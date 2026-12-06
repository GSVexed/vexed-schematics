"""Offline regression of playable Ink v6.3.0 lazy round adapters."""
from pathlib import Path
import argparse, subprocess, tempfile
ap=argparse.ArgumentParser()
ap.add_argument("--luau",required=True)
args=ap.parse_args()
base=Path(__file__).resolve().parents[1]
tools=base.parent
mock=(tools/"ink-game-hub-v3/tests/mock.luau").read_text(encoding="utf-8")
auto=(tools/"ink-game-autoexec-v6.3.0.lua").read_text(encoding="utf-8")
sources={p.stem:p.read_text(encoding="utf-8") for p in (tools/"ink-game-v6-components").glob("*.lua")}
assert len(sources)==14
def literal(s):
    assert "]================]" not in s
    return "[================["+s+"]================]"
prefix="local fixture=assert(loadstring("+literal(mock)+"))()\n"
prefix+="local RELEASE_VERSION=\"6.3.0\"\nlocal COMPONENTS_PIN=\""+base.joinpath("src/COMPONENTS_COMMIT").read_text().strip()+"\"\nlocal AUTOEXEC="+literal(auto)+"\nlocal SOURCES={\n"
for name,src in sorted(sources.items()):
    prefix+="  ["+repr(name)+"]="+literal(src)+",\n"
prefix+="}\n"
with tempfile.TemporaryDirectory(prefix="ink-playable-") as folder:
    file=Path(folder)/"playable_release.luau"
    file.write_text(prefix+(base/"tests/playable_release.luau").read_text(encoding="utf-8"),encoding="utf-8")
    subprocess.run([args.luau,str(file)],check=True,timeout=50)
print("INK_V630_PLAYABLE_REGRESSION=PASS")
