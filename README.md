# Bag of Tricks (`BagOfTricks`)

> **AI Disclosure:** This addon was developed with the assistance of AI coding tools. All features are tested in-game, and bug reports or contributions are welcome.

A modular **World of Warcraft: Forever** (`Interface: 16001`) addon for miscellaneous quality-of-life tweaks and utilities that don't need their own standalone addon.

## Modules
- **`stacksize` (Stack Size)** — Adds a `Stack Size: <N>` line to all item tooltips (`GameTooltip`, `ItemRefTooltip`, comparison tooltips, etc.) for items that stack above 1.
- **`commands` (Addon Commands)** — Searchable UI (`/bot commands` or `/bot slash`) showing the root slash command and aliases for all currently installed addons. Click any row to insert its root command into chat.
- **`campfirebuddy` (Campfire Buddy)** *(opt-in, disabled by default)* — Coordinates 3/5/10-slot campfires, profession fixtures, reagent/stash tracking, tooltips, and party/raid sync (`/bot cb`, `/bot cb mine`, `/bot cb sync`, `/bot cb announce`, `/bot cb reset`, `/bot cb dump`). Enable in `/bot` Settings or via `/bot enable campfirebuddy`.
- **`macromind` (Macromind)** *(opt-in, disabled by default)* — Dynamic target-capture macro slots via keybindings, auto-managed Health/Mana/Item macros, Soul Shard Trimmer, Macro Helper, and floating manager window (`/bot mm`, `/bot mm settings`, `/bot mm show|hide`, `/bot mm trimshards`, `/bot mm reset`; also registers `/mm` when standalone Macromind is not loaded). Enable in `/bot` Settings or via `/bot enable macromind`.
- **`deathroll` (Death Roll)** *(opt-in, disabled by default)* — Two-player Death Roll tracker with one-click ceiling rolls, strict turn validation, roll history, optional gold wager & chat announce, and W/L stats (`/bot dr`, `/bot dr 1000`, `/bot dr roll`, `/bot dr reset`, `/bot dr stats`). Enable in `/bot` Settings or via `/bot enable deathroll`.

## Installation
Copy `BagOfTricks/` into your WoW Forever AddOns folder, or run the included PowerShell script:

```powershell
.\BagOfTricks\deploy.ps1 -WowLocation "C:\Program Files (x86)\World of Warcraft"
# Or use -Symlink for live development:
.\BagOfTricks\deploy.ps1 -WowLocation "C:\Program Files (x86)\World of Warcraft" -Symlink
```

## Slash Commands
- `/bot` or `/bot settings` — Open the Bag of Tricks Settings window
- `/bot status` — Print registered modules and their status in chat
- `/bot commands` or `/bot slash` — Open the Addon Slash Commands window
- `/bot toggle <module>` — Toggle a module on or off (e.g. `/bot toggle stacksize`)
- `/bot enable <module>` — Enable a module
- `/bot disable <module>` — Disable a module
- `/bot <module>` — Shortcut to toggle a module (or open its UI)
- `/bot help` — Show command usage
