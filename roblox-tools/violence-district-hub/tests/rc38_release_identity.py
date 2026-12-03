"""Test the actual rc38 release verifier without compiling or running the hub."""
from copy import deepcopy
import hashlib
from pathlib import Path
import subprocess
import tempfile

from validate_rc38 import VERSION, validate_release_identity


def main():
    passed = 0

    def git(repo, *args):
        return subprocess.check_output(['git', *args], cwd=repo,
                                       stderr=subprocess.PIPE, timeout=30)

    def commit(repo, message):
        git(repo, 'add', 'roblox-tools')
        git(repo, '-c', 'user.name=VD release fixture',
            '-c', 'user.email=vd-fixture@example.invalid', 'commit', '-q', '-m', message)
        return git(repo, 'rev-parse', 'HEAD').decode().strip()

    with tempfile.TemporaryDirectory(prefix='vd-rc38-release-identity-') as directory:
        base = Path(directory)
        repo = base/'origin'
        repo.mkdir()
        git(repo, 'init', '-q')
        artifacts = repo/'roblox-tools'
        artifacts.mkdir()
        names = {
            'hub': f'violence-district-hub-v{VERSION}.lua',
            'bootstrap': f'violence-district-autoexec-v{VERSION}.lua',
        }
        payloads = {
            'hub': b'-- rc38 verifier fixture: immutable hub\nreturn {}\n',
            'bootstrap': b'-- rc38 verifier fixture: pinned bootstrap\nreturn {}\n',
        }
        (artifacts/names['hub']).write_bytes(payloads['hub'])
        source_pin = commit(repo, 'Source hub only')
        (artifacts/names['bootstrap']).write_bytes(payloads['bootstrap'])
        commit(repo, 'Add subsequent release bootstrap')
        manifest = {
            'version': VERSION, 'universe': 6739698191, 'hubCommit': source_pin,
            'files': {key: {'name': name, 'bytes': len(payloads[key]),
                            'sha256': hashlib.sha256(payloads[key]).hexdigest()}
                      for key, name in names.items()},
        }

        def verify(name, mutate=None, expected_error=None, at_repo=repo, fetch=False):
            nonlocal passed
            candidate = deepcopy(manifest)
            if mutate:
                mutate(candidate)
            try:
                validate_release_identity(candidate, artifact_dir=at_repo/'roblox-tools',
                                          repo=at_repo, fetch_pinned_hub=fetch)
            except ValueError as error:
                if expected_error is None or expected_error not in str(error):
                    raise AssertionError(name+': unexpected rejection: '+str(error)) from error
            else:
                if expected_error is not None:
                    raise AssertionError(name+': invalid release identity was accepted')
            passed += 1
            print('PASS '+name)

        # A source-only commit must remain valid: the final bootstrap belongs
        # to the subsequent release commit, not to the pinned payload commit.
        absent_bootstrap = subprocess.run(
            ['git', 'cat-file', '-e', source_pin+':roblox-tools/'+names['bootstrap']],
            cwd=repo, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=30)
        assert absent_bootstrap.returncode != 0
        verify('source commit plus subsequent release bootstrap is valid')

        (artifacts/names['hub']).write_bytes(b'-- another valid commit, different hub\n')
        wrong_pin = commit(repo, 'Different payload for wrong-pin regression')
        (artifacts/names['hub']).write_bytes(payloads['hub'])
        verify('existing 40-hex commit with different hub bytes is rejected',
               lambda m: m.update(hubCommit=wrong_pin), 'different hub bytes')
        verify('missing valid-looking SHA is rejected without fetching',
               lambda m: m.update(hubCommit='0'*40), 'commit is unavailable')
        verify('mutable reference is rejected before any fetch',
               lambda m: m.update(hubCommit='main'), 'immutable 40-hex SHA', fetch=True)
        verify('rc34 hub artifact name cannot masquerade as rc38',
               lambda m: m['files']['hub'].update(name='violence-district-hub-v2.0.0-rc.34.lua'),
               'hub artifact name must be exactly')
        verify('rc34 bootstrap artifact name cannot masquerade as rc38',
               lambda m: m['files']['bootstrap'].update(name='violence-district-autoexec-v2.0.0-rc.34.lua'),
               'bootstrap artifact name must be exactly')
        verify('wrong byte count is rejected even when the checksum is correct',
               lambda m: m['files']['hub'].update(bytes=m['files']['hub']['bytes']+1),
               'hub artifact byte count mismatch')
        verify('wrong checksum is rejected even when the byte count is correct',
               lambda m: m['files']['bootstrap'].update(sha256='0'*64),
               'bootstrap artifact checksum mismatch')

        # Exercise the real opt-in fetch against a local shallow clone. This
        # requires no internet or remote application writes.
        shallow = base/'shallow'
        git(base, 'clone', '-q', '--depth', '1', repo.as_uri(), str(shallow))
        for key, name in names.items():
            (shallow/'roblox-tools'/name).write_bytes(payloads[key])
        verify('shallow checkout refuses an unfetched payload commit',
               expected_error='commit is unavailable', at_repo=shallow)
        verify('opt-in fetch resolves and verifies the exact immutable payload',
               at_repo=shallow, fetch=True)
    print(f'VD_RC38_RELEASE_IDENTITY=PASS cases={passed}')


if __name__ == '__main__':
    main()
