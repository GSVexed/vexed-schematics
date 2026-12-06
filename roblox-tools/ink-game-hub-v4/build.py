"""Build v4 from standalone SAFE core and lazy gameplay feature modules.

The SAFE core does not contain the ~90 KB gameplay plugin. The plugin is not
downloaded until a user explicitly activates it in Ink Game's v4 menu.
"""
from pathlib import Path

root = Path(__file__).resolve().parent
tools = root.parent
name = "4.1.0"
packages = [
    ("U", "util"), ("Logic", "logic"), ("Index", "index"),
    ("Sender", "input"), ("Context", "context"), ("QTE", "qte"),
    ("Cookie", "cookie"), ("Checks", "checks"), ("Assists", "assists"),
    ("Navigation", "navigation"), ("Glass", "glass"), ("Visuals", "visuals"),
]
prefix = (
    "-- Vexed Ink v4 feature package; compiled only on user activation.\n"
    "if game.GameId~=7008097940 then return end\n"
)
modules = "\n".join(
    "local " + symbol + "=(function()\n"
    + (root / "src" / (filename + ".luau")).read_text(encoding="utf-8")
    + "\nend)()" for symbol, filename in packages
)
plugin = (root / "src/engine.luau").read_text(encoding="utf-8")
features = prefix + modules + "\n" + plugin.rstrip() + "\n"
core = (
    "-- Vexed Ink v4 SAFE core; zero gameplay work until activation.\n"
    + (root / "src/core.luau").read_text(encoding="utf-8").rstrip()
    + "\n"
)
fpath = tools / "ink-game-hub-v4-features.lua"
cpath = tools / f"ink-game-hub-v{name}.lua"
auto_path = tools / f"ink-game-autoexec-v{name}-safe.lua"
fpath.write_text(features, encoding="utf-8", newline="\n")
cpath.write_text(core, encoding="utf-8", newline="\n")
# Own the ~19 KB SAFE core locally. No network request during auto-execute.
auto = ("-- Vexed Ink v4.1.0 SAFE autoexec (owned Ink-only bootstrap).\n"
        "-- Self-contained startup; feature bundle is optional and downloaded only on activation.\n"
        "if not game:IsLoaded() then game.Loaded:Wait() end\n"
        "if game.GameId~=7008097940 then return end\n" + core)
auto_path.write_text(auto, encoding="utf-8", newline="\n")
import hashlib
print(f"INK_V4_BUILD=OK safe_core_bytes={cpath.stat().st_size} features_bytes={fpath.stat().st_size} autoexec_bytes={auto_path.stat().st_size}")
print("INK_V4_AUTOEXEC_SHA256="+hashlib.sha256(auto_path.read_bytes()).hexdigest())
