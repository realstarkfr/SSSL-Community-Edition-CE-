# SSSL 0.5.0 - HYPERVISOR

> **Your tiny virtual data center.** Give programs a budget, set priorities and watch them take turns. Hardware profiles and reservations are simulated; the execution counters are real VM counters.

## Scope
An application-level, cooperative virtual hardware controller. These are gameplay resource limits, not real OS virtualization, CPU cores, physical RAM, threads, or performance benchmarks. DATAVERSE can map verified gameplay hardware upgrades to these trusted controls later; no vouchers, costs, upgrade purchases or game hooks are installed here. The default profile preserves the original eight-process, 64-operation ceiling. The host is responsible for calling exactly one tick OR debug step per eligible settled frame. The RC8 bridge and workspace codec are unchanged.

## Hardware profiles

| Profile ID | Registered slots | Virtual RAM credits | Global operations/tick |
|---|---:|---:|---:|
| micro | 2 | 64 | 8 |
| edge | 4 | 192 | 16 |
| core | 6 | 320 | 32 |
| datacenter (default) | 8 | 512 | 64 |

Every profile allows at most two game reads and one transfer attempt per tick, across the entire supervisor. The effective VM slice is the minimum of the profile budget, the caller budget and the process slice (1-64). Smaller slices trade completion latency for smaller batches of work. They cannot preempt slow native callbacks. Every handler retains the 2,048-operation hard limit, 16 confirmed moves, and existing stack, queue and function limits. Credits are reserved upon successful registration: `4 + ceil(source_bytes / 1024) + ceil(compiled_instructions / 128)`. They include a fictional base reservation and source/code cost, NOT bytes of Lua heap or a worst-case actual allocation. Suspension retains the reservation. Successful removal releases it. Downgrade or admission is rejected without eviction when slots or credits do not fit. An invalid compile does not reserve credits. All settings reset with a new workspace/supervisor; the source save format remains schema 1.

## Scheduling and process control
Smooth weighted round robin selects one eligible VM per tick, with priorities `background=1`, `normal=2`, `high=3`, `critical=4`. All equal priorities reproduce the old round-robin order for continuously runnable programs. For stable queues and configuration, relative slice counts follow the weights; a background process still receives slices. This is not a wall-clock time-share or latency guarantee. Idle or suspended programs do not accumulate credit. Membership, priority and suspension changes reset credit. Per-process slices can be configured separately; higher priority means more opportunities, not larger native budgets. If every pending job is suspended, `tick()` returns `0,nil,'all pending processes suspended'`; zero steps alone does not prove a queue is empty (also possible at a breakpoint). Inspect status to distinguish these states.

Suspending freezes pending instructions, including a prepared multi-card transfer; confirmed prior moves are not reversed. A suspended VM rejects new dispatches and debugger steps. Wake resumes eligibility without adding an event. A rejected dispatch still consumes the global receipt. Global pause still blocks all scheduled work; waking a process cannot clear it. The breakpoint owner cannot be suspended while the breakpoint is active; resume or cancel first. Cancel discards queued jobs without undoing native mutations. Deactivation cancels and removes the process. Native uncertainty locks the entire supervisor/workspace, cancels pending jobs and prevents reconfiguration or wake-up. No auto-retry or unlock. Reentrant mutations are rejected.

## Trusted API (Supervisor and Workspace)
Use workspace methods in production; never run a second supervisor against the same run. Methods return `true, detail?` or `false, reason`; read methods return detached copies. All resource settings are trusted host controls, never accessible from player SSSL code.

- `hardware()` returns profile, `slots`, `used_slots`, `memory`, `reserved`, `free`, `instructions`, `reads`, `transfers`, and `profiles` array (id, slots, memory, instructions).
- `configure_hardware(profile_id)` selects a profile only if current reservations fit; success returns the new hardware snapshot. It does not activate jobs, grant permissions, or persist anything.
- `set_priority(id, priority)` changes a registered process's weight.
- `set_slice(id, integer)` changes its requested operation ceiling (1-64, further clamped by profile/caller).
- `suspend_process(id)` and `resume_process(id)` freeze/wake a registered process without canceling jobs.
- `cancel(id)`, `deactivate(id)` (workspace) and `remove(id)` (supervisor, no pending jobs) retain their existing meanings.
- `status().runtime` (workspace) / `status()` (supervisor) adds `hardware`, `profile` (aggregate counters), `scheduler_ticks`, `idle_ticks`, and per-program `resources` with memory, priority, weight, requested slice, effective slice, suspended flag, and counters. `state()` remains the lightweight supervisor state getter.
- `SSSL.describe(handle)` adds `source_bytes` and `instructions`, the compiler's total generated operation count across handlers/functions. This is code size, not execution time.

## Execution profiler
All counters are real runtime observations, cumulative for the session, capped at 10^12. Per-process counters disappear when the process is removed; aggregates remain until reopening. `slices` includes normal and debug slices (including zero-operation breakpoint stops); `debug_slices` counts debugger operations requested against eligible pending targets. `operations` is the interpreter-reported operation count, including transfer attempts and faulting operations. Unexpected supervisor exceptions may make partial operation counts unavailable; `exceptions` tracks those. `read_attempts` and `transfer_attempts` count actual host invocations. `confirmed`, `blocked`, `uncertain` classify transfer responses, including exceptions/invalid return states as uncertain. Confirmed means the adapter reported `ok`; uncertain can include a mutation that committed but could not be safely saved. Never use these counters to reconcile the ledger. `wait_ticks` counts eligible runnable processes not selected; `accepted_events`, `rejected_events`, `cancelled_jobs`, `breakpoints` report corresponding scheduler observations. `scheduler_ticks` counts valid unpaused regular ticks, `idle_ticks` those with no runnable process. Counters do not measure elapsed time, actual CPU usage or physical RAM. Profile real frame time and allocations in native integration before making performance claims.

## Studio Resource Manager
Start the standalone preview in LÖVE 11.5, use Resources in the top-right to switch pages. Choose Micro, Edge, Core, Datacenter; inspect reserved credits and process slots; click the priority and slice buttons to cycle options, Suspend/Wake to control eligibility, Cancel to discard jobs. The page shows per-process queue state and actual operation/read/confirmed-transfer counts plus aggregate telemetry. Editor or Escape returns to source. The preview denies all game reads/transfers, does not modify physical hardware, and does not persist settings. It keeps executing eligible computation-only jobs when the resource page is visible; native Balatro overlays must instead stop the frame driver. The native UI should render these real workspace APIs, not create a second scheduler.

## QA / integration gate
2,717 language, workspace, Studio and hypervisor assertions (380 additional over 0.4.0, including 16 additional mocked preview callbacks). 14,491 total RC8 assertions (93 additional). The suite checks admission limits, downgrade rejection, exact 1:2:3:4 scheduling over 100 one-operation ticks for four continuously runnable programs, global bounds, suspension, stale receipts, cancellation, debug restrictions, reentrant host calls, detached snapshots, profiling, session resets, and native snapshot/metadata restoration against the actual RC8 transfer source with mocked game objects. It also checks global shutdown on uncertain save. Real LuaJIT and LÖVE graphics/clipboard/live Balatro behavior remain unverified. The resource page callback test does not verify visual rendering. Native lifecycle hooks, hardware purchases/upgrade effects and automatic events remain future integration work. Do not enable automation before live RC8 transfer and lifecycle QA.
