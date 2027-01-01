# Changelog

All notable changes, features, and fixes for this project are documented in this file.

---

## [Unreleased]

---

## [0.9.8] - 2027-01-01

### Added

- **Tidy Up (`Sources/CatNest/world/roomlayout.swift`, `Sources/CatNest/app/appmenu.swift`)**: "Tidy Up Homes & Toys" (整理房子和玩具) in the paw menu lines up every home and building and puts the toys on the desktop into the cabinet in one click. A toy in use goes in when the pet is done. The new layout stays, and pets keep playing.

### Changed

- **Calm Mode Puts Pets To Sleep (`Sources/CatNest/world/neatbeds.swift`, `Sources/CatNest/world/neatmode.swift`)**: Turning on Calm Mode or studying with the timer sends every pet to its own place to sleep until it ends. Cats still get up to eat or drink. Automatic calm (Settings > Focus) works as before.

### Fixed

- **Complete Pet Panels (`Sources/CatNest/app/apppetpanels.swift`, `Sources/CatNest/ui/infopanel.swift`)**: Right-clicking the fish tank opens its panel again instead of a two-line menu, and clicking a fish, jellyfish, axolotl, turtle or orca there opens its own card. Right-clicking a dog house, cat tree, cage or other home lists the pets inside, so a dog or cat asleep out of sight can still be opened. Dog panels add energy, mood, days at home, treats and brushing; bird and hamster panels add their color; tiger panels add the count at home. Bars show percentages, long names fit, and open panels stay up to date. The Collection lists every pet's breed, species or color.

---

## [0.9.7] - 2026-12-31

### Changed

- **One Calm Mode (`Sources/CatNest/app/appcalm.swift`, `Sources/CatNest/app/appmenu.swift`)**: Study, Tidy Mode and Calm Mode are now one Calm Mode (安静模式) with one submenu in the menu bar and the Windows tray. Turning it on tidies the desktop, keeps pets quiet at their own places and mutes sounds; turning it off puts everything back. The study timer is an option inside it. Breaks relax the mode unless you turned it on yourself, pausing keeps it calm, and stopping the timer leaves a mode you turned on yourself running. Automatic calm (Settings > Focus) works as before and never moves anything.
- **Saves (`Sources/CatNest/save/savestore.swift`)**: Saves with Tidy Mode or Calm Mode on open with the merged mode on. `tidyMode` is still read (older versions and the web app write it) but no longer written.
- **Fish Shop Tabs By Pet (`Sources/CatNest/ui/shoppanel.swift`, `web/ui.js`)**: The shop tabs are now All, Cats, Dogs, Small Pets, Fish Tank, Toys, and Room, so everything for one pet sits together. All lists items in the same order, with each pet next to its home. Prices and items are unchanged.
- **See-Through Mode (`Sources/CatNest/app/appmenu.swift`)**: Ghost Mode is now called See-Through Mode (通透模式) in the menu. It works the same, and the saved setting carries over.

### Removed

- The separate Study and Tidy Mode menu entries and the "Neat While Studying" switch. The study timer now always tidies.

### Fixed

- **Layout Lost After A Crash (`Sources/CatNest/app/appdelegate.swift`, `Sources/CatNest/world/roomlayout.swift`)**: Autosaves made while the desktop was tidied, or while the Fullscreen Room was open, stored the temporary positions. They now always store your own layout.
- **Save Codes Between Web And Desktop (`web/save.js`, `web/sim.js`, `web/ui.js`, `web/data.js`)**: Web saves now use the desktop save format, so the desktop app reads codes that contain cats, dogs, birds or hamsters from the web. Existing browser saves and copied codes are upgraded when they load.
- **Fish Payouts After Moving A Save (`web/sim.js`, `web/save.js`)**: The web now treats `fishClock` as a companion-clock reading, like the desktop. A desktop save no longer earns thousands of fish within a minute on the web.
- **Cats From The Desktop (`web/save.js`, `web/ui.js`)**: Desktop cats keep their life stage, bond, needs, accessory and parents on the web instead of showing as new kittens.

---

## [0.9.6] - 2026-12-25

### Added

- **Christmas Celebration Gift (`Sources/CatNest/app/appgift.swift`)**: Added the Christmas greeting ("Merry Christmas, guys! — From Even") with a festive 1,225-fish reward for each player (automatically topping up saves that already claimed the earlier 1,000-fish gift by +225 fish to keep the economy balanced).
- **Fish Shop Category Tabs (`Sources/CatNest/ui/shoppanel.swift`)**: Added All, Care, Pets, Homes, and Decor tabs for faster browsing, with snapshot-signature change detection to avoid redundant redraws.
- **Multi-Pet Collection View (`Sources/CatNest/ui/collectionpanel.swift`, `Sources/CatNest/app/apppanels.swift`)**: Expanded the Collection panel to display all household pets (cats, dogs, snakes, tigers, birds, hamsters, and aquarium creatures) alongside formatted progress counters.
- **Editable Quiet Hours And App Rules (`Sources/CatNest/ui/settingspanel.swift`)**: Added start/end time pickers for Quiet Hours and a removable custom app-rule list in Settings > Focus.

### Changed

- **Minimal Menu Bar (`Sources/CatNest/app/appmenu.swift`)**: Removed macOS menu items already managed in Settings, Shop, and Collection while preserving Windows tray toggles and the limited Santa Suit switch.
- **Unified Audio Settings (`Sources/CatNest/ui/settingspanel.swift`, `Sources/CatNest/app/apppanels.swift`, `Sources/CatNest/platform/audiocues.swift`, `Sources/CatNest/app/apppetcalls.swift`)**: Moved Pet Calls into Settings > Audio and enforced global silence checks across sound cues (with preview override).
- **Shared DeskPet Protocol (`Sources/CatNest/world/deskpet.swift`, `Sources/CatNest/world/playroom.swift`, `Sources/CatNest/world/gameloop.swift`)**: Unified common pet motion and drag queries across dogs, snakes, tigers, and critters, replacing per-frame array allocations with zero-allocation loops.
- **Performance And Disk I/O (`Sources/CatNest/app/appdelegate.swift`, `Sources/CatNest/save/savestore.swift`)**: Throttled background slow ticks while hidden or sleeping, stored and invalidated repeating timers cleanly on quit, and skipped redundant save writes when encoded bytes are unchanged.

### Fixed

- **Save Import Persistence (`Sources/CatNest/app/appdelegate.swift`, `Sources/CatNest/app/apppanels.swift`, `Sources/CatNest/ui/settingspanel.swift`)**: Guarded autosave and termination flushes after importing a save code so the imported save is not overwritten, and added a direct Restart Now action.
- **Low Power Dragging (`Sources/CatNest/world/playroom.swift`, `Sources/CatNest/world/gameloop.swift`)**: Kept smooth drag frame rates in Low Power Mode for all pets, toys, and the dog house.
- **Dead Settings Toggle (`Sources/CatNest/ui/settingspanel.swift`, `Sources/CatNest/app/apppanels.swift`)**: Removed the unused Immortal Mode toggle from Settings while preserving backward-compatible save decoding.

---

## [0.9.5] - 2026-12-24

### Changed

- **Fullscreen Room (`Sources/CatNest/world/roomspace.swift`, `Sources/CatNest/world/fullscreenroom.swift`)**: On macOS the room now opens in its own native full screen space instead of covering the desktop. Swipe between the room, the desktop and other apps. Pets stay in the room while you are elsewhere, and the paw menu offers a way back. Windows keeps the full-size window.

### Fixed

- Cats now hide with the other pets when "Hide in Fullscreen" or a workflow rule hides everyone.

---

## [0.9.4] - 2026-12-24

### Added

- **Pet Sitter (`Sources/CatNest/app/apppetsitter.swift`, `tests/catnesttests/petsittertests.swift`)**: Hire a sitter from the paw menu under Care & Play. For 7 days the sitter keeps that pet fed, and keeps cats watered. A cat, snake, bird or hamster costs 50 fish treats, a dog or tiger 100. Hire one at any time, extend early, or hire for everyone at once.

### Changed

- **Tidy Mode (`Sources/CatNest/world/neatmode.swift`, `Sources/CatNest/world/neatbeds.swift`)**: Pets no longer go to sleep when it turns on. They stay awake at their own places, sit, lie down, groom and look around, and only walk less. They sleep there when they are actually tired.

### Fixed

- "Go Home" for dogs and snakes walks them home again instead of letting them sleep on the spot.

---

## [0.9.3] - 2026-12-24

### Added

- **Limited Santa Suit (`Sources/CatNest/app/appgift.swift`, `Sources/CatNest/cats/accessories.swift`, `tests/catnesttests/santasuittests.swift`)**: Everyone who opens CatNest before January 7, 2027 gets one free Santa suit to keep. Cats wear it in every pose. Put it on or take it off for all cats from the paw menu under Display; their previous accessories come back when it is off. It is never for sale.

### Changed

- **Tidy Mode (`Sources/CatNest/world/neatbeds.swift`, `Sources/CatNest/world/playhouse.swift`)**: Every sleeping place now holds one pet. Extra cats sleep on the cat tree, then in the Playhouse; only when everything is full do pets sleep on the open floor, spaced apart. Outside Tidy Mode, dog beds and tiger dens also hold one pet each.
- **Fullscreen Room (`Sources/CatNest/world/fullscreenroom.swift`, `Sources/CatNest/platform/winorder.swift`)**: Other windows can now sit on top of the room, and switching apps no longer closes it. Click any visible part to bring it back to the front, or use the exit button to leave. It still closes when another app goes fullscreen on Mac.

### Fixed

- The study clock no longer covers the exit button of the room.

---

## [0.9.2] - 2026-12-24

### Added

- **Pet Calls (`Sources/CatNest/world/petcalls.swift`, `Sources/CatNest/app/apppetcalls.swift`, `Sources/CatNest/platform/winsound.swift`, `tests/catnesttests/petcalltests.swift`)**: Once in a while a pet meows, barks or chirps, always for a reason: no water, no food, hungry, wants a walk or feels lonely. A small bubble says why. Calls are at least 40 minutes apart, and silent at night, in calm mode and while studying. Turn them off in the paw menu under Display. Sounds are synthesized in code and work on Windows too.

---

## [0.9.1] - 2026-12-23

### Added

- **Hanging Bird Cage (`Sources/CatNest/world/pethomeart.swift`, `Sources/CatNest/world/pethome.swift`)**: The bird perch is now a cage that hangs from the top of the screen and takes no floor space. Upgrades you already bought carry over.
- **Hanging Branches (`Sources/CatNest/app/apphomes.swift`, `Sources/CatNest/critters/critter.swift`)**: Leafy branches grow down from the top of the screen and birds fly up to sit on them. The first is free with a bird, and the shop sells two more (100 and 150 fish).

### Changed

- **Simpler Right-Click (`Sources/CatNest/ui/infopanel.swift`, `Sources/CatNest/app/apptuck.swift`, `Sources/CatNest/app/appmenu.swift`)**: Right-click only shows what belongs to that pet or object. Shop, codes, food and water, toy cabinet, adopting a cat, size, hide all and quit are in the paw menu.

---

## [0.9.0] - 2026-12-23

### Added

- **Playhouse (`Sources/CatNest/world/playhouse.swift`, `Sources/CatNest/world/playguests.swift`, `Sources/CatNest/world/playhouseart.swift`, `tests/catnesttests/playhousetests.swift`)**: A small two-floor house in the shop (300 fish) that every pet can use. Cats, dogs and hamsters climb the ladder and come down the slide, birds fly up, and snakes and tigers play in the ball pit. It has 3 levels, for 2, 3 or 4 pets at once.
- **Tidy Mode (`Sources/CatNest/world/neatmode.swift`, `Sources/CatNest/world/roomlayout.swift`, `Sources/CatNest/world/tidyup.swift`, `tests/catnesttests/tidyuptests.swift`)**: A menu switch that stays on until you turn it off. Buildings move to both sides with even spacing, toys go into the cabinet, and every pet walks home. Turning it off puts everything back.
- **Homes For Dogs And Tigers (`Sources/CatNest/world/pethomeart.swift`, `Sources/CatNest/world/pethome.swift`)**: Tigers get a free den, and dogs that don't fit in the dog house get a free dog bed.
- **Home Upgrades (`Sources/CatNest/app/apphomes.swift`, `Sources/CatNest/world/pethomedecor.swift`)**: Every pet home can be upgraded to level 3 in the shop. It looks nicer and naps there lift the pet's mood a little more, and it takes no extra space.
- **Room Decorations (`Sources/CatNest/world/roomdecor.swift`, `Sources/CatNest/app/appdecor.swift`)**: A fireplace, bookshelf, picture wall, Christmas tree and string lights for the Fullscreen Room. Buy them in the shop and show or hide them from the menu.
- **Four Themes (`Sources/CatNest/app/themes.swift`, `Sources/CatNest/world/fullscreenroom.swift`)**: Christmas Cabin, Sakura, Ocean and Starry Night, with their own wallpaper patterns. Themes can now be changed from the menu, on Windows too.
- **More In The Right-Click Panels (`Sources/CatNest/ui/errandrow.swift`, `Sources/CatNest/app/apperrands.swift`)**: Play, Home, Playhouse and Hide buttons for every pet. Right-clicking an object opens a small menu.
- **Hide One Thing (`Sources/CatNest/world/deskthing.swift`, `Sources/CatNest/app/apptuck.swift`)**: Right-click any pet or object to hide only that one. Hidden pets rest where they are and don't get hungry. "Show Everything" in the paw menu brings them all back.
- **Creators (`Sources/CatNest/app/appmenu.swift`)**: Help & Language > Creators shows who made CatNest.

### Changed

- **Grouped Menu (`Sources/CatNest/app/appmenu.swift`, `Sources/CatNest/app/statusbarcontroller.swift`)**: The menu bar and tray menu keep the everyday items on top and sort the rest into submenus.
- **Bigger Buildings In The Fullscreen Room (`Sources/CatNest/world/roomlayout.swift`)**: Buildings grow up to 1.5 times when there is room, spread out evenly, and pet homes show furnished interiors. Leaving the room restores your layout.
- **Neat While Studying (`Sources/CatNest/app/appstudy.swift`)**: Now uses the same layout as Tidy Mode, and all pets go home, not only cats.

### Removed

- **Tidy Up (`Sources/CatNest/world/tidyup.swift`)**: The one-time menu item is replaced by Tidy Mode.

### Fixed

- **Online Promo Codes On Windows (`Sources/CatNest/save/promoonline.swift`, `Sources/CatNest/app/appshop.swift`)**: The Windows build now checks newer promo codes online instead of always calling them invalid.
- **Missing Menu Icons (`Sources/CatNest/app/menuinfo.swift`, `tests/catnesttests/menutests.swift`)**: Icons that some macOS versions don't have now fall back to one that exists.

---

## [0.8.4] - 2026-12-22

### Added

- **Tiger Cub (`Sources/CatNest/tigers/tiger.swift`, `Sources/CatNest/tigers/tigerart.swift`, `Sources/CatNest/app/apptiger.swift`, `tests/catnesttests/tigertests.swift`)**: A new pet you can pick when you start a new home. It's a big, sleepy cat at heart: it walks around, sits, lies down, naps, grooms its paw, yawns, and crouches and pounces on toys. Click to pet it, scroll on it to scratch its chin, drag to pick it up, and right-click for treats and renaming. Cats watch it from a safe distance.
- **Tigers In The Shop (`Sources/CatNest/app/apptiger.swift`, `Sources/CatNest/app/appshop.swift`)**: Tiger cubs can now be adopted in the shop too, so existing homes can have one. You can keep up to 2; the first costs 300 fish and the second 400. A tiger picked as your starter is free and counts as the first.
- **Neat While Studying (`Sources/CatNest/world/neatmode.swift`, `Sources/CatNest/app/appstudy.swift`, `tests/catnesttests/neatmodetests.swift`)**: A new "Neat While Studying" switch next to Study Mode in the menu. While you study, the buildings and toys are lined up neatly and every cat goes to the cat house to sleep. When the break starts (or you pause or stop), everything goes back where it was and the cats wake up. Off by default.
- **Rename Card (`Sources/CatNest/app/apprenamecard.swift`, `Sources/CatNest/app/appshop.swift`, `tests/catnesttests/renamecardtests.swift`)**: The shop now sells a Rename Card for 50 fish. A cat's first rename is still free; each later rename uses one card. The Rename button comes back on renamed cats while you have a card.
- **Birds And Hamsters (`Sources/CatNest/critters/critter.swift`, `Sources/CatNest/critters/critterart.swift`, `Sources/CatNest/app/appcritter.swift`, `tests/catnesttests/crittertests.swift`)**: Two new pets in the shop, up to 2 of each, in four colors. Birds fly between their perch, the cat tree and the top of your front window, and hop, peck and sing. Hamsters scurry around, nibble seeds and run on the wheel, mostly at night. Click to pet, drag to pick up, right-click for treats and renaming.
- **Bird Perch And Hamster Cage (`Sources/CatNest/world/pethomeart.swift`, `Sources/CatNest/world/pethome.swift`)**: Free homes that appear with your first bird or hamster. They can be dragged, and Tidy Up includes them. In calm mode and while studying, birds and hamsters go home and rest.
- **Playful Chases (`Sources/CatNest/cats/attraction.swift`)**: Cats come over to watch birds and hamsters and sometimes chase them for a few steps. The bird flies up and the hamster runs off, so nobody is ever caught.

### Changed

- **Starter Choices (`Sources/CatNest/ui/starterpicker.swift`)**: The Tiger Cub replaces the Fish Tank as the fourth choice for a new home. Existing fish tanks are unchanged, and you can still get one in the shop.

---

## [0.8.3] - 2026-12-21

### Added

- **Playground Window (`Sources/CatNest/world/playground.swift`, `Sources/CatNest/world/terrain.swift`, `Sources/CatNest/world/playroom.swift`, `tests/catnesttests/playgroundtests.swift`)**: A new "Playground Window" menu item (Mac) opens a pixel yard window you can move and resize. While it's open, every pet, building and toy moves into the yard and stays there, so your desktop is clear; cats don't jump onto other windows. Close it and everyone goes back to the Dock. It remembers its size and position, and reopens on launch if you left it open. Opening the Fullscreen Room closes it, and the other way round.
- **Free Homes For Cats And Snakes (`Sources/CatNest/world/pethome.swift`, `Sources/CatNest/world/pethomeart.swift`, `Sources/CatNest/cats/attraction.swift`, `Sources/CatNest/snakes/snakeacts.swift`, `tests/catnesttests/pethometests.swift`)**: If you have a cat, a little wooden cat house appears on the ground; if you have a snake, a glass terrarium appears. They are free. Sleepy cats walk in and sleep on the cushion, and sleepy snakes crawl into the terrarium and coil up on the sand. Drag either one to move it (saved), and Tidy Up includes them.
- **Tidy Up (`Sources/CatNest/world/tidyup.swift`, `Sources/CatNest/app/appinteractions.swift`, `tests/catnesttests/tidyuptests.swift`)**: A new "Tidy Up" menu item spaces the cat tree, dog house, aquarium and loose toys evenly along the ground with no overlap, keeping their left-to-right order. If everything doesn't fit, the loose toys go back into the cabinet first. The new positions are saved.

### Fixed

- **One-Click Update No Longer Opens The Web Page (`Sources/CatNest/app/updater.swift`, `tests/catnesttests/updatetargettests.swift`)**: When CatNest can't replace itself, because its folder is read-only or macOS runs it from a temporary read-only copy (App Translocation, common after opening a browser download directly), the update now installs the new version to `~/Applications/CatNest.app` after asking, instead of opening the release page. Later updates then work in one click.

---

## [0.8.2] - 2026-12-20

### Changed

- **Online Promo Codes (`Sources/CatNest/save/promoonline.swift`, `Sources/CatNest/app/appshop.swift`, `Sources/CatNest/app/cloudconfig.swift`, `tests/catnesttests/promoonlinetests.swift`)**: New promo codes can be added on the server without a new release. A code the app doesn't know is checked against the online list (salted digests only; the typed code never leaves your Mac). The built-in codes still work offline. How to add one is in `docs/guide.zh-cn.md`.
- **Given-Away Cats Stay In Their New Home (`Sources/CatNest/save/giveaway.swift`, `Sources/CatNest/app/appgiveaway.swift`)**: A cat you give away no longer comes back to visit, including cats given away before this update. Dogs still visit every 2 to 4 days and can be brought home.
- **Remove The Cat Tree (`Sources/CatNest/app/appshop.swift`, `Sources/CatNest/cats/cattree.swift`)**: Right-click the cat tree to take it down. The fish treats spent on it are not refunded, and you can build a new one in the shop.
- **Safer Updates (`Sources/CatNest/app/updater.swift`)**: The in-app updater now checks the SHA-256 that GitHub reports for `CatNest.zip` before it unpacks anything. A broken or swapped download shows an error and the old version keeps running. Releases without a reported SHA-256 update as before.
- **Installer (`install.sh`)**: The one-line installer no longer calls the GitHub API or needs `python3`. It downloads `CatNest.zip` directly with retries, checks its SHA-256, and explains failures in Chinese and English, including what to do when GitHub cannot be reached. `CATNEST_BASE_URL` can point it at a mirror. Releases now also ship a fixed-name `CatNest.sha256`.
- **Source Layout**: Source files moved into feature folders (`app`, `cats`, `dogs`, `snakes`, `aquarium`, `study`, `world`, `ui`, `save`, `platform`) and every file name is lowercase. `scripts/check-repository.py` now checks lowercase names under `Sources`, `tests` and `scripts`, and fails on a Swift file longer than 900 lines. Rules are in `contributing.md`.

### Added

- **Anonymous Install Count (`Sources/CatNest/app/usagestats.swift`, `Sources/CatNest/ui/settingspanel.swift`, `tests/catnesttests/usagestatstests.swift`)**: Once a day CatNest sends a random ID, its version and `mac`, so we can count how many people installed it and how many still use it. Nothing about your cats or computer is sent. Turn it off in Settings > General. Details are in `security.md`.
- Save compatibility and needs tests (`tests/catnesttests/savecompattests.swift`): oldest single-cat saves, unknown future fields, empty saves, export and import, and the needs floors and bond levels.

---

## [0.8.1] - 2026-12-09

### Added

- **Study Mode (`Sources/CatNest/StudyTimer.swift`, `Sources/CatNest/StudyClock.swift`, `Sources/CatNest/StudyClockArt.swift`, `Sources/CatNest/AppStudy.swift`)**: Turn on Study Mode from the menu or tray and a wooden sign clock drops down on a rope in the top-right corner. Shake it (or click it) to start: 25 minutes of study, then a 5-minute break, repeating until you turn it off. Drag the sign to swing it; it stays upright and sways along its rope. Right-click it to pause or resume. Pets stay calm while you study, celebrate each finished round, and you earn 15 fish per round. Debug flag: `--debug-study` (40-second study, 20-second break).
- **Miss You Notification (`Sources/CatNest/MissYou.swift`, `Sources/CatNest/MissYouMac.swift`)**: If your pets have not been on the desktop for 24 hours, because they were hidden or CatNest was closed, a notification says your pet misses you. On Mac it arrives even when CatNest is closed, and clicking it brings the pets back. On Windows a tray balloon appears while CatNest is running. Debug flag: `--debug-missyou` (15 seconds).

### Changed

- **Easier Toy Storage (`Sources/CatNest/Cabinet.swift`, `Sources/CatNest/Playroom.swift`)**: A toy you drag onto the cabinet goes straight in, even when the cabinet is closed. The door opens as soon as the toy touches it. A toy you throw at the cabinet also goes in.

### Removed

- **25-Minute Focus Session**: Replaced by Study Mode.

---

## [0.8.0] - 2026-12-09

### Added

- **Dog Overhaul (`Sources/CatNest/Dog.swift`, `Sources/CatNest/DogActs.swift`, `Sources/CatNest/DogPhysics.swift`, `Sources/CatNest/DogArt.swift`)**: Dogs gained 20 new behaviors with 15 new poses for all six breeds: pick up and drag with the mouse (dangling, then a bounce on landing), yawn, ear scratch, shake off, sneeze, roll over, tail chase, zoomies, tail-wag sit, howl (huskies most of all), panting after running, begging near treats, nudging and carrying floor toys to the cursor, drinking from the fountain, sniffing the bowl, greeting cats, reacting to zooming cats, and following the cursor. Dog windows now stay still while the dog moves inside them, like cats, so moving dogs no longer load the system WindowManager. The "wants a walk" pose no longer shows a leash hanging to the floor. Debug flag: `--debug-dog-acts`.
- **Dog House (`Sources/CatNest/DogHouse.swift`, `Sources/CatNest/DogHouseArt.swift`, `Sources/CatNest/AppDogHouse.swift`)**: A kennel in the fish shop (120 fish, upgrades for 200 and 300) that holds 1, 2, then 4 dogs. Tired dogs walk over and sleep inside with their heads peeking out of the door. Click it to wake them, drag it to move it, right-click to open the shop. Debug flag: `--debug-doghouse`.
- **Choose Your First Pet (`Sources/CatNest/Starter.swift`, `Sources/CatNest/AppStarter.swift`, `Sources/CatNest/StarterPicker.swift`)**: A brand-new save opens a picker with four choices (kitten, puppy, snake, or fish tank), and you can take exactly one. The tutorial follows the pet you chose. The app now works with no cats at all: the menu, info panel, collection, and accessories adapt, strays still visit, and you cannot give away your last pet of any kind. Existing saves never see the picker. Debug flag: `--debug-starter` (uses an in-memory save).
- **Fish Tank And Aquatic Pets (`Sources/CatNest/Aquarium.swift`, `Sources/CatNest/AquariumArt.swift`, `Sources/CatNest/AquariumSim.swift`, `Sources/CatNest/AquariumPanel.swift`, `Sources/CatNest/AppAquarium.swift`)**: A floor tank in the fish shop (150 fish, upgrades for 220 and 320) that holds 3, 5, then 8 animals: goldfish, clownfish, jellyfish, axolotl, a small turtle (medium tank), and a chibi orca (large tank, one only) that rolls, blows a spout, and breaches with a splash. Click the water to sprinkle food, tap the glass to startle the fish, hover to have them follow your finger, right-click for the tank panel and renaming. Cats sit and watch the tank and dogs sniff it. The shop panel now has pages. Debug flag: `--debug-aquarium`.
- **Pet Snakes (`Sources/CatNest/Snake.swift`, `Sources/CatNest/SnakeArt.swift`, `Sources/CatNest/SnakeActs.swift`, `Sources/CatNest/SnakeSkin.swift`, `Sources/CatNest/SnakePanel.swift`, `Sources/CatNest/AppSnake.swift`)**: Adopt up to 3 round-eyed snakes in the fish shop (corn snake, ball python, milk snake, green tree python). They slither in waves, coil up to sleep, flick their tongues, sway, bask, yawn, hide in the cardboard box, coil around toys, curl up beside sleeping pets, and shed a skin that cats like to bat. Click to pet, drag to pick up, scroll for a chin rub, right-click for a care panel with treats and renaming. Cats watch from a polite distance and dogs come over to sniff or bark. Debug flag: `--debug-snake`.
- **Fullscreen Room (`Sources/CatNest/FullscreenRoom.swift`)**: A menu and tray toggle that fills the screen with a cozy pixel room behind the pets: striped wallpaper, a rug, plants, and a big window whose sky follows the time of day. Pets walk along the room floor and gather at the window. Leave with the corner button, Esc (Mac), or the menu.
- **Play Together Menu (`Sources/CatNest/AppInteractions.swift`)**: A laser pointer that cats pounce on and dogs chase, a feather wand on the cursor, "Call Everyone" to the cursor, a group photo with a soft camera flash, a bedtime button, double-click a cat for a high five or a dog for a paw shake, shake the mouse near a sleeping pet to wake it gently, and cats peeking at dogs napping in the dog house.
- **Give A Pet To A New Home (`Sources/CatNest/AppGiveaway.swift`, `Sources/CatNest/GiveAway.swift`)**: Cats and dogs can be given away from their panels (not your only cat, and not a dog out on a walk). A given-away pet comes back to visit every 2 to 4 days for 20 to 40 minutes, and you can take it back home during a visit. The confirmation dialog defaults to "Keep" so a stray Return key does not send a pet away. Debug flag: `--debug-giveaway`.

- **Dog Needs, Personalities, Tricks, And Care Panel (`Sources/CatNest/dogintelligence.swift`, `Sources/CatNest/Dog.swift`, `Sources/CatNest/DogPanel.swift`, `Sources/CatNest/AppDog.swift`, `tests/catnesttests/petexpansiontests.swift`)**: Added distinct dog needs (hunger, energy, coat hygiene, play, and walk desire), 8 dog traits, 5 bond-unlocked tricks (sit, shake paw, spin, play bow, roll over), `DogEmotionEngine` autonomous decision-making, and an upgraded right-click dog care panel with Treat, Brush, Belly Rub, and Trick actions plus best-friend display while preserving backward-compatible `DogRecord` decoding.
- **Spontaneous Multi-Pet Social Engine (`Sources/CatNest/petsocial.swift`, `Sources/CatNest/Playroom.swift`, `Sources/CatNest/AppDelegate.swift`, `Sources/CatNest/progression.swift`)**: Added personality- and affinity-driven spontaneous interactions across Dog-Cat (nose boops, play-bow paw-taps, gentle chase, cuddle naps, watching grooming), Dog-Dog (pack play-bows, pack zoomies, belly wrestling, puppy nap piles), and Cat-Cat (allogrooming, shared snuggles, pounce tag, head-tilt greetings) with persistent bidirectional friendships, diary entries, and new milestone badges (`Cross-Species Pals`, `Trick Master`, `Fluffy & Pampered`, `Pack Harmony`) and daily wish (`Pamper a pup or cat`).
- **Expressive Cat And Dog Animations (`Sources/CatNest/CatArt.swift`, `Sources/CatNest/CatActs.swift`, `Sources/CatNest/DogArt.swift`)**: Added 3 new cat poses and acts (`headTilt`, `snuggle`, `happyBounce`) and 8 new dog poses (`playBow`, `bellyUp`, `headTilt`, `stretch`, `spin`, `dig`, `trickPaw`, `cuddle`) with smoother post-nap stretch transitions and calm-mode restraint.
- **Visible Cat Accessories (`Sources/CatNest/CatArt.swift`, `Sources/CatNest/accessories.swift`, `Sources/CatNest/AppPanels.swift`, `tests/catnesttests/progressiontests.swift`)**: Rendered all 9 equippable cat accessories directly onto pet sprites and portraits with live refresh on purchase or equip.
- **Room Theme Palettes (`Sources/CatNest/themes.swift`, `Sources/CatNest/ToyArt.swift`, `Sources/CatNest/CatTree.swift`, `Sources/CatNest/Playroom.swift`, `Sources/CatNest/AppPanels.swift`)**: Applied active room themes across cat trees, toys, and shop icon caches immediately on selection.
- **Adaptive Owner Habits And Stray Synergy (`Sources/CatNest/emotionengine.swift`, `Sources/CatNest/AppStray.swift`, `Sources/CatNest/AppDelegate.swift`, `tests/catnesttests/intelligencetests.swift`)**: Wired `OwnerHabits` peak-hour and belly-rub learning into cat emotional biases, recorded completed focus sessions into habit hours, aligned stray visit intervals with peak companion hours, and guarded stray arrivals during active focus sessions.
- **Seasonal Desk Calendar & Cozy Greeting (`Sources/CatNest/AmbientSeason.swift`, `Sources/CatNest/SaveStore.swift`, `Sources/CatNest/AppDelegate.swift`, `tests/catnesttests/progressiontests.swift`)**: Added zero-network local-calendar seasonal detection (`DeskSeason`: Spring/Summer/Autumn/Winter) that silently logs a cozy Cat Diary entry and awards `+10` seasonal Fish Treats once per season without popups or workflow interruption.
- **Pomodoro Deep-Work Focus Companion (`Sources/CatNest/FocusTimer.swift`, `Sources/CatNest/StatusBarController.swift`, `Sources/CatNest/WinSystem.swift`, `Sources/CatNest/AppDelegate.swift`, `tests/catnesttests/coretests.swift`)**: Added a workflow-safe 25-minute Focus Session toggle in the menu bar / tray menu that automatically switches pets into quiet Calm Mode during work blocks and rewards completion with a gentle Dock celebration, `+15` Fish Treats, and a Cat Diary entry without stealing window focus.
- **Ambient Circadian Rhythm And Quirk Depth (`Sources/CatNest/emotionengine.swift`, `tests/catnesttests/intelligencetests.swift`)**: Added `DayPhase` circadian ambient biases (crepuscular dawn/dusk playfulness, midday sunbeam naps, calm late-night rest) and wired behavioral biases for the `.sunSeeker` and `.boxObsessed` quirks with unit tests.
- **Click-Through Ghost Mode (`Sources/CatNest/PixelInput.swift`, `Sources/CatNest/StatusBarController.swift`, `Sources/CatNest/WinSystem.swift`, `Sources/CatNest/AppDelegate.swift`, `Sources/CatNest/SaveStore.swift`)**: Added a persisted **Ghost Mode (Click-Through)** toggle in the menu bar / tray menu that keeps all pet and toy windows 100% click-through at 55% opacity so pets never interrupt clicks near the Dock or active window edges.

### Changed

- **Cuter Plush Adult Cat Proportions (`Sources/CatNest/Growth.swift`, `Sources/CatNest/CatArt.swift`, `tests/catnesttests/petexpansiontests.swift`)**: Redesigned grown adult cats with rounder plush proportions (`bodyW: 14, bodyH: 8, legH: 3, headW: 11, headH: 9`), preserved cute paws (`paws: true`), added soft cheek fluff, bright eye catchlights, and fuller curved tail tips while maintaining unmistakable visual growth from kitten to young to adult.
- **Modular Panel Coordinators (`Sources/CatNest/AppPanels.swift`, `Sources/CatNest/AppDelegate.swift`)**: Extracted `openSettings()` and `openCollection()` out of `AppDelegate.swift` into a dedicated `AppPanels.swift` extension to improve modularity and maintainability.

---

## [0.7.2] - 2026-12-08

### Added

- **Stray Cat Visits (`Sources/CatNest/AppStray.swift`)**: Every few companion hours a stray with a random coat and personality drops in for 15 to 30 minutes. It plays, grooms and nuzzles with your cats, and your cats are extra curious about it. It does not take a household slot. Feed it (bowl, treats or hand-fed kibble) and it remembers your home and visits more often. Right-click it and choose "Take It In" to adopt it when there is room. If it pairs with one of your adult cats, it leaves the kitten with you, bringing new coats into the family.

### Changed

- **No Breeding Between Close Relatives (`Sources/CatNest/Kinship.swift`)**: Parents and children, and siblings or half-siblings, no longer have kittens together. Kittens now also record their parents' IDs.
- **No Cat Limit, Two Kittens Per Pair (`Sources/CatNest/Dog.swift`, `Sources/CatNest/CatInteract.swift`)**: There is no longer a cap on cats. Instead of each cat having at most 2 kittens in its life, each pair of cats can have at most 2 kittens together. Dogs are still capped at 4, and no longer share a total limit with cats.

---

## [0.7.1] - 2026-12-08

### Added

- **Update Reminder And One-Click Update (`Sources/CatNest/Updater.swift`, `Sources/CatNest/AppUpdate.swift`)**: CatNest checks GitHub for a newer release 20 seconds after launch and every 6 hours. A new version appears as "Update to x.y.z" at the top of the menu bar menu, with a one-time bubble pointing at the paw. One click downloads the release, verifies the bundle ID and version, saves, swaps the app, and reopens it.

### Fixed

- **Calm Mode Stutter (`Sources/CatNest/GameLoop.swift`, `Sources/CatNest/workflowmonitor.swift`)**: Calm Mode no longer caps the frame rate at 4 fps. A meeting app now counts only when it is the frontmost app, not merely running in the background, and fullscreen counts as gaming only when the frontmost app is categorized as a game.
- **Whole-Mac Lag While Cats Walk (`Sources/CatNest/CatController.swift`, `Sources/CatNest/PixelInput.swift`)**: On macOS each cat window is now larger than the cat and stays still while the cat walks inside it; the window only moves when the cat reaches its edge. Moving six windows 60 times a second kept the system WindowManager at about 30% CPU; it now stays under 3%.

---

## [0.7.0] - 2026-12-08

### Added

- **Hidden Promo Code Reward (`Sources/CatNest/PromoStore.swift`, `tests/catnesttests/coretests.swift`)**: Added a new salted SHA-256 promo code entry (`promo-2026-02`, granting `+7,777` fish treats once per save) with persistence and duplicate-redemption unit tests, without storing any plaintext code in source or documentation.

### Changed

- **Automated Release Creation (`.github/workflows/release.yml`, `scripts/build-app.sh`)**: Bumped app version to `0.7.0` and made the GitHub Actions release workflow automatically create the GitHub Release when a new `v*` tag is pushed before uploading universal macOS archive assets.

---

## [0.6.3] - 2026-12-08

### Added

- **CI And Release Workflows (`.github/workflows/ci.yml`, `.github/workflows/release.yml`)**: Added GitHub Actions workflows for documentation compliance checks, macOS Swift builds, and tagged release asset packaging.
- **SwiftPM Test Suite And Compliance Script (`Package.swift`, `tests/catnesttests/`, `scripts/check-repository.py`)**: Split `Package.swift` into `CatNestLib`, `CatNest`, and `CatNestTests` with 16 XCTest cases and automated repository compliance checks in CI.
- **Smart Workflow Awareness & Settings (`Sources/CatNest/workflowmonitor.swift`, `Sources/CatNest/settingspanel.swift`, `Sources/CatNest/savecodec.swift`, `Sources/CatNest/audiocues.swift`)**: Added permission-free Calm Corner / Auto-Hide detection for meetings, presentations, fullscreen gaming, quiet hours, and per-app rules; added native `SettingsPanelController` (`Cmd+,`), optional procedural `AudioCues`, and SHA-256 `CN1:` portable save codes.
- **Cat Intelligence 2.0 & Social Affinity (`Sources/CatNest/emotionengine.swift`, `Sources/CatNest/Journal.swift`, `Sources/CatNest/CatInteract.swift`)**: Added 8 emergent emotions, 6 quirks, 4 new traits (`curious`, `independent`, `zen`, `collector`), `OwnerHabits` learning, and persisted pairwise `AffinityTier` group activities.
- **Multi-Display Traversal, Safe Perching, And Expressive Acts (`Sources/CatNest/Terrain.swift`, `Sources/CatNest/CatBehavior.swift`, `Sources/CatNest/CatPhysics.swift`, `Sources/CatNest/CatActs.swift`)**: Added horizontal multi-display traversal, macOS traffic-light safe zone exclusion (`84pt`), cursor-safe window avoidance, and `.slowBlink` / `.sunbathe` acts.
- **Genetics 2.0, Accessories, Themes, And Collection Panel (`Sources/CatNest/Coat.swift`, `Sources/CatNest/accessories.swift`, `Sources/CatNest/themes.swift`, `Sources/CatNest/progression.swift`, `Sources/CatNest/collectionpanel.swift`)**: Added coat pattern/eye/ear/tail genetics, 9 accessories, 4 room themes, 12 milestone badges, daily wishes, Family Tree & Memorial viewer, and Postcard PNG export.
- **Dogs And Walks**: Six randomly rolled dog breeds with several coats each, adopted from the Fish Shop. Dogs wander the Dock, wait with their leash when they want to go out, and are walked in a scrolling meadow window where they sniff flowers, chase butterflies, fetch a thrown ball and find fish treats (`Sources/CatNest/DogArt.swift`, `Sources/CatNest/Dog.swift`, `Sources/CatNest/WalkPanel.swift`, `Sources/CatNest/DogPanel.swift`, `Sources/CatNest/AppDog.swift`).
- **Household Limit**: Up to 6 pets in total and at most 4 of each kind; adoption and kittens stop when the home is full.
- **Windows Port (Testing)**: Shared gameplay code now builds on Windows through a small AppKit look-alike layer (`WinKit.swift`, `WinWindows.swift`, `WinSystem.swift`) over a Win32 backend with layered windows, a tray icon menu, taskbar ground, and raw-input key counting (`WinBackend.swift`). GitHub Actions builds `CatNest-windows.zip` on the `windows` branch, and `scripts/check-windows.sh` typechecks the Windows code on a Mac.
- **Hand Feeding**: Drag kibble out of the food bowl and drop it on a cat to hand-feed it, or toss it on the floor for the nearest cat; hungry cats gain bond from hand feeding (`Sources/CatNest/Feeder.swift`, `Sources/CatNest/Treats.swift`, `Sources/CatNest/CatActs.swift`).

### Changed

- **Workflow Runner And Action Alignment (`.github/workflows/ci.yml`, `.github/workflows/release.yml`)**: Targeted `macos-15` runners, added read-only `contents` permissions to CI, and upgraded `actions/checkout` to `@v7`.
- **Platform Neutral Core**: Timers, delays, idle time, logging, launch options, and window info moved out of AppKit-only code so both platforms share them (`Platform.swift`, `LaunchOptions.swift`, `Log.swift`, `WindowInfo.swift`, `PixelInput.swift`, `MenuInfo.swift`, `AppDelegateMac.swift`).
- **Windows Build On Main (`.github/workflows/windows.yml`)**: The Windows test build now also runs on pushes to `main`.
- **Promo Codes On Windows (`Sources/CatNest/SHA256Lite.swift`)**: Promo code hashing falls back to a small pure Swift SHA-256 where CryptoKit is missing, so the Windows build compiles; results match CryptoKit byte for byte.
- **Performance, Caching, And Accessibility (`Sources/CatNest/WindowScanner.swift`, `Sources/CatNest/GameLoop.swift`, `Sources/CatNest/CatArt.swift`, `Sources/CatNest/InfoPanel.swift`, `Sources/CatNest/ShopPanel.swift`)**: Added async background `WindowScanner` caching, Low Power Mode `15` fps ambient cap, bounded `128`-entry LRU `SpriteBook` cache, and VoiceOver accessibility labels on `InfoPanelView` and `ShopPanelView`.

### Removed

- **Planet Meow Departure**: Cats no longer leave for Planet Meow. Old saves that mention departed cats still load.

---

## [0.6.2] - 2026-12-06

### Fixed

- **State Integrity & Physics (`Sources/CatNest/CatBehavior.swift`, `Sources/CatNest/CatNeeds.swift`, `Sources/CatNest/CatTreeBehavior.swift`, `Sources/CatNest/CatPhysics.swift`, `Sources/CatNest/CatController.swift`, `Sources/CatNest/CatInteract.swift`, `Sources/CatNest/CatPlay.swift`)**: Released `Station.user` on all interruptions, cleared stale pending flags across `walk(to:)`, `visitCat`, `greet`, and `screensChanged()`, added a distance guard to `arrivedAtTree`, approached bowls/fountains from the nearer side, prevented intentional downward jumps from being intercepted by lower windows, and guarded drag/release events during UFO departure.

### Changed

- **Performance & Battery Efficiency (`Sources/CatNest/AppDelegate.swift`, `Sources/CatNest/GameLoop.swift`, `Sources/CatNest/Playroom.swift`, `Sources/CatNest/AppShop.swift`, `Sources/CatNest/AppGameplay.swift`, `Sources/CatNest/Toy.swift`, `Sources/CatNest/SaveStore.swift`)**: Reduced `WindowScanner` polling when fullscreen auto-hide is disabled, lowered the idle FPS floor to `2` fps, allowed App Nap when treat sticks rest idle on the floor, cached static Fish Shop icons and `DateFormatter`s, made `Toy.bubbleSizes` static, and moved `SaveStore` JSON encoding and atomic writes to a background queue with `flush()` on quit.
- **Animations, Desktop Awareness & Social Behaviours (`Sources/CatNest/CatArt.swift`, `Sources/CatNest/CatActs.swift`, `Sources/CatNest/CatBehavior.swift`, `Sources/CatNest/CatPhysics.swift`, `Sources/CatNest/CatInteract.swift`, `Sources/CatNest/CatController.swift`)**: Differentiated all 4 `.licking` frames, made `.wiggle` symmetrical, smoothed `.swatDown`, added `.crouching` tail-twitch anticipation, boosted FPS for all active particles, enabled window-to-window hops, startled reactions on rapid window drags, window-perched cursor curiosity, and curling up next to sleeping friends.
- **UI & Quality-of-Life Polish (`Sources/CatNest/InfoPanel.swift`, `Sources/CatNest/ShopPanel.swift`, `Sources/CatNest/AppDelegate.swift`, `Sources/CatNest/Cabinet.swift`)**: Added `Esc` to close `InfoPanel` and `ShopPanel`, outside-click dismissal for the open `Cabinet`, bond-heart and text overflow clamping, muted styling for disabled/unaffordable buttons, menu bar sync with the selected cat, renaming at any life stage, and a restart confirmation before changing scale.

---

## [0.6.1] - 2026-12-06

### Added

- **Launch Promo Code Reward (`Sources/CatNest/PromoStore.swift`)**: Added the first hashed promo code entry (`promo-2026-01`, granting `+2,026` fish treats once per save) without storing any plaintext code in source or documentation.
- **Right-Click Cat Panel Redeem Button (`Sources/CatNest/InfoPanel.swift`, `Sources/CatNest/AppDelegate.swift`)**: Added a dedicated **Redeem** (`兑换码`) button directly alongside **Fish Shop** (`小鱼干商店`) on the right-click cat info panel, in addition to the Fish Shop header button and menu bar **Redeem Code…** (`兑换码…`) item.

### Changed

- **Menu Bar & Installer Polish (`Sources/CatNest/StatusBarController.swift`, `install.sh`, `readme.zh-cn.md`)**: Moved **Redeem Code…** (`兑换码…`) directly beneath **Fish Shop…** in the menu bar for immediate visibility, and updated `install.sh` to dynamically resolve the latest `.zip` release asset.

---

## [0.6.0] - 2026-12-06

### Added

- **Expanded Cat Behaviours & Anti-Repetition (`Sources/CatNest/CatBehavior.swift`, `Sources/CatNest/CatActs.swift`, `Sources/CatNest/CatInteract.swift`)**: Added a 3-step recent-choice cooldown (`0.25x` weight decay), morning/day/night activity and sleep biases, `Window Peek` and `Paw Bat` micro-acts, gentle cursor curiosity, and mutual grooming and chases between cats.
- **Hidden Promo Code Redemption (`Sources/CatNest/PromoStore.swift`, `Sources/CatNest/AppShop.swift`, `Sources/CatNest/SaveStore.swift`)**: Added salted `CryptoKit.SHA256` promo code redemption via the **Redeem Code…** (`兑换码…`) menu bar action with per-save duplicate protection.
- **Daily Care Bonus (`Sources/CatNest/AppGameplay.swift`)**: Added a `+15` fish treat bonus on your first pet or play interaction each calendar day (`SaveData.dailyBonusDay`).
- **Multi-Cat InfoPanel Switcher (`Sources/CatNest/InfoPanel.swift`, `Sources/CatNest/AppDelegate.swift`)**: Added `‹` / `›` switcher buttons on the `InfoPanel` portrait when multiple cats are active.
- **Hide In Fullscreen Toggle (`Sources/CatNest/StatusBarController.swift`, `Sources/CatNest/GameLoop.swift`)**: Added a **Hide in Fullscreen** (`全屏时隐藏`) menu bar toggle persisted in `SaveData.hideInFullscreen`.

### Changed

- **Documentation Cleanup**: Removed remaining emojis from `README.md` and synchronized `changelog.md` and `readme.md` for `0.6.0`.

---

## [0.5.5] - 2026-12-04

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

### Changed

- **Standardized `.gitignore` Architecture**: Organized `.gitignore` into explicit whitelist and ignored artifact sections aligned with workspace standards (`.gitignore`).
- **Breeding Pacing And Litter Limits**: Adjusted kitten breeding cooldowns and capped each cat at two kittens over its lifetime while updating build packaging metadata to `0.5.2` (`Sources/CatNest/CatInteract.swift`, `scripts/build-app.sh`).
- **Version 0.5.3**: Build packaging metadata updated to `0.5.3` (`scripts/build-app.sh`).
- **Version 0.5.4**: Build packaging metadata updated to `0.5.4` (`scripts/build-app.sh`).
- **Shop In The Cat Panel (0.5.5)**: The right-click cat panel gains a full-width Fish Shop button that opens the shop above the cat; build packaging metadata updated to `0.5.5` (`Sources/CatNest/InfoPanel.swift`, `scripts/build-app.sh`).

### Fixed

- **Documentation Policy Alignment**: Removed the emoji icon from the Fish Shop instructions in `readme.zh-cn.md`.
