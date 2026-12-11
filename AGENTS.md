# Agent Guidelines For CatNest

Follow the canonical organization rules in `BigBrainDevBros/.github` (`template.md` and `check.md`).

## Core Invariants

- **Native Local-First Companion**: Pure Swift + AppKit macOS desktop pet with local saves and zero telemetry; keep macOS and Windows parity clean without breaking `swift test`.
- **Naming Exceptions**: Keep new files lowercase under `sources/catnestmain/`, `tests/`, and `scripts/` (`Package.swift`, `AGENTS.md`, `.github/CODEOWNERS`, and legacy `Sources/CatNest/` exempt).
- **Release & Gatekeeper Policy**: Never embed direct `.zip`/`.dmg` download links in Markdown; route installs through Homebrew (`AMFI-Disable/tap`) or GitHub Releases with SHA-256 verification.

## Local Verification Commands

```bash
swift build
swift test
python3 scripts/check-repository.py
bash -n install.sh && bash -n scripts/build-app.sh
```
