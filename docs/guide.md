# CatNest Gameplay And Developer Guide

English | [简体中文](guide.zh-cn.md) | [Back To Home](../readme.md)

## Gameplay

When you open CatNest for the first time, a 9-step tutorial walks you through the cat, food bowl, water dispenser, treat shelf, and toy cabinet. You can skip it at any time or replay it from the menu bar paw icon (`Tutorial`).

- **Menu Bar Paw Icon**: Shows your cat's name, coat, companion time, and time until the next growth stage. Includes quick actions to refill food/water, hide/show, or quit.
- **Right-Click Info Panel**: Right-click a cat for its portrait, name, stage, companion progress, feeding log, and buttons to rename, play, go home or hide. Right-click an object to hide it. Everything else is in the paw menu.
- **Click**: Pet the cat (shows hearts; wakes sleeping cats).
- **Drag**: Pick up the cat by the scruff and drop it (flicking adds momentum).
- **Autonomous Behavior**: Cats walk, sit, groom, loaf, and sleep above the Dock, occasionally hopping onto the top edge of the frontmost window.
- **Growth**: Grows into a kitten after 10 companion hours and an adult cat after 40 hours.
- **Fullscreen Handling**: Drops to the bottom of the screen when an app enters fullscreen and hops back onto the Dock when exiting.

### More Interactions

- **Press And Hold**: Strokes the cat continuously, raising mood.
- **Scroll Wheel Over Cat**: Belly rub interaction.
- **Shake While Holding**: Makes the cat dizzy with stars upon release.
- **Fast Mouse Movement Nearby**: Cat pounces toward the cursor.

### Multiple Cats And Kittens

- Click **Adopt Cat** in the panel to adopt another cat. Each cat has its own name, coat, sex, state, and bond level.
- Each cat's first rename is free via the **Rename** button (up to 12 characters). To rename again, buy a **Rename Card** in the shop (50 fish each, one per rename).
- Two adult cats of opposite sexes that rub against each other 5 times (while fed and in good mood) can have a kitten with inherited coat traits and slight random variation.

## Tidy Up

**Tidy Up Homes & Toys** in the paw menu lines the buildings up along both sides, spaces out hanging homes, and puts the toys on the desktop into the cabinet. A toy a pet is using goes in when the pet is done. The new layout stays; pets keep playing as usual.

## Calm Mode

The paw menu (tray menu on Windows) has one **Calm Mode** submenu:

- **Calm Mode On**: Buildings move to both sides, toys go into the cabinet, every pet goes to sleep at its own place (cats still get up when hungry or thirsty), and sounds are muted. Turn it off and everything goes back where it was. It stays on after a restart.
- **Study Timer (25 + 5 min)**: A wooden clock drops from the top-right corner and Calm Mode starts. Shake or click the clock to begin 25 minutes of study. Each finished round earns 15 fish treats.
- **Breaks**: Everything goes back and pets play for 5 minutes, unless you turned Calm Mode on yourself; then it stays calm. Pausing keeps the desktop as it is.
- **Stopping**: Click **Study Timer** again to put away only the clock. Turning Calm Mode off also stops the timer.

Meetings, presentations, fullscreen games, quiet hours and app rules (Settings > Focus) can still calm pets automatically. That never moves anything on your desktop.

## Fish Shop And Progression

- Earn fish by petting, feeding, and spending companion time with your cats.
- Spend fish in the **Fish Shop** to upgrade the Auto Feeder, Big Water Tank, Cat Tree, Cat Treats, Catnip, and unlock new toys.
- The shop is sorted into tabs: **All**, **Cats**, **Dogs**, **Small Pets** (snakes, birds, hamsters, tigers), **Fish Tank**, **Toys**, and **Room** (Fullscreen Room decorations). Each pet sits next to its home. Upgrades for a home show up once you have that home.
- **Redeem Codes**: Enter gift codes in the panel's **Redeem** dialog for bonus fish or special items.

## Source Map (`Sources/CatNest/`)

- `app/appdelegate.swift`: Menu bar status item, panel lifecycle, and global hotkeys.
- `CatWindow.swift` / `cats/catcontroller.swift`: Transparent overlay window, physics, and autonomous state machine.
- `CatArtist.swift` / `cats/coat.swift`: Procedural pixel-art cat renderer and coat genetics.
- `InfoPanelView.swift`: Right-click status panel, progress bars, and action buttons.
- `ShopView.swift`: Fish Shop UI and upgrades.
- `app/l10n.swift`: English, Simplified Chinese, and Traditional Chinese localization.
- `app/devtools.swift`: CLI preview generators (`--panel-preview`, `--shop-preview`, `--iconset`).

## Packaging As An App Bundle

Run `./scripts/build-app.sh` on macOS to compile a universal `.app` bundle.
