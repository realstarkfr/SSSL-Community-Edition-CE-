# Release QA - SSSL_1.0.3_COMMUNITY

> **Proof beats patch-note magic.** Here is the evidence, including the tests we could not run. Historical outputs are not new live-host results.

Fresh local test run for this distribution: Lua 5.4 via the provided C test shim linked to the installed real Lua 5.4 shared library; Node 22, Python 3. No interpreter binary is included. The regression suite covers the compiler, scheduler, package manager, mocked LÖVE callbacks, CLI, and mocked VS Code APIs. Core Lua modules and all original PNG/ICO assets are byte-identical to 1.0.2. The separate RC8 source archive was not available: its older captured test report is historical and not a fresh integration run.

Pending: GitHub-hosted CI execution, Lua 5.5/5.1-5.3 and LuaJIT actual tests, real VS Code installation and Windows registry behavior, LÖVE rendering, RC8/Balatro live acceptance. Local Lua 5.5.1 source download could not resolve the upstream host. CI is configured for the official Lua 5.5.1 SHA-256 from https://www.lua.org/ftp/; other CI runtimes are distro packages. Windows job parses PowerShell only and does not touch the registry.

Proposed MIT source license and separate branding/artwork notice require owner clearance before public publication. No repository, tag, public release, branch or marketplace publication was created.

## Local run

```text

=== Lua 5.4 shared-library CLI shim (local) ===
RUNTIME Lua 5.4 | Lua 5.4
OK TOOLCHAINCHECK | 36 instructions | SSSL 1.0.0
INFO line 3: 42.0
DONE line 12: handler complete
PASS SSSL: 1104 assertions (Lua runtime, synthetic host)
PASS SUBROUTINE: 416 additional assertions (functions, compiler linking, diagnostics)
PASS SUPERVISOR: 135 additional assertions (fairness, shared limits, uncertainty)
SUBTOTAL BEFORE EXAMPLE CHECKS: 1655 assertions
PASS EXAMPLES AND BOUNDARY: 7 additional assertions
FINAL TOTAL: 1662 assertions
PASS WORKSPACE: 395 assertions (codec, real temp-file shim, lifecycle, failures)
WORKSPACE RELEASE TOTAL: 2057 assertions
PASS STUDIO CORE: 264 assertions (editing, highlighting, breakpoints, stepping, source approvals)
PASS RESOURCE MANAGER PREVIEW: 16 assertions (LÖVE callbacks mocked)
PASS STUDIO PREVIEW: 32 assertions (LÖVE callbacks mocked, no rendering verification)
DEVELOPER STUDIO RELEASE TOTAL: 2353 assertions
PASS HYPERVISOR: 364 assertions (admission, weighted fairness, process controls, profiling, lock and reload)
HYPERVISOR RELEASE TOTAL: 2717 assertions
PASS STANDARD LIBRARY: 239 assertions
DEVELOPER TOOLCHAIN RELEASE TOTAL: 2956 assertions
PASS PACKAGE MANAGER: 308 assertions (codec, version graph, atomic persistence, permissions, preview callbacks)
PACKAGE MANAGER RELEASE TOTAL: 3264 assertions
PASS GENESIS: 1619 additional assertions (frame gate, control bytes, malformed source and packages)
GENESIS RELEASE TOTAL: 4883 assertions
PASS PACKAGE CLI: 14 checks (Lua subprocess, canonical examples, CRLF transport, invalid inputs)
PASS TOOLCHAIN: 62 checks (real Lua CLI subprocess, mocked VS Code extension APIs)
PASS: supplied runtime, offline regressions only
```

## Mission Control documentation refresh

Fresh local rerun using the real Lua 5.4 shared-library CLI shim: 4,883 core assertions, 14 package CLI checks, 62 VS Code toolchain checks (mocked host), and all three new offline tutorial missions passed. The new mission checks are included in `tests/runtime_matrix.py` and therefore in the configured GitHub workflow. Existing core and artwork remain unchanged. No new Windows, VS Code GUI, Balatro, RC8, or other interpreter acceptance is claimed.
