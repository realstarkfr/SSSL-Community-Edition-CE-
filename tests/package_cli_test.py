"""Run local package CLI using an explicitly provided trusted Lua executable."""
from pathlib import Path
import subprocess, sys
root=Path(__file__).resolve().parents[1]
lua=sys.argv[1]
checks=0
def call(*args, data=b''):
    return subprocess.run([lua,str(root/'tools/sssl_pkg.lua'),*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,cwd=root,timeout=5)
def check(cond):
    global checks
    assert cond, f'package CLI assertion {checks+1}'
    checks+=1
src=(root/'examples/standard_library.sssl').read_bytes()
p=call('pack','math_demo','1.0.0',data=src);check(p.returncode==0);check(p.stdout.startswith(b'# SSSLP1 math_demo 1.0.0 '))
check(p.stdout==(root/'examples/math_demo.sspkg').read_bytes())
r=call('inspect',data=p.stdout);check(r.returncode==0);check(b'math_demo' in r.stdout)
r=call('unpack',data=p.stdout);check(r.returncode==0);check(r.stdout==src)
check(call('inspect',data=p.stdout.replace(b'\n',b'\r\n')).returncode==0)
check(call('inspect',data=p.stdout+b'x').returncode!=0)
check(call('pack','../evil','1.0.0',data=src).returncode!=0)
check(call('pack','bad','01.0.0',data=src).returncode!=0)
check(call('pack','bad','1.0.0','bad@1.0.0',data=src).returncode!=0)
check(call('pack','bad','1.0.0',data=b'PROGRAM').returncode!=0)
check(call('unknown',data=src).returncode!=0)
print(f'PASS PACKAGE CLI: {checks} checks (Lua subprocess, canonical examples, CRLF transport, invalid inputs)')
