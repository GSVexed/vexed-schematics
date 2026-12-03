"""Exercise actual pallet source against match replays and native-contract fixtures.

Use --baseline-git-ref to demonstrate which regressions fail before the fix.
The motion lookback is explicitly a synthetic continuation, not a claim about
unrecorded frames or proof of a live server outcome.
"""
import argparse
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--luau', required=True)
    parser.add_argument('--compile')
    sources = parser.add_mutually_exclusive_group()
    sources.add_argument('--baseline-git-ref')
    sources.add_argument('--pallet-source', type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    if args.baseline_git_ref:
        pallet = subprocess.check_output(
            ['git', 'show', f'{args.baseline_git_ref}:roblox-tools/violence-district-hub/src/pallet.luau'],
            cwd=root, text=True)
    else:
        pallet = (args.pallet_source or root / 'src/pallet.luau').read_text()
    scope = (root / 'src/scope.luau').read_text()
    # Reuse the established deterministic engine primitives, not old assertions
    # or a generated release bundle. Every scenario below mounts current source.
    primitives = (root / 'tests/rc27_combat.luau').read_text()
    primitives = primitives[:primitives.index('local Assist,Pallet,Parry,Scope=')]
    primitives += '\nlocal Pallet,Scope=load(PALLET),load(SCOPE)\n'
    parts = [f'local PALLET = [================[{pallet}]================]',
             f'local SCOPE = [================[{scope}]================]', primitives,
             (root / 'tests/rc34_pallet_reliability.luau').read_text()]
    with tempfile.TemporaryDirectory(prefix='vd-rc34-pallet-') as directory:
        path = Path(directory) / 'suite.luau'
        path.write_text('\n'.join(parts))
        if args.compile:
            subprocess.run([args.compile, str(path)], stdout=subprocess.DEVNULL, check=True)
        result = subprocess.run([args.luau, str(path)], text=True, capture_output=True, timeout=60)
        print(result.stdout, end='')
        if result.returncode:
            print(result.stderr, end='')
            raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()
