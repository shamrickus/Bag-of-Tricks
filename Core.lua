local ADDON_NAME, BOT = ...
_G.BagOfTricks = BOT

local function GetAddonVersion()
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local v = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
        if v and v ~= "" then return v end
    elseif GetAddOnMetadata then
        local v = GetAddOnMetadata(ADDON_NAME, "Version")
        if v and v ~= "" then return v end
    end
    return "dev"
end

BOT.VERSION = GetAddonVersion()
BOT.SCHEMA_VERSION = 1
BOT.Modules = {}
BOT.ModuleOrder = {}

local initialized = false

local function CopyDefaults(dst, src)
    if type(src) ~= "table" then return end
    for k, v in pairs(src) do
        if dst[k] == nil then
            if type(v) == "table" then
                dst[k] = {}
                CopyDefaults(dst[k], v)
            else
                dst[k] = v
            end
        elseif type(v) == "table" and type(dst[k]) == "table" then
            CopyDefaults(dst[k], v)
        end
    end
end

function BOT.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66CCFF[Bag of Tricks]|r " .. tostring(msg))
    end
end

local function EnsureModuleDB(key, mod)
    BagOfTricksDB = BagOfTricksDB or {}
    if BagOfTricksDB.schemaVersion == nil then
        BagOfTricksDB.schemaVersion = BOT.SCHEMA_VERSION
    end
    BagOfTricksDB.modules = BagOfTricksDB.modules or {}

    local mdb = BagOfTricksDB.modules[key]
    if type(mdb) ~= "table" then
        mdb = {}
        BagOfTricksDB.modules[key] = mdb
    end

    if mod.schemaVersion then
        local curVer = tonumber(mdb.schemaVersion) or 0
        if curVer < mod.schemaVersion then
            if type(mod.MigrateDB) == "function" then
                mod:MigrateDB(mdb, curVer, mod.schemaVersion)
            end
            mdb.schemaVersion = mod.schemaVersion
        end
    end

    if mdb.enabled == nil then
        mdb.enabled = (mod.defaultEnabled == true)
    end
    if mod.defaults then
        CopyDefaults(mdb, mod.defaults)
    end
    return mdb
end

local function EnsureModuleCharDB(key, mod)
    BagOfTricksCharDB = BagOfTricksCharDB or {}
    if BagOfTricksCharDB.schemaVersion == nil then
        BagOfTricksCharDB.schemaVersion = BOT.SCHEMA_VERSION
    end
    BagOfTricksCharDB.modules = BagOfTricksCharDB.modules or {}

    local cdb = BagOfTricksCharDB.modules[key]
    if type(cdb) ~= "table" then
        cdb = {}
        BagOfTricksCharDB.modules[key] = cdb
    end

    local targetVer = mod.charSchemaVersion or mod.schemaVersion
    if targetVer then
        local curVer = tonumber(cdb.schemaVersion) or 0
        if curVer < targetVer then
            if type(mod.MigrateCharDB) == "function" then
                mod:MigrateCharDB(cdb, curVer, targetVer)
            end
            cdb.schemaVersion = targetVer
        end
    end

    if mod.charDefaults then
        CopyDefaults(cdb, mod.charDefaults)
    end
    return cdb
end

function BOT:RegisterModule(key, mod)
    assert(type(key) == "string" and key ~= "", "Module key must be a non-empty string")
    assert(type(mod) == "table", "Module definition must be a table")

    local lowerKey = key:lower()
    mod.key = lowerKey
    mod.name = mod.name or key
    mod.description = mod.description or ""
    if mod.defaultEnabled == nil then
        mod.defaultEnabled = false
    end

    if not self.Modules[lowerKey] then
        table.insert(self.ModuleOrder, lowerKey)
    end
    self.Modules[lowerKey] = mod

    if initialized then
        local mdb = EnsureModuleDB(lowerKey, mod)
        local cdb = EnsureModuleCharDB(lowerKey, mod)
        if mdb.enabled and mod.OnEnable then
            mod:OnEnable(mdb, cdb)
        end
    end

    return mod
end

function BOT:GetModuleDB(key)
    local lowerKey = key and key:lower()
    local mod = lowerKey and self.Modules[lowerKey]
    if not mod then return nil end
    return EnsureModuleDB(lowerKey, mod)
end

function BOT:GetModuleCharDB(key)
    local lowerKey = key and key:lower()
    local mod = lowerKey and self.Modules[lowerKey]
    if not mod then return nil end
    return EnsureModuleCharDB(lowerKey, mod)
end

function BOT:IsModuleEnabled(key)
    local mdb = self:GetModuleDB(key)
    return mdb ~= nil and mdb.enabled == true
end

function BOT:SetModuleEnabled(key, enabled)
    local lowerKey = key and key:lower()
    local mod = lowerKey and self.Modules[lowerKey]
    if not mod then
        return false, "Unknown module: " .. tostring(key)
    end

    local mdb = EnsureModuleDB(lowerKey, mod)
    local cdb = EnsureModuleCharDB(lowerKey, mod)
    local newState = not not enabled
    if mdb.enabled == newState then
        return true, mod.name .. " is already " .. (newState and "enabled" or "disabled") .. "."
    end

    mdb.enabled = newState
    if newState then
        if mod.OnEnable then mod:OnEnable(mdb, cdb) end
    else
        if mod.OnDisable then mod:OnDisable(mdb, cdb) end
    end

    if self.Settings and self.Settings.Refresh then
        self.Settings.Refresh()
    end

    return true, mod.name .. " " .. (newState and "|cff33ff66enabled|r" or "|cffff5555disabled|r") .. "."
end

function BOT:Init()
    if initialized then return end
    initialized = true

    BagOfTricksDB = BagOfTricksDB or {}
    if BagOfTricksDB.schemaVersion == nil then
        BagOfTricksDB.schemaVersion = BOT.SCHEMA_VERSION
    end
    BagOfTricksDB.modules = BagOfTricksDB.modules or {}

    BagOfTricksCharDB = BagOfTricksCharDB or {}
    if BagOfTricksCharDB.schemaVersion == nil then
        BagOfTricksCharDB.schemaVersion = BOT.SCHEMA_VERSION
    end
    BagOfTricksCharDB.modules = BagOfTricksCharDB.modules or {}

    for _, key in ipairs(self.ModuleOrder) do
        local mod = self.Modules[key]
        if mod then
            local mdb = EnsureModuleDB(key, mod)
            local cdb = EnsureModuleCharDB(key, mod)
            if mdb.enabled and mod.OnEnable then
                mod:OnEnable(mdb, cdb)
            end
        end
    end

    if self.Settings and self.Settings.Init then
        self.Settings.Init()
    end
end

function BOT:PrintStatus()
    BOT.Print("v" .. BOT.VERSION .. " — Registered modules:")
    if #self.ModuleOrder == 0 then
        BOT.Print("  (none)")
        return
    end
    for _, key in ipairs(self.ModuleOrder) do
        local mod = self.Modules[key]
        local status = self:IsModuleEnabled(key) and "|cff33ff66ON|r" or "|cffff5555OFF|r"
        local desc = (mod.description and mod.description ~= "") and (" - " .. mod.description) or ""
        BOT.Print(string.format("  [%s] |cffffffff%s|r (%s)%s", status, mod.name, key, desc))
    end
end

function BOT:PrintHelp()
    BOT.Print("Commands:")
    BOT.Print("  /bot — Open the Bag of Tricks Settings window")
    BOT.Print("  /bot settings (or config / options) — Open the Settings window")
    BOT.Print("  /bot status (or list) — Print modules and their status in chat")
    BOT.Print("  /bot commands (or /bot slash) — Open the Addon Slash Commands UI")
    BOT.Print("  /bot cb (or /bot campfire) — Campfire Buddy commands (when enabled)")
    BOT.Print("  /bot mm (or /bot macromind) — Macromind commands (when enabled)")
    BOT.Print("  /bot dr (or /bot deathroll) — Death Roll tracker & roller (when enabled)")
    BOT.Print("  /bot toggle <module> — Toggle a module on or off")
    BOT.Print("  /bot enable <module> — Enable a module")
    BOT.Print("  /bot disable <module> — Disable a module")
    BOT.Print("  /bot help — Show this help message")
end

function BOT:HandleSlashCommand(msg)
    local trimmed = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, rest = trimmed:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "" or cmd == "settings" or cmd == "config" or cmd == "options" then
        if not (self.Settings and self.Settings.Toggle and self.Settings.Toggle()) then
            self:PrintStatus()
        end
    elseif cmd == "list" or cmd == "status" then
        self:PrintStatus()
    elseif cmd == "help" or cmd == "?" then
        self:PrintHelp()
    elseif cmd == "slash" or cmd == "addons" then
        local mod = self.Modules["commands"]
        if mod and mod.OnSlash then
            mod:OnSlash(rest or "")
        end
    elseif cmd == "cb" or cmd == "campfire" then
        local mod = self.Modules["campfirebuddy"]
        if mod and mod.OnSlash then
            mod:OnSlash(rest or "")
        end
    elseif cmd == "mm" then
        local mod = self.Modules["macromind"]
        if mod and mod.OnSlash then
            mod:OnSlash(rest or "")
        end
    elseif cmd == "dr" then
        local mod = self.Modules["deathroll"]
        if mod and mod.OnSlash then
            mod:OnSlash(rest or "")
        end
    elseif cmd == "enable" or cmd == "on" then
        local target = rest:match("^(%S+)")
        if not target then
            BOT.Print("Usage: /bot enable <module>")
            return
        end
        local _, response = self:SetModuleEnabled(target, true)
        BOT.Print(response)
    elseif cmd == "disable" or cmd == "off" then
        local target = rest:match("^(%S+)")
        if not target then
            BOT.Print("Usage: /bot disable <module>")
            return
        end
        local _, response = self:SetModuleEnabled(target, false)
        BOT.Print(response)
    elseif cmd == "toggle" then
        local target = rest:match("^(%S+)")
        if not target then
            BOT.Print("Usage: /bot toggle <module>")
            return
        end
        local _, response = self:SetModuleEnabled(target, not self:IsModuleEnabled(target))
        BOT.Print(response)
    elseif self.Modules[cmd] then
        local mod = self.Modules[cmd]
        if (rest ~= "" or mod.openOnBareSlash) and mod.OnSlash then
            mod:OnSlash(rest)
        else
            local _, response = self:SetModuleEnabled(cmd, not self:IsModuleEnabled(cmd))
            BOT.Print(response)
        end
    else
        BOT.Print("Unknown command: " .. cmd .. ". Type /bot help for usage.")
    end
end

-- Event bootstrap
local eventFrame = CreateFrame and CreateFrame("Frame")
if eventFrame then
    eventFrame:RegisterEvent("ADDON_LOADED")
    eventFrame:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" and name == ADDON_NAME then
            BOT:Init()
        end
    end)
end

-- Slash commands
SLASH_BAGOFTRICKS1 = "/bot"
SLASH_BAGOFTRICKS2 = "/bagoftricks"
if SlashCmdList then
    SlashCmdList["BAGOFTRICKS"] = function(msg)
        BOT:HandleSlashCommand(msg)
    end
end
