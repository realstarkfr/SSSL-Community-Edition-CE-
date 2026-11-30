# Join the crew 🚀

The DATAVERSE has room for curious beginners, Lua wizards, documentation heroes, and bug hunters. Small contributions count. A good bug report is a feature in disguise.

## Pick a quest

- **First contact:** Improve a tutorial or add a tiny offline example.
- **Bug hunter:** Reproduce a problem with a minimal SSSL program and a regression test.
- **Toolsmith:** Improve the CLI, VS Code tools or Developer Studio.
- **Systems engineer:** Discuss compiler, scheduler or native integration changes before altering contracts.

## The launch rules

SSSL is a standalone, Lua-based event language. Keep the ten runtime modules compatible with Lua 5.1-style syntax and LuaJIT; prefer pure Lua and bounded operations. Do not add arbitrary host execution, new gameplay dependencies, automatic transfer dispatch or unsafe native hooks. Preserve the existing schema and source/package contracts. Discuss breaking changes before proposing them.

Run `python tests/runtime_matrix.py /absolute/path/to/lua` (Python and Node are optional development dependencies); add regression cases for bug fixes. Build with `python tools/build_distribution.py --output dist`. The release manifest intentionally rejects core changes until the hashes are explicitly reviewed and updated. If you change the compiler or CLI, synchronize the bundled extension copies and rerun tests. Do not commit local settings, personal data, save files, RC8 source, generated ZIPs or VSIX files. Submit focused pull requests with test results and runtime versions. Ensure you have the rights to contribute your changes under the repository's approved license.


Use the pull request template. Explain the why, show the test evidence, and be kind to fellow contributors. No live-host compatibility claims without real-host evidence.
