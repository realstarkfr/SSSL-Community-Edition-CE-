# Security and responsible reporting

> **Protect the crew.** Found a security issue? Use a private reporting route rather than a public bug thread. The technical scope and reporting requirements follow.

The interpreter accepts untrusted SSSL source; the Lua host, external Lua executable, native mod code, and VS Code extension are trusted components. Offline execution has no game host. Do not use SSSL as an isolation boundary for malicious Lua mods. Please use the repository's private vulnerability reporting feature if enabled, or contact the maintainer privately through an agreed channel. Do not post secrets, save files, private code or exploitable details in public issues. Include the version, a minimal reproducible example, impact and relevant sanitized output. No guaranteed response time or formal security audit is promised.
