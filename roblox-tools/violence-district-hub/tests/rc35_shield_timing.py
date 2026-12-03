"""Exercise observer ownership and timing evidence on the actual shield module.

Uses the independently audited native-contract helper, without importing its
cases or inventing a server implementation. Baseline comparison uses the same
current fixtures and requires named behavioral failures.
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
    parser.add_argument('--baseline-fixture-git-ref', help='Use the contemporaneous fixture for baseline proof')
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    repo = root.parents[1]
    helpers = (root / 'tests/rc35_timing_contract.luau').read_text().split(
        'case("native initialization copies timings', 1)[0]
    cases = (root / 'tests/rc35_shield_timing.luau').read_text()
    source_path = root / 'src/shieldmotion.luau'

    def execute(ref=None, fixture_ref=None):
        if fixture_ref:
            helper_source = subprocess.check_output(
                ['git', 'show', f'{fixture_ref}:{(root/"tests/rc35_timing_contract.luau").relative_to(repo)}'],
                cwd=repo, text=True)
            actual_helpers = helper_source.split('case("native initialization copies timings',1)[0]
            actual_cases = subprocess.check_output(
                ['git', 'show', f'{fixture_ref}:{(root/"tests/rc35_shield_timing.luau").relative_to(repo)}'],
                cwd=repo, text=True)
        else:
            actual_helpers,actual_cases = helpers,cases
        source = (subprocess.check_output(
            ['git', 'show', f'{ref}:{source_path.relative_to(repo)}'], cwd=repo, text=True)
            if ref else source_path.read_text())
        program = actual_helpers.replace('-- @SHIELDMOTION@',
                                  f'local ShieldMotion = (function()\n{source}\nend)()') + actual_cases
        with tempfile.TemporaryDirectory(prefix='vd-rc35-shield-timing-') as directory:
            path = Path(directory) / 'suite.luau'
            path.write_text(program)
            if args.compiler:
                subprocess.run([args.compiler, str(path)], check=True, stdout=subprocess.DEVNULL)
            return subprocess.run([args.luau, str(path)], capture_output=True, text=True, timeout=60)

    if args.baseline_git_ref:
        baseline = execute(args.baseline_git_ref, args.baseline_fixture_git_ref)
        print(baseline.stdout, end='')
        expected_failures = {
            'Charge rechecks the actual timer instead of a latched patch flag',
            'current desired timer readback does not require a claimed write',
            'owned renderer stop forwards every argument return and native error',
            'install readback failure retains ownership until safe rollback',
            'restore failure is retryable and foreign replacements survive',
            'an old renderer observer cannot borrow replacement clock readbacks',
            'native local expiry is recorded before an inbound receipt',
            'a late receipt alone is not observed active burst duration',
            'actual native movement beyond three seconds is bounded evidence',
            'a new stop never inherits the previous charged receipt interval',
            'active guard without an accepted owned clock rejects prewarm',
            'exact loaded native start prepares config and preserves call contract',
        }
        failures = re.findall(r'^FAIL (.+?):', baseline.stdout, flags=re.MULTILINE)
        summaries = re.findall(r'^VD_RC35_SHIELD_TIMING=.*$', baseline.stdout, flags=re.MULTILINE)
        expected_summary = 'VD_RC35_SHIELD_TIMING=FAIL cases_passed=3 cases_failed=12 assertions=66'
        if (baseline.returncode != 1 or summaries != [expected_summary]
                or len(failures) != 12 or set(failures) != expected_failures):
            print(baseline.stderr, end='')
            raise SystemExit('Baseline must reproduce exactly the 12 reviewed rc34 timing failures '
                             'with exit 1 and the expected 3-pass/12-fail summary.')
        print('VD_RC35_SHIELD_TIMING_BASELINE=EXPECTED_BEHAVIORAL_FAILURE')
    result = execute()
    print(result.stdout, end='')
    if result.returncode:
        print(result.stderr, end='')
        raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()
