# Release channels and publishing

> **Launch day, without accidentally launching the private build.** Use the public stable repository for reviewed releases and keep personal development genuinely private. Follow the rights and QA gates below.

**This archive: 1.0.3 / stable.** Core language and VM: 1.0.0. The public stable line is 1.0.3; personal development starts at 1.0.4-dev.1 (extension numeric version 1.0.4). Both share the same extension identifier; install only one. To switch back, uninstall the current extension and install the chosen VSIX. Windows Explorer registration is shared and optional; use the stable setup, not two registrations. The stable preview keeps its old save identity; the personal dev preview has a new isolated identity. Neither changes Balatro's native save schema. Development changes are not automatically merged or published.

## Before publishing (owner review required)

- Review the proposed MIT LICENSE for source and documentation. Confirm you own or have permission to license all included code and docs. Confirm redistribution rights and explicit reuse terms for the Gemini PNG/ICO artwork; see ASSET-NOTICE.md. Do not publish until this review is complete.
- Verify the GitHub CI matrix after uploading; it is newly added and has not run on GitHub here. Run the real VS Code and Windows setup tests and your Lua 5.5 executable check. Keep RC8/live game acceptance separate. If those checks are incomplete, describe the release as an offline-tested standalone candidate rather than certified game support.
- Review the actual archive and repository contents for private information. No credentials or personal developer material belong in public releases.

## Public repository (suggested name: SSSL)

Create a new empty public repository only after the rights review, with no generated README/license. Extract the **stable** archive and open its inner folder in VS Code. From its PowerShell terminal:

```powershell
git init -b main
git add --all
git status
git diff --cached --stat
git commit -m "SSSL v1.0.3 COMMUNITY"
git remote add origin https://github.com/YOUR-ACCOUNT/SSSL.git
git push -u origin main
```

Replace YOUR-ACCOUNT with your actual account; use GitHub authentication. Do not paste access tokens into the command or repository. Review staged files before committing; `.gitignore` excludes generated VSIX/ZIP, local configs and saves, but it is not a security scanner. Wait for the Actions tests to finish. After QA and approval, `git tag -a v1.0.3 -m "SSSL v1.0.3 COMMUNITY"` and `git push origin v1.0.3`. In GitHub Releases, draft a release for that tag, paste the notes in GITHUB-RELEASE.md, and upload the stable ZIP, SHA-256 file, and VSIX from the stable ZIP. Publish only after verifying the release contents. If checks are unresolved, mark it as a prerelease and describe the gaps.

## Personal development (suggested separate PRIVATE repository: SSSL-Dev)

Use a separate local folder and, if desired, a separately created **private** GitHub repository. Do not push personal work to a public `dev` branch (all branches in a public repository are public). Do not create a public fork for private work. Initialize from the personal dev archive using `git init -b dev`, inspect staged files, commit, and add the private repository's actual URL only after confirming its visibility. Keep secrets outside source control even in private repositories. Promote only reviewed changes into stable, using a new public patch version and tested artifacts; never copy private configuration wholesale. Personal source is not automatically private simply because of its filename.

## Build and verify locally

Python 3.10+ and Node 18+ are development-only requirements; no new game dependencies. From the distribution root:

```powershell
python tests/runtime_matrix.py 'C:\path\to\lua55.exe'
python tools/build_distribution.py --output dist
```

The packager uses an explicit file allowlist, checks core hashes and bundled compiler copies, rebuilds the VSIX, verifies ZIP entries, and writes a SHA-256 sidecar. Review changes to release-files.txt and release.json intentionally. This process does not run native game or Windows registration tests, does not publish, and does not certify the CI workflow. Use `Get-FileHash -Algorithm SHA256` to check a downloaded release against the published checksum. A checksum detects corruption, not publisher identity. The proposed MIT license is not a substitute for rights clearance.
