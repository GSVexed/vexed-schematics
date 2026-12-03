"""Execute the real RiotShieldClient timing/hub code under a deterministic
native physics fixture; never treat fixture stuns as live game results."""
from pathlib import Path
import argparse
import tempfile
import subprocess


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--luau",required=True)
    parser.add_argument("--compile")
    args=parser.parse_args()
    root=Path(__file__).resolve().parents[1]
    fixture=(root/"tests/rc35_timing_contract.luau").read_text()
    prefix=fixture.split('case("native initialization copies timings',1)[0]
    source=(root/"src/shieldmotion.luau").read_text()
    suite=(root/"tests/rc42_fast_ramp.luau").read_text()
    code=prefix.replace("-- @SHIELDMOTION@",f"local ShieldMotion=(function()\n{source}\nend)()")
    code+="\n"+suite
    with tempfile.TemporaryDirectory(prefix="vd-rc42-ramp-") as directory:
        path=Path(directory)/"suite.luau"
        path.write_text(code)
        if args.compile:
            subprocess.run([args.compile,str(path)],stdout=subprocess.DEVNULL,check=True)
        result=subprocess.run([args.luau,str(path)],capture_output=True,text=True,timeout=90)
        print(result.stdout,end="")
        if result.returncode:
            print(result.stderr,end="")
            raise SystemExit(result.returncode)


if __name__=="__main__":
    main()
