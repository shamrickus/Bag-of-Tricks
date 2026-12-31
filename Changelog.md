# Changelog

All notable changes to **Bag of Tricks** will be documented in this file.

## [Unreleased]

### Added
- Added an AI disclosure notice to the top of `README.md`.

---

## [0.2.0] - 2026-12-29

### Added
- **Macromind module** (`macromind`, opt-in, `/bot mm` & `/mm`):
  - Folded in dynamic target-capture macro slots via keybindings (`Bindings.xml`), Macro Helper editor/builder, and floating manager window.
  - Updated default global target template to `/targetexact <TargetName>`, `/tm !7`, `/targetlasttarget [dead]`, `/cleartarget [dead]` with automatic per-character schema migration (`charSchemaVersion = 2`).
  - Added **Poison** item helper category (`MM Poison`) supporting Instant, Deadly, Crippling, Mind-numbing, Wound, and Any Poison (all Classic/Forever ranks plus dynamic detection).
  - Added **Enchanting** subcategory with **Wizard Oil** (`MM WizOil`) and **Mana Oil** (`MM ManaOil`) item helper macros.
  - Added **Engineering** subcategory with **Dynamite** (`MM Dynamite` / `MM DynCursor`) and **Bomb** (`MM Bomb` / `MM BombCursor`) item helper macros in Targeting Reticle and `@cursor` modes, with Engineering skill filtering.
  - Added an **Exclude food/drink that grants buffs** option to Macromind's Food and Water item helper rules (skips Well Fed / stat-buff foods like Smoked Sagefish), plus a collapsible **Well Fed Food** subcategory with individual opt-in macros for each buff subtype (`MM BuffFood` Any, `MM FoodStats`, `MM FoodAP`, `MM FoodSP`, `MM FoodHeal`, `MM FoodMP5`, and `MM FoodProf`).
  - Grouped **Item Helper** into collapsible subcategories (**General**, **Well Fed Food**, **Scrolls**, **Elixirs**, **Enchanting**, **Engineering**, **Mage**, **Rogue**, **Warlock**) with per-subtype opt-in macros for Well Fed Food, Scrolls, and Elixirs, per-macro 1-click **Min / Max** (`least -> most` / `most -> least`) sort order toggles, and automatic expansion for General, your class, and learned professions.
  - Moved **Soul Shard Trimmer** into the **Warlock** subcategory in Item Helper.
  - Added **Graphics Helper** tab with **Ground Clutter Toggle** (`MM GroundClutter`, toggling `groundEffectDensity` / `groundEffectDist` between saved values and minimum `16` / `1`) and **Above-Max Graphics** (`MM UltraGfx`).
- **Death Roll module** (`deathroll`, opt-in, `/bot dr`):
  - Automatic `CHAT_MSG_SYSTEM` roll tracking with strict two-player turn enforcement, one-click ceiling roller (`RandomRoll`), roll history, optional gold wager & chat announce, solo practice mode, and a **Stats & Runs** tab tracking W/L, win rate, streaks, min/max/avg rolls, head-to-head rival records, and the last 50 previous runs with hoverable roll chains.
- **Release packaging**:
  - Added `release.ps1` to bundle runtime addon files into `dist/BagOfTricks-v<version>.zip` while excluding dev scripts, tests, and checking for local machine path leaks.
  - Added `dist/` to `.gitignore`.

### Changed
- Made `BagOfTricks.toc` (`## Version:`) the single source of truth for addon version across `Core.lua`, `Settings.lua`, `CampfireBuddy`, and `release.ps1`.

### Fixed
- Fixed `ADDON_ACTION_FORBIDDEN` login error in **Campfire Buddy** by removing the protected `COMBAT_LOG_EVENT_UNFILTERED` event registration.
- Fixed `SlashCmdList` global taint in `Core.lua` that could trigger secret-value comparison errors when executing built-in slash commands like `/tm !7`.

---

## [0.1.0] - 2026-12-22

### Added
- Initial release of **Bag of Tricks** (`/bot`, `/bagoftricks`) for World of Warcraft: Forever (`Interface: 16001`).
- Modular core framework (`Core.lua`) with account-wide (`BagOfTricksDB`) and per-character (`BagOfTricksCharDB`) SavedVariables, versioned schema migrations, and opt-in module registration.
- Modular sidebar **Settings UI** (`Settings.lua`) with a **Global** section and Blizzard Options → AddOns launcher.
- **Stack Size** module (`stacksize`): displays max stack size on all item tooltips for items stacking above 1.
- **Addon Commands** module (`commands`, `/bot commands`): searchable UI listing the root slash command and aliases for all installed addons (reading both `SlashCmdList` and `hash_SlashCmdList`).
- **Campfire Buddy** module (`campfirebuddy`, opt-in, `/bot cb`): coordinates 3/5/10-slot campfires, profession fixtures, bag/bank material tracking, world tooltips, and party/raid sync.
- `deploy.ps1` deployment script supporting `-WowLocation` and `-Symlink`.
