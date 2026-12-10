from pathlib import Path
import hashlib
import json
import re

root = Path(__file__).resolve().parents[1]
tools = root.parent
src = root / "src"
manifest = json.loads((root / "release-manifest.json").read_text(encoding="utf-8"))
pin = (src / "COMPONENTS_COMMIT").read_text(encoding="ascii").strip()
assert re.fullmatch(r"[a-f0-9]{40}", pin) and pin != "0" * 40
assert manifest["version"] == "7.0.1"
assert manifest["components_commit"] == pin
assert manifest["feature_settings"] == 9
assert len(list((tools / "ink-game-v7-components").glob("*.lua"))) == 15
for relative, expected in manifest["files"].items():
    path = tools / relative
    assert path.is_file(), relative
    assert path.stat().st_size == expected["bytes"], relative
    assert hashlib.sha256(path.read_bytes()).hexdigest() == expected["sha256"], relative

all_source = "\n".join(path.read_text(encoding="utf-8") for path in src.glob("*.luau"))
engine = (src / "engine.luau").read_text(encoding="utf-8")
core = (src / "core.luau").read_text(encoding="utf-8")
assert engine.count("Run.Heartbeat") == 1
assert "RenderStepped" not in all_source
assert "GetDescendants" not in all_source
assert "ContextActionService" not in all_source
assert "WalkSpeed" not in all_source
assert "Humanoid:Move" not in all_source
for removed in ("LunchboxRecovery", "Pentathlon", "Ddakji", "MingleMap", "fearTarget"):
    assert removed not in all_source, removed
for selected in ("qte=true", "cookie=true", "tug=true", "balance=true", "jump=true", "glass=true", "hns=true", "zoom=true", "antiidle=true"):
    assert selected in core, selected
assert "runtime unloaded" in engine
assert "Dalgona=true" in engine
assert "self.index:step(36,0.00020)" in (src / "cookie.luau").read_text(encoding="utf-8")
assert "self.index:step(28,0.00020)" in (src / "tug.luau").read_text(encoding="utf-8")
assert "self.index:step(20,0.00015)" in (src / "jump.luau").read_text(encoding="utf-8")
print("INK_CORE7_STATIC_CONTRACT=PASS")
