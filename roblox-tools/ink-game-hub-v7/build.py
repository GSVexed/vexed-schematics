"""Build Ink Core 7 as small independently compiled components."""
from pathlib import Path
import hashlib
import json
import re

root = Path(__file__).resolve().parent
tools = root.parent
version = "7.0.1"
commit = (root / "src" / "COMPONENTS_COMMIT").read_text(encoding="ascii").strip()
assert re.fullmatch(r"[a-f0-9]{40}", commit)

packages = [
    ("U", "util"),
    ("Logic", "logic"),
    ("Scope", "scope"),
    ("Runtime", "runtime"),
    ("Index", "index"),
    ("Sender", "input"),
    ("Context", "context"),
    ("QTE", "qte"),
    ("Cookie", "cookie"),
    ("Tug", "tug"),
    ("Jump", "jump"),
    ("Glass", "glass"),
    ("HNS", "hns"),
    ("Visuals", "visuals"),
    ("Engine", "engine"),
]
destination = tools / "ink-game-v7-components"
destination.mkdir(parents=True, exist_ok=True)
symbols = [symbol for symbol, _ in packages]

for symbol, filename in packages:
    source = (root / "src" / f"{filename}.luau").read_text(encoding="utf-8").rstrip()
    if symbol == "Engine":
        assert not re.search(r"\[=*\[", source), "Engine long strings require whitespace-preserving emission"
        source = "\n".join(
            line.lstrip()
            for line in source.splitlines()
            if line.strip() and not line.lstrip().startswith("--")
        )
    dependencies = [f"local {name}=deps.{name}" for name in symbols if name != symbol]
    wrapper = (
        f"-- Vexed Ink Core 7 module {symbol} / {version}.\n"
        "if game.GameId~=7008097940 then return end\n"
        "return function(deps)\n"
        + "\n".join(dependencies)
        + "\n"
        + source
        + "\nend\n"
    )
    target = destination / f"{symbol}.lua"
    target.write_text(wrapper, encoding="utf-8", newline="\n")
    assert target.stat().st_size <= 40000, f"{symbol} exceeds the isolated component ceiling"

core = (root / "src" / "core.luau").read_text(encoding="utf-8").rstrip()
controller = (root / "src" / "controller.luau").read_text(encoding="utf-8").rstrip()
assert core.endswith("-- CORE7_CONTROLLER_FOLLOWS")
assert 'local VERSION="7.0.1"' in core
assert 'local VERSION_COMPONENT="7.0.1"' in controller
assert "__PIN_COMPONENT_COMMIT__" in controller
controller = controller.replace("__PIN_COMPONENT_COMMIT__", commit)
joined = "-- Vexed Ink Core 7 clean selected runtime.\n" + core + "\n" + controller + "\n"

hub = tools / f"ink-game-core-v{version}.lua"
hub.write_text(joined, encoding="utf-8", newline="\n")
autoexec = tools / f"ink-game-autoexec-v{version}.lua"
autoexec.write_text(
    f"-- Vexed Ink Core v{version} automatic bootstrap.\n"
    "-- Clean selected runtime; 6.3.2 remains the verified rollback.\n"
    "if not game:IsLoaded() then game.Loaded:Wait() end\n"
    "if game.GameId~=7008097940 then return end\n"
    + joined,
    encoding="utf-8",
    newline="\n",
)

files = [hub, autoexec] + sorted(destination.glob("*.lua"))
manifest = {
    "version": version,
    "components_commit": commit,
    "feature_settings": 9,
    "files": {
        str(path.relative_to(tools)): {
            "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        }
        for path in files
    },
    "rollback": {
        "version": "6.3.2",
        "commit": "88b99452959243bbce14589bd1cffb393408f564",
        "bootstrap": "ink-game-autoexec-v6.3.2.lua",
        "sha256": "6fe5ca56da8ac416cb8d8c0b1b8491cfb14d1ad79f4ffeca2c915647c79ce2d0",
    },
    "secondary_rollback": {
        "version": "6.3.1",
        "commit": "d6a155bac7e87ff45ed5599840a29deaaca6f529",
        "bootstrap": "ink-game-autoexec-v6.3.1.lua",
        "sha256": "d1989224775a0e71bd18737f851f07dea304df457e495bfe669f5f34edc002d1",
    },
}
(root / "release-manifest.json").write_text(
    json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n"
)

print(f"INK_CORE7_BUILD=OK autoexec_bytes={autoexec.stat().st_size}")
print("INK_CORE7_AUTOEXEC_SHA256=" + hashlib.sha256(autoexec.read_bytes()).hexdigest())
print("INK_CORE7_MODULE_COUNT=" + str(len(packages)))
for symbol, _ in packages:
    target = destination / f"{symbol}.lua"
    print(f"INK_CORE7_MODULE={symbol}:{target.stat().st_size}")
