## 1.0.3 - COMMUNITY
- Mission Control documentation refresh: friendlier landing page and onboarding, three runnable offline missions, feature-request template, and matching VSIX documentation. No core or save-format changes.
- Separate public stable and personal development distribution channels. Core SSSL remains 1.0.0, workspace schema 1.
- Add GitHub repository documentation, proposed MIT source license and asset review notice, offline CI matrix, and allowlisted release packaging.
- VSIX version 1.0.3; shared extension ID means only one channel can be installed at a time.
- Stable preview save identity preserved.

## 1.0.2 - RUNTIME UNITY (distribution and VS Code extension)
- Recommend Lua 5.5 for standalone development; retain compatibility targets Lua 5.1-5.4 and LuaJIT. No interpreter bundled.
- Add `sssl_cli.lua check`, real runtime identification and fixed offline probes for built-ins, arithmetic, strings, loops and assertions; integrate into the VS Code picker and toolchain check.
- Add an explicit multi-executable regression runner. Actual Lua 5.4: 4,883 runtime assertions, 14 package CLI checks, 62 toolchain checks passed. Other target interpreters are not available here.
- Preserve all ten native modules, SSSL 1.0.0 syntax, save schema, package formats, artwork and Windows registration.

## 1.0.1 - GENESIS POLISH (distribution and VS Code extension)
- Add root-level Windows setup, status and removal launchers that work regardless of the current terminal directory. Auto-detect VS Code or request a custom Code.exe path.
- Preserve existing SSSL ProgID and Windows user-selected defaults. Register a named default-app candidate and assign the SSSL class default only if unassigned; copy the original ICO to a persistent current-user location and notify Explorer.
- Add built-in function hovers, completion replacement for full identifier tokens, compile/run toolbar actions, a confirmed Lua executable picker and a real offline toolchain probe. The picker saves only a successful selection in user settings. No runtime bundled.
- Upgrade the locally packaged VSIX to 1.0.1. Keep core SSSL language/VM at 1.0.0; no grammar, save, schema, package, transfer or branding changes. See POLISH-QA.md for current verification and pending Windows acceptance.

## 1.0.0 - GENESIS
- Add trusted frame driver for one scheduler operation per monotonic frame receipt; deferred single-step, native busy/overlay gate, close and cancel on run change, fail-closed observer exceptions. No game hooks installed.
- Reject unsupported ASCII control bytes in compiler source, consistent with workspace validation. Keep syntax, package envelope, workspace schema 1, RC8 adapter and resource ceilings intact.
- Add 500 deterministic malformed-input tests, native frame-driver regression, reproducible package CLI tests and synthetic CPU/heap benchmark. Update optional VS Code extension to 1.0.0 using identical compiler bytes. Preserve all four original branding images and ICO.
- Offline QA: 4,883 SSSL assertions, 14,685 RC8 regression assertions, 41 VS Code bridge checks, 14 package CLI checks. See RELEASE.md for live acceptance gates.

## 0.7.0 - PACKAGE MANAGER
- Local single-program `.sspkg` envelopes, canonical LF/CRLF transport, strict numeric versions and exact dependency graph validation.
- Atomic installation/upgrade/removal in existing dual-slot workspace; protected managed IDs, no grants, no job replay.
- Functional standalone Package Manager preview with clipboard review, confirmation, export and source inspection.
- Offline pack/inspect/unpack CLI; two examples, updated VS Code VSIX and DATAVERSE handoff.
- QA: 3,264 Lua assertions, 14,576 RC8 integration assertions, 41 toolchain and 14 package CLI checks. Live testing still required.

## 0.6.0 - STANDARD LIBRARY & DEVELOPER TOOLCHAIN
- 24 pure namespaced math, text, type and advisory transfer helpers; linked at compile time and bounded by the existing VM.
- Standalone Lua CLI and local VSIX with `.sssl` recognition, highlighting, completions, snippets, first-error diagnostics, compile/offline run/bytecode listing commands.
- Original Gemini artwork plus derived file and extension PNG icons and seven-size ICO. Optional current-user Windows handler registration.
- Preserved RC8 adapter, schema 1, resource limits and manual-only integration. Native game hooks, live debugging, real VS Code/Windows QA and LuaJIT/LOVE live QA remain pending.

# HYPERVISOR 0.5.0

- Four simulated hardware profiles with bounded registered slots, deterministic virtual RAM reservation and per-tick VM operation budget. Atomic rejection of incompatible downgrades, no eviction.
- Smooth weighted round-robin priorities (1:2:3:4), per-process operation slice, suspend/wake and cancellation. Global breakpoint and uncertainty semantics retained.
- Detached per-process and aggregate profiling counters for actual VM operations, reads, transfer attempts and outcomes, queue wait, cancellation and debugger slices. No physical CPU or memory measurement claims.
- Standalone Developer Studio Resource Manager with real hardware/profile and process controls. Settings/counters are session-local; source codec/schema, SSSL grammar and RC8 transfer adapter unchanged.
- Offline QA: 2,717 assertions (+380, including 16 Resource Manager callback checks), 14,491 RC8 assertions (+93). Mocked native snapshots restore metadata; uncertain transfer stops other processes. Real LuaJIT/LÖVE/native behavior remains unverified; no actual gameplay hardware purchases or automatic hooks.

# DEVELOPER STUDIO 0.4.0

- Source editor with byte-position selection, insertion/deletion, UTF-8 continuation-aware cursor movement, line mapping, bounded 32-level undo/redo, and tolerant syntax highlighting.
- Trusted Studio controller: explicit save/compile/activate of exact source revision, edit invalidation, dirty draft protection, targeted manual runs, pause/resume/cancel, session breakpoints and detached runtime inspection.
- Executable source line breakpoints pause the entire supervisor; repeated loop visits can break again. Instruction stepping works only while the supervisor is paused and retains the native transfer budget and terminal uncertainty lock.
- Standalone LÖVE preview with functional workspace browser, editor, clipboard import/export, console, diagnostic line highlighting, breakpoint gutter, permission manifest and inspector. Separate LÖVE identity, no native game queries or transfers, no imported-script autoactivation. No new external runtime required by DATAVERSE.
- Existing grammar, workspace schema, interpreter resource limits and RC8 adapter unchanged. No automatic events or Balatro-native GUI hooks added.
- Offline QA: 2,337 assertions (280 additional), including 16 preview callback assertions with mocked graphics and input. RC8 regression: 14,398 assertions (64 additional), including breakpoint/step transfers preserving Joker metadata and debugger-triggered native uncertainty globally cancelling other jobs. Live LÖVE rendering, LuaJIT and Balatro runtime unverified.

# WORKSPACE 0.3.0

- Persistent source/config library: 32 scripts, 16 KiB each, 256 KiB combined, with case-sensitive IDs and display labels. Invalid syntax may be saved as drafts; activation requires a fresh compile.
- Declarative `SSSLW1` schema with bounded canonical length-prefix encoding, Adler-32 integrity checks and strict decoding. No executable save data or bytecode import.
- LÖVE filesystem adapter: two alternating fixed save slots, expected-revision checks, exact readback, no silent fallback on detected damage. Single-writer and best-effort durability; not cryptographic authentication or guaranteed power-loss atomicity.
- Trusted workspace editor API: create/list/get/replace/delete, import/export raw text, validation and detached compiler/debug diagnostics. Active programs must be stopped before editing/deletion.
- Session-local explicit grants limited to the compiled manifest; no self-grants, persisted approvals or automatic activation/replay. Targeted manual dispatch only until native lifecycle QA.
- Workspace closes/cancels safely; conflict, ambiguous write or native uncertainty stops further work. No automatic unlock. Added lightweight supervisor state getter.
- Language grammar, interpreter limits and RC8 adapter unchanged; version increased to 0.3.0. RC8 source and storage schema not modified. In-game editor and real native hooks remain deferred.

## QA
2,057 language/workspace assertions, including 1,662 prior assertions and 395 new workspace assertions. Exact RC8 integration: 14,334 assertions, including 45 new workspace bridge checks. Temporary-file tests verify revision round trips, malformed/truncated/corrupt records, stale revisions, interrupted writes, permission isolation and no job replay. Mock RC8 test preserves Joker metadata on a manual round trip and blocks queued transfers following an uncertain workspace write. Offline tests only, no live game or real LÖVE verification.

## Earlier milestones
0.2.0 SUBROUTINE: pure functions, static call linking, ASSERT, permission manifests, detached bytecode/runtime diagnostics, multi-program supervisor. 0.1.0 FOUNDATION: bounded compiler/interpreter, event handlers and permission-gated RC8 transfer adapter.
