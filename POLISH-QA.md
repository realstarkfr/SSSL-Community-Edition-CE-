# GENESIS POLISH 1.0.1 - QA and acceptance

> **The boss battle: desktop acceptance.** Offline checks are useful, but Windows and VS Code still need real hands-on testing. Use the checklist below.

This is a Windows setup and VS Code developer-tooling update. The core Lua runtime and standalone preview are still 1.0.0. No new game runtime dependencies, save changes, artwork changes, native hooks or integration claims.

## Executed offline
- Lua syntax compilation and language/workspace/Studio/hypervisor/package/frame-driver regression: 4,883 assertions passed (real Lua 5.4 shared library, synthetic host and mocked LÖVE callbacks).
- Package CLI: 14 checks passed, using a real Lua 5.4 subprocess through the test-only C shim.
- VS Code toolchain: 56 checks passed (15 more than the previous distribution). Real Lua subprocesses; mock VS Code APIs. Added tests for the offline check, successful configuration, failed/cancelled/untrusted selection, user-setting scope, hover, comments/strings and mid-token completion replacement.
- Rebuilt VSIX 1.0.1; package XML, manifest, resources and compiler identity checked. No actual VS Code installation performed.
- Original source modules, preview, CLI, examples, Gemini images, ICO and RC8 adapter are preserved byte-for-byte against the supplied archive. RC8's previous 14,685-assertion mock test output is retained; a separate RC8 source archive was not provided for a fresh run.

## Required Windows desktop acceptance (not performed here)
1. Extract the complete archive to a path containing spaces. Open the inner folder and double-click Setup-SSSL-Windows.cmd; try from a different working directory as well.
2. Verify automatic detection for user/system VS Code. For custom paths, verify manual input and an invalid path fail without changing registration.
3. Run Check-SSSL-Windows.cmd. Confirm the registered command quotes both the executable and `%1` and the icon file exists in LocalAppData. Test initially unassigned .sssl and an existing alternative default; the latter must be preserved. Confirm no changes to UserChoice or other extensions.
4. Confirm the registered handler is offered in Windows Default apps or Open with. Select it deliberately if needed; verify a custom file icon and double-click opening in VS Code. Refresh Explorer or sign out/in if required. Move the extracted package to another directory and confirm the icon stays available. The icon is still subject to Windows association behavior.
5. Re-run setup and verify it is idempotent. Choose another default if needed, run Remove-SSSL-Windows.cmd and confirm only SSSL-owned keys/ICO were removed. Verify the existing alternative app still works.
6. Install the VSIX in actual desktop VS Code 1.85+. Verify hover, autocomplete, snippets, toolbar commands, executable picker, offline check, diagnostics, restricted-workspace behavior, and user-level settings. Verify actual Lua 5.4 works on Windows; LuaJIT and LÖVE 11.5 still require live QA.

The scripts use current-user registry keys and a process-local RemoteSigned policy in the launcher. Organizational policies may prevent execution. The installer is not digitally signed. Do not bypass policies; inspect the script and use the targeted Unblock-File procedure only if you trust the archive and local policy permits it. Windows registration and GUI behavior cannot be certified from this Linux environment.
