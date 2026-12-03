"""Run actual rc27 shield modules against deterministic native-protocol fixtures."""
from pathlib import Path
import argparse
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--luau', required=True)
    parser.add_argument('--compile', dest='compiler')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    program = (root/'tests/rc27_shield_harness.luau').read_text()
    modules = '\n'.join('local '+name+' = (function()\n'+(root/'src'/file).read_text()+'\nend)()'
                        for name, file in [('Rules', 'rules.luau'), ('ShieldMotion', 'shieldmotion.luau'),
                        ('ShieldSteer', 'shieldsteer.luau'), ('ShieldHoming', 'shieldhoming.luau')])
    program = program.replace('-- @MODULES@', modules)
    with tempfile.TemporaryDirectory(prefix='vd-rc27-shield-') as directory:
        path = Path(directory)/'test.luau'
        path.write_text(program)
        if args.compiler:
            subprocess.run([args.compiler, str(path)], check=True, stdout=subprocess.DEVNULL)
        subprocess.run([args.luau, str(path)], check=True)


if __name__ == '__main__':
    main()
