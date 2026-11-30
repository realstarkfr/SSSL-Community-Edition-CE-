# DATAVERSE handoff - SSSL 1.0.0 GENESIS

> **Passing the controls to the next developer.** Everything the next maintainer needs to continue without guessing. Keep the integration gates, version boundaries and save invariants intact.

Project: Streaming Server Storage 2.0 - THE DATAVERSE, Kingsofnine Studios.
Base mod: StreamingServerStorage_v1.1.0_RC8_TRANSFER_ASSURANCE.zip.
Language component: SSSL_1.0.2_RUNTIME_UNITY.zip (supersedes earlier distribution versions; do not load multiple copies). Core Lua runtime is unchanged from GENESIS 1.0.0.

Attach both archives. Read README.md, PACKAGE_MANAGER.md, TOOLCHAIN.md, HYPERVISOR.md, STUDIO.md, LANGUAGE.md, WORKSPACE.md, INTEGRATION.md and CHANGELOG.md. The SSSL compiler/interpreter and editor are working Lua components, and the root main.lua/conf.lua form a standalone LÖVE developer preview. The preview denies native gameplay access. It is not a Steamodded mod or a verified native Balatro menu. Preserve RC8's six banks, 60,038,100 nominal capacity, native snapshots, transaction journal, save schema, UI and art. No additional runtime dependencies, fake controls or arbitrary Lua execution from player source.

## DATAVERSE integration gate
Phase 0 FOUNDATION LOCK (live RC8 transfers), A KERNEL, B HARDWARE, C HYPERVISOR, D AUTOMATA (integrate SSSL), E CYBERWAR, F DATAVERSE OS, G SINGULARITY, H OPTIMIZATION, RC1. Keep SSSL opt-in/manual-only until RC8 transfer/lifecycle QA. Use one workspace, one supervisor and one RC8 adapter bound to an active run. The supervisor now implements simulated hardware reservations, weighted scheduling, suspend/wake and real counters. It is cooperative, not physical virtualization. Never tick child VMs independently, execute from scoring/retrigger code, restore jobs, or auto-retry uncertain transfers. Close on run exit and require human-reviewed reconciliation for uncertainty locks.

## New STUDIO layer
Copy all ten src/*.lua modules (not the root main.lua or conf.lua) to the approved component directory. Setup `Workspace(S, Codec, Supervisor, Host(transfer, active_game, get_context), Store(Codec, love.filesystem), Package(S, Codec))`, then `Studio(workspace, Editor, Codec)`. One writer to the two fixed workspace save files. Source IDs, labels and revisions only; 32 saved scripts, up to eight active subject to selected virtual hardware profile and RAM credits. Source import/export is plain text. Invalid drafts may be saved, but compile exact saved revision and display source + permission manifest before explicit activation. Grants/breakpoints/jobs/hardware profiles/process settings/profiling are session-only. Studio provides editing, syntax highlighting, undo/redo, validation, run controls, inspection, line breakpoints and opcode stepping. The native menu should wire actual Studio APIs. Opening an overlay must stop native execution. Run/Resume/Step button callbacks request work; close overlay and execute only in the normal settled-frame driver. At most one tick OR debug step per frame. Do not bypass native gates. Breakpoints globally pause the supervisor; a step may commit one card move and cannot undo it. Any uncertainty locks the workspace; do not reopen just to bypass locks. Workspace schema 1 is unchanged. Preserve both save slots for reviewed recovery.

## New HYPERVISOR layer
Use the existing Workspace instance and expose the resource APIs described in HYPERVISOR.md. Profile options are micro (2 slots/64 vRAM/8 ops), edge (4/192/16), core (6/320/32), datacenter (8/512/64). Default preserves 0.4.0 limits. The RAM reservation formula is fictional; it is not a heap measurement. Native hardware purchases and resource costs belong to DATAVERSE phases B/C, not this package. Never create an additional supervisor per VM, never increase global transfer/read ceilings, and do not bypass locks using profile changes. Resource Manager preview is functional via workspace API; native UI must call the same APIs.

## STANDARD LIBRARY & DEVELOPER TOOLCHAIN
24 pure namespaced built-ins and a compiler listing/metadata API. The optional VS Code extension and CLI use the same compiler, but never bind the native host. Copy only the ten `src/*.lua` modules into DATAVERSE; leave vscode/, tools/, windows/, test binaries, root main.lua and conf.lua out of the gameplay runtime. The branding originals may be used for native UI by the next project. Preserve the single run-scoped supervisor, schema 1, shared quotas and manual-only execution. No new host permissions or game hooks.

## GENESIS release and integration gate
All planned standalone language milestones are implemented. Read RELEASE.md and FRAME_DRIVER.md. Live game lifecycle hooks, native UI and actual game acceptance remain DATAVERSE tasks. VS Code debugging integration beyond the compiler listing is deferred. Use the new frame driver instead of calling workspace.tick or workspace.debug_step directly from game callbacks.

## Test handoff
Re-run both commands in README.md. Reports: 4,883 language/workspace/Studio/hypervisor/library/package/frame-gate assertions, 14,685 RC8 regression assertions, 41 toolchain checks and 14 package CLI checks under Lua 5.4. Preview callback tests use LÖVE-shaped mocks and do not verify rendering, native clipboard or actual LÖVE runtime. Native RC8 integration tests use its actual source service but mocked Balatro objects. Live LuaJIT/LÖVE and game compatibility remain unverified. Use a disposable run/profile before enabling gameplay automation.

VS Code extension callbacks were tested against a mock API with actual Lua CLI subprocesses, not the real VS Code host. The local VSIX and seven-size ICO are structurally validated; Windows registration and actual VS Code installation remain pending.

## 0.7.0 package integration
See [PACKAGE_MANAGER.md](PACKAGE_MANAGER.md). Pass `Package = load('src/sssl/package_manager.lua')(S,C)` as the sixth Workspace argument. This module is required for managed entries. Local packages are one program each; dependencies are exact-version co-installation checks, not language imports. Package actions are trusted UI operations only. Preserve the existing dual-slot schema, explicit per-revision activation, one shared supervisor, and manual-only native dispatch. No auto-grants, automatic dependency execution or native changes on install. Do not downgrade a workspace containing managed entries to pre-0.7.0.

## GENESIS integration
Load the tenth module `frame_driver.lua` and construct one driver for the workspace, as described in FRAME_DRIVER.md. Wire only a verified frame counter and settled-state observer. No native hooks were installed. Final live gates are in RELEASE.md. The 0.7.0 workspace schema and package envelope are unchanged; back up both source slots before replacing the component.

## 1.0.2 RUNTIME UNITY
The standalone CLI and VS Code extension now identify the actual Lua family and run an expanded fixed diagnostic. No change to the ten runtime modules or native integration. Lua 5.5 is the recommended development target; 5.1-5.4 and LuaJIT are compatibility targets. Only Lua 5.4 was executed here; see RUNTIME-UNITY.md. Keep Balatro/LÖVE on its own runtime.

## SSSL_1.0.3_COMMUNITY distribution note
See GITHUB-QA.md and PUBLISHING.md for this channel, current offline checks, publication requirements and remaining host verification. Core remains 1.0.0.
