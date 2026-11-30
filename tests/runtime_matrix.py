"""Optional developer QA; run every installed, trusted standalone Lua explicitly.
Usage: python tests/runtime_matrix.py /path/to/lua5.5 /path/to/lua5.4 /path/to/luajit
No interpreter is downloaded, discovered, or installed automatically.
"""
from pathlib import Path
import argparse
import os
import re
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('executables', nargs='+', help='absolute paths to trusted Lua executables')
args = parser.parse_args()
env = {k:v for k,v in os.environ.items() if not re.match(r'^LUA_(INIT|PATH|CPATH)(_|$)', k, re.I)}
node = shutil.which('node')
if not node:
    parser.error('Node.js is required for the optional VS Code regression tests.')

def execute(command):
    result = subprocess.run(command, cwd=root, env=env, input=b'', stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    output = result.stdout.decode('utf-8', errors='replace')
    print(output, end='' if output.endswith('\n') else '\n', flush=True)
    if result.returncode:
        raise RuntimeError(f'process returned {result.returncode}')
    return output

failed = False
for executable in args.executables:
    exe = Path(executable)
    print(f'\n=== {exe} ===', flush=True)
    try:
        if not exe.is_absolute() or not exe.is_file():
            raise ValueError('supply an absolute path to an existing executable')
        probe = execute([str(exe), 'tools/sssl_cli.lua', 'check'])
        if not (re.search(r'^RUNTIME .+ \| Lua 5\.[1-5]$', probe, re.M) and re.search(r'^INFO line 3: 42(?:\.0+)?$', probe, re.M) and re.search(r'^DONE line \d+: handler complete$', probe, re.M)):
            raise RuntimeError('unexpected runtime probe result')
        smoke = execute([str(exe), 'tests/smoke.lua'])
        if 'GENESIS RELEASE TOTAL: 4883 assertions' not in smoke:
            raise RuntimeError('missing complete regression result')
        execute([sys.executable, 'tests/package_cli_test.py', str(exe)])
        execute([node, 'tests/toolchain.test.js', str(exe)])
        execute([sys.executable, 'tests/mission_test.py', str(exe)])
        print('PASS: supplied runtime, offline regressions only', flush=True)
    except (ValueError, RuntimeError, OSError, subprocess.TimeoutExpired) as exc:
        failed = True
        print(f'FAIL: {exc}', flush=True)
sys.exit(1 if failed else 0)
