# BagOfTricks — Agent Guide

## Overview
**BagOfTricks** (`/bot`, `/bagoftricks`) is a modular "forever" quality-of-life addon for **World of Warcraft: Forever** (`Interface: 16001`). It hosts miscellaneous tweaks and folded-in addons as self-contained modules under a shared namespace, SavedVariables table, and Settings UI.

## Target Client & WoW API Notes
- **Interface Version:** `16001` (World of Warcraft: Forever, Retail-derived APIs).
- **Lua Sandbox:** WoW Lua 5.1 environment; `debug.getinfo` is unavailable in-game.
- **Modern APIs to prefer (with legacy fallbacks where practical):**
  - Tooltips: `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, ...)` (always guard `tooltip:IsForbidden()` and `issecretvalue`).
  - Items: `C_Item.GetItemMaxStackSizeByID` / `C_Item.GetItemInfo` (fallback `GetItemInfo`).
  - AddOns: `C_AddOns.GetNumAddOns` / `GetAddOnInfo` / `IsAddOnLoaded` (fallback global functions).
  - Frames: `BackdropTemplateMixin and "BackdropTemplate" or nil` when calling `SetBackdrop`.
  - Options: `Settings.RegisterCanvasLayoutCategory` / `Settings.RegisterAddOnCategory` (fallback `InterfaceOptions_AddCategory`).
- **Slash Commands Gotcha:** Blizzard's `ChatFrame_ImportListToHash` moves entries out of `SlashCmdList` into `hash_SlashCmdList` (and clears `SlashCmdList[key]`) on the first slash command executed, while leaving `_G["SLASH_<KEY><N>"]` intact.
- **Protected Events:** Never register `COMBAT_LOG_EVENT_UNFILTERED` — it is protected in WoW Forever (`16001`) and triggers `ADDON_ACTION_FORBIDDEN` even inside `pcall`. Use `UNIT_SPELLCAST_SUCCEEDED` instead.
- **Global Table Taint:** Never write `SlashCmdList = SlashCmdList or {}` (or reassign any Blizzard global table). Even when already truthy, reassigning `_G.SlashCmdList` taints the global variable and taints Blizzard's `ChatFrameEditBox` / `SlashCommands.lua`, breaking secret-value comparisons in built-in slash commands like `/tm !7`. Always use `if SlashCmdList then SlashCmdList[...] = ... end`.

## Directory Layout
```
BagOfTricks/
├── BagOfTricks.toc          # Manifest & load order (Core -> Settings -> Modules\*)
├── Bindings.xml             # Keybindings (loaded by WoW from addon root; used by Macromind)
├── Core.lua                 # Namespace (BOT / _G.BagOfTricks), module registry, DB, /bot commands
├── Settings.lua             # Sidebar Settings UI ("Global" + per-module sections) & Blizzard Options launcher
├── Modules/
│   ├── StackSize.lua        # Appends max stack size to all item tooltips when > 1
│   ├── AddonCommands.lua    # Searchable UI listing root slash commands of installed addons (/bot commands)
│   ├── DeathRoll.lua        # Two-player Death Roll tracker & one-click roller (opt-in, disabled by default; /bot dr)
│   ├── CampfireBuddy/       # Folded-in Campfire Buddy module (opt-in, disabled by default; /bot cb)
│   └── Macromind/           # Folded-in Macromind module (opt-in, disabled by default; /bot mm, /mm)
├── tests/
│   └── test_bagoftricks.lua # Standalone Lua 5.1+ unit tests with mocked WoW globals
├── deploy.ps1               # Deploys (copy or -Symlink) to <WowLocation>\_forever_\Interface\AddOns\BagOfTricks
├── release.ps1              # Bundles runtime addon files into dist/BagOfTricks-v<version>.zip (excludes dev/tests)
└── README.md
```

## Module Design Requirements
All new functionality and modules MUST meet the following criteria:
1. **Opt-in by default (`defaultEnabled = false`):** Every new module or feature must start **disabled by default** so existing users are never overloaded or surprised by new behavior after an update. Users should explicitly opt in via the Settings UI or `/bot enable <module>`.
2. **Versioned settings & data migrations:** Stored SavedVariables (`BagOfTricksDB` and per-module `BagOfTricksDB.modules[key]`) must be safely migratable across versions whenever a schema or breaking change is introduced:
   - Track a schema version (e.g. `db.schemaVersion`) for any module or global data structure whose format may evolve.
   - Run idempotent, sequential migration steps (`v1 -> v2 -> ...`) on load (`BOT:Init` / `OnEnable`) before applying defaults or reading stored values, preserving user settings and data rather than wiping them.
   - Never assume old keys are absent or new keys already exist in an upgraded user's SavedVariables.

## Adding or Folding In a Module
1. Create `Modules/<ModuleName>.lua` and add `Modules\<ModuleName>.lua` to `BagOfTricks.toc`.
   - `deploy.ps1` copies the entire `Modules/` directory recursively; only update `deploy.ps1` if adding new top-level files or folders.
2. Start the file with `local _, BOT = ...` and avoid leaking globals.
3. Register the module with `BOT:RegisterModule(key, mod)`:
   ```lua
   local MyMod = {
       name = "My Module",
       description = "Short one-line description shown in Settings and /bot status.",
       defaultEnabled = false,  -- new modules must always be opt-in
       openOnBareSlash = false, -- set true if `/bot <key>` should open a UI instead of toggling
       defaults = {             -- persisted under BagOfTricksDB.modules[key]
           schemaVersion = 1,
       },
   }

   function MyMod:OnEnable(db) end
   function MyMod:OnDisable(db) end
   function MyMod:OnSlash(args) end            -- optional: `/bot <key> <args>`
   function MyMod.Toggle() end                 -- optional: adds an "Open" button in Global Settings
   function MyMod:BuildSettings(container) end -- optional: auto-adds a sidebar section in Settings.lua

   BOT:RegisterModule("mymod", MyMod)
   ```
4. Modules that hook WoW events/tooltips should check an `enabled` flag inside callbacks so toggling the module off in Settings or via `/bot disable <key>` takes effect immediately without requiring `/reload`.
5. Keep module-specific state under `BOT:GetModuleDB(key)` (`BagOfTricksDB.modules[key]`).

## Testing & Deployment
- **Unit tests:** Add mock-based tests for pure logic in `tests/test_bagoftricks.lua` (`lua BagOfTricks/tests/test_bagoftricks.lua`).
- **Deploy to WoW Forever:**
  ```powershell
  .\BagOfTricks\deploy.ps1 -WowLocation "C:\Program Files (x86)\World of Warcraft"
  .\BagOfTricks\deploy.ps1 -WowLocation "C:\Program Files (x86)\World of Warcraft" -Symlink
  ```
- **Build redistributable release zip:**
  ```powershell
  .\BagOfTricks\release.ps1
  ```
