import argparse
import subprocess
import tempfile
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--luau", required=True)
args = parser.parse_args()
directory = Path(__file__).resolve().parent
source = (directory.parent / "jailbreak-visuals-v1.lua").read_text()
harness = (directory / "lifecycle.luau").read_text()
assert "]====]" not in source
with tempfile.TemporaryDirectory(prefix="jailbreak-visuals-check-") as location:
    target = Path(location) / "run.luau"
    target.write_text("local SOURCE = [====[" + source + "]====]\n" + harness)
    subprocess.run([args.luau, str(target)], check=True)
