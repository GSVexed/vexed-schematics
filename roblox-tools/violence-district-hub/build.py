"""Deterministically build the complete rc47 hub and immutable verified bootstrap."""
from pathlib import Path
import argparse
import hashlib
import re

ROOT = Path(__file__).resolve().parent
VERSION = '2.0.0-rc.47'
MODULES = (
    ('config', 'Config'), ('scope', 'Scope'), ('rules', 'Rules'),
    ('bootstrap', 'Bootstrap'), ('recorder', 'Recorder'), ('inputs', 'Inputs'),
    ('metrics', 'Metrics'), ('cursor', 'Cursor'), ('camera', 'Camera'),
    ('visuals', 'Visuals'), ('assist', 'Assist'), ('pallet', 'Pallet'),
    ('evidence', 'Evidence'), ('parry', 'Parry'), ('shieldsteer', 'ShieldSteer'),
    ('shieldhoming', 'ShieldHoming'), ('shieldmotion', 'ShieldMotion'), ('shieldguide', 'ShieldGuide'),
    ('shieldpickup', 'ShieldPickup'), ('autocrouch', 'AutoCrouch'), ('ui', 'Ui'),
)


def build():
    parts = [f'-- Violence District Hub {VERSION}\n-- Generated from violence-district-hub/src; helpers included.\n']
    for name, symbol in MODULES:
        body = (ROOT/'src'/f'{name}.luau').read_text()
        parts.append(f'local {symbol} = (function()\n{body}\nend)()\n')
    parts.append((ROOT/'src/runtime.luau').read_text())
    return '\n'.join(parts)


def bootstrap(ref, digest):
    source = (ROOT/'src/bootstrap.luau').read_text().split('[====[\n', 1)[1].split(']====]', 1)[0]
    return source.replace('@COMMIT@', ref).replace('@HASH@', digest)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true', help='Validate committed bundle without writing')
    parser.add_argument('--bootstrap-ref', help='Immutable commit containing the validated hub')
    args = parser.parse_args()
    if args.bootstrap_ref and not re.fullmatch(r'[0-9a-f]{40}', args.bootstrap_ref):
        parser.error('--bootstrap-ref must be an immutable commit SHA')
    text = build()
    output = ROOT.parent/f'violence-district-hub-v{VERSION}.lua'
    if args.check:
        if not output.exists() or output.read_bytes() != text.encode():
            raise SystemExit('FAIL: generated bundle differs from source')
    else:
        output.write_bytes(text.encode())
    digest = hashlib.sha256(text.encode()).hexdigest()
    print(f'VD_RC47_BUNDLE_SHA256={digest} bytes={len(text.encode())}')
    if args.bootstrap_ref:
        body = bootstrap(args.bootstrap_ref, digest)
        path = ROOT.parent/f'violence-district-autoexec-v{VERSION}.lua'
        if args.check:
            if path.read_bytes() != body.encode():
                raise SystemExit('FAIL: bootstrap differs from immutable release identity')
        else:
            path.write_bytes(body.encode())
        print(f'VD_RC47_BOOTSTRAP_SHA256={hashlib.sha256(body.encode()).hexdigest()}')


if __name__ == '__main__':
    main()
