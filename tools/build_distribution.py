"""Build a reviewed allowlisted SSSL distribution; never publish or install it."""
from pathlib import Path, PurePosixPath
import argparse, hashlib, json, subprocess, sys, zipfile
root = Path(__file__).resolve().parents[1]
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
meta = json.loads((root / 'release.json').read_text(encoding='utf-8'))
name = meta['archive_name']
assert name.startswith('SSSL_') and all(c.isalnum() or c in '._-' for c in name)
assert meta['channel'] in ('stable', 'personal-dev')
assert meta['core_version'] == '1.0.0'
assert set(meta['core_sha256']) == {p.relative_to(root).as_posix() for p in (root/'src').glob('*.lua')}
for rel, expected in meta['core_sha256'].items():
    assert sha(root/rel) == expected, f'Core changed: {rel}; review and update manifest intentionally.'
assert (root/'src/sssl.lua').read_bytes() == (root/'vscode/src/sssl.lua').read_bytes()
assert (root/'tools/sssl_cli.lua').read_bytes() == (root/'vscode/tools/sssl_cli.lua').read_bytes()
pkg = json.loads((root/'vscode/package.json').read_text(encoding='utf-8'))
assert pkg['version'] == meta['extension_version']
assert pkg['name'] == 'sssl-language-support' and pkg['publisher'] == 'kingsofnine-studios'
assert "t.identity='" + meta['preview_identity'] + "'" in (root/'conf.lua').read_text(encoding='utf-8')
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
args.output.mkdir(parents=True, exist_ok=True)
subprocess.run([sys.executable, str(root/'tools/package_vsix.py')], check=True, cwd=root)
vsix = root/f'SSSL_Language_Support-{pkg["version"]}.vsix'
with zipfile.ZipFile(vsix) as z:
    assert z.testzip() is None
    assert json.loads(z.read('extension/package.json')) == pkg
    assert z.read('extension/src/sssl.lua') == (root/'src/sssl.lua').read_bytes()
    assert z.read('extension/LICENSE.txt') == (root/'LICENSE').read_bytes()
files = (root/'release-files.txt').read_text(encoding='utf-8').splitlines()
assert len(files) == len(set(files)) and 'release-files.txt' in files
for rel in files:
    p = PurePosixPath(rel)
    assert p.as_posix() == rel and not p.is_absolute() and '..' not in p.parts and '.git' not in p.parts
    assert not any(part.lower() in ('private', 'node_modules', '.env', 'dist', 'local') for part in p.parts)
    f = root/rel
    assert f.is_file() and not f.is_symlink() and f.resolve().is_relative_to(root)
    assert all(not parent.is_symlink() for parent in f.parents if parent != root and parent.is_relative_to(root))
output = args.output/(name+'.zip')
with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED,compresslevel=9) as z:
    for rel in sorted(files+[vsix.name]):
        info = zipfile.ZipInfo(name+'/'+rel, (2026,11,29,0,0,0)); info.compress_type = zipfile.ZIP_DEFLATED
        info.external_attr = 0o100644 << 16
        z.writestr(info,(root/rel).read_bytes())
with zipfile.ZipFile(output) as z:
    assert z.testzip() is None and len(z.namelist()) == len(files)+1
    for rel in files+[vsix.name]: assert z.read(name+'/'+rel) == (root/rel).read_bytes()
(args.output/(output.name+'.sha256')).write_text(sha(output)+'  '+output.name+'\n',encoding='ascii')
print(f'PASS {meta["channel"]}: {output.name}, {len(files)+1} files, {output.stat().st_size:,} bytes; local ZIP/VSIX checks only')
