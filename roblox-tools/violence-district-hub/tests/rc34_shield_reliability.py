"""Run native-render ordering and ownership regressions on the actual modules.

--baseline-git-ref runs these same cases against the previous source first and
requires a failing baseline; current source must then pass every scenario.
"""
from pathlib import Path
import argparse
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--luau', required=True)
    parser.add_argument('--compile', dest='compiler')
    parser.add_argument('--baseline-git-ref')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    repo = root.parents[1]
    fixtures = (root / 'tests/rc27_shield_harness.luau').read_text().split(
        'check(ShieldMotion.stopReason', 1)[0]
    cases = (root / 'tests/rc34_shield_reliability.luau').read_text()

    def execute(ref=None):
        modules = []
        for name, filename in [('Rules', 'rules.luau'), ('ShieldMotion', 'shieldmotion.luau'),
                               ('ShieldSteer', 'shieldsteer.luau'), ('ShieldHoming', 'shieldhoming.luau')]:
            path = root / 'src' / filename
            content = (subprocess.check_output(
                ['git', 'show', f'{ref}:{path.relative_to(repo)}'], cwd=repo, text=True)
                if ref else path.read_text())
            modules.append(f'local {name} = (function()\n{content}\nend)()')
        program = fixtures.replace('-- @MODULES@', '\n'.join(modules)) + cases
        with tempfile.TemporaryDirectory(prefix='vd-rc34-shield-') as directory:
            path = Path(directory) / 'regressions.luau'
            path.write_text(program)
            if args.compiler:
                subprocess.run([args.compiler, str(path)], check=True, stdout=subprocess.DEVNULL)
            return subprocess.run([args.luau, str(path)], text=True, capture_output=True)

    if args.baseline_git_ref:
        baseline = execute(args.baseline_git_ref)
        print(baseline.stdout, end='')
        if baseline.returncode == 0 or 'VD_RC34_SHIELD_RELIABILITY=FAIL' not in baseline.stdout:
            raise SystemExit('Baseline must fail named behavioral regressions, not compilation or setup.')
        print('VD_RC34_SHIELD_BASELINE=EXPECTED_BEHAVIORAL_FAILURE')
    result = execute()
    print(result.stdout, end='')
    if result.returncode:
        print(result.stderr, end='')
        raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()
