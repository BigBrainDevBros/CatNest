# Changelog

All notable changes, features, and fixes for this project are documented in this file.

---

## [Unreleased]

### Added

- **First-Run Interactive Tutorial**: Added a pixel bubble tutorial guiding new users through the cat, food bowl, water fountain, treat shelf, and toy cabinet with English, Simplified Chinese, and Traditional Chinese localization (`Sources/CatNest/Tutorial.swift`).
- **Personalities And Favorite Toys**: Added two inherited or random personality traits per cat and favorite toy discovery after repeated play (`Sources/CatNest/Journal.swift`, `Sources/CatNest/AppGameplay.swift`).
- **Fish Treats And Toy Unlocks**: Added fish treat rewards earned through companionship, play, milestones, and cat treats to unlock locked toys on the cabinet shelf (`Sources/CatNest/AppGameplay.swift`, `Sources/CatNest/Playroom.swift`).
- **Menu Bar Cat Diary**: Added a persistent cat diary tracking recent play, treats, social interactions, growth milestones, and departures (`Sources/CatNest/Journal.swift`, `Sources/CatNest/StatusBarController.swift`).
- **Desktop Reactions And Planet Meow Departure**: Added reactions to fast typing, user idle periods, and hourly stretches, plus an animated UFO departure sequence triggered when the owner is active at the computer (`Sources/CatNest/Departure.swift`, `Sources/CatNest/AppGameplay.swift`).
- **Repository Documentation And Security Policy**: Added bilingual `readme.md` and `readme.zh-cn.md`, `security.md`, and lowercase `license` aligned with workspace standards.

- **Buy Cat Treats With Fish**: Clicking the empty treat shelf spends 30 fish treats on one cat treat, and a new menu bar item restocks the shelf to three; a note explains when fish treats run short (`Sources/CatNest/Treats.swift`, `Sources/CatNest/AppGameplay.swift`, `Sources/CatNest/StatusBarController.swift`).

- **Fish Shop**: A menu bar Fish Shop panel with six items (auto feeder, water tank, cat tree, treat, catnip, toy unlock), showing levels, prices, and how many fish treats are still missing (`Sources/CatNest/ShopPanel.swift`, `Sources/CatNest/AppShop.swift`).
- **Auto Feeder And Water Tank Upgrades**: A five-level feeder hopper that refills the empty bowl from storage (4 to 25 bowls) and a three-level water tank that grows the fountain (`Sources/CatNest/Feeder.swift`).
- **Cat Tree**: A seven-piece draggable cat tree with platforms, condo, hammock, lookout, bed, top throne, scratching post, and swinging pom-pom; cats climb, bump each other, hide in the condo, nap, scratch, bat the ball, swat down, and can be dropped onto any spot by mouse (`Sources/CatNest/CatTree.swift`, `Sources/CatNest/CatTreeBehavior.swift`).
- **Catnip**: Sprinkling catnip from the shop makes every cat roll, spin, hop, and purr, with a three-minute cooldown (`Sources/CatNest/AppShop.swift`).

- **Dogs And Walks**: Six randomly rolled dog breeds with several coats each, adopted from the Fish Shop. Dogs wander the Dock, wait with their leash when they want to go out, and are walked in a scrolling meadow window where they sniff flowers, chase butterflies, fetch a thrown ball and find fish treats (`Sources/CatNest/DogArt.swift`, `Sources/CatNest/Dog.swift`, `Sources/CatNest/WalkPanel.swift`, `Sources/CatNest/DogPanel.swift`, `Sources/CatNest/AppDog.swift`).
- **Household Limit**: Up to 6 pets in total and at most 4 of each kind; adoption and kittens stop when the home is full.
- **Windows Port (Testing)**: Shared gameplay code now builds on Windows through a small AppKit look-alike layer (`WinKit.swift`, `WinWindows.swift`, `WinSystem.swift`) over a Win32 backend with layered windows, a tray icon menu, taskbar ground, and raw-input key counting (`WinBackend.swift`). GitHub Actions builds `CatNest-windows.zip` on the `windows` branch, and `scripts/check-windows.sh` typechecks the Windows code on a Mac.
- **Hand Feeding**: Drag kibble out of the food bowl and drop it on a cat to hand-feed it, or toss it on the floor for the nearest cat; hungry cats gain bond from hand feeding (`Sources/CatNest/Feeder.swift`, `Sources/CatNest/Treats.swift`, `Sources/CatNest/CatActs.swift`).

### Removed

- **Planet Meow Departure**: Cats no longer leave for Planet Meow. Old saves that mention departed cats still load.

### Changed

- **Platform Neutral Core**: Timers, delays, idle time, logging, launch options, and window info moved out of AppKit-only code so both platforms share them (`Platform.swift`, `LaunchOptions.swift`, `Log.swift`, `WindowInfo.swift`, `PixelInput.swift`, `MenuInfo.swift`, `AppDelegateMac.swift`).
- **Standardized `.gitignore` Architecture**: Organized `.gitignore` into explicit whitelist and ignored artifact sections aligned with workspace standards (`.gitignore`).
- **Breeding Pacing And Litter Limits**: Adjusted kitten breeding cooldowns and capped each cat at two kittens over its lifetime while updating build packaging metadata to `0.5.2` (`Sources/CatNest/CatInteract.swift`, `scripts/build-app.sh`).
- **Version 0.5.3**: Build packaging metadata updated to `0.5.3` (`scripts/build-app.sh`).
- **Version 0.5.4**: Build packaging metadata updated to `0.5.4` (`scripts/build-app.sh`).
- **Shop In The Cat Panel (0.5.5)**: The right-click cat panel gains a full-width Fish Shop button that opens the shop above the cat; build packaging metadata updated to `0.5.5` (`Sources/CatNest/InfoPanel.swift`, `scripts/build-app.sh`).
