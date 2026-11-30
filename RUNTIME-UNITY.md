# SSSL 1.0.2 - RUNTIME UNITY

> **One language, many Lua engines.** Lua 5.5 is the recommended target. Older versions and LuaJIT are compatibility targets; actual verification matters more than a version badge.
Kingsofnine Studios | Core language version 1.0.0

## Compatibility policy

| Host | Intended role | Evidence for this release |
|---|---|---|
| Lua 5.5.x | Recommended standalone development target | Source review only; interpreter unavailable |
| Lua 5.4.x | Backward-compatible standalone development | Offline regressions passed on available Lua 5.4 shared library |
| Lua 5.3.x | Legacy standalone development | Pending interpreter tests |
| Lua 5.2.x | Legacy standalone development | Pending interpreter tests |
| Lua 5.1.x | Legacy standalone development | Pending interpreter tests |
| LuaJIT 2.1 | Balatro/LÖVE integration target; optional standalone CLI | Pending interpreter and actual game tests |

These are project compatibility targets, not claims that older Lua branches still receive upstream security or bug fixes. Official Lua version history: https://www.lua.org/versions.html . Lua 5.5 does not require changing Balatro's embedded LuaJIT. Never substitute a different Lua binary or DLL into the game. Keep the game runtime and standalone developer runtime separate. Standard 64-bit Lua builds with double-precision numbers are intended; custom numeric configurations are not certified. No Lua executables, DLLs or compiled Lua chunks are bundled. All runtime modules and artwork are unchanged from GENESIS 1.0.0; the existing source-based package and workspace formats are retained. Lua bytecode is not interchangeable between upstream versions; SSSL's own textual listing is not a Lua binary chunk.

## Using your installed Lua 5.5
Install the local 1.0.2 VSIX. In desktop VS Code, open the command palette and run `SSSL: Configure Lua Executable`. Pick the trusted executable you actually installed (its name might be lua.exe or lua55.exe). Confirm execution. A fixed offline SSSL program runs before the application-level setting is saved. `SSSL: Check Toolchain` repeats the probe and prints its observed Lua family and LuaJIT version if available. Standard Lua's `_VERSION` reports the major/minor family, not the patch release; use your interpreter's `-v` command to check its exact release. A successful short probe does not certify all functionality on that interpreter.

From the extracted package root, PowerShell example (replace the path with your actual executable):

```powershell
& 'C:\Lua\lua55.exe' -v
& 'C:\Lua\lua55.exe' .\tools\sssl_cli.lua check
```

## Run full offline regression matrix
Optional development QA only: Python 3 and Node.js are needed for the existing test harnesses, not for SSSL runtime or ordinary VS Code use. Supply absolute paths to any installed trusted standalone interpreters. No automatic executable search, download or installation.

```powershell
python .\tests\runtime_matrix.py 'C:\Lua55\lua.exe' 'C:\Lua54\lua.exe' 'C:\LuaJIT\luajit.exe'
```

The runner invokes the actual interpreter for the fixed check and full Lua smoke suite, then package CLI and VS Code mock API regressions. It exits nonzero if any supplied runtime fails. It reports each observed runtime rather than inferring versions from file names. It cannot certify interpreters not supplied to it. Save the result from your PC for release acceptance.

## Current evidence and limitations
- Available Linux Lua 5.4 shared library through a test-only standalone C CLI shim: fixed diagnostic passed, 4,883 core regression assertions, 14 package CLI checks and 62 VS Code toolchain checks passed. The 5.4 syntax check also passed. See `tests/runtime_matrix_output.txt`.
- Rebuilt VSIX 1.0.2, structurally verified with identical compiler source. Actual Windows VS Code GUI/registry, Lua 5.5 and older Lua/LuaJIT interpreter tests remain pending. The Linux environment could not obtain other runtime binaries or source.
- The previous RC8 integration mock report is preserved but was not rerun because the separate RC8 archive is unavailable. Actual game transfer, LÖVE rendering, lifecycle and mod stack testing remain acceptance gates. No native game hook or additional gameplay dependency was introduced.
