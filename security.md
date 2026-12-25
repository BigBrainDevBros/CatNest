# Security Policy

## Supported Versions

Only the latest release of `CatNest` is actively supported with security updates and compatibility patches.

| Version | Supported |
| :--- | :--- |
| Latest Release | Yes |
| Older Releases | No |

## Reporting A Vulnerability

If you discover a security vulnerability or unintended data exposure in `CatNest`, please do **not** open a public issue.

Instead, report it privately through one of the following channels:

- **GitHub Security Advisories**: Open a private security advisory on `https://github.com/BigBrainDevBros/CatNest/security/advisories/new`.
- **Direct Email**: Contact `evengao6688@gmail.com` with reproduction steps, affected environment details, and impact summary.

## What CatNest Sends Over The Network

- **Update check** (`Sources/CatNest/app/updater.swift`): reads `https://api.github.com/repos/BigBrainDevBros/CatNest/releases/latest` every 6 hours.
- **Online promo codes** (`Sources/CatNest/save/promoonline.swift`): only when a typed code is not one of the codes built into the app, a `GET` reads the salted SHA-256 digests of the active codes from the same Supabase project. The typed code is never sent; it is checked on your Mac. Plain-text codes are stored nowhere.
- **Anonymous install count** (`Sources/CatNest/app/usagestats.swift`): at most once a day, a `POST` to a Supabase `ping` function with a random UUID created on first launch, the app version and `mac`. The key in the app is a public publishable key that can only call `ping`; it cannot read any stored rows. The ID lives in the app's preferences, not in the save file, so save codes never carry it. It is off once **Settings > General > Send Anonymous Install Count** is unchecked, and it never runs from a development build.
