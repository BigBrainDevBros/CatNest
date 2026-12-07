<div align="center">

# CatNest

**Pixel Desktop Cat Companion Built With Native Swift And AppKit For macOS**

![Platform](https://img.shields.io/badge/Platform-macOS%2013%2B-blue?style=flat-square)
![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange?style=flat-square)
![Release](https://img.shields.io/badge/Release-v0.6.2-blue?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)

[中文文档](readme.zh-cn.md) · [Changelog](changelog.md) · [Security Policy](security.md) · [MIT License](license)

</div>

---

## Key Features

- **Dock And Window Playground**: Walks, naps, grooms, and leaps onto active window edges above the macOS Dock without requiring Accessibility or Screen Recording permissions.
- **Zero External Dependencies**: Written purely in Swift and AppKit using system frameworks, with localized English, Simplified Chinese, and Traditional Chinese interfaces.
- **Interactive Toys And Care**: Includes a food bowl, water fountain, daily cat treats (buy extras with fish treats, 30 each), ten unlockable physics-driven toys, a toy cabinet, and persistent local saves (`~/Library/Application Support/CatNest/`).
- **Fish Shop, Auto Feeder, And Cat Tree**: Spend fish treats in the menu bar Fish Shop on an upgradable auto feeder (up to 25 stored bowls), a bigger water tank, catnip, treats, toy unlocks, and a seven-piece cat tree that gets pricier with each piece. Cats hop level to level, bump each other off spots, hide in the condo, nap in the hammock, scratch the post, bat the pom-pom, and you can drag cats onto any platform or into the condo.
- **Growth, Personalities, And Multi-Cat Households**: Supports kittens growing through life stages, inherited coat genetics and personalities, a cat diary, and a nine-step first-run tutorial.

---

## Installation

### Via GitHub Releases

Download verified release builds from [GitHub Releases](https://github.com/BigBrainDevBros/CatNest/releases) and verify the SHA-256 checksum before extracting:

```bash
shasum -a 256 CatNest-0.6.2.zip
```

Because this is an unnotarized open-source build signed ad-hoc, macOS Gatekeeper quarantines downloaded bundles by default:

```bash
xattr -dr com.apple.quarantine /Applications/CatNest.app
```

Alternatively, open **System Settings > Privacy & Security** and click **Open Anyway**.

### Quick Shell Installer

Review [`install.sh`](install.sh) before running the automated release installer:

```bash
curl -fsSL https://raw.githubusercontent.com/BigBrainDevBros/CatNest/main/install.sh | bash
```

### Dogs And Walks

Adopt puppies from the Fish Shop. Each one has a random breed and coat: Pomeranian, Shiba Inu, Husky, Corgi, Bichon or Dachshund. Dogs live on the Dock beside the cats. When a dog wants to go out it sits holding its leash; click it to open a meadow window and walk it. While you walk, it sniffs flowers, chases butterflies and fetches the ball you throw, and you can pick up fish treats along the way. A home can have up to 6 pets, with at most 4 cats and at most 4 dogs.

### Windows (Testing)

A Windows build lives on the `windows` branch and is not released yet. Every push to that branch is compiled on Windows by GitHub Actions: open [Actions → Windows build](https://github.com/BigBrainDevBros/CatNest/actions/workflows/windows.yml), pick the latest green run, and download the `CatNest-windows` artifact. Unzip it and run `CatNest.exe` (SmartScreen: **More info → Run anyway**). Requires 64-bit Windows 10 or 11. The cat walks on the taskbar, and a paw icon in the notification area opens the menu.

---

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

See [readme.zh-cn.md](readme.zh-cn.md) for the full gameplay manual, debug flags, and source file map.
