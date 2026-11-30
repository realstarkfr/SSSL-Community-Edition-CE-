# SSSL 1.0.2 RUNTIME UNITY - release acceptance

> **The launch checklist.** A release is earned by evidence, not hype. Read the tested scope and remaining acceptance gates before calling it production-ready.

This update adds runtime detection and version-independent offline checks on top of the Windows and VS Code improvements in 1.0.1. The original 1.0.0 runtime acceptance record below remains applicable. See RUNTIME-UNITY.md for current results and POLISH-QA.md for the historical 1.0.1 record. The original RC8 mock report is carried forward, not rerun against a separate archive.

Kingsofnine Studios | Streaming Server Storage 2.0 - THE DATAVERSE

**Status: standalone language feature-complete, offline-tested integration candidate.** This package is not an installable Steamodded mod. No actual Balatro or VS Code GUI host, Windows registry, real LuaJIT or LÖVE render test was available. The v1.0.0 version identifies the completed standalone feature roadmap, not certification of native gameplay.

## Evidence
- Language/workspace/Studio/Hypervisor/library/package/frame-driver: 4,883 assertions, 1,619 new over 0.7.0. Includes 500 deterministic malformed source/package samples; this is bounded robustness testing, not exhaustive fuzzing or a formal security audit.
- Actual unmodified RC8 source service with mocked game objects: 14,685 assertions, 109 new. Preserved Joker XMult and custom metadata in mock round trip. Duplicate frame receipts and unsafe frames did not mutate the ledger. Previous uncertainty tests remain in regression.
- VS Code bridge: 41 checks, real Lua 5.4 subprocess and mocked VS Code API. VSIX structure verified; install not tested.
- Package CLI: 14 checks, real Lua 5.4 subprocess. Benchmark: see tests/benchmark_output.txt; CPU time and retained Lua heap under synthetic workload, not FPS or native memory usage.
- Original four Gemini images, RC8 adapter and existing Windows ICO preserved byte-for-byte. No extra gameplay runtime dependency. Runtime module count: ten. Workspace and package formats unchanged. New compiler rejects unsupported ASCII control bytes.

## Threat model and remaining limits
Player source and package envelopes are untrusted data. The compiler has no arbitrary Lua eval, OS/network/FS calls or imported bytecode. Scalar bounds, compile limits, execution quotas and explicit grants apply. Functions are nonrecursive; built-ins are pure. The host, UI and lifecycle driver are trusted Lua integration code and not a sandbox against malicious third-party Lua mods. Checksums detect damage but do not authenticate publishers. No script-wide rollback, guaranteed save durability, cross-mod universal compatibility or native parallel execution is promised. Standard library helpers do not bypass inventory or native transaction constraints.

## Required acceptance in DATAVERSE (do not mark passed without evidence)
1. Phase 0: replace old RC8 install cleanly. Disposable save: vanilla Tarot, modded consumable, scaled Joker upload/download, metadata and save/reload, negative/full-inventory cases, recovery journal and save rejection.
2. Run the same tests under actual installed LuaJIT/LÖVE 11.5. Test standalone Studio rendering, keyboard/clipboard, save directories, resource and package panels.
3. Test VSIX install in desktop Windows VS Code. Verify recognition, syntax, diagnostics, snippets, CLI path, optional icon theme/file association. Do not require Windows registration or VS Code for game users.
4. Integrate exactly one workspace, supervisor, adapter and frame driver per active run. Do not install the root preview main/conf into Balatro. Bind observed settled-frame lifecycle, use explicit per-revision grants and manual dispatch only. Test overlay closure, run exit, rejected and uncertain transfers, duplicate receipts, debug step, no replay. Never enable automated lifecycle events before manual native QA.
5. Test actual mod stack, save durability, performance and memory; use measured frame times, not synthetic benchmark claims. Implement and verify the native DATAVERSE UI, hardware economy and event mapping in the next project. Preserve all six RC8 banks and 60,038,100 nominal capacity.

See HANDOFF.md, FRAME_DRIVER.md and INTEGRATION.md for source integration. Preserve both workspace slots before upgrades; do not downgrade managed packages to pre-0.7.0. The included VSIX is local and not published to a marketplace.

## SSSL_1.0.3_COMMUNITY distribution note
See GITHUB-QA.md and PUBLISHING.md for this channel, current offline checks, publication requirements and remaining host verification. Core remains 1.0.0.
