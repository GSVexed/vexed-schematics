"""VEXED / INK v6: build 14 independently compiled gameplay modules.

The autoexecuted hub contains only its UI, preference store and slow round
monitor. Modules are downloaded and compiled one at a time, separated by
scheduled delays, never in one monolithic 100 KB loadstring call.
"""
from pathlib import Path
import hashlib
import re
import json

root = Path(__file__).resolve().parent
tools = root.parent
name = "6.3.0"
commit = (root / "src" / "COMPONENTS_COMMIT").read_text(encoding="ascii").strip()
assert re.fullmatch(r"[a-f0-9]{40}", commit)
packages = [
    ("U","util"), ("Logic","logic"), ("Runtime","runtime"), ("Index","index"),
    ("Sender","input"), ("Context","context"), ("QTE","qte"),
    ("Cookie","cookie"), ("Checks","checks"), ("Assists","assists"),
    ("Navigation","navigation"), ("Glass","glass"), ("Visuals","visuals"),
    ("Engine","engine"),
]
module_dest = tools / "ink-game-v6-components"
module_dest.mkdir(parents=True, exist_ok=True)
dependencies = [n for n, _ in packages]
for symbol, filename in packages:
    source_file = root / f"src/{filename}.luau"
    source = source_file.read_text(encoding="utf-8").rstrip()
    if symbol=="Engine":
        # Keep the downloaded bytecode-sized Lua chunk below the 32 KB safety
        # ceiling without making the editable source difficult to maintain.
        # Remove comment-only lines, blank lines and leading indentation; never
        # rewrite expressions, strings or actual executable code.
        assert not re.search(r"\[=*\[", source), "Long strings need whitespace-preserving emission"
        source="\n".join(
            line.lstrip()
            for line in source.splitlines() if line.strip() and not line.lstrip().startswith("--")
        )
    # All dependencies are lexically provided by the factory: never write
    # mutable shared globals or depend on loadstring's caller environment.
    lines = [f"local {n}=deps.{n}" for n in dependencies if n != symbol]
    wrapper = (
        f"-- Vexed Ink V6 module {symbol} / {name}.\n"
        "if game.GameId~=7008097940 then return end\n"
        "return function(deps)\n" + "\n".join(lines)
        + "\n" + source + "\nend\n"
    )
    path = module_dest / f"{symbol}.lua"
    path.write_text(wrapper, encoding="utf-8", newline="\n")
    assert path.stat().st_size <= 32000, f"{symbol} must not compile as an oversized Lua chunk"
core = (root / "src/core.luau").read_text(encoding="utf-8").rstrip()
assert f'local VERSION="{name}"' in core
controller = (root / "src/controller.luau").read_text(encoding="utf-8").rstrip()
assert core.endswith("-- V5_CONTROLLER_FOLLOWS")
assert "__PIN_COMPONENT_COMMIT__" in controller
assert f'local VERSION_COMPONENT="{name}"' in controller
controller = controller.replace("__PIN_COMPONENT_COMMIT__",commit)
joined = ("-- Vexed Ink V6 automatic UI and isolated runtime supervisor.\n"
          + core + "\n" + controller + "\n")
core_path = tools / f"ink-game-hub-v{name}.lua"
core_path.write_text(joined,encoding="utf-8",newline="\n")
auto = (
    f"-- Vexed Ink v{name} PLAYABLE autoexec (owned Ink-only bootstrap).\n"
    "-- Small staged modules, durable per-feature preferences, no ACTIVATE.\n"
    "if not game:IsLoaded() then game.Loaded:Wait() end\n"
    "if game.GameId~=7008097940 then return end\n" + joined
)
auto_path = tools / f"ink-game-autoexec-v{name}.lua"
auto_path.write_text(auto,encoding="utf-8",newline="\n")
print("INK_V6_BUILD=OK autoexec_bytes="+str(auto_path.stat().st_size))
print("INK_V6_AUTOEXEC_SHA256="+hashlib.sha256(auto_path.read_bytes()).hexdigest())
print("INK_V6_MODULE_COUNT="+str(len(packages)))
for symbol, _ in packages:
    path = module_dest / f"{symbol}.lua"
    print("INK_V6_MODULE="+symbol+":"+str(path.stat().st_size))

files=[core_path,auto_path]+sorted(module_dest.glob("*.lua"))
manifest={"version":name,"components_commit":commit,"feature_settings":26,"files":{
    str(p.relative_to(tools)):{"bytes":p.stat().st_size,"sha256":hashlib.sha256(p.read_bytes()).hexdigest()}
    for p in files},"rollback":{"commit":"76469978b88180df24085fd68e1b16a0ae5f6326",
    "bootstrap":"ink-game-autoexec-v6.2.0.lua","sha256":"b667388c87921c24407be43db8a30753d6e242174ba7b47ace944973ae8caa31"}}
(root/"release-manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
