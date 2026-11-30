# GENESIS frame driver - trusted integration contract

> **One frame. One operation. No chaos.** The frame gate keeps trusted integration predictable, including when you are debugging. Follow this contract before wiring any native hooks.

`src/frame_driver.lua` is a pure Lua factory. It does not attach native hooks, inspect physical hardware, or provide permission grants. It consumes one frame receipt even if the game is busy, preventing duplicate calls with that receipt. The workspace owns the scheduler and native adapter. The driver is an additional lifecycle gate, not a replacement for RC8 transaction validation.

```lua
local Driver = load('src/sssl/frame_driver.lua')
-- w is the one existing run-scoped Workspace, configured as in INTEGRATION.md.
-- observed_settled must be a trusted function built from verified game lifecycle behavior.
local driver = Driver(w, active_game, function() return G end, observed_settled)
-- In the verified update boundary only:
-- driver.frame(frame_receipt)
```

`observed_settled(context, bound_game)` must return exactly `true` only when the active run is settled, outside scoring/retrigger, animations, native actions, UI transitions and save callbacks. It must be read-only. If that observation cannot be established, return false. Do not use a constant true in production. The driver independently checks run identity, `G.GAME`, overlay, action, disabled saving and controller lock. The RC8 adapter independently checks native transfer readiness. Native read and mutation effects are synchronous trusted host operations; do not invoke them from any other scheduler.

- `frame(receipt)` requires a positive integer strictly greater than the previous receipt, at most 1e12. The same trusted frame counter must be used for every call at the native boundary. Returns steps, program ID, optional reason. On a safe frame, executes one `workspace.tick()` or one queued `workspace.debug_step(id)`, never both. A busy frame consumes its receipt but performs neither operation.
- `request_step(id)` accepts one pending target. The workspace must already be paused and the target pending; it validates that when executing. A pending step survives busy frames, but is consumed exactly once on the next settled frame; if the workspace rejects it, no automatic retry occurs. UI must call `clear_step()` before Resume, Cancel, changing targets, or dismissing the debugger. Do not call Studio.step directly in native UI.
- `clear_step()` cancels the queued request (not already committed transfers).
- `status()` is a detached lightweight snapshot, not a native status scan. Consult `workspace.status()` for workspace lock and transaction state.
- `close()` drops the request and closes the workspace, canceling queued jobs. Must be called on run exit before a new driver is created. Changed run identity or observer exceptions close the driver and workspace. If close fails or a native transfer was uncertain, review and reconcile before creating any replacement. Never create a new driver merely to bypass an uncertainty lock.

A frame driver only enforces receipts supplied to it; callers must not manufacture multiple IDs in one native frame or instantiate multiple drivers. Do not call Workspace.tick/Workspace.debug_step directly alongside this driver. Source edits, permission approval and package actions are trusted UI operations, not automatic gameplay. The standalone Studio preview remains a separate sandbox and continues using its own controller callbacks.

Tests cover duplicate receipts (including blocked frames), reentrant frame calls, overlay/controller gating, delayed steps, clearing pending requests, observer failure, run identity change and native mock stateful Joker round trips. Live lifecycle and rendering acceptance remain pending.
