# SSSL 1.0.0 language specification — GENESIS

> **The rulebook of the DATAVERSE.** Want to teach the machine a new trick? Start with the grammar below. The language is deliberately small, predictable and powerful within its boundaries.

## Lexical grammar
Source is a line-oriented text format, one statement per line. NUL and ASCII control characters other than tab, LF and CR are rejected. Blank lines and `#` comments are accepted; a `#` in a string is literal. Identifiers are ASCII letters, digits and underscores (first character cannot be a digit), case-insensitive and at most 48 bytes. Keywords and paths are case-insensitive. Strings preserve case, allow `\"` and `\\` escapes, and are limited to 256 bytes. Number literals are unsigned decimal integers or decimal fractions (`0.5`, not `.5`); unary minus is separate. No exponent notation, concatenation operator (use TEXT.CONCAT), arrays, tables, arbitrary host calls, or arbitrary field access. `TRUE` and `FALSE` are boolean literals.

## Statement grammar (informal EBNF)
```
program     = PROGRAM identifier newline { handler | function }
function    = FUNCTION identifier ( [ identifier { , identifier } ] ) newline { statement } END newline
handler     = WHEN event newline { statement } END newline
statement   = LET identifier = expr newline
            | SET identifier = expr newline
            | PRINT expr newline
            | IF expr newline { statement } [ ELSE newline { statement } ] END newline
            | REPEAT expr newline { statement } END newline
            | (UPLOAD | DOWNLOAD) partition expr newline
            | ASSERT expr [ , string_literal ] newline
            | RETURN expr newline  # functions only
```
There is no outer `END` for PROGRAM. At least one event handler is required. Each event can occur once as a handler declaration. Top-level function definitions may appear before or after handlers. `LET` creates or overwrites a variable within the current invocation; `SET` requires an existing variable. Variables are invocation-local (handler or function), not global or saved. `PRINT` appends a bounded console message. `REPEAT` evaluates its count once and runs its body zero to 32 times. `IF` and boolean operators require actual booleans. Errors halt the current handler; earlier confirmed transfers remain committed. No script-wide atomic transaction or rollback is implied. `ASSERT condition, "message"` stops the handler if condition is false; condition must be boolean. Message is optional and must be a string literal.

### Expressions
In precedence order (highest first): unary `-`, `NOT`; `* / %`; `+ -`; `< <= > >= == !=`; `AND`; `OR`. Parentheses override precedence. Binary operators associate left-to-right. AND and OR short-circuit. Numeric arithmetic/ordering requires bounded finite numbers; equality compares scalar values without coercion. Division/modulo by zero and overflow are errors. Numbers are bounded to absolute 1e12, not arbitrary precision. The language does not depend on Balatro big-number types.

### Event names
`MANUAL`, `ROUND_START`, `ROUND_END`, `BOSS_ACTIVE`, `INVENTORY_FULL`, `SHOP_ENTER`, `SHOP_EXIT`, `HAND_END`. The parser and scheduler recognize these; only trusted mod code can emit them. Native Balatro event mappings are not installed yet. A handler will not run just because it is declared. Events require monotonically increasing positive integer IDs for a runtime instance. A duplicate/pending event or old ID is rejected. There is no automatic replay, durable event receipt persistence or background execution after the game closes.

### Read-only values
- `MONEY`: current ordinary numeric dollars, if provided by host.
- `INVENTORY.FREE`: apparent consumable slots available.
- `INVENTORY.JOKER_FREE`: apparent Joker slots available.
- `STORAGE.TOTAL`: stored card count, excluding protected recovery.
- `STORAGE.TAROT`, `STORAGE.PLANET`, `STORAGE.SPECTRAL`, `STORAGE.BROADCAST`, `STORAGE.MODDED`, `STORAGE.JOKER`: partition counts.

These are live queries, not a transaction snapshot. Functions cannot perform host queries directly, but handlers may pass the result as an argument. The free-slot values are advisory, especially for Negative cards, stacked inventory or custom mods; RC8's transfer gate remains authoritative. Missing/opaque/non-scalar values halt the handler.

### Commands
`UPLOAD partition quantity` and `DOWNLOAD partition quantity` require an explicit integer 1-8 and a separately granted direction/partition permission. Partition names are the six listed above. No `ALL`, Recovery partition, exact card key or arbitrary action. RC8 chooses eligible records/cards using its existing bulk selection order. Each operation attempts one card per tick; a partially completed command does not roll back successful prior moves. Blocked moves terminate the current handler; uncertain operations lock the entire runtime and discard pending jobs. No automatic retries. `PRINT` after a transfer executes only if the command completes.

## Functions (new in 0.2.0)
```
FUNCTION Min(a, b)
    IF a < b
        RETURN a
    ELSE
        RETURN b
    END
END
WHEN MANUAL
    PRINT Min(3, 5)
END
```
The snippet follows a `PROGRAM` header. Functions use case-insensitive identifiers and positional arguments evaluated left to right. Zero-argument calls are supported. A function gets isolated variables, operand stack and loop state; parameters are copied scalar values. Return values may be numbers, strings or booleans. A call can appear anywhere an expression is permitted, including transfer quantities, conditions and arguments. Functions may use LET, SET, IF/ELSE, REPEAT, ASSERT, RETURN and other user-defined functions. They may not use PRINT, game-state queries, or native transfer commands. There are no closures, global variables, native host calls or dynamic dispatch. Calling a function never grants a permission.

The compiler links every call including forward references, rejects unknown functions and wrong arity, prohibits direct and indirect recursion, and bounds static call depth. A control-flow pass conservatively requires a RETURN on all normal exit paths, even if a branch or loop is believed always to return at runtime. An assertion or other runtime error can still stop a job. All function instructions count against the enclosing event budget, and function execution can yield between ticks. The three new reserved words FUNCTION, RETURN and ASSERT cannot be used as identifiers. Rename any pre-existing scripts using those identifiers; all original bundled programs are still supported.

## Fixed per-runtime limits
| Limit | Value |
|---|---:|
| Source size | 16,384 bytes |
| Lines | 256 (including trailing blank line if present) |
| Total tokens / per line | 4,096 / 96 |
| Expression and block depth | 20 |
| Compiled instructions across program | 4,096 |
| Variables per frame (parameters included) | 32 |
| Functions per program | 24 |
| Parameters per function | 8 |
| Nested active function frames | 8 |
| Operand stack entries per frame | 128 |
| Repeat count | 32 |
| Queue length | 8 jobs |
| Steps per handler, including transfer attempts | 2,048 |
| Steps per tick | 64 |
| Host reads per tick | 2 |
| Native transfer attempts per tick | 1 |
| Requested card count per command | 8 |
| Confirmed moves budget per handler | 16 |
| Retained log entries | 64 |

These limits constrain interpreter work. They do not preempt a slow native or third-party Lua callback, or guarantee a frame-time bound. The supplied supervisor enforces a global budget across up to eight registered programs when the trusted driver calls its tick once per frame. It does not preempt native calls or run in the background. No arbitrary Lua execution, filesystem/network access, FFI, shell commands or dynamic code loading is exposed to SSSL programs. Trusted Lua host code remains a separate trust boundary.

## Workspace and deferred features
WORKSPACE adds trusted source/config persistence and raw source import/export without changing the SSSL language syntax. It does not expose filesystem calls or persistence to scripts; see WORKSPACE.md. Persistent variables, native script editor, import/export packaging, serialized bytecode files, `ACTIVATE`/card use and native gameplay event bindings remain deferred. HYPERVISOR implements trusted simulated hardware reservations, weighted scheduling and process controls, not native gameplay upgrades or physical resource virtualization. See HYPERVISOR.md. Add native integration only after kernel and transfer live QA.

## Debugging
No new language syntax in 0.4.0. Breakpoints and instruction stepping are trusted host controls, not SSSL commands. Source line numbers come from the compiled listing. A single step executes one virtual opcode or one pending native transfer attempt; it does not necessarily complete a source statement.

No grammar changes in 0.5.0. Hardware configuration, priority and process suspension are trusted host APIs, not language syntax.

## Standard library (0.6.0)
Qualified calls `NAMESPACE.NAME(args)` now resolve to 24 fixed pure built-ins. Arguments are scalar expressions, evaluated left to right; unknown names or arity are compile errors. User function declarations remain unqualified. See TOOLCHAIN.md for the full API. No host calls are exposed through the library. All existing transfer gates and instruction budgets are unchanged.

See PACKAGE_MANAGER.md for the 0.7.0 package envelope and offline package CLI. The source language and existing library calls are unchanged.
