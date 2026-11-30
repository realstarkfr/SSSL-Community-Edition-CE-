"""Run SSSL against an unmodified RC8 source tree in a temporary copy."""
from pathlib import Path
import sys, shutil, tempfile, subprocess
root = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2:
    raise SystemExit('Usage: python tests/run_rc8_integration.py /path/to/StreamingServerStorage')
rc8 = Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as tmp:
    dst = Path(tmp)/'rc8'
    shutil.copytree(rc8, dst, ignore=shutil.ignore_patterns('assets', '__pycache__'))
    dest = dst/'sssl_test';dest.mkdir()
    for p in (root/'src').glob('*.lua'): shutil.copy2(p,dest/p.name)
    smoke=dst/'tests/smoke.lua'
    original=smoke.read_text()
    marker="print('TRANSFER ASSURANCE: '..(checks-start8)..' targeted assertions passed')"
    if original.count(marker)!=1: raise SystemExit('Expected exact RC8 test fixture not found')
    smoke.write_text(original.replace(marker,(root/'tests/rc8_cases.inc').read_text()+'\n'+marker))
    subprocess.run([sys.executable, str(dst/'tests/run_lua_smoke.py')],cwd=dst,check=True)
