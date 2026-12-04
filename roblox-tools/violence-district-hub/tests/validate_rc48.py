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
VERSION = '2.0.0-rc.48'
LUAU_COMMIT = '97b2f4bf9cd935bed666f3e643a3b749b4d22f38'
BASELINE = '32b2de13b285e160031bebbd955ebd243802974e'
ISOLATION_BASELINE = '79c27c82a0869368c41fa078a94a04561d536ec1'
CROUCH_BEHAVIOR_BASELINE = '7ab439e1c8a203243acaedb1a86a9862e7641202'
LEGACY_RC46_BASELINE = 'fa34980401b43d0bf5e21008c3876638241c4587'
LEGACY_RC45_BASELINE = '30af46bea5e6617efb29f051f614cdba066c96eb'
LEGACY_RC44_BASELINE = '130aef63dc6fbe70b24736f8cb32c4e34bf29090'
AURA_BASELINE = '2897d23f571d929f9e19442312df7ab6b7997e00'
LEGACY_FIXTURE_BASELINE = '87f065e9c092578271ba0d2f009cacc199b037c3'
RC33_BASELINE = 'bda8accfe962b9a26552adb0b29392f57ca8a443'
PROTECTED = {
    'violence-district-hub-v2.0.0-rc.47.lua': '9dcea2a4b314efd358ee1330addc741bfa4826586026014a29885c8e9b04adb0',
    'violence-district-autoexec-v2.0.0-rc.47.lua': '43b88fe7da160040c4ce571f1d284a94f51e72fb2a6076909f0c8c6848fb9953',
    'violence-district-hub-v2.0.0-rc.46.lua': '7547e0fa034a0943beb7eae33058efc9fade584d35cad910c73827e8ba92330c',
    'violence-district-autoexec-v2.0.0-rc.46.lua': 'ea57b967212178d6905bed876eff17af5ffa27791f6432c6d6eba0f7f7fbee96',
    'violence-district-hub-v2.0.0-rc.45.lua': '076c7e4ecd5489fda98bf43b2fb1ecc7373f17cb1cc79d77bf5bb89f785188ea',
    'violence-district-autoexec-v2.0.0-rc.45.lua': 'b452dd386334d5949810ca452ba7a82db42809efb3fdcb9c376cf242e8054f5c',
    'violence-district-hub-v2.0.0-rc.44.lua': '51c14f1be49be1149a04ee88ebfb66eee93eb6a91f541a539de463f28943b3b1',
    'violence-district-autoexec-v2.0.0-rc.44.lua': '6f25108edc1fdfec462b82e7358519de617f4962a210fc888be4cb13c7367540',
    'violence-district-hub-v2.0.0-rc.43.lua': '34d6c8e4c3a585d72ecd35dc6d45e01dd45f492e1059e8263c6aac79bc738d51',
    'violence-district-autoexec-v2.0.0-rc.43.lua': 'e0071f5da8ece554290db40c3555582192699a41e060a7b7b32c11f27340011e',
    'violence-district-hub-v2.0.0-rc.42.lua': 'e562338b1f8976f798625d26d03c187da7b6bdc96579008daf759a41f99d4368',
    'violence-district-autoexec-v2.0.0-rc.42.lua': '2a0c725ba47e8a9a1cfea5dc7671bef42a6028b79073400982289b85bdbdc476',
    'violence-district-hub-v2.0.0-rc.41.lua': 'd3c4fd51d23ba1fafcf7e1a63a8a03d1e226df4768ed8aa94e4db5b34d441d64',
    'violence-district-autoexec-v2.0.0-rc.41.lua': 'e3c353c1d80d5029c8a14d5526b9d2b8ef029e036c50eaf1824bb97b9751431c',
    'violence-district-hub-v2.0.0-rc.40.lua': '6e7e5ade8cd30dd3ed4b0fbec19757d44e4322eed5d096f4b314f5d4737ebdd8',
    'violence-district-autoexec-v2.0.0-rc.40.lua': '9554fda4df6cce3778f3de91a1d3de704705b33aeb41fa2b7bc27c46f1ecf3d0',
    'violence-district-hub-v2.0.0-rc.39.lua': '348f34a4a1fb97a765381504d6ce4c58ea3835721e63a371899fbf9136e62b46',
    'violence-district-autoexec-v2.0.0-rc.39.lua': 'df5b3413f7b3b89ee4ef1c6cddc5df1d449daa006db246903355418b960b2c17',
    'violence-district-hub-v2.0.0-rc.38.lua': '5a4a16614381253b2c543899f8d922713def380e455305dafa6f1bda3b37f963',
    'violence-district-autoexec-v2.0.0-rc.38.lua': '37df04b34abb7639f320fe6f17b7bc0a10b6207fbb8b56ed1b915069ec8c8b59',
    'violence-district-hub-v2.0.0-rc.37.lua': '8aeb7a959b8363f2a365ebdbfb0b595f2edb6b8070aa403dd653ec580bba7212',
    'violence-district-autoexec-v2.0.0-rc.37.lua': '8f2666ba68d0cb38b085a589577b311dd7c50e743fab8a0a77335219ea55e747',
    'violence-district-hub-v2.0.0-rc.36.lua': '8573553b4525c606750443016d5a37a14e033d6cfa4bfc290f4a5fcafe916656',
    'violence-district-autoexec-v2.0.0-rc.36.lua': 'e65e68cf47146ed9b4bdaa65a57fce547e85a558594390ce7dbd8894720317ce',
    'violence-district-hub-v2.0.0-rc.35.lua': 'a6fbd8a0a2f2007e363dd7376fa1b04ac871bb0cb02976dae0ad55cf7b7761bb',
    'violence-district-autoexec-v2.0.0-rc.35.lua': 'fc60eff5cf3b06d959b110d0b67a8ad04482b5a748b439287a20594f8276dbed',
    'violence-district-hub-v2.0.0-rc.34.lua': '39fc01c574122bda60a7a8d096d1ff0bb46363dafe325ebfb800d07b65741869',
    'violence-district-autoexec-v2.0.0-rc.34.lua': '52eb22c6186ece1b440c368c84e5d1856e53170169eb7cb50aaec6811f5da8ec',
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


def validate_release_identity(manifest, *, artifact_dir=ROOT.parent, repo=REPO,
                              fetch_pinned_hub=False):
    """Join the release manifest, checked local bytes and immutable source commit.

    The source commit contains the hub. A subsequent release commit adds its
    checksum-pinned bootstrap and manifest, so the bootstrap need not exist in
    the source commit. Fetching is opt-in for a shallow CI checkout.
    """
    if not isinstance(manifest, dict) or manifest.get('version') != VERSION:
        raise ValueError('Release manifest version mismatch')
    if manifest.get('universe') != 6739698191:
        raise ValueError('Release manifest universe mismatch')
    pin = manifest.get('hubCommit')
    if not isinstance(pin, str) or not re.fullmatch(r'[0-9a-f]{40}', pin):
        raise ValueError('Pinned hub commit must be an immutable 40-hex SHA')
    files = manifest.get('files')
    if not isinstance(files, dict):
        raise ValueError('Release manifest files are missing')
    expected_names = {
        'hub': f'violence-district-hub-v{VERSION}.lua',
        'bootstrap': f'violence-district-autoexec-v{VERSION}.lua',
    }
    checked = {}
    for key, expected_name in expected_names.items():
        item = files.get(key)
        if not isinstance(item, dict) or item.get('name') != expected_name:
            raise ValueError(f'{key} artifact name must be exactly {expected_name}')
        payload = (Path(artifact_dir) / expected_name).read_bytes()
        if type(item.get('bytes')) is not int or item['bytes'] != len(payload):
            raise ValueError(f'{key} artifact byte count mismatch')
        digest = item.get('sha256')
        if (not isinstance(digest, str) or not re.fullmatch(r'[0-9a-f]{64}', digest)
                or hashlib.sha256(payload).hexdigest() != digest):
            raise ValueError(f'{key} artifact checksum mismatch')
        checked[key] = payload

    def has_commit():
        return subprocess.run(['git', 'cat-file', '-e', pin+'^{commit}'], cwd=repo,
                              stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                              timeout=30).returncode == 0

    if not has_commit():
        if not fetch_pinned_hub:
            raise ValueError('Pinned hub commit is unavailable; fetch it or enable --fetch-pinned-hub')
        fetched = subprocess.run(['git', 'fetch', '--depth', '1', 'origin', pin], cwd=repo,
                                 capture_output=True, text=True, timeout=60)
        if fetched.returncode or not has_commit():
            raise ValueError('Pinned hub commit fetch failed: '+fetched.stderr.strip())
    pinned_path = 'roblox-tools/'+expected_names['hub']
    pinned = subprocess.run(['git', 'show', pin+':'+pinned_path], cwd=repo,
                            capture_output=True, timeout=30)
    if pinned.returncode:
        raise ValueError('Pinned hub commit does not contain the expected rc48 hub artifact')
    if pinned.stdout != checked['hub']:
        raise ValueError('Pinned hub commit contains different hub bytes')


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--luau', required=True)
    p.add_argument('--compile', required=True)
    p.add_argument('--output', type=Path)
    p.add_argument('--check-git-isolation', action='store_true')
    p.add_argument('--fetch-pinned-hub', action='store_true',
                   help='Fetch a missing immutable manifest hub commit for shallow CI')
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

    manifest_path = ROOT.parent/'violence-district-rc48-release.json'
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else None
    command = [sys.executable, str(ROOT/'build.py'), '--check']
    if manifest:
        validate_release_identity(manifest, fetch_pinned_hub=args.fetch_pinned_hub)
        command += ['--bootstrap-ref', manifest['hubCommit']]
        print('VD_RC48_PINNED_RELEASE_IDENTITY=PASS')
    run('reproducible-build', command)
    run('release-identity-adversarial-cases',
        [sys.executable, str(ROOT/'tests/rc48_release_identity.py')],
        required_output='VD_RC48_RELEASE_IDENTITY=PASS')
    for filename, expected in PROTECTED.items():
        assert sha(ROOT.parent/filename) == expected, 'Rollback/default changed: '+filename
    print('VD_RC48_ROLLBACK_BYTES=PASS')
    if args.check_git_isolation:
        changed = subprocess.check_output(['git', 'diff', '--name-only', ISOLATION_BASELINE], cwd=REPO, text=True).splitlines()
        allowed = ('roblox-tools/violence-district-hub/',
                   'roblox-tools/violence-district-hub-v2.0.0-rc.48.lua',
                   'roblox-tools/violence-district-autoexec-v2.0.0-rc.48.lua',
                   'roblox-tools/violence-district-rc48-release.json',
                   'roblox-tools/VD_RC48_', '.github/workflows/validate-vd-rc48')
        assert all(path.startswith(allowed) for path in changed), 'Unrelated repository changes'
        print('VD_RC48_REPOSITORY_ISOLATION=PASS')

    sources = sorted((ROOT/'src').glob('*.luau'))
    sources += [ROOT.parent/f'violence-district-hub-v{VERSION}.lua']
    if manifest:
        sources += [ROOT.parent/f'violence-district-autoexec-v{VERSION}.lua']
    for path in sources:
        result = subprocess.run([args.compile, str(path)], stdout=subprocess.DEVNULL,
                                stderr=subprocess.PIPE, text=True, timeout=30)
        if result.returncode:
            raise SystemExit(str(path)+'\n'+result.stderr)
    print(f'VD_RC48_OFFICIAL_LUAU_COMPILE=PASS_{len(sources)}')
    run('core-input-crouch-integrity', [args.luau, str(ROOT/'tests/rc48_core.luau')])
    run('archive-session-parser', [sys.executable, str(ROOT/'tests/rc27_archive_audit.py'), '--self-test'])
    for filename, name in (
        ('rc27_shield_tests.py', 'shield-lifecycle-timing'),
        ('rc27_combat_test.py', 'combat-native-actions'),
        ('rc27_shieldguide_test.py', 'shield-body-guide'),
        ('rc27_lifecycle.py', 'delayed-character-input-lifecycle'),
        ('rc33_ui_visuals.py', 'ui-settings-esp'),
        ('rc48_integration.py', 'complete-bundle-lifecycle'),
        ('rc34_pallet_reliability.py', 'pallet-request-recovery-and-timing'),
        ('rc34_shield_reliability.py', 'shield-heading-ownership-and-cleanup'),
    ):
        command = [sys.executable, str(ROOT/'tests'/filename), '--luau', args.luau]
        if filename == 'rc34_shield_reliability.py':
            command += ['--baseline-git-ref', RC33_BASELINE]
        run(name, command)
    run('real-native-fast-startup-and-ramp-linked-boost-are-independent-of-stun',
        [sys.executable, str(ROOT/'tests/rc42_fast_ramp.py'),
         '--luau', args.luau, '--compile', args.compile],
        required_output='VD_RC42_FAST_RAMP=PASS')
    run('exact-native-original-shield-indicator-and-bounded-diagnostics',
        [sys.executable, str(ROOT/'tests/rc42_native_indicator.py'),
         '--luau', args.luau, '--compile', args.compile],
        required_output='VD_RC42_NATIVE_INDICATOR=PASS')
    run('native-shield-timing-contract-and-rc34-comparison', [sys.executable,
        str(ROOT/'tests/rc35_timing_contract.py'), '--luau', args.luau,
        '--compile', args.compile, '--baseline-git-ref', BASELINE,
        '--baseline-fixture-git-ref', LEGACY_FIXTURE_BASELINE],
        required_output='VD_RC35_TIMING_CONTRACT=PASS')
    run('native-shield-timing-ownership-and-rc34-comparison', [sys.executable,
        str(ROOT/'tests/rc35_shield_timing.py'), '--luau', args.luau,
        '--compile', args.compile, '--baseline-git-ref', BASELINE,
        '--baseline-fixture-git-ref', LEGACY_FIXTURE_BASELINE],
        required_output='VD_RC35_SHIELD_TIMING=PASS')
    run('pallet-regressions-fail-on-rc33', [sys.executable,
        str(ROOT/'tests/rc34_pallet_reliability.py'), '--luau', args.luau,
        '--baseline-git-ref', RC33_BASELINE], expected_code=1,
        required_output='rc34 pallet reliability: ')
    run('teammate-aura-recovery-and-camera-distance', [sys.executable,
        str(ROOT/'tests/rc43_teammate_aura.py'), '--luau', args.luau],
        required_output='VD_RC43_TEAMMATE_AURA=PASS')
    run('teammate-aura-regressions-fail-on-rc42', [sys.executable,
        str(ROOT/'tests/rc43_teammate_aura.py'), '--luau', args.luau,
        '--baseline-git-ref', AURA_BASELINE], expected_code=1,
        required_output='VD_RC43_TEAMMATE_AURA=FAIL')
    run('shield-and-magic-flashlight-regressions', [sys.executable,
        str(ROOT/'tests/rc44_improvements.py'), '--luau', args.luau,
        '--compile', args.compile, '--baseline-git-ref', LEGACY_RC44_BASELINE],
        required_output='VD_RC44_IMPROVEMENTS=PASS')
    run('vault-shield-controls-pickup-and-zombie-activation', [sys.executable,
        str(ROOT/'tests/rc45_features.py'), '--luau', args.luau,
        '--compile', args.compile, '--baseline-git-ref', LEGACY_RC45_BASELINE],
        required_output='VD_RC45_FEATURES=PASS')
    run('aura-native-conflicts-packet-motion-and-pickup-counterplay', [sys.executable,
        str(ROOT/'tests/rc46_features.py'), '--luau', args.luau,
        '--compile', args.compile, '--baseline-git-ref', LEGACY_RC46_BASELINE],
        required_output='VD_RC46_FEATURES=PASS')
    run('crouch-recovery-and-release-ownership', [sys.executable,
        str(ROOT/'tests/rc47_crouch.py'), '--luau', args.luau],
        required_output='VD_RC47_CROUCH=PASS')
    run('crouch-release-regressions-fail-on-rc46', [sys.executable,
        str(ROOT/'tests/rc47_crouch.py'), '--luau', args.luau,
        '--baseline-git-ref', CROUCH_BEHAVIOR_BASELINE], expected_code=1,
        required_output='VD_RC47_CROUCH=FAIL')
    run('bootstrap-promotes-known-old-queued-release-only-when-idle', [sys.executable,
        str(ROOT/'tests/rc48_bootstrap.py'), '--luau', args.luau],
        required_output='VD_RC48_BOOTSTRAP=PASS')
    run('whitespace', ['git', 'diff', '--check', BASELINE])
    report = {'version': VERSION, 'status': 'passed', 'compilerCommit': LUAU_COMMIT,
              'compiledFiles': len(sources), 'hubSha256': sha(sources[-2] if manifest else sources[-1]),
              'checks': results, 'liveServerValidation': False,
              'limitations': ['Deterministic engine fixtures, not live Roblox rendering.',
                              '1.5s native Charge input and 4s local charged phase are client timing changes; server-side stun and duration acceptance remain unverified.',
                              'Native 3s reference and local readiness/burst HUD are visibly distinguished.',
                              'Early-stun receipts are only correlated evidence, not a verified server-side threshold.',
                              'Native captured-timer preparation, current readbacks and stop-origin observations need current-client and live-gameplay confirmation.',
                              'rc48 visual events describe Highlight object state, not guaranteed pixel visibility.',
                              'Camera RMB and lobby toggle parity are fixture-verified, not live-match proof.',
                              'Normal rush +7% request does not prove server or physical speed acceptance.',
                              'Wall-stop safety cleanup does not shorten genuine native self-stun.',
                              'High-ping killer latency is unobservable; only local RTT and attack cue are used.',
                              'Left Alt pursuit uses measured physical speed when available, with native speed fallback; no Q activation remains, and live server movement validation is unproven.',
                              'Left Alt key-up smooths manual WASD handoff; focus loss cancels it, and the actual wall self-stun remains unchanged.',
                              'The original native stun-ready UIGradient duration remains 3.0s irrespective of the separately adjustable manual boost input.',
                              'Per-attempt bounded native visual samples correlate the cue, gate, Charge, wall/carry and server stun without inventing success or private server timestamps.',
                              'First-time indicator functions discovered after tween launch cannot be retroactively rescheduled; this condition is explicitly diagnosed.',
                              'A native local Charge input at 1.5s or 2s does not imply a real earlier-than-3s killer stun; original native stun cue stays at 3s.',
                              'rc40 match: 9 accepted rushes, 2 genuine killerstuns at native rush ages 6.08s and 13.19s, no under-3s accepted killerstun.',
                              'The rc40 native 1.5s-duration cue launched milliseconds before RushResult; later pre-ack event ownership is now corrected.',
                              'An early killer-geometry overlap with server wall stop is not evidence of a server stun or accepted hit.',
                              'Actual server timer source remains unavailable; neither client clock spoofing nor local STUN_READY_TIME proves an accelerated server threshold.',
                              'Carry-drop without killerstun below three seconds remains unobserved and must be verified independently.',
                              'Shield save guidance uses observed native rush age, separating early manual boost input from the original three-second stun cue.',
                              'The native stock stun-ready cue and FOV/animation-ready callbacks remain at 3 seconds, independent of earlier manual boost eligibility.',
                              'Shield startup shortens the native factory/renderer speed ramp to a default 2s and optionally adjusts only owned startup/transition AnimationTrack speed to 1.12.',
                              'A 2s native ramp and 1.12x startup animation are local changes; exact live physical movement gain and server recognition require a real match.',
                              'Boost-at-ramp is a manual native Charge input, not a guaranteed server-accepted pre-3s charged phase or stun.',
                              'The previous rc40 match confirmed ~14.1 studs/s physical speed at ~1.9s from a 3s ramp, but not the 7% extra native velocity request.',
                              'Normal movement 2% haste does not apply to active Riot Shield rushes.',
                              'The stock server killer stun requirement remains 3 seconds; no artificial server clock, generated remote or false green stun cue is used.',
                              'Bounded per-attempt diagnostics capture real startup/animation playback, physical and commanded speeds, sampled displacement, network ping, original 3s stun cue, manual boost phase and incoming stop receipts.',
                              'Left Alt acquisition and release are logged, and Q no longer initiates shield pursuit; connected apps and private session export still require normal user approval.',
                              'PreSimulation reconciliation preserves the current native heading and exact accepted constraint; physical and server speed gain remain unverified.',
                              'Magic flashlight widens acquisition around the local player without changing server blind-angle, range, fuel or occlusion decisions.',
                              'Beam submissions and observed blind-state changes never establish personal attribution or a confirmed save.',
                              'Shield-width sweeps are bounded local path estimates, not full native collision proof.',
                              'Arrival and observed pickup-animation remaining times are estimates, not guaranteed save windows.',
                              'Fast-vault diagonal eligibility still uses the native fastest tier and preserves Shift-up and native slowdown/blocked behavior; server acceptance needs a live match.',
                              'Manual shield input is remapped only inside a fresh accepted native rush; ordinary movement and blocked input remain native.',
                              'Pickup warnings use the matching real non-looping killer animation, not a guessed server pickup clock or carrying flag.',
                              'Awake zombie state is inferred from explicit signals or sustained locomotion; dormant, dead, in-place bobbing, single relocations and real players remain excluded.',
                              'The reviewed rc44 match registered 10 zombie candidates with zero rendered and no wake events; raw activation flags were not present in that recorder.',
                              'The reviewed rc44 match observed physical normal shield speed around 18.18 against an 18.19 request; this is client movement evidence, not an authoritative server-speed proof for rc48.',
                              'Fixture timings are not an in-game performance comparison.']}
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(report, indent=2)+'\n')
    print('VD_RC48_RELEASE_GATE=PASS')


if __name__ == '__main__':
    main()
