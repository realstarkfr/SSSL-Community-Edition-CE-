# Mission Control — The First Three Quests 🚀

You are the operator of a tiny fictional data station. Your tools: a real SSSL compiler, a bounded VM, and your imagination. These are learning challenges, not live game operations, automated achievements, or hardware controls.

## How to play

Install the VSIX and configure Lua using [START-HERE.txt](START-HERE.txt). Open each `.sssl` file in VS Code and run **SSSL: Run MANUAL Handler (Offline)**. Or use the commands below in Command Prompt / a POSIX shell, from the distribution root. The CLI adds diagnostic prefixes (`INFO line ...`) and a completion message; the tables below show just the program messages. Numeric formatting can vary by Lua runtime.

### 01 — First Contact | Rookie

**File:** [01_hello_dataverse.sssl](examples/missions/01_hello_dataverse.sssl)

**Goal:** Learn `PROGRAM`, `WHEN MANUAL`, `PRINT`, and text helpers. Broadcast the first transmission.

```sh
lua tools/sssl_cli.lua run < examples/missions/01_hello_dataverse.sssl
```

Expected:

```text
HELLO, DATAVERSE!
System status: ONLINE
```

**Bonus:** Replace `online` with your own callsign. What does `TEXT.UPPER` do?

### 02 — Power Core | Engineer

**File:** [02_power_core.sssl](examples/missions/02_power_core.sssl)

**Goal:** Use a variable, a bounded loop and an assertion to reach a fictional power level of 100.

```sh
lua tools/sssl_cli.lua run < examples/missions/02_power_core.sssl
```

Expected:

```text
100
POWER CORE ONLINE
```

**Bonus:** Change the loop count to 4, observe the assertion failure, then repair the charge increment to 25. Never confuse this local variable with physical hardware.

### 03 — Cargo Commander | Systems operator

**File:** [03_cargo_commander.sssl](examples/missions/03_cargo_commander.sssl)

**Goal:** Write a helper function and calculate a safe quantity from fictional stock and free slots. No actual transfer occurs.

```sh
lua tools/sssl_cli.lua run < examples/missions/03_cargo_commander.sssl
```

Expected:

```text
CARGO PLAN APPROVED
4
```

**Bonus:** Change the fictional free slots to 2, update the assertion and conditional, then check the result. The safe-quantity helper calculates a number; it grants no transfer permissions.

## Your personal mission log

- [ ] First Contact — I ran a program.
- [ ] Power Core — I understood a loop and an assertion.
- [ ] Cargo Commander — I called a function and planned a quantity.
- [ ] Explorer — I opened a bytecode listing and compared it to my source.
- [ ] Architect — I wrote a new offline program and tested it.

These are self-tracked tutorial milestones, not an in-game reward system. Want another quest? Explore [functions](examples/functions.sssl), [the standard library](examples/standard_library.sssl), and the [language rulebook](LANGUAGE.md). For native integration, read the [contract](INTEGRATION.md) first.
