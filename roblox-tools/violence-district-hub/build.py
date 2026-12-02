"""Build the self-contained Violence District Hub; no runtime downloads."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent
names = ('config', 'scope', 'rules', 'bootstrap', 'recorder', 'cursor', 'camera', 'visuals', 'assist', 'pallet', 'ui')
parts = ['-- Violence District Hub 2.0.0-rc.2\n-- Generated from violence-district-hub/src.\n']
for name in names:
    parts.append('local ' + name.title() + ' = (function()\n' + (ROOT/'src'/f'{name}.luau').read_text() + '\nend)()\n')
parts.append((ROOT/'src/runtime.luau').read_text())
text = '\n'.join(parts)
for name in ('violence-district-hub-v2.0.0-rc.2.lua', 'violence-district-hub.lua'):
    (ROOT.parent/name).write_text(text)
print(f'Built {len(text.encode()):,} bytes')
