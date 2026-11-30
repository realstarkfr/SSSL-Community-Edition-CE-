<p align="center">
  <img src="branding/sssl_logo.png" width="180" alt="SSSL project logo">
</p>

<h1 align="center">SSSL — Welcome to the DATAVERSE</h1>

<p align="center"><strong>Streaming Server Scripting Language · Kingsofnine Studios</strong></p>
<p align="center">v1.0.3 · COMMUNITY · Public stable candidate · Rights and live QA review pending</p>

> Small language. Big imagination. Your mission starts with a single line of code.

A community-first playground for learning, scripting, and building the next chapter of the DATAVERSE. SSSL is an event-driven scripting language written in Lua, designed around bounded execution, a real compiler and VM, and a developer playground. Write little programs, inspect their bytecode, manage virtual resources, and discover what your scripts can do.

[Start here](START-HERE.txt) · [Mission Control](MISSIONS.md) · [Language guide](LANGUAGE.md) · [Developer Studio](STUDIO.md) · [Contribute](CONTRIBUTING.md)

## 🚀 Launch your first program

```sssl
PROGRAM FirstContact
WHEN MANUAL
    PRINT "HELLO, DATAVERSE!"
    PRINT TEXT.CONCAT("System status: ", TEXT.UPPER("online"))
END
```

Expected program messages:

```text
HELLO, DATAVERSE!
System status: ONLINE
```

1. Extract the entire distribution. Open `START-HERE.txt` for setup and the optional Windows file icon.
2. In desktop VS Code, install `SSSL_Language_Support-1.0.3.vsix` using **Install from VSIX**. Open `examples/missions/01_hello_dataverse.sssl`.
3. Configure a trusted standalone Lua executable with **SSSL: Configure Lua Executable**, then run **SSSL: Check Toolchain**.
4. Use **SSSL: Run MANUAL Handler (Offline)**. Look in **Output → SSSL**. You just sent your first transmission!

You can also use the terminal from this folder. With Lua on your PATH, use Command Prompt on Windows, or a POSIX shell:

```sh
lua tools/sssl_cli.lua run < examples/missions/01_hello_dataverse.sssl
```

The CLI reads source from standard input. In Windows PowerShell, open a Command Prompt terminal for `<` redirection, or use the VS Code command instead. The package does not bundle Lua. Lua 5.5 is the recommended standalone target; only Lua 5.4 was tested locally. See [runtime compatibility](RUNTIME-UNITY.md).

## 🎮 Choose your adventure

| Area | What you get to explore |
| --- | --- |
| [Mission Control](MISSIONS.md) | Three runnable beginner challenges with expected outputs |
| [Language rulebook](LANGUAGE.md) | Variables, conditions, functions, loops, events and built-ins |
| [Developer Studio](STUDIO.md) | A LÖVE preview with an editor, debugger and actual VM controls |
| [Virtual data center](HYPERVISOR.md) | Simulated hardware, scheduling, suspension and profiling |
| [Package station](PACKAGE_MANAGER.md) | Local source bundles and exact-version dependency checks |
| [Toolchain](TOOLCHAIN.md) | VS Code commands, diagnostics, snippets, CLI and icons |
| [Integration bridge](INTEGRATION.md) | Trusted DATAVERSE integration contract and native QA gates |

## 🛠️ Know before launch

The standalone playground is real SSSL, not a mock language. It has **no live game access**; the package is not an installable Steamodded mod. Virtual hardware is simulated, and native Balatro integration is still awaiting acceptance. The core is SSSL 1.0.0 with workspace schema 1. The proposed MIT source license and separate artwork rights require owner review before public release. See [release acceptance](RELEASE.md), [QA evidence](GITHUB-QA.md), [asset notice](ASSET-NOTICE.md) and [publishing guide](PUBLISHING.md).

## Under the hood

SSSL is a restricted, event-driven language implemented in Lua for Streaming Server Storage 2.0 - THE DATAVERSE. HYPERVISOR extends the compiler, workspace and Developer Studio with simulated hardware profiles, reservation admission, weighted scheduling, process suspension, profiling and a functional Resource Manager. 0.6.0 adds 24 pure namespaced standard-library calls, a trusted offline CLI, optional VS Code tooling and supplied SSSL branding. 0.7.0 adds local versioned source bundles, dependency validation, managed workspace entries, a Package Manager preview and offline package CLI. GENESIS adds a trusted frame driver, source control-byte validation, release regression and a reproducible synthetic benchmark. The workspace schema remains unchanged.

**Release status: standalone language feature-complete; offline-tested DATAVERSE integration candidate.** See RELEASE.md for remaining acceptance gates.

**Integration component, not an installable Steamodded mod.** No native game hooks or menus are installed. RC8's source and transaction adapter are unchanged. The preview runs actual SSSL code and keeps a separate workspace; game reads and card transfers are denied. All native game operations require verified DATAVERSE integration. No additional game runtime dependencies.

**Distribution and toolchain:** Start with `START-HERE.txt`. The core language/VM still reports version 1.0.0; the ten runtime modules, native adapter, artwork, package and workspace formats are byte-for-byte unchanged.

Lua 5.5 is the recommended standalone development target. Lua 5.1-5.5 and LuaJIT are compatibility targets; only Lua 5.4 was available for offline testing in this release. See `RUNTIME-UNITY.md` for the test matrix and how to verify your actual executable. The Windows setup from 1.0.1 is preserved.

## Package
- `src/sssl.lua`, `src/supervisor.lua`: compiler, VM, shared-budget scheduler, hardware reservations, process controls, profiling, breakpoint and step support.
- `src/frame_driver.lua`: run-scoped single-receipt frame gate, deferred debug step, run-exit cleanup.
- `src/rc8_adapter.lua`: unchanged native transaction-service bridge.
- `src/workspace_codec.lua`, `src/love_workspace_store.lua`, `src/workspace.lua`: schema-1 program library and dual-slot source persistence.
- `src/package_manager.lua`: bounded source envelope, manifest validation and exact-version dependency graph.
- `PACKAGE_MANAGER.md`: package CLI, management API, import UI and integration safeguards.
- `src/editor.lua`, `src/studio.lua`: editor and trusted Studio controller.
- `main.lua`, `conf.lua`: standalone LÖVE preview only. Run with LÖVE 11.5; never load these files in Balatro.
- `HYPERVISOR.md`: resource profiles, scheduler, API, metrics and QA.
- `STUDIO.md`: controls, API, scheduling contract and QA limits.
- `WORKSPACE.md`, `LANGUAGE.md`, `INTEGRATION.md`, `HANDOFF.md`, `CHANGELOG.md`: technical documentation.
- `examples/`, `tests/`: runnable scripts, test suite and captured reports.

## VS Code and branding
Install the included VSIX in desktop VS Code. Static editing tools need no Lua executable; compile/run/listing and compiler diagnostics require a configured trusted standalone Lua executable. See TOOLCHAIN.md and vscode/README.md. For Windows Explorer icons, double-click `Setup-SSSL-Windows.cmd` after extracting the entire archive. The optional registration helper and original ICO are in windows/. `Check-SSSL-Windows.cmd` reports the association; `Remove-SSSL-Windows.cmd` removes SSSL-owned registration. The four original images are in branding/. The optional JavaScript extension does not enter Balatro.

## Run standalone preview
Extract the ZIP and open its folder in LÖVE 11.5 (`love /path/to/extracted/folder`). Compile the default program, activate (no game permissions), optionally set a breakpoint on PRINT by clicking the gutter, then Run. Step or Resume after a breakpoint. The program prints 42. Click Resources to switch to the Resource Manager, change simulated hardware, set priority/slice, suspend/wake or cancel a registered program, and inspect execution counters. This preview is for development; the actual Balatro integration only needs the Lua modules.

## Development tests
```
python tests/run_lua_smoke.py
python tests/run_rc8_integration.py /path/to/StreamingServerStorage
node tests/toolchain.test.js /absolute/path/to/lua
python tests/package_cli_test.py /absolute/path/to/lua
lua tests/benchmark.lua
```
Use an extracted, complete RC8 source archive for the second command. Or run `lua tests/smoke.lua` from this directory. Reports use Lua 5.4, mocked game objects, temporary-file workspace tests and mocked LÖVE preview callbacks. Real LuaJIT, LÖVE rendering and live native behavior are not verified.

See HYPERVISOR.md and STUDIO.md for the complete workflow and integration requirements. Stop before editing an active program. Save and compile the exact revision before activation; all grants and breakpoints are session-only. No automatic gameplay dispatch or job replay. One scheduler operation per frame, even while debugging. A native uncertainty lock remains terminal until reviewed reconciliation.

## 0.7.0 package integration
See [PACKAGE_MANAGER.md](PACKAGE_MANAGER.md). Pass `Package = load('src/sssl/package_manager.lua')(S,C)` as the sixth Workspace argument. This module is required for managed entries. Local packages are one program each; dependencies are exact-version co-installation checks, not language imports. Package actions are trusted UI operations only. Preserve the existing dual-slot schema, explicit per-revision activation, one shared supervisor, and manual-only native dispatch. No auto-grants, automatic dependency execution or native changes on install. Do not downgrade a workspace containing managed entries to pre-0.7.0.

---

**Keep experimenting. Keep testing. Keep the DATAVERSE weird (and stable).**
