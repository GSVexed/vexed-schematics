from pathlib import Path
import argparse
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--luau', required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]

def literal(source):
    assert ']==========]' not in source
    return '[==========[' + source + ']==========]'

modules = [('Core', 'core'), ('Scope', 'scope'), ('Steering', 'steering'), ('Drivetrain', 'drivetrain'), ('Camera', 'camera'),
           ('Vehicle', 'vehicle'), ('Nameplates', 'nameplates'), ('Visuals', 'visuals'), ('UI', 'ui')]
module_source = '\n'.join('local ' + name + '=(function()\n' + (root / 'src' / (file + '.luau')).read_text() + '\nend)()' for name, file in modules)
module_source += '\nreturn {' + ','.join(name + '=' + name for name, _ in modules) + '}\n'
prefix = 'local fixture=assert(loadstring(' + literal((root / 'tests' / 'mock.luau').read_text()) + '))()\n'
prefix += 'local MODULES=' + literal(module_source) + '\n'
prefix += 'local BUNDLE=' + literal((root.parent / 'bvs-hub-v1.0.0-rc6.lua').read_text()) + '\n'
prefix += 'local AUTOEXEC=' + literal((root.parent / 'bvs-autoexec-v1.0.0-rc6.lua').read_text()) + '\n'
prefix += 'local LEGACY_BUNDLE=' + literal((root.parent / 'bvs-hub-v1.0.0-rc1.lua').read_text()) + '\n'
prefix += 'local PREVIOUS_BUNDLE=' + literal((root.parent / 'bvs-hub-v1.0.0-rc5.lua').read_text()) + '\n'
tests = [x for x in sorted((root / 'tests').glob('*.luau')) if x.name != 'mock.luau']
with tempfile.TemporaryDirectory(prefix='bvs-tests-') as directory:
    for test in tests:
        path = Path(directory) / test.name
        path.write_text(prefix + test.read_text())
        subprocess.run([args.luau, str(path)], check=True, timeout=30)
print(f'{len(tests)} suites passed')

