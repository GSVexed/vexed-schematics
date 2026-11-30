"""Run collector lifecycle and byte integrity checks with a provided Luau CLI."""
import argparse
import base64
import json
import subprocess
import tempfile
import zlib
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--luau", required=True)
args = parser.parse_args()
test_dir = Path(__file__).resolve().parent
source = (test_dir.parent / "jailbreak-bytecode-collector-v1.lua").read_text()
harness = (test_dir / "collector_harness.luau").read_text()
fixtures = {
    1: bytes([14, 1, 2, 3]), 2: bytes([14, 1, 2, 3]), 3: bytes([14, 2, 0, 4]),
    4: bytes(range(256)), 5: b"a", 6: b"ab", 7: b"abc",
    8: b"x" * 50000 + bytes([0, 255]), 10: b"client",
}
expected = "local EXPECTED = {\n" + "\n".join(
    f"[{index}] = {{base64 = {json.dumps(base64.b64encode(value).decode())}, "
    f"adler32 = {zlib.adler32(value)}, bytes = {len(value)}}},"
    for index, value in fixtures.items()
) + "\n}\n"
assert "]====]" not in source
program = "local SOURCE = [====[" + source + "]====]\n" + expected + harness
with tempfile.TemporaryDirectory(prefix="jailbreak-collector-test-") as directory:
    test_file = Path(directory) / "collector.generated.luau"
    test_file.write_text(program)
    subprocess.run([args.luau, str(test_file)], check=True)
