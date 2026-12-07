"""Fail closed if shipped bytes, maintained source and immutable pin diverge."""
from pathlib import Path
import hashlib
import json
import subprocess

root=Path(__file__).resolve().parents[1]
tools=root.parent
manifest=json.loads((root/'release-manifest.json').read_text())
pin=(root/'src/COMPONENTS_COMMIT').read_text().strip()
assert manifest['version']=='6.3.2' and manifest['components_commit']==pin
for name,entry in manifest['files'].items():
    path=tools/name
    data=path.read_bytes()
    assert hashlib.sha256(data).hexdigest()==entry['sha256'], name
    assert len(data)==entry['bytes'], name
    if name.startswith('ink-game-v6-components/'):
        old=subprocess.check_output(['git','show',f'{pin}:roblox-tools/{name}'])
        assert old==data, f'Shipped component is not the pinned component: {name}'
assert len(manifest['files'])==16
print('INK_V632_REPRODUCIBLE_PIN=VERIFIED_14_COMPONENTS_AND_2_BOOTSTRAPS')
