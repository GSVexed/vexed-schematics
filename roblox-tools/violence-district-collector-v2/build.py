"""Bundle the reviewed modules into one executor script; no network or dependencies."""
from pathlib import Path
root = Path(__file__).resolve().parent
modules = []
for name in ('lifecycle', 'serializer', 'writer'):
    modules.append('local ' + name.title() + ' = (function()\n' + (root/'src'/f'{name}.luau').read_text() + '\nend)()\n')
output = root.parent/'violence-district-match-collector-v2.lua'
output.write_text('-- Violence District background match collector v2.0.1\n'
                  '-- Generated from violence-district-collector-v2/src; manual execution only.\n'
                  + '\n'.join(modules) + (root/'src/runtime.luau').read_text())
print(output)

(root.parent/"violence-district-match-collector-v2.0.1.lua").write_text(output.read_text())
