<div align="center">

<img src="docs/icon.png" width="128" height="128" alt="CatNest Icon" />

# CatNest

**Pixel Desktop Pet Companion Built With Native Swift And AppKit For macOS**

![Platform](https://img.shields.io/badge/Platform-macOS%2013%2B-blue?style=flat-square)
![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange?style=flat-square)
![Release](https://img.shields.io/badge/Release-v0.9.7-blue?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)

[简体中文](readme.zh-cn.md) · [Changelog](changelog.md) · [Security Policy](security.md) · [MIT License](license)

[AMFI World](https://amfi-disable.github.io/) · [AMFI Studio](https://amfi-disable.github.io/#studio)

</div>

---

## Feature Showcase

**CatNest** lives above your macOS Dock and window edges without requiring Accessibility or Screen Recording permissions. Built purely with Swift and AppKit, it pairs zero-dependency native performance with an interactive multi-pet household, smart workflow awareness (Calm Corner / Auto-Hide during meetings, presentations, and fullscreen gaming), Low Power Mode throttling, emotional & social cat intelligence, Genetics 2.0, wearable accessories, room themes, a Collection & Family Tree panel, portable save codes, and optional synthesized sound cues.

### Interactive Panels And Economy

Right-click any pet (or use the menu bar pawprint icon) to check needs, bond level, and personality traits, or open the **Fish Shop** to upgrade your room and redeem promo codes.

<table>
  <tr>
    <td align="center" width="42%">
      <img src="docs/panel.png" width="260" alt="Right-click Cat Info Panel" /><br />
      <sub><strong>Cat Info Panel</strong> — Needs, Bond Hearts, Actions, And Redeem</sub>
    </td>
    <td align="center" width="58%">
      <img src="docs/shop.png" width="380" alt="Fish Shop Panel" /><br />
      <sub><strong>Fish Shop</strong> — Auto Feeder, Water Tank, Cat Tree, Treats, Toys, And Puppies</sub>
    </td>
  </tr>
</table>

### Cats, Coats, And Cat Tree

Kittens grow through life stages, inherit coat genetics and personalities, and there is no limit on cats (each pair has at most 2 kittens, and close relatives never breed; dogs are capped at 4). Spend fish treats to build a 7-piece **Cat Tree** where cats climb, scratch, nap in the hammock, or hide in the condo.

![Cat Sprites, Coats, And Growth Stages](docs/cats.png)

<p align="center">
  <img src="docs/tree.png" width="420" alt="Seven-Piece Cat Tree Progression" />
</p>

### Dogs And Meadow Walks

Adopt puppies from the **Fish Shop** across six breeds (**Pomeranian**, **Shiba Inu**, **Husky**, **Corgi**, **Bichon**, and **Dachshund**). Dogs roam the Dock beside your cats and sit holding a leash when they want to go outside—click to open the interactive meadow walk window, throw the ball, pet your dog, and collect bonus fish treats.

<p align="center">
  <img src="docs/walk-demo.gif" width="600" alt="Animated Meadow Walk Demo" />
</p>

![Six Dog Breeds And Poses](docs/dogs.png)

### Toys, Care, And Persistence

| Feature | Details |
| :--- | :--- |
| **Dock And Window Physics** | Walks, naps, grooms, bats at the cursor, and leaps onto active window edges above the Dock |
| **Zero Permissions** | No Screen Recording or Accessibility permissions required; local saves stored in `~/Library/Application Support/CatNest/` |
| **Toys And Care** | 10 unlockable physics-driven toys, a toy cabinet, daily cat treats, catnip, Auto Feeder (up to 25 bowls), and Big Water Tank |
| **Homes And Playhouse** | Every pet has a place to sleep, homes can be upgraded without taking extra space, and all pets can climb and slide in a shared Playhouse |
| **Pet Sitter** | Pay fish treats and a sitter keeps a pet fed for 7 days: 50 for a cat, snake, bird or hamster, 100 for a dog or tiger |
| **Calm Mode** | One menu switch lines the buildings up along both sides, puts toys away, mutes sounds, and keeps every pet awake but quiet at its own place. Turning it off puts everything back. An optional study timer (25 + 5 minutes) lives inside it |
| **Stray Visits And Updates** | Periodic stray cat visits you can feed or adopt, kinship breeding protection, low-CPU sticky windows, and one-click GitHub update reminders |
| **Localization** | English, Simplified Chinese, and Traditional Chinese built in, plus a 9-step first-run tutorial and cat diary |

<p align="center">
  <img src="docs/toys.png" width="560" alt="Unlockable Physics Toys" />
</p>

---

## Mobile Web App

CatNest also includes an iPhone-ready **Progressive Web App (PWA)** under [`web/`](web/) for mobile browsers and Home Screen installation. It features touch-first sanctuary controls, the 7-piece Cat Tree, Meadow Walk fetch mini-game, Fish Shop, Tidy Mode, EN/SC/TC localization, offline Service Worker caching, and portable `CN1:` save codes compatible with desktop CatNest.

---

## Installation

### Via Homebrew Tap (Recommended)

```bash
brew tap AMFI-Disable/tap
brew install --cask catnest
```

### Quick Shell Installer

Review [`install.sh`](install.sh) before running the automated release installer:

```bash
curl -fsSL https://raw.githubusercontent.com/BigBrainDevBros/CatNest/main/install.sh | bash
```

### Manual Release Installation

Download verified release builds from [GitHub Releases](https://github.com/BigBrainDevBros/CatNest/releases) and verify the SHA-256 checksum before extracting:

```bash
shasum -a 256 CatNest-0.9.7.zip
```

Because this is an unnotarized open-source build signed ad-hoc, macOS Gatekeeper quarantines downloaded bundles by default:

```bash
xattr -dr com.apple.quarantine /Applications/CatNest.app
```

Alternatively, open **System Settings > Privacy & Security** and click **Open Anyway**.

### Windows (Testing)

A Windows build lives on the `windows` branch and is not released yet. Every push to that branch is compiled on Windows by GitHub Actions: open [Actions - Windows build](https://github.com/BigBrainDevBros/CatNest/actions/workflows/windows.yml), pick the latest green run, and download the `CatNest-windows` artifact. Unzip it and run `CatNest.exe` (SmartScreen: **More info > Run anyway**). Requires 64-bit Windows 10 or 11.

---

## Privacy And Anonymous Install Count

CatNest keeps your cats and save file on your Mac. It goes online for two things only:

- **Update check**: every 6 hours it asks GitHub for the latest release version.
- **Anonymous install count**: once a day it sends a random ID made on first launch, the CatNest version, and `mac`. No names, no save data, no computer or account details. This is how we know how many people use CatNest. Turn it off in **Settings > General > Send Anonymous Install Count**, and nothing more is sent.

## Building From Source

Requires macOS 13 or later with Xcode or Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/BigBrainDevBros/CatNest.git
cd CatNest
swift run
```

Package a universal `.app` bundle using the build script:

```bash
./scripts/build-app.sh
```

See [Gameplay And Developer Guide](docs/guide.md) ([简体中文](docs/guide.zh-cn.md)) for the full gameplay manual, debug flags, and source file map.
