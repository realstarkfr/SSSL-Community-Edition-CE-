# SSSL Language Support 1.0.3 (stable)
**Kingsofnine Studios | Streaming Server Scripting Language**

> **Your editor is now a DATAVERSE command center.** Write SSSL, get syntax help, inspect bytecode and launch real offline programs from the toolbar. You bring the Lua executable; SSSL brings the compiler.

**First mission:** create a `.sssl` file, paste the example below, and run the MANUAL handler. Look for `Hello, DATAVERSE` in Output → SSSL.


VS Code editing support for `.sssl` source. This is a locally installable, unpublished developer extension, not a separate Balatro mod. No JavaScript is needed by SSSL inside Balatro; the extension host uses JavaScript only for VS Code tooling. The bundled compiler is the exact Lua implementation shipped in DATAVERSE's SSSL component.

## Install
1. Use desktop VS Code 1.85 or newer. From Extensions, choose **Install from VSIX...** and select `SSSL_Language_Support-1.0.3.vsix`. Alternatively use `code --install-extension <path-to-vsix>`.
2. Open a `.sssl` file. Syntax highlighting, bracket pairing, completions, snippets and the default language icon are available without a Lua executable. The icon is a language fallback; themes with their own mapping or disabled language icons can override it.
3. For compilation and offline execution, select a trusted standalone Lua executable. Lua 5.5 is the recommended target; Lua 5.1-5.4 and LuaJIT are also compatibility targets. Only Lua 5.4 was tested for this distribution. Run **SSSL: Configure Lua Executable** in the command palette, select the trusted executable and confirm. The offline probe must pass before settings are changed. Alternatively, open user settings JSON and set `"sssl.luaExecutable": "C:\\path\\to\\lua.exe"` using your real executable path. Do not set this to Code.exe, Balatro.exe or love.exe. The user-configured executable is trusted code. The extension will not use a workspace-provided executable or spawn a shell. In a restricted workspace, execution and compiler diagnostics are disabled. No Lua runtime is bundled.
4. Open the command palette and select **SSSL: Compile Current Program**, **SSSL: Run MANUAL Handler (Offline)** or **SSSL: Show Bytecode Listing**. Results appear in Output > SSSL. The editor title bar also has compile and offline run controls. Hover over any of the 24 built-in functions to see its signature and description. Run **SSSL: Check Toolchain** to verify the configured Lua executable and offline compiler/runtime. The check reports the detected runtime family and, for LuaJIT, its version. It exercises arithmetic, built-in functions, text operations, assertions and loops. With the executable configured and workspace trusted, edits trigger debounced first-error compiler diagnostics; disable with `sssl.diagnosticsOnEdit`.

```sssl
PROGRAM Hello
WHEN MANUAL
    PRINT TEXT.CONCAT("Hello, ", TEXT.UPPER("dataverse"))
    PRINT MATH.POW(2, 10)
END
```

The Run command executes the current editor text, including unsaved edits, in the actual bounded SSSL VM with no game host, no card permissions, and only the MANUAL event. Native game reads and transfers intentionally fail. The listing is a textual compiler listing, not a VS Code debug adapter. Use the separate LÖVE Studio preview for breakpoint/step inspection. No live Balatro debugger, language server, automatic file association, marketplace publishing or cloud services are installed. Maximum input 16 KiB and external process timeout five seconds.

The provided Gemini artwork is used for the language icon and extension listing icon. The separate Windows ICO is not installed automatically; run Setup-SSSL-Windows.cmd in the extracted distribution for optional Explorer registration. Existing default apps are preserved.

## Validation status
The compiler bridge ran real Lua 5.4 subprocesses in a test-only CLI shim, and VS Code callbacks were checked against mocked APIs. The VSIX is structurally packaged and inspected, but actual VS Code installation, Windows Explorer, Lua 5.5/5.1-5.3, LuaJIT and LÖVE live rendering have not been tested here.
