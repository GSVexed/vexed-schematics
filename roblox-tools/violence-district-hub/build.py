"""Build the self-contained Violence District Hub; no runtime downloads."""
from pathlib import Path
import argparse
import re

ROOT = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument('--bootstrap-ref', help='Publish a bootstrap pinned to this already verified hub commit')
args = parser.parse_args()
if args.bootstrap_ref and not re.fullmatch(r'[0-9a-f]{40}', args.bootstrap_ref):
    parser.error('--bootstrap-ref must be an immutable commit SHA')
names = ('config', 'scope', 'rules', 'bootstrap', 'recorder', 'cursor', 'camera', 'visuals', 'assist', 'pallet', 'evidence', 'parry', 'ui')
parts = ['-- Violence District Hub 2.0.0-rc.11\n-- Generated from violence-district-hub/src.\n']
for name in names:
    parts.append('local ' + name.title() + ' = (function()\n' + (ROOT/'src'/f'{name}.luau').read_text() + '\nend)()\n')
parts.append((ROOT/'src/runtime.luau').read_text())
text = '\n'.join(parts)
for name in ('violence-district-hub-v2.0.0-rc.11.lua', 'violence-district-hub.lua'):
    (ROOT.parent/name).write_text(text)
print(f'Built {len(text.encode()):,} bytes')

if args.bootstrap_ref:
    source = (ROOT/'src/bootstrap.luau').read_text().split('[==[', 1)[1].split(']==]', 1)[0].lstrip('\n')
    source = source.replace('vexed-schematics/main/', 'vexed-schematics/' + args.bootstrap_ref + '/')
    path = ROOT.parent/'violence-district-autoexec-v2.0.0-rc.11.lua'
    path.write_text(source)
    print('Built pinned autoexec: ' + path.name)
