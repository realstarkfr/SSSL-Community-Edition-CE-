"""Offline checks for the three beginner missions, using a trusted Lua executable."""
from pathlib import Path
import re, subprocess, sys
root = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2:
    raise SystemExit("Usage: python tests/mission_test.py /absolute/path/to/lua")
exe = Path(sys.argv[1])
if not exe.is_absolute() or not exe.is_file():
    raise SystemExit("Select an existing trusted absolute Lua executable path")
cases = {
    "01_hello_dataverse.sssl": ["HELLO, DATAVERSE!", "System status: ONLINE"],
    "02_power_core.sssl": [100, "POWER CORE ONLINE"],
    "03_cargo_commander.sssl": ["CARGO PLAN APPROVED", 4],
}
for name, expected in cases.items():
    source = (root / "examples/missions" / name).read_bytes()
    p = subprocess.run([str(exe), "tools/sssl_cli.lua", "run"], cwd=root,
                       input=source, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=10)
    output = p.stdout.decode("utf-8", errors="replace")
    assert p.returncode == 0, (name, output, p.stderr)
    messages = re.findall(r"^INFO line \d+: (.*)$", output, re.M)
    assert len(messages) == len(expected), (name, messages)
    for actual, want in zip(messages, expected):
        assert (float(actual) == want if isinstance(want, int) else actual == want), (name, actual, want)
    assert re.search(r"^DONE line \d+: handler complete$", output, re.M), (name, output)
    print("PASS mission:", name)
print("PASS: 3 offline tutorial missions")
