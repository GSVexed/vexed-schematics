"""Execute shield timing patches against independent native-contract closures.

These are behavioral engine-boundary fixtures, not a server implementation.
Numeric CAPTURE VAL/closed CAPTURE UPVAL values are copied when a child is
created; mutable native clocks/phase flags remain shared reference cells.
"""
import argparse
from pathlib import Path
import re
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--luau', required=True)
    parser.add_argument('--compile', dest='compiler')
    parser.add_argument('--baseline-git-ref')
    parser.add_argument('--baseline-fixture-git-ref', help='Historical fixture for historical baseline source')
    parser.add_argument('--source-git-ref', help='Run only this source revision, for an explicit baseline report')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    repo = root.parents[1]
    fixture = (root / 'tests/rc35_timing_contract.luau').read_text()
    source_path = root / 'src/shieldmotion.luau'

    def run(ref=None, fixture_ref=None):
        actual_fixture = (subprocess.check_output(
            ['git', 'show', f'{fixture_ref}:{(root / "tests/rc35_timing_contract.luau").relative_to(repo)}'],
            cwd=repo, text=True) if fixture_ref else fixture)
        source = (subprocess.check_output(
            ['git', 'show', f'{ref}:{source_path.relative_to(repo)}'], cwd=repo, text=True)
            if ref else source_path.read_text())
        program = actual_fixture.replace('-- @SHIELDMOTION@',
                                  f'local ShieldMotion = (function()\n{source}\nend)()')
        with tempfile.TemporaryDirectory(prefix='vd-rc35-timing-contract-') as directory:
            path = Path(directory) / 'suite.luau'
            path.write_text(program)
            if args.compiler:
                subprocess.run([args.compiler, str(path)], check=True, stdout=subprocess.DEVNULL)
            return subprocess.run([args.luau, str(path)], text=True, capture_output=True, timeout=60)

    if args.baseline_git_ref:
        baseline = run(args.baseline_git_ref, args.baseline_fixture_git_ref)
        print(baseline.stdout, end='')
        expected_failures = {
            'prewarmed native factory creates a four-second renderer without late scan',
            'patching a live renderer also repairs future factory copies',
            'readiness scheduling uses every real captured duration',
            'stale same-character guard cannot inherit active clock ownership',
            'two 2.8-second receipts do not count toward the selected 1.5-second evidence window',
        }
        observed_failures = set(re.findall(r'^FAIL (.*?): ', baseline.stdout, flags=re.MULTILINE))
        expected_summary = 'VD_RC35_TIMING_CONTRACT=FAIL cases_passed=8 cases_failed=5 '
        if (baseline.returncode != 1 or expected_summary not in baseline.stdout
                or observed_failures != expected_failures):
            print(baseline.stderr, end='')
            raise SystemExit('Baseline must expose the five known rc34 timing failures, not setup or compilation.')
        print('VD_RC35_TIMING_CONTRACT_BASELINE=EXPECTED_BEHAVIORAL_FAILURE')
    result = run(args.source_git_ref)
    print(result.stdout, end='')
    if result.returncode:
        print(result.stderr, end='')
        raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()
