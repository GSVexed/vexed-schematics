"""Run the existing minigame fixtures against the exact v6 source selection."""
from pathlib import Path
import argparse, subprocess, tempfile
parser=argparse.ArgumentParser()
parser.add_argument("--luau",required=True)
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
tools=root.parent
old=tools/"ink-game-hub-v3/tests"
def literal(text):
    assert "]================]" not in text
    return "[================["+text+"]================]"
sources={p.stem:p.read_text() for p in (tools/"ink-game-hub-v4/src").glob("*.luau")}
sources.update({p.stem:p.read_text() for p in (root/"src").glob("*.luau")})
prefix="local fixture=assert(loadstring("+literal((old/"mock.luau").read_text())+"))()\n"
prefix+="local SOURCES={"+",".join("["+repr(k)+"]="+literal(v) for k,v in sorted(sources.items()))+"}\n"
names=["checks","cookie","glass","input","navigation","pentathlon","qte","visuals"]
with tempfile.TemporaryDirectory(prefix="ink-v6-mechanics-") as work:
    for name in names:
        path=Path(work)/(name+".luau")
        path.write_text(prefix+(old/(name+".luau")).read_text())
        subprocess.run([args.luau,str(path)],check=True,timeout=45)
print("INK_V6_MECHANICS=PASS_8")
