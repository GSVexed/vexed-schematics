"""Execute Ink Core 7 component and lifecycle fixtures with the pinned Luau interpreter."""
from pathlib import Path
import argparse
import os
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--luau", required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
tools = root.parent
mock = (tools / "ink-game-hub-v3/tests/mock.luau").read_text(encoding="utf-8")
autoexec = (tools / "ink-game-autoexec-v7.0.0.lua").read_text(encoding="utf-8")
components = {
    path.stem: path.read_text(encoding="utf-8")
    for path in (tools / "ink-game-v7-components").glob("*.lua")
}
assert len(components) == 15

def literal(value: str) -> str:
    assert "]================]" not in value
    return "[================[" + value + "]================]"

prefix = "local fixture=assert(loadstring(" + literal(mock) + "))()\n"
prefix += 'local RELEASE_VERSION="7.0.0"\n'
prefix += 'local COMPONENTS_PIN="' + (root / "src/COMPONENTS_COMMIT").read_text().strip() + '"\n'
prefix += "local AUTOEXEC=" + literal(autoexec) + "\n"
prefix += "local SOURCES={\n"
for name, source in sorted(components.items()):
    prefix += "  [" + repr(name) + "]=" + literal(source) + ",\n"
prefix += "}\n"

tests = sorted((root / "tests").glob("*.luau"))
with tempfile.TemporaryDirectory(prefix="ink-core7-") as directory:
    for test in tests:
        path = Path(directory) / test.name
        path.write_text(prefix + test.read_text(encoding="utf-8"), encoding="utf-8")
        try:
            subprocess.run([args.luau, str(path)], check=True, timeout=45)
        except subprocess.CalledProcessError:
            failure = Path(os.environ.get("INK_TEST_FAILURE", "/tmp/ink-core7-failure.luau"))
            failure.write_text(path.read_text(encoding="utf-8"), encoding="utf-8")
            raise
print("INK_CORE7_TESTS=PASS_" + str(len(tests)))
