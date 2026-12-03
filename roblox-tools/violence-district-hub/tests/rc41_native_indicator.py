"""Exercise the original native Riot Shield UIGradient function and captured
readiness on the real hub code using the pinned Luau harness.

The strict server is intentionally independent of the client's indicator;
these are client/UI tests and do not simulate a real server bypass.
"""
import argparse
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--luau", required=True)
    parser.add_argument("--compile", dest="compiler")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    fixtures = (root/"tests/rc35_timing_contract.luau").read_text()
    setup = fixtures.split('case("native initialization copies timings',1)[0]
    source = (root/"src/shieldmotion.luau").read_text()
    suite = (root/"tests/rc41_native_indicator.luau").read_text()
    code = setup.replace("-- @SHIELDMOTION@",f"local ShieldMotion = (function()\n{source}\nend)()")
    code += "\n"+suite
    with tempfile.TemporaryDirectory(prefix="vd-rc41-native-indicator-") as directory:
        path=Path(directory)/"suite.luau"
        path.write_text(code)
        if args.compiler:
            subprocess.run([args.compiler,str(path)],check=True,stdout=subprocess.DEVNULL)
        result=subprocess.run([args.luau,str(path)],capture_output=True,text=True,timeout=90)
        print(result.stdout,end="")
        if result.returncode:
            print(result.stderr,end="")
            raise SystemExit(result.returncode)


if __name__=="__main__":
    main()
