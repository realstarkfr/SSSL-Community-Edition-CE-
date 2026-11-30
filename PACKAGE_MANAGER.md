# SSSL 1.0.0 - PACKAGE MANAGER

> **Small packages, big plans.** Bundle a program, inspect its manifest, and install it deliberately. Dependencies are local, exact-version co-installation checks, not an online package registry.
Kingsofnine Studios | Project DATAVERSE

The package manager is a local, declarative, single-program distribution and installation system. A `.sspkg` contains one compiled-valid SSSL source program, an ID, a numeric version and up to eight exact-version dependencies. It contains no Lua, bytecode, external executable, install script, permissions, file paths or network instructions. The package manager is a trusted host API, not a callable SSSL standard-library function.

## Build and inspect in VS Code's terminal
Use a trusted standalone Lua executable, from the extracted distribution root. The commands below use shell stdin/stdout redirection (Command Prompt on Windows; Bash on Linux/macOS). In Windows PowerShell, open a Command Prompt terminal for byte-preserving redirection.

```
lua tools/sssl_pkg.lua pack math_demo 1.0.0 < examples/standard_library.sssl > math_demo.sspkg
lua tools/sssl_pkg.lua inspect < math_demo.sspkg
lua tools/sssl_pkg.lua unpack < math_demo.sspkg > recovered.sssl
lua tools/sssl_pkg.lua pack math_client 1.0.0 math_demo@1.0.0 < examples/package_client.sssl > math_client.sspkg
```

Both example bundles are supplied in `examples/`. They are real packages and can be installed in the standalone Studio. Install `math_demo` first, then `math_client`. The latter is a co-install dependency demonstration, not a call to another program's functions. Inspect never executes source; unpack returns source only. Package IDs are lowercase ASCII (`[a-z][a-z0-9_]*`, max 32 chars); versions are numeric `MAJOR.MINOR.PATCH` with canonical components 0-99999, no pre-release/build tags or leading zeroes. Dependencies use `id@version`, unique IDs, sorted canonically; no self-dependencies or cycles. There is no online package registry, automatic dependency download, version ranges, dependency code linking, batch upgrade or automatic installation. Resolve dependencies manually in topological order. To upgrade a dependency with installed dependents pinned to its old version, deactivate/remove those dependents, upgrade, then reinstall compatible versions. Active packages cannot be upgraded or removed. No in-place rollback; back up bundles and both workspace files for reviewed recovery.

## Standalone Studio workflow
1. Open the extracted folder in LÖVE 11.5. Click **Packages**.
2. Copy the contents of `examples/math_demo.sspkg` in a text editor. Click **Review clipboard**. Read identity, version, dependency list, requested transfer permissions and source preview.
3. Click **Install / upgrade** separately. It commits the reviewed immutable text at the reviewed workspace revision. Clipboard changes after review do not change the candidate. The new program is inactive.
4. Click **Open source** to see all source, including the manifest comment. Managed entries are read-only in Studio. Compile, activate with no permissions in the standalone preview, then use Run in the editor for a MANUAL handler. The standalone host denies all gameplay access.
5. **Copy bundle** exports the exact canonical installed envelope. **Remove** requires a second confirmation, an inactive package, an unchanged workspace revision and a valid remaining dependency graph. Closing or reloading the workspace does not replay work.

The preview shows only the first 14 source lines at import review; inspect the full source before activation. The native UI should show the complete source and compiled permission manifest before any activation. Package management is separate from granting permissions; even a valid package is untrusted until its exact source/revision is explicitly approved. There is no publisher verification or signature. The checksum detects accidental corruption, not maliciously recomputed or signed content.

## Runtime API (trusted host only)
Instantiate the package module with the same compiler and workspace codec:

```lua
local Package = load('src/sssl/package_manager.lua')(S, C)
local workspace, err = Workspace(S, C, Supervisor, host, Store(C, love.filesystem), Package)
```

Use one workspace per run, one writer and one scheduler, as before. All package and workspace mutations are host actions, not operations from inside SSSL. The package factory is a ninth Lua module, and its public functions are dot-called.

| API | Result |
|---|---|
| `Package.pack(id, version, deps, source)` | Canonical `.sspkg` text or nil/error; compiler validates source including manifest. |
| `Package.inspect(raw)` | Detached metadata, exact canonical bundle, normalized source, dependencies, events, requested permissions, key or nil/error. |
| `Package.compare(a,b)` | -1, 0 or 1 for numeric version order, nil for invalid versions. |
| `workspace.package_list()` | Detached installed records (including active flag), revision. |
| `workspace.package_plan(raw)` | Candidate metadata, prior version if upgrade, revision or nil/error. Does not write. Validates full proposed graph and capacity. |
| `workspace.package_install(raw, expected)` | true/new revision or false/error. Use exactly the reviewed immutable bundle and its revision; does not activate. Revalidates candidate and graph. |
| `workspace.package_export(id)` | Canonical bundle and revision or nil/error. |
| `workspace.package_remove(id, expected)` | true/new revision or false/error. Rejects active or referenced packages. |

The stored entry ID is `__pkg_` + package ID and the label is `id@version`. `list` and `get` return a `managed` flag. `create`, `import_source`, `replace` and `delete` cannot modify reserved IDs; Studio prevents direct edits. `Studio.clear()` closes a clean, inactive selection. Use `workspace.activate(key, explicit_grants, current_revision)` and targeted MANUAL dispatch only after the usual approval and native integration gates. Dependencies are installed-version constraints only; they do not activate or execute other programs. Do not wire package import to activation, run, native transfer, OS execution, file extraction or any network action.

## Data format and migration
`# SSSLP1 <id> <version> <sorted-comma-separated-deps-or-> <8-lowercase-hex-Adler32>\n<source>` is a canonical, LF-separated text envelope. The checksum covers the manifest up to (but not including) the checksum, a newline, and source. CRLF transport is normalized to LF, bare CR is rejected, and source is otherwise preserved. The entire canonical envelope counts toward the 16 KiB per-source limit and 256-line compiler limit; the manifest consumes one line, so installed compiler diagnostics use line numbers one higher than unpacked source. The original 32 workspace entries and 256 KiB combined source capacity are shared by packages and ordinary programs. No additional package database or save schema is introduced. The workspace codec's existing checksummed dual-slot commit atomically writes source plus package metadata. It is still single-writer and not guaranteed power-loss durable.

On 0.7.0 and later open, all managed records must have matching IDs, labels, canonical envelopes and a consistent acyclic dependency graph. Invalid records or missing dependencies fail closed, not silently removed. If a legacy 0.6.0 user happened to choose a reserved `__pkg_` ID (case-insensitive), back up the old workspace and rename the entry using the old editor before upgrading. Do not downgrade to pre-0.7.0 workspace code while managed packages exist: older versions do not enforce package protections. Back up both save slots before upgrades. No jobs, permissions, debugger state or hardware settings persist. The package module must be passed to Workspace whenever managed entries are present. No changes to RC8's save schema or card ledger.

## QA
Lua 5.4 offline regression: 3,264 assertions total, including 308 new package tests (canonical framing, corruption, dependencies, exact version upgrades, capacity, permission isolation, dual-slot writes, reload, fail-closed writes and mocked LÖVE package UI). RC8 integration: 14,576 total assertions including 49 new package checks using actual RC8 transfer service with mocked game objects. 41 existing toolchain checks pass using real Lua subprocess and mocked VS Code APIs. CLI round trips and malformed package rejection tested separately. No live Balatro, Windows, actual VS Code installation, LÖVE rendering or LuaJIT testing here. No extra gameplay runtime dependencies or new artwork.
