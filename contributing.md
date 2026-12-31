# Contributing To CatNest

CatNest is built by BigBrainDevBros. These are the rules every change follows, for people and for coding agents.

## Branches And Pull Requests

- Work on a branch and open a pull request into `main`. Do not push to `main` directly.
- A pull request merges only when both checks are green: CI (macOS build and tests) and Windows build.
- Shared code must still compile for Windows. Run `scripts/check-windows.sh` on a Mac before you push. The guard for Mac-only code is `#if canImport(AppKit) && !WINSHIM`.

## Commit Messages

`type: word word word` (a lowercase type and exactly three lowercase words), for example `feat: add fish tank` or `fix: stray cat spawn`. Types: `feat`, `fix`, `docs`, `test`, `ci`, `chore`, `refactor`, `perf`, `style`.

## Source Layout

| Folder | What lives there |
| --- | --- |
| `Sources/CatNest/app/` | App start-up, menu bar, updater, settings that span features (`appdelegate*.swift`, `app*.swift`) |
| `Sources/CatNest/cats/` | Cat behaviour, needs, art, genetics (`coat.swift`, `kinship.swift`), journal |
| `Sources/CatNest/dogs/` | Dogs and the dog house |
| `Sources/CatNest/snakes/` | Pet snakes |
| `Sources/CatNest/aquarium/` | Fish tank |
| `Sources/CatNest/study/` | Study timer and companion clock |
| `Sources/CatNest/world/` | Ground, toys, feeder, treats, playroom, full-screen room |
| `Sources/CatNest/ui/` | Panels shared by several features |
| `Sources/CatNest/save/` | Save file, save codes, promo codes, give-away |
| `Sources/CatNest/platform/` | Windows shim (`win*.swift`), windows and input |

- File names are lowercase with no separators, for example `catbehavior.swift`. `scripts/check-repository.py` enforces this in CI.
- Keep a file under 900 lines; split it by feature before that (CI fails above 900). Aim for 600.
- Put a new file in the folder of the feature it belongs to. SwiftPM picks up every file under `Sources/CatNest`, so no build settings change.

## Save Files

- Every new field in `SaveData` is optional or has a default, and is read with `decodeIfPresent`, so older saves keep loading.
- Add a case to `tests/catnesttests/savecompattests.swift` when you change what is saved.
- The web app (`web/`) reads and writes the same saves. `tests/fixtures/` holds codes made by each side for the other to read: `tests/catnesttests/websavetests.swift` and `scripts/check-web.mjs` fail when they are stale and say how to regenerate them. Never regenerate `legacy-web-codes.json`.

## Versions And Releases

- A normal release adds 0.0.1 (0.8.1 to 0.8.2). Only a very large change, like the 0.5.0 personality and journal update, adds 0.1.0.
- Release by pushing a tag `vX.Y.Z` after the version bump commit is on `main`. The Release workflow builds the app and uploads `CatNest.zip` with its SHA-256.
- The in-app updater checks the SHA-256 GitHub reports for `CatNest.zip` before it installs anything.

## Tests

```bash
swift build && swift test
python3 scripts/check-repository.py
node scripts/check-web.mjs
bash scripts/check-windows.sh
```
