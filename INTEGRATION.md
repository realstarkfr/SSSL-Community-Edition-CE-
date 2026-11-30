# DATAVERSE integration contract

> **The bridge to the real DATAVERSE.** The standalone playground is not the live game. Integrators: follow the native acceptance gates below before enabling card transfers.

## API (trusted Lua callers only)
`sssl.compile(source)` returns opaque program handle or `nil, diagnostic`. `sssl.describe(handle)` returns a detached name/event/version descriptor with function names and a static list of requested transfer permissions. This list does not grant permissions. `sssl.inspect(handle)` returns a detached instruction listing with source line numbers, parameters and separate handler/function bodies. There is no bytecode import API. `sssl.limits()` returns a detached limits table. `sssl.new(handle, host, options)` creates a runtime or returns `nil, diagnostic` for invalid handle/host/options.

`host.read(path)` returns a bounded scalar, or `nil, reason`. It must be read-only. `host.transfer(direction, partition)` must perform at most one move through the native transaction service and return one of:
- `"ok", message`: exactly one move confirmed and save request accepted.
- `"blocked", reason`: no mutation confirmed and native state known safe.
- `"uncertain", reason`: outcome or persistence uncertain; do not retry.

An exception or malformed transfer return also locks the runtime. Neither host method receives arbitrary code, card objects or user-supplied keys. Do not trust user-provided Lua modules as SSSL applications.

Permission options are explicit per runtime: `{download={Planet=true}, upload={Tarot=true}}`. All absent or false flags deny transfer. Keep the trusted UI confirmation separate from program source; an imported script must not grant its own permissions.

Runtime methods (dot-call):
- `vm.emit(event, id)` -> boolean and optional reason. IDs are positive integers strictly increasing per accepted event. A pending event type cannot be queued again. Accepted IDs are session-local; never auto-replay jobs on reload.
- `vm.tick([budget])` -> executed step count and optional reason. Default/max 64, 2 read calls and 1 mutation attempt per tick. Call at most once per frame per selected runtime; use the supplied supervisor for multiple programs, never tick its child runtimes separately.
- `vm.pause()`, `vm.resume()`, `vm.cancel()` -> boolean. Cancel drops pending jobs but never rolls back a completed transfer. Resume cannot clear uncertainty locks.
- `vm.state()` -> lightweight detached `{paused, locked, pending, last_event_id}`; no log copying.
- `vm.status()` -> detached `{name, paused, locked, pending, last_event_id, logs}`. Logs now include event ID, scope and line where available.
- `vm.debug_snapshot()` -> detached job/variable/call-frame and transfer progress snapshot; use for a trusted debugger, never expose native card objects. Returns nil while the VM is busy. Use `tick(1)` on a deliberately scheduled, unpaused runtime for one instruction; a native transfer attempt can still occur.

## RC8 source integration
Copy all ten `src/*.lua` modules to the DATAVERSE mod's `src/sssl/` directory. The following direct VM and supervisor examples are lower-level test alternatives; use the WORKSPACE.md setup for normal integration, never alongside another runtime. In RC8-style `main.lua`, the existing local `load(path)` calls `SMODS.load_file` and returns the module. The existing local `transfer` and `active_game` must be injected from the same main module. RC8's public `mod.sss` API does not currently expose the required private bulk transfer functions; do not invent a public API.

The following is a concrete trusted integration example, **not automatically installed by this package**. Run it only from a deliberate opt-in QA action after confirming an active, settled, initialized run. `source` is the player's SSSL text from the approved editor/import flow. Keep the host instance and VM scoped to that run.

```lua
local SSSL = load('src/sssl/sssl.lua')
local make_host = load('src/sssl/rc8_adapter.lua')
local function build_sssl_vm(source, permissions)
    local program, err = SSSL.compile(source)
    if not program then return nil, err end
    if not active_game() then return nil, 'No active run' end
    local ok, host = pcall(make_host, transfer, active_game, function() return G end)
    if not ok then return nil, tostring(host) end
    return SSSL.new(program, host, permissions)
end
```

For manual QA, use a script with a `WHEN MANUAL` handler, then dispatch `vm.emit('MANUAL', 1)` from a trusted UI action. Subsequent ticks must be driven by a trusted frame driver (prefer the supplied supervisor), not a tight loop in Balatro. Never call `tick` from a scoring/retrigger callback, during native card animation, or while an overlay is open. RC8's existing native gates additionally reject unsafe states. Event hooks must be explicitly deduplicated at each genuine game lifecycle boundary, with monotonically increasing IDs; define `ROUND_START` etc. using observed native lifecycle behavior, not guessed SMODS callbacks. Create no implicit event on reload. Pause/cancel on run exit, and discard the VM when `active_game()` changes. Do not restore queued jobs from saves.

The RC8 adapter calls `transfer.status(game,false,false)` and `transfer.bulk(game,direction,revision,partition,nil,1)`. It checks run identity, menu/controller state, revision receipts and journal/integrity state, then calls `transfer.request_save(game)` after each confirmed move. The native save request is queued; acceptance is not evidence of durable disk persistence. If the request fails after a committed move, the VM locks with an explicit message; the committed move is not rolled back. Existing native transaction recovery stays authoritative. Do not write directly into `sss_localhost_storage`, mutate card metadata from SSSL, or bypass the transfer service. The adapter does not clear journals. A fresh runtime is only appropriate after a deliberate human-reviewed reconciliation of uncertain effects.

## Supervisor API (lower-level testing; WORKSPACE is preferred for DATAVERSE)
In the same trusted run-scoped integration point:
```lua
local SSSL = load('src/sssl/sssl.lua')
local make_host = load('src/sssl/rc8_adapter.lua')
local make_supervisor = load('src/sssl/supervisor.lua')
local supervisor = make_supervisor(SSSL, make_host(transfer, active_game, function() return G end))
-- Only after explicit player approval; source contains valid SSSL text.
local ok, metadata_or_error = supervisor.register('reserve', source, {download={Planet=true}})
-- On an intentional manual QA action, if registration succeeded:
-- supervisor.dispatch('MANUAL', 1, 'reserve')
-- Later, one supervisor.tick() per settled gameplay frame.
```
The factory requires matching SSSL 1.0.0 modules. The supervisor owns its private runtime instances and shares one RC8 adapter bound to the current run. Never also tick a standalone VM against that same run in production.

- `register(id, source, permissions)` validates source and copies permissions; returns boolean and descriptor/error. IDs are case-sensitive ASCII identifiers of up to 48 bytes. Maximum eight registrations by default; selected profile and virtual RAM reservations can reduce this. It does not run the source.
- `dispatch(event, receipt [, id])` sends an event to all matching handlers in registration order or one specified program. Returns per-recipient acceptance/error reports or nil/error for invalid dispatch. A positive monotonic receipt is consumed globally even when all recipients reject the event; no automatic retry. Registrations do not receive past dispatches. A queued duplicate event type is rejected for each recipient.
- `tick([budget])` runs one smooth weighted round-robin VM slice and returns steps, program ID, optional reason. Max 64 interpreter steps (further limited by the selected profile and process slice), two host reads, and one native mutation attempt across the whole supervisor per tick. A caller must invoke it only once per eligible frame. No concurrent threads. Empty queues are skipped.
- `pause`, `resume`, `cancel([id])`, `remove(id)` manage execution; removal requires no pending job. Cancel cannot roll back a confirmed transfer. A mutation uncertainty or internal runtime tick exception permanently locks this supervisor, halts future ticks and cancels queued jobs (best effort on internal faults). No reset/unlock API; only deliberate reviewed reconciliation can justify a fresh run-scoped supervisor.
- `status`, `inspect(id)`, `debug_snapshot(id)` return detached read-only-by-copy information for the Studio UI. No public raw VM reference is provided. Supervisor mutation methods reject reentrant calls during tick.

No lifecycle hook is installed by this package. The driver must stop on menus, animation, scoring, unsafe native states, and run exit. The supervisor is an in-memory cooperative dispatcher, not OS-level process isolation. The native host remains trusted and may be slow. Do not persist or replay its job queues or receipts. The Studio controller and standalone LÖVE preview now exist; the native Balatro GUI remains deferred.

## QA gates for Phase 0
1. Confirm RC8 live manual upload/download for vanilla Tarot, modded consumable and stateful Joker, including save/reload and inventory capacity failures. Do not expand until these pass.
2. Run package tests and RC8 integration tests after any refactor. Verify the host still accepts exactly the expected API and revision contract.
3. Start a disposable run. Enable a single explicit direction/partition permission; confirm manual SSSL event triggers one actual move and a save request. Verify scaling, edition, sticker and modded metadata where supported.
4. Test no-permission scripts, full inventory, empty storage, unsupported cards, menus, pending animation, stale run, partial transfer and interrupted save. Ensure rejected actions have no unreported effects and no duplicate replay.
5. Profile actual frame time with the intended mod stack. Use the supplied shared-budget supervisor and avoid repeated status scans; no performance guarantees until measured.
6. WORKSPACE provides a separately versioned source/config library and manual-only dispatch. Verify actual LÖVE save behavior and explicit permission approval on a disposable profile. Only after live QA add automatic lifecycle events, native program editor and broader commands. Never persist VM queues or replay native mutations automatically.

## Compatibility decision
Keep the existing RC8 save schema, capacity, six banks and source code intact. This component is pure Lua; LÖVE is needed for the eventual game UI, not for the compiler. Test under the actual LuaJIT/LÖVE environment before release. Do not claim universal support for arbitrary third-party card types or arbitrary mod callback behavior.

## WORKSPACE integration (0.4.0, schema 1 unchanged)
Use `WORKSPACE.md` as the authoritative contract for persistent source storage and the trusted editor API. A single workspace owns its supervisor and bound RC8 adapter. `supervisor.state()` is the lightweight status getter added in 0.3.0; the workspace handles native uncertainty and source-store uncertainty without auto-unlock. Native direct VM and supervisor examples above remain suitable for isolated tests only.

## DEVELOPER STUDIO integration (0.4.0)
See `STUDIO.md`. Load `editor.lua` and `studio.lua` through the trusted module loader, then construct `Studio(workspace, Editor, Codec)`. Do not load the standalone root `main.lua` or `conf.lua` into Balatro. `workspace.set_breakpoints(id, lines)` and `workspace.debug_step(id)` forward to the single supervisor. A breakpoint pauses all supervised programs. A step must be scheduled as the **only** scheduler operation for that eligible frame; it can perform one confirmed native card move. Do not execute a step directly from an overlay, scoring hook, or button callback. Use a request flag, close the overlay, check native conditions, then consume the flag once in the regular driver. Never automatically resume paused jobs on a game transition. Review locks through the existing RC8 recovery flow. No new events or permissions are enabled.

## HYPERVISOR integration (0.5.0)
See HYPERVISOR.md for authoritative resource contracts. The existing module filenames remain; 0.7.0 adds package_manager.lua and the optional sixth Workspace parameter. The default datacenter profile preserves the former limits. Use `workspace.configure_hardware(id)`, `workspace.set_priority(id,priority)`, `workspace.set_slice(id,n)`, `workspace.suspend_process(id)`, `workspace.resume_process(id)` and `workspace.hardware()` in the trusted native UI/kernel. These do not modify RC8, grant permission or enable events. DATAVERSE may map separately verified hardware upgrades to profile selection; no economy hooks are provided. Use aggregate counters and per-process resource snapshots, not physical RAM or CPU claims. Never restore resource settings or jobs automatically from the workspace source save. Respect the one-operation-per-frame integration rule and uncertainty locks.

## STANDARD LIBRARY & DEVELOPER TOOLCHAIN (0.6.0)
See TOOLCHAIN.md. All ten runtime modules remain self-contained. New built-ins are pure scalar calls; no new host interface or permissions. The optional CLI and VS Code extension are developer-only and must not be loaded into Balatro. Keep source workspace schema 1, one supervisor, manual-only events and all RC8 live QA gates.

## 0.7.0 package integration
See [PACKAGE_MANAGER.md](PACKAGE_MANAGER.md). Pass `Package = load('src/sssl/package_manager.lua')(S,C)` as the sixth Workspace argument. This module is required for managed entries. Local packages are one program each; dependencies are exact-version co-installation checks, not language imports. Package actions are trusted UI operations only. Preserve the existing dual-slot schema, explicit per-revision activation, one shared supervisor, and manual-only native dispatch. No auto-grants, automatic dependency execution or native changes on install. Do not downgrade a workspace containing managed entries to pre-0.7.0.

## GENESIS frame driver (1.0.0)
For normal DATAVERSE integration, use the trusted frame driver in FRAME_DRIVER.md as the sole scheduling entry point. The older direct tick examples are test-only. The driver requires observed native lifecycle callbacks supplied by DATAVERSE; it does not implement or guess Balatro hooks. The workspace and RC8 adapter remain authoritative for permissions, capacity, integrity and uncertain effects.
