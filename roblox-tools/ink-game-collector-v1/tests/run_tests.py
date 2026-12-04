"""Exercise the actual bundled collector with an event-driven Roblox mock, then verify saved bytes."""
import argparse
import base64
import json
from pathlib import Path
import subprocess
import tempfile
import zlib

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--luau', required=True)
args = parser.parse_args()
source = (root.parent/'ink-game-collector-v1.0.1.lua').read_text()
parts = []
for name, text in [('SOURCE', source), ('WRITER', (root/'src/writer.luau').read_text()), ('SERIALIZER', (root/'src/serializer.luau').read_text())]:
    assert ']====]' not in text
    parts.append(f'local {name} = [====[{text}]====]')
program = '\n'.join(parts) + '\n' + (root/'tests/harness.luau').read_text()
with tempfile.TemporaryDirectory(prefix='ink-capture-tests-') as directory:
    path = Path(directory)/'test.luau'
    path.write_text(program)
    proc = subprocess.run([args.luau, str(path)], capture_output=True, text=True, timeout=120)
    if proc.returncode:
        print(proc.stdout[:3000]); print(proc.stderr[:5000]); raise SystemExit(proc.returncode)
    marker, payload = proc.stdout.split('EXPORT\t', 1)
    print(marker.strip())
    exported = json.loads(payload)
for group in ['writer', 'runtime']:
    files = exported[group]
    manifest = json.loads(next(v for k,v in files.items() if k.endswith('_manifest.json')))
    assert manifest['complete'] is True
    content = []
    for part in manifest['parts']:
        data = files[part['name']].encode()
        assert len(data) == part['bytes']
        assert zlib.adler32(data) == part['adler32']
        content.append(data)
    joined = b''.join(content)
    assert len(joined) == manifest['total_bytes']
    rows = [json.loads(line) for line in joined.splitlines()]
    assert len(rows) == manifest['total_records']
    assert [r['seq'] for r in rows] == list(range(1, len(rows)+1))
    assert rows[0]['kind'] == 'header' and rows[-1]['kind'] == 'summary'
    if group == 'runtime':
        programs = {r['id']:r for r in rows if r['kind']=='program'}
        chunks = {}
        for r in rows:
            if r['kind']=='program_chunk':
                chunks.setdefault(r['program'], {})[r['index']] = base64.b64decode(r['data'], validate=True)
        recovered = []
        for pid,meta in programs.items():
            raw = b''.join(chunks[pid][i] for i in range(1, meta['chunks']+1))
            assert len(raw) == meta['byte_length'] and zlib.adler32(raw) == meta['adler32']
            recovered.append(raw)
        assert b'x'*50000+bytes([0,255]) in recovered
        assert bytes([14,1,2,3]) in recovered and bytes([14,2,0,4]) in recovered
        assert b'late' in recovered
        assert b'delayed' in recovered
        assert not any(r['kind']=='action_input' and r['input']=='Unknown' for r in rows)
        assert any(r['kind']=='qte_open' for r in rows) and any(r['kind']=='qte_close' for r in rows)
        assert any(r['kind']=='action_input' and r['input']=='F' and r['processed'] for r in rows)
        assert any(r['kind']=='gui_changed' and r['value']=='R' for r in rows)
        assert any(r['kind']=='value_changed' and r['value']==3 for r in rows)
        assert rows[-1]['in_game_decompile_calls'] == rows[-1]['game_remote_calls'] == 0
print('PASS: independent Python JSON, exact binary/Base64, per-part Adler-32, sequential records, manifests and summaries.')
