"""Release gate: real official-Luau execution, reproducible bytes and isolation.

Fixtures exercise client behavior. They do not prove any live server outcome.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
VERSION = '2.0.0-rc.34'
LUAU_COMMIT = '97b2f4bf9cd935bed666f3e643a3b749b4d22f38'
BASELINE = 'bda8accfe962b9a26552adb0b29392f57ca8a443'
PROTECTED = {
    'violence-district-hub-v2.0.0-rc.33.lua': '45e4eb58d184efecf7ab51cbfbc4fca94a426bd9ce8b8055d2f1a213fc37d902',
    'violence-district-autoexec-v2.0.0-rc.33.lua': '4a5691a7d26f0dc50adb50eb8e5ca135d776b6ccc024e5fef4422eb8fab516c8',
    'violence-district-hub-v2.0.0-rc.32.lua': '542089034dfc330c3e922251e8dbfc0b9842c38211a71c8d44db33d6fd160673',
    'violence-district-autoexec-v2.0.0-rc.32.lua': '3d160835eb859480d0bdd94acdab7ae2a1b9b3ea64bd3095ae939b4e57ae071f',
    'violence-district-hub-v2.0.0-rc.31.lua': '02d55e91da99c72ea17a9590c50f58af24b2949f6e7ef69f8f7bbdd8845e650a',
    'violence-district-autoexec-v2.0.0-rc.31.lua': 'f835c79b5168b896de4567c74827c2af87deafee30ee9db0e1f09ea9f0ae6b8c',
    'violence-district-hub-v2.0.0-rc.30.lua': '68fe1b87be215fe1d7740d24617d93942a26256e4246282d53e86241876b44c7',
    'violence-district-autoexec-v2.0.0-rc.30.lua': '2c870853a7a49d4775b8e7c4995754e22ea23aad778a5cfec2723b3d949ec40f',
    'violence-district-hub-v2.0.0-rc.29.lua': '86dbfa55f8610aaf20421898634ca36ed70a6e8bee7f0e663214110c391ac5da',
    'violence-district-autoexec-v2.0.0-rc.29.lua': 'd7894066e54c40f2d2ec7090629a9de9acd661b59f5635b4585ae1398d4823cf',
    'violence-district-hub-v2.0.0-rc.28.lua': 'f2ef285ebffb24af79e2a2f8ce72c63e522641d67e0077655127189b392aac22',
    'violence-district-autoexec-v2.0.0-rc.28.lua': '761f0a02695db90ce801d8f882701663d4baf1d9d48c2996e7dbce8837c5c583',
    'violence-district-hub-v2.0.0-rc.27.lua': '617da3bdadb1231b6681641739c23287658ef7b5c348b908bcf49ae8ca1232d2',
    'violence-district-autoexec-v2.0.0-rc.27.lua': 'fe788bb55b8441b7f9b447c753f3e3c5118b65053b9c157e685e1dd2b2570db8',
    'violence-district-hub-v2.0.0-rc.26.lua': '0d775a939eb9729d046f183a8bfc43678b133a1b0788e532fe629e341bf43a03',
    'violence-district-autoexec-v2.0.0-rc.26.lua': '4969e7bb007d63eddf84fcab1f2998a746de8c27c5c88ed5afaae609c9be2599',
    'violence-district-hub.lua': '66666d3974cf8f6736431313f79f54836311c849436e825330ffdbeecccf5279',
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--luau', required=True)
    p.add_argument('--compile', required=True)
    p.add_argument('--output', type=Path)
    p.add_argument('--check-git-isolation', action='store_true')
    args = p.parse_args()
    results = []

    def run(name, command, expected_code=0, required_output=None):
        start = time.monotonic()
        result = subprocess.run(command, cwd=REPO, capture_output=True, text=True, timeout=150)
        print(result.stdout, end='')
        if result.returncode != expected_code or (required_output and required_output not in result.stdout):
            print(result.stderr, file=sys.stderr)
            raise SystemExit(f'FAIL {name}: exit {result.returncode}')
        results.append({'name': name, 'passed': True,
                        'expectedExitCode': expected_code,
                        'seconds': round(time.monotonic()-start, 4),
                        'output': result.stdout.strip().splitlines()})

    manifest_path = ROOT.parent/'violence-district-rc34-release.json'
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else None
    command = [sys.executable, str(ROOT/'build.py'), '--check']
    if manifest:
        assert manifest['version'] == VERSION and manifest['universe'] == 6739698191
        assert re.fullmatch(r'[0-9a-f]{40}', manifest['hubCommit'])
        command += ['--bootstrap-ref', manifest['hubCommit']]
        for key in ('hub', 'bootstrap'):
            item = manifest['files'][key]
            path = ROOT.parent/item['name']
            assert path.parent == ROOT.parent and sha(path) == item['sha256'], key+' checksum'
    run('reproducible-build', command)
    for filename, expected in PROTECTED.items():
        assert sha(ROOT.parent/filename) == expected, 'Rollback/default changed: '+filename
    print('VD_RC34_ROLLBACK_BYTES=PASS')
    if args.check_git_isolation:
        changed = subprocess.check_output(['git', 'diff', '--name-only', BASELINE], cwd=REPO, text=True).splitlines()
        allowed = ('roblox-tools/violence-district-hub/',
                   'roblox-tools/violence-district-hub-v2.0.0-rc.34.lua',
                   'roblox-tools/violence-district-autoexec-v2.0.0-rc.34.lua',
                   'roblox-tools/violence-district-rc34-release.json',
                   'roblox-tools/VD_RC34_', '.github/workflows/validate-vd-rc34.yml')
        assert all(path.startswith(allowed) for path in changed), 'Unrelated repository changes'
        print('VD_RC34_REPOSITORY_ISOLATION=PASS')

    sources = sorted((ROOT/'src').glob('*.luau'))
    sources += [ROOT.parent/f'violence-district-hub-v{VERSION}.lua']
    if manifest:
        sources += [ROOT.parent/f'violence-district-autoexec-v{VERSION}.lua']
    for path in sources:
        result = subprocess.run([args.compile, str(path)], stdout=subprocess.DEVNULL,
                                stderr=subprocess.PIPE, text=True, timeout=30)
        if result.returncode:
            raise SystemExit(str(path)+'\n'+result.stderr)
    print(f'VD_RC34_OFFICIAL_LUAU_COMPILE=PASS_{len(sources)}')
    run('core-input-crouch-integrity', [args.luau, str(ROOT/'tests/rc34_core.luau')])
    run('archive-session-parser', [sys.executable, str(ROOT/'tests/rc27_archive_audit.py'), '--self-test'])
    for filename, name in (
        ('rc27_shield_tests.py', 'shield-lifecycle-timing'),
        ('rc27_combat_test.py', 'combat-native-actions'),
        ('rc27_shieldguide_test.py', 'shield-body-guide'),
        ('rc27_lifecycle.py', 'delayed-character-input-lifecycle'),
        ('rc33_ui_visuals.py', 'ui-settings-esp'),
        ('rc34_integration.py', 'complete-bundle-lifecycle'),
        ('rc34_pallet_reliability.py', 'pallet-request-recovery-and-timing'),
        ('rc34_shield_reliability.py', 'shield-heading-ownership-and-cleanup'),
    ):
        command = [sys.executable, str(ROOT/'tests'/filename), '--luau', args.luau]
        if filename == 'rc34_shield_reliability.py':
            command += ['--baseline-git-ref', BASELINE]
        run(name, command)
    run('pallet-regressions-fail-on-rc33', [sys.executable,
        str(ROOT/'tests/rc34_pallet_reliability.py'), '--luau', args.luau,
        '--baseline-git-ref', BASELINE], expected_code=1,
        required_output='rc34 pallet reliability: 3 cases passed, 18 failed;')
    run('whitespace', ['git', 'diff', '--check', BASELINE])
    report = {'version': VERSION, 'status': 'passed', 'compilerCommit': LUAU_COMMIT,
              'compiledFiles': len(sources), 'hubSha256': sha(sources[-2] if manifest else sources[-1]),
              'checks': results, 'liveServerValidation': False,
              'limitations': ['Deterministic engine fixtures, not live Roblox rendering.',
                              '1.5s stun and 4s burst remain client timing experiments, not server-authoritative changes.',
                              'Native 3s reference and local readiness/burst HUD are visibly distinguished.',
                              'Early-stun receipts are only correlated evidence, not a verified server-side threshold.',
                              'Native heading and request recovery changes need live gameplay confirmation.',
                              'Fixture timings are not an in-game performance comparison.']}
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(report, indent=2)+'\n')
    print('VD_RC34_RELEASE_GATE=PASS')


if __name__ == '__main__':
    main()
