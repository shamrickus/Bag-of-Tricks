local _, BOT = ...

-- Macromind module folded into Bag of Tricks.
-- Creates target-based macros in dynamic slots via keybindings, auto-managed
-- item/potion macros, Soul Shard Trimmer, and a floating manager window.

local MM = {
    name = "Macromind",
    settingsTitle = "Macromind",
    description = "Dynamic target macros via keybinds, auto-managed potion/item macros, and floating manager (/bot mm).",
    defaultEnabled = false, -- Opt-in by default
    openOnBareSlash = true,
    schemaVersion = 1,
    charSchemaVersion = 2,
    MAX_SLOTS = 18,
    MAX_MACRO_BODY = 255,
    MAX_MACRO_NAME = 16,
    DEFAULT_TEMPLATE = "/targetexact <TargetName>\n/tm !7\n/targetlasttarget [dead]\n/cleartarget [dead]",
    DEFAULT_ICON = "INV_Misc_Spyglass_02",
    INITIAL_SLOT_COUNT = 3,
    GRAPHICS_CLUTTER_MACRO_NAME = "MM GroundClutter",
    GRAPHICS_CLUTTER_MACRO_ICON = "INV_Misc_Herb_01",
    GRAPHICS_CLUTTER_MACRO_BODY = "/run BagOfTricks.Macromind:ToggleGroundClutter()",
    GRAPHICS_ULTRA_MACRO_NAME = "MM UltraGfx",
    GRAPHICS_ULTRA_MACRO_ICON = "INV_Misc_Spyglass_03",
    GRAPHICS_ULTRA_MACRO_BODY = "/run for k,v in pairs({groundEffectDensity=256,groundEffectFade=370,groundEffectDist=500,lodObjectFadeScale=200,lodObjectCullSize=8,terrainLodDist=1000,ResampleAlwaysSharpen=1,reflectionMode=3,weatherdensity=3})do C_CVar.SetCVar(k,v)end",
}

BOT.Macromind = MM

MM.pendingCaptures = {}
MM.pendingUIRefresh = false
MM.isSyncingMacro = false

local enabled = false

-- Native WoW Key Bindings display labels (referenced by BagOfTricks/Bindings.xml)
_G.BINDING_HEADER_MACROMIND = "Bag of Tricks: Macromind"
_G.BINDING_NAME_MACROMIND_TOGGLE = "Toggle Floating Window"
for i = 1, MM.MAX_SLOTS do
    _G["BINDING_NAME_MACROMIND_SET_" .. i] = "Save Target to Slot " .. i
end

local function IsSecret(value)
    return _G.issecretvalue and _G.issecretvalue(value) or false
end

function MM:IsEnabled()
    return enabled
end

function MM:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[Macromind]|r " .. tostring(msg))
    end
end

function MM:Trim(str)
    if type(str) ~= "string" then
        return ""
    end
    return str:match("^%s*(.-)%s*$")
end

-- Schema migrations (idempotent, versioned)
function MM:MigrateCharDB(charDB, fromVersion, toVersion)
    if fromVersion < 1 then
        -- Opportunistically import from legacy standalone MacromindDB if present
        local legacy = _G.MacromindDB
        if type(legacy) == "table" then
            local keys = {
                "globalTemplate", "defaultIcon", "window", "items",
                "potions", "shardTrimmer", "slots",
            }
            for _, k in ipairs(keys) do
                if charDB[k] == nil and legacy[k] ~= nil then
                    charDB[k] = legacy[k]
                end
            end
        end
    end
    if fromVersion < 2 then
        -- Upgrade untouched v1 default globalTemplate to the new default
        if charDB.globalTemplate == "/targetexact <TargetName>" then
            charDB.globalTemplate = self.DEFAULT_TEMPLATE
        end
    end
end

function MM:GetUniqueDefaultMacroName(preferredIndex)
    local used = {}
    if self.db and self.db.slots then
        for _, slot in ipairs(self.db.slots) do
            if slot.macroName then
                used[slot.macroName] = true
            end
        end
    end

    local candidate = "MM " .. tostring(preferredIndex)
    if not used[candidate] then
        return candidate
    end

    for i = 1, self.MAX_SLOTS * 2 do
        local name = "MM " .. tostring(i)
        if not used[name] then
            return name
        end
    end

    return candidate
end

function MM:GetDefaultIcon()
    if self.db and type(self.db.defaultIcon) == "string" and self:Trim(self.db.defaultIcon) ~= "" then
        return self.db.defaultIcon
    end
    return self.DEFAULT_ICON
end

function MM:ApplyDefaultIconToAllSlots()
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot update macro icons while in combat.")
        return false
    end

    local icon = self:GetDefaultIcon()
    for _, slot in ipairs(self.db.slots or {}) do
        slot.icon = icon
        if (slot.body and slot.body ~= "") or self:FindCharacterMacroIndex(slot.macroName) then
            self:SyncSlotMacro(slot)
        end
    end

    if self.RefreshUI then self:RefreshUI() end
    self:Print("Applied default icon (" .. icon .. ") to all slots.")
    return true
end

function MM:CreateDefaultSlot(index)
    return {
        macroName = self:GetUniqueDefaultMacroName(index),
        targetName = "",
        customTemplate = "",
        body = "",
        icon = self:GetDefaultIcon(),
    }
end

function MM:InitDB()
    local charDB = BOT:GetModuleCharDB("macromind")
    self.db = charDB

    if type(self.db.globalTemplate) ~= "string" or self.db.globalTemplate == "" then
        self.db.globalTemplate = self.DEFAULT_TEMPLATE
    end

    if type(self.db.defaultIcon) ~= "string" or self:Trim(self.db.defaultIcon) == "" then
        self.db.defaultIcon = self.DEFAULT_ICON
    end

    if type(self.db.window) ~= "table" then
        self.db.window = {}
    end
    if type(self.db.window.point) ~= "string" then
        self.db.window.point = "CENTER"
    end
    if type(self.db.window.relativePoint) ~= "string" then
        self.db.window.relativePoint = "CENTER"
    end
    if type(self.db.window.x) ~= "number" then
        self.db.window.x = 0
    end
    if type(self.db.window.y) ~= "number" then
        self.db.window.y = 0
    end
    if self.db.window.shown == nil then
        self.db.window.shown = true
    end
    if self.db.window.locked == nil then
        self.db.window.locked = false
    end

    if type(self.db.items) ~= "table" then
        self.db.items = self.GetDefaultItemRules and self:GetDefaultItemRules() or {}
        if type(self.db.potions) == "table" then
            for _, rule in ipairs(self.db.items) do
                if rule.id == "health_potion" then
                    if self.db.potions.enableHealth ~= nil then
                        rule.enabled = self.db.potions.enableHealth and true or false
                    end
                    if self.db.potions.highestFirst ~= nil then
                        rule.highestFirst = self.db.potions.highestFirst and true or false
                    end
                    if type(self.db.potions.healthIcon) == "string" and self:Trim(self.db.potions.healthIcon) ~= "" then
                        rule.icon = self.db.potions.healthIcon
                    end
                elseif rule.id == "mana_potion" then
                    if self.db.potions.enableMana ~= nil then
                        rule.enabled = self.db.potions.enableMana and true or false
                    end
                    if self.db.potions.highestFirst ~= nil then
                        rule.highestFirst = self.db.potions.highestFirst and true or false
                    end
                    if type(self.db.potions.manaIcon) == "string" and self:Trim(self.db.potions.manaIcon) ~= "" then
                        rule.icon = self.db.potions.manaIcon
                    end
                end
            end
            self.db.potions = nil
        end
    else
        local existingById = {}
        for i, rule in ipairs(self.db.items) do
            if type(rule) == "table" and rule.id then
                existingById[rule.id] = rule
                rule.macroName = self:SanitizeMacroName(rule.macroName, i)
                rule.category = type(rule.category) == "string" and rule.category or "custom"
                rule.stat = type(rule.stat) == "string" and rule.stat or "any"
                rule.customFilter = type(rule.customFilter) == "string" and rule.customFilter or ""
                rule.enabled = rule.enabled and true or false
                rule.highestFirst = rule.highestFirst and true or false
                rule.excludeBuffItems = rule.excludeBuffItems and true or false
                if rule.category == "buff_food" then
                    if type(rule.buffFoodTypes) ~= "table" then
                        rule.buffFoodTypes = {}
                        if type(rule.stat) == "string" and rule.stat ~= "" and rule.stat ~= "any" then
                            rule.buffFoodTypes[rule.stat] = true
                        end
                    end
                end
                if type(rule.icon) ~= "string" or self:Trim(rule.icon) == "" then
                    rule.icon = "INV_MISC_QUESTIONMARK"
                end
            end
        end
        if self.GetDefaultItemRules then
            for _, def in ipairs(self:GetDefaultItemRules()) do
                if not existingById[def.id] then
                    self.db.items[#self.db.items + 1] = def
                end
            end
        end
    end

    if type(self.db.shardTrimmer) ~= "table" then
        self.db.shardTrimmer = {}
    end
    if self.db.shardTrimmer.enabled == nil then
        self.db.shardTrimmer.enabled = false
    end

    if type(self.db.itemGroupCollapsed) ~= "table" then
        self.db.itemGroupCollapsed = {}
    end

    if type(self.db.graphics) ~= "table" then
        self.db.graphics = {}
    end
    if self.db.graphics.groundClutterMinimized == nil then
        self.db.graphics.groundClutterMinimized = false
    end

    if type(self.db.slots) ~= "table" then
        self.db.slots = {}
        for i = 1, self.INITIAL_SLOT_COUNT do
            self.db.slots[i] = self:CreateDefaultSlot(i)
        end
    else
        for i, slot in ipairs(self.db.slots) do
            if type(slot) ~= "table" then
                self.db.slots[i] = self:CreateDefaultSlot(i)
            else
                slot.macroName = self:SanitizeMacroName(slot.macroName, i)
                slot.targetName = type(slot.targetName) == "string" and slot.targetName or ""
                slot.customTemplate = type(slot.customTemplate) == "string" and slot.customTemplate or ""
                slot.body = type(slot.body) == "string" and slot.body or ""
                if slot.icon == nil or slot.icon == "" then
                    slot.icon = self:GetDefaultIcon()
                end
            end
        end
    end
end

function MM:GetEffectiveTemplate(slot)
    if slot and type(slot.customTemplate) == "string" and self:Trim(slot.customTemplate) ~= "" then
        return slot.customTemplate
    end
    return (self.db and self.db.globalTemplate) or self.DEFAULT_TEMPLATE
end

local TARGET_MARKER_NAMES = {
    clear = 0,
    none = 0,
    star = 1,
    circle = 2,
    diamond = 3,
    triangle = 4,
    moon = 5,
    square = 6,
    cross = 7,
    x = 7,
    skull = 8,
}

function MM:BuildMacroBody(slot, targetName)
    local template = self:GetEffectiveTemplate(slot)
    local safeTarget = type(targetName) == "string" and targetName or ""

    local body = template:gsub("<TargetName>", function()
        return safeTarget
    end)

    body = body:gsub("<TargetMarker:([^>]+)>", function(arg)
        local key = self:Trim(arg):lower()
        local num = tonumber(key)
        if num and num >= 0 and num <= 8 then
            return "/tm " .. tostring(math.floor(num))
        end
        local mapped = TARGET_MARKER_NAMES[key]
        if mapped ~= nil then
            return "/tm " .. tostring(mapped)
        end
        return "/tm 8"
    end)

    body = body:gsub("<TargetMarker>", function()
        return "/tm 8"
    end)

    if #body > self.MAX_MACRO_BODY then
        body = body:sub(1, self.MAX_MACRO_BODY)
        self:Print("Warning: generated macro exceeded 255 characters and was truncated.")
    end

    return body
end

function MM:EnsureSlot(slotIndex)
    if slotIndex < 1 or slotIndex > self.MAX_SLOTS then
        return nil
    end

    while #self.db.slots < slotIndex do
        local nextIndex = #self.db.slots + 1
        self.db.slots[nextIndex] = self:CreateDefaultSlot(nextIndex)
    end

    return self.db.slots[slotIndex]
end

function MM:AddSlot()
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot add a macro slot while in combat.")
        return nil
    end

    if #self.db.slots >= self.MAX_SLOTS then
        self:Print("Maximum of " .. self.MAX_SLOTS .. " slots reached (WoW Character Macro limit).")
        return nil
    end

    local newIndex = #self.db.slots + 1
    local slot = self:CreateDefaultSlot(newIndex)
    self.db.slots[newIndex] = slot

    if self.RefreshUI then self:RefreshUI() end
    return newIndex
end

function MM:ClearSlot(slotIndex)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot clear a macro slot while in combat.")
        return false
    end

    local slot = self.db.slots[slotIndex]
    if not slot then
        return false
    end

    slot.targetName = ""
    slot.body = ""

    if self:FindCharacterMacroIndex(slot.macroName) then
        self:SyncSlotMacro(slot)
    end

    if self.RefreshUI then self:RefreshUI() end
    self:Print("Cleared slot " .. slotIndex .. " (" .. slot.macroName .. ").")
    return true
end

function MM:RemoveSlot(slotIndex)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot remove a macro slot while in combat.")
        return false
    end

    local slot = self.db.slots[slotIndex]
    if not slot then
        return false
    end

    local removedName = slot.macroName
    self:DeleteSlotMacro(slot)
    table.remove(self.db.slots, slotIndex)

    if self.CloseEditDialogIfEditing then
        self:CloseEditDialogIfEditing(slotIndex)
    end

    if self.RefreshUI then self:RefreshUI() end
    self:Print("Removed slot " .. slotIndex .. " (" .. removedName .. ").")
    return true
end

function MM:UpdateSlot(slotIndex, updates)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot edit macro slots while in combat.")
        return false
    end

    local slot = self.db.slots[slotIndex]
    if not slot then
        return false
    end

    local previousName = slot.macroName

    if updates.macroName ~= nil then
        slot.macroName = self:SanitizeMacroName(updates.macroName, slotIndex)
    end
    if updates.icon ~= nil then
        local trimmedIcon = self:Trim(tostring(updates.icon))
        slot.icon = trimmedIcon ~= "" and trimmedIcon or self:GetDefaultIcon()
    end
    if updates.customTemplate ~= nil then
        slot.customTemplate = tostring(updates.customTemplate)
    end
    if updates.targetName ~= nil then
        slot.targetName = tostring(updates.targetName)
    end
    if updates.body ~= nil then
        local body = tostring(updates.body)
        if #body > self.MAX_MACRO_BODY then
            body = body:sub(1, self.MAX_MACRO_BODY)
        end
        slot.body = body
    end

    if slot.body ~= "" or self:FindCharacterMacroIndex(previousName) then
        self:SyncSlotMacro(slot, previousName)
    end

    if self.RefreshUI then self:RefreshUI() end
    return true
end

function MM:ApplyTargetToSlot(slotIndex, targetName)
    local slot = self:EnsureSlot(slotIndex)
    if not slot then
        return false
    end

    slot.targetName = targetName
    slot.body = self:BuildMacroBody(slot, targetName)

    self:SyncSlotMacro(slot)
    if self.RefreshUI then self:RefreshUI() end

    self:Print("Slot " .. slotIndex .. " (" .. slot.macroName .. ") -> " .. targetName)
    return true
end

function MM:CaptureTargetToSlot(slotIndex)
    if not enabled or not self.db then
        return
    end

    if type(slotIndex) ~= "number" or slotIndex < 1 or slotIndex > self.MAX_SLOTS then
        return
    end

    if not UnitExists or not UnitExists("target") then
        self:Print("No target selected.")
        return
    end

    local targetName = UnitName("target")
    if IsSecret(targetName) or type(targetName) ~= "string" or targetName == "" then
        self:Print("Cannot read target name in the current state.")
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        self.pendingCaptures[slotIndex] = targetName
        self:Print("In combat — Slot " .. slotIndex .. " will update to '" .. targetName .. "' when combat ends.")
        return
    end

    self:ApplyTargetToSlot(slotIndex, targetName)
end

function MM:FlushPendingCaptures()
    if not enabled or (InCombatLockdown and InCombatLockdown()) then
        return
    end

    local processedAny = false
    for i = 1, self.MAX_SLOTS do
        local targetName = self.pendingCaptures[i]
        if targetName then
            self.pendingCaptures[i] = nil
            self:ApplyTargetToSlot(i, targetName)
            processedAny = true
        end
    end

    if self.pendingUIRefresh and not processedAny then
        self.pendingUIRefresh = false
        if self.RefreshUI then self:RefreshUI() end
    end
end

function MM:SetSlotCaptureKeybind(slotIndex, keyCombo)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot change keybindings while in combat.")
        return false
    end
    if type(slotIndex) ~= "number" or slotIndex < 1 or slotIndex > self.MAX_SLOTS then
        return false
    end

    local command = "MACROMIND_SET_" .. slotIndex
    local key1, key2 = GetBindingKey(command)
    if key1 then
        SetBinding(key1)
    end
    if key2 then
        SetBinding(key2)
    end

    if keyCombo and keyCombo ~= "" then
        local ok = SetBinding(keyCombo, command)
        if not ok then
            self:Print("Could not bind '" .. tostring(keyCombo) .. "' to Slot " .. slotIndex .. ".")
            return false
        end
        SaveBindings(GetCurrentBindingSet())
        self:Print("Slot " .. slotIndex .. " capture keybind set to " .. keyCombo .. ".")
    else
        SaveBindings(GetCurrentBindingSet())
        self:Print("Cleared capture keybind for Slot " .. slotIndex .. ".")
    end

    if self.UpdateKeybindLabels then
        self:UpdateKeybindLabels()
    end
    return true
end

function MM:ClearSlotCaptureKeybind(slotIndex)
    return self:SetSlotCaptureKeybind(slotIndex, nil)
end

-- ============================================================
-- Graphics Helper (Ground Clutter Toggle & Above-Max Graphics)
-- ============================================================
local function GetCVarSafe(name)
    if C_CVar and C_CVar.GetCVar then
        return C_CVar.GetCVar(name)
    elseif GetCVar then
        return GetCVar(name)
    end
    return nil
end

local function SetCVarSafe(name, value)
    if C_CVar and C_CVar.SetCVar then
        return C_CVar.SetCVar(name, value)
    elseif SetCVar then
        return SetCVar(name, value)
    end
    return false
end

MM.ULTRA_GRAPHICS_CVARS = {
    groundEffectDensity = 256,
    groundEffectFade = 370,
    groundEffectDist = 500,
    lodObjectFadeScale = 200,
    lodObjectCullSize = 8,
    terrainLodDist = 1000,
    ResampleAlwaysSharpen = 1,
    reflectionMode = 3,
    weatherdensity = 3,
}

MM.GROUND_CLUTTER_MIN_DENSITY = 16
MM.GROUND_CLUTTER_MIN_DIST = 1

function MM:GetCurrentGroundClutterCVars()
    local density = tonumber(GetCVarSafe("groundEffectDensity")) or 0
    local dist = tonumber(GetCVarSafe("groundEffectDist")) or 0
    return density, dist
end

function MM:ToggleGroundClutter()
    if not self.db then
        self:InitDB()
    end
    local gfx = self.db.graphics
    if type(gfx) ~= "table" then
        gfx = {}
        self.db.graphics = gfx
    end

    local curDensity, curDist = self:GetCurrentGroundClutterCVars()

    -- If user manually raised CVars (e.g. via Above-Max macro) while marked minimized,
    -- treat them as active so the next toggle captures the new values and minimizes again.
    local minDens = tonumber(gfx.appliedMinDensity) or self.GROUND_CLUTTER_MIN_DENSITY
    local minDist = tonumber(gfx.appliedMinDist) or self.GROUND_CLUTTER_MIN_DIST
    if gfx.groundClutterMinimized and (curDensity > minDens or curDist > minDist) then
        gfx.groundClutterMinimized = false
    end

    if not gfx.groundClutterMinimized then
        gfx.savedGroundEffectDensity = curDensity
        gfx.savedGroundEffectDist = curDist
        gfx.groundClutterMinimized = true
        SetCVarSafe("groundEffectDensity", self.GROUND_CLUTTER_MIN_DENSITY)
        SetCVarSafe("groundEffectDist", self.GROUND_CLUTTER_MIN_DIST)
        local actualDensity, actualDist = self:GetCurrentGroundClutterCVars()
        gfx.appliedMinDensity = actualDensity
        gfx.appliedMinDist = actualDist
        self:Print(string.format(
            "Ground clutter minimized (Density=%d, Dist=%d; saved %d / %d).",
            actualDensity, actualDist, curDensity, curDist
        ))
    else
        local restoreDensity = tonumber(gfx.savedGroundEffectDensity) or 64
        local restoreDist = tonumber(gfx.savedGroundEffectDist) or 70
        gfx.groundClutterMinimized = false
        SetCVarSafe("groundEffectDensity", restoreDensity)
        SetCVarSafe("groundEffectDist", restoreDist)
        self:Print(string.format("Ground clutter restored (Density=%d, Dist=%d).", restoreDensity, restoreDist))
    end

    if self.RefreshGraphicsHelperUI then
        self:RefreshGraphicsHelperUI()
    end
end

function MM:ApplyAboveMaxGraphics()
    for k, v in pairs(self.ULTRA_GRAPHICS_CVARS) do
        SetCVarSafe(k, v)
    end
    if self.db and self.db.graphics then
        self.db.graphics.groundClutterMinimized = false
    end
    self:Print("Applied Above-Max graphics CVars.")
    if self.RefreshGraphicsHelperUI then
        self:RefreshGraphicsHelperUI()
    end
end

function MM:SyncGraphicsMacro(kind)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot create or update macros while in combat.")
        return false
    end
    if kind == "clutter" then
        local ok = self:SyncSlotMacro({
            macroName = self.GRAPHICS_CLUTTER_MACRO_NAME,
            icon = self.GRAPHICS_CLUTTER_MACRO_ICON,
            body = self.GRAPHICS_CLUTTER_MACRO_BODY,
        })
        if ok then
            self:Print("Synced macro '" .. self.GRAPHICS_CLUTTER_MACRO_NAME .. "'.")
        end
        return ok
    elseif kind == "ultra" then
        local ok = self:SyncSlotMacro({
            macroName = self.GRAPHICS_ULTRA_MACRO_NAME,
            icon = self.GRAPHICS_ULTRA_MACRO_ICON,
            body = self.GRAPHICS_ULTRA_MACRO_BODY,
        })
        if ok then
            self:Print("Synced macro '" .. self.GRAPHICS_ULTRA_MACRO_NAME .. "'.")
        end
        return ok
    end
    return false
end

function MM:PickupGraphicsMacro(kind)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot pick up macros while in combat.")
        return
    end
    local name = (kind == "ultra") and self.GRAPHICS_ULTRA_MACRO_NAME or self.GRAPHICS_CLUTTER_MACRO_NAME
    local idx = self:FindCharacterMacroIndex(name)
    if not idx then
        if self:SyncGraphicsMacro(kind) then
            idx = self:FindCharacterMacroIndex(name)
        end
    end
    if idx then
        PickupMacro(idx)
    else
        self:Print("Unable to pick up '" .. name .. "' — character macro tab may be full.")
    end
end

-- Global entry points invoked by BagOfTricks/Bindings.xml
function _G.Macromind_CaptureTargetToSlot(slotIndex)
    if not enabled then
        MM:Print("Macromind is disabled. Enable it in /bot Settings or run /bot enable macromind.")
        return
    end
    MM:CaptureTargetToSlot(slotIndex)
end

function _G.Macromind_ToggleWindow()
    if not enabled then
        MM:Print("Macromind is disabled. Enable it in /bot Settings or run /bot enable macromind.")
        return
    end
    if MM.ToggleMainFrame then
        MM:ToggleMainFrame()
    end
end

-- Event dispatcher (registered only while module is enabled)
local EVENTS = {
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "UPDATE_BINDINGS",
    "UPDATE_MACROS",
    "BAG_UPDATE_DELAYED",
    "PLAYER_LEVEL_UP",
    "SKILL_LINES_CHANGED",
}

local eventFrame = CreateFrame and CreateFrame("Frame")
if eventFrame then
    eventFrame:SetScript("OnEvent", function(_, event)
        if not enabled then return end
        if event == "PLAYER_LOGIN" then
            if not (InCombatLockdown and InCombatLockdown()) then
                if MM.SyncAllPopulatedSlots then MM:SyncAllPopulatedSlots() end
                if MM.SyncItemMacros then MM:SyncItemMacros() end
            end
            if MM.RefreshUI then MM:RefreshUI() end
        elseif event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_LEVEL_UP" or event == "SKILL_LINES_CHANGED" then
            if MM.SyncItemMacros then MM:SyncItemMacros() end
        elseif event == "PLAYER_REGEN_DISABLED" then
            if MM.CancelKeybindCapture then MM:CancelKeybindCapture() end
        elseif event == "PLAYER_REGEN_ENABLED" then
            MM:FlushPendingCaptures()
            if MM.pendingItemScan and MM.SyncItemMacros then
                MM:SyncItemMacros()
            end
        elseif event == "UPDATE_BINDINGS" then
            if MM.UpdateKeybindLabels then MM:UpdateKeybindLabels() end
        elseif event == "UPDATE_MACROS" then
            if not MM.isSyncingMacro and not (InCombatLockdown and InCombatLockdown()) then
                if MM.RefreshUI then MM:RefreshUI() end
                if MM.RefreshItemUI then MM:RefreshItemUI() end
                if MM.settingsFrame and MM.settingsFrame:IsShown() and MM.RefreshMacroHelperList then
                    MM:RefreshMacroHelperList()
                end
            end
        end
    end)
end

-- Module lifecycle
function MM:OnEnable()
    enabled = true
    self:InitDB()

    if eventFrame then
        for _, ev in ipairs(EVENTS) do
            pcall(eventFrame.RegisterEvent, eventFrame, ev)
        end
    end

    if self.InitUI then
        self:InitUI()
        if self.mainFrame and self.db and self.db.window then
            if self.db.window.shown then
                self.mainFrame:Show()
            else
                self.mainFrame:Hide()
            end
        end
    end

    if not (InCombatLockdown and InCombatLockdown()) then
        if self.SyncAllPopulatedSlots then self:SyncAllPopulatedSlots() end
        if self.SyncItemMacros then self:SyncItemMacros() end
    end
    if self.RefreshUI then self:RefreshUI() end
end

function MM:OnDisable()
    enabled = false
    if eventFrame then
        eventFrame:UnregisterAllEvents()
    end
    if self.HideAllWindows then
        self:HideAllWindows()
    end
end

function MM.Toggle()
    if not enabled then
        BOT.Print("Macromind is disabled. Enable it in /bot Settings or run /bot enable macromind.")
        return
    end
    if MM.ToggleMainFrame then
        MM:ToggleMainFrame()
    end
end

function MM:OnSlash(msg)
    if not enabled then
        BOT.Print("Macromind is disabled. Enable it in /bot Settings or run /bot enable macromind.")
        return
    end

    local cmd = self:Trim(msg or ""):lower()
    if cmd == "" or cmd == "toggle" then
        if self.ToggleMainFrame then self:ToggleMainFrame() end
    elseif cmd == "show" then
        if self.SetMainFrameShown then self:SetMainFrameShown(true) end
    elseif cmd == "hide" then
        if self.SetMainFrameShown then self:SetMainFrameShown(false) end
    elseif cmd == "settings" or cmd == "config" or cmd == "options" then
        if self.OpenSettingsDialog then self:OpenSettingsDialog() end
    elseif cmd == "reset" then
        if self.ResetWindowPosition then self:ResetWindowPosition() end
    elseif cmd == "trimshards" or cmd == "trim" then
        if self.TrimExcessSoulShard then
            self:TrimExcessSoulShard(false)
        end
    elseif cmd == "clutter" or cmd == "groundclutter" then
        self:ToggleGroundClutter()
    elseif cmd == "ultragfx" or cmd == "maxgfx" then
        self:ApplyAboveMaxGraphics()
    elseif cmd == "help" then
        self:Print("Commands:")
        self:Print("  /bot mm — Toggle the floating Macromind window")
        self:Print("  /bot mm show | hide — Show or hide the window")
        self:Print("  /bot mm settings — Open Target, Item, Macro, & Graphics Helper settings")
        self:Print("  /bot mm clutter — Toggle groundEffectDensity & groundEffectDist to/from minimum")
        self:Print("  /bot mm ultragfx — Apply Above-Max graphics CVars")
        self:Print("  /bot mm trimshards — Destroy 1 excess Soul Shard beyond Soul/Reagent Bag capacity")
        self:Print("  /bot mm reset — Reset window position to screen center")
        self:Print("Tip: Click any slot's Bind button or open Options -> Keybindings -> Bag of Tricks: Macromind.")
    else
        self:Print("Unknown command '" .. cmd .. "'. Type /bot mm help for usage.")
    end
end

-- Bag of Tricks Settings sidebar section
function MM:BuildSettings(container)
    local title = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", container, "TOPLEFT", 12, -12)
    title:SetText("|cff33ccffMacromind|r")

    local line = container:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    line:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    line:SetColorTexture(0.20, 0.70, 0.90, 0.40)

    local desc = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -8)
    desc:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetText("Dynamic target-capture macro slots via keybindings, auto-managed Health/Mana/Item macros, Soul Shard Trimmer, and Macro Helper.")

    local toggleWinBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    toggleWinBtn:SetSize(160, 24)
    toggleWinBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -14)
    toggleWinBtn:SetText("Toggle Floating Window")
    toggleWinBtn:SetScript("OnClick", function()
        MM.Toggle()
    end)

    local openCfgBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    openCfgBtn:SetSize(175, 24)
    openCfgBtn:SetPoint("LEFT", toggleWinBtn, "RIGHT", 8, 0)
    openCfgBtn:SetText("Open Macromind Config")
    openCfgBtn:SetScript("OnClick", function()
        if not enabled then
            BOT.Print("Macromind is disabled. Enable it in Global Settings first.")
            return
        end
        if MM.OpenSettingsDialog then
            MM:OpenSettingsDialog()
        end
    end)

    local resetPosBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    resetPosBtn:SetSize(160, 24)
    resetPosBtn:SetPoint("TOPLEFT", toggleWinBtn, "BOTTOMLEFT", 0, -8)
    resetPosBtn:SetText("Reset Window Position")
    resetPosBtn:SetScript("OnClick", function()
        if not enabled then
            BOT.Print("Macromind is disabled. Enable it in Global Settings first.")
            return
        end
        if MM.ResetWindowPosition then
            MM:ResetWindowPosition()
        end
    end)

    local trimBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    trimBtn:SetSize(175, 24)
    trimBtn:SetPoint("LEFT", resetPosBtn, "RIGHT", 8, 0)
    trimBtn:SetText("Trim 1 Excess Soul Shard")
    trimBtn:SetScript("OnClick", function()
        if not enabled then
            BOT.Print("Macromind is disabled. Enable it in Global Settings first.")
            return
        end
        if MM.TrimExcessSoulShard then
            MM:TrimExcessSoulShard(false)
        end
    end)

    local cbLock = CreateFrame("CheckButton", nil, container, "UICheckButtonTemplate")
    cbLock:SetSize(24, 24)
    cbLock:SetPoint("TOPLEFT", resetPosBtn, "BOTTOMLEFT", 0, -14)
    cbLock.label = cbLock:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbLock.label:SetPoint("LEFT", cbLock, "RIGHT", 6, 0)
    cbLock.label:SetText("Lock floating window position")
    cbLock:SetScript("OnClick", function(self)
        local cdb = BOT:GetModuleCharDB("macromind")
        if cdb then
            cdb.window = cdb.window or {}
            cdb.window.locked = self:GetChecked() and true or false
        end
        if MM.UpdateLockButton then MM:UpdateLockButton() end
    end)

    local cbShard = CreateFrame("CheckButton", nil, container, "UICheckButtonTemplate")
    cbShard:SetSize(24, 24)
    cbShard:SetPoint("TOPLEFT", cbLock, "BOTTOMLEFT", 0, -4)
    cbShard.label = cbShard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbShard.label:SetPoint("LEFT", cbShard, "RIGHT", 6, 0)
    cbShard.label:SetText("Show Soul Shard Trimmer bar on floating window")
    cbShard:SetScript("OnClick", function(self)
        local cdb = BOT:GetModuleCharDB("macromind")
        if cdb then
            cdb.shardTrimmer = cdb.shardTrimmer or {}
            cdb.shardTrimmer.enabled = self:GetChecked() and true or false
        end
        if MM.RefreshUI then MM:RefreshUI() end
    end)

    local hint = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", cbShard, "BOTTOMLEFT", 4, -14)
    hint:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText("Slash commands: /bot mm (or /mm), /bot mm settings, /bot mm show|hide, /bot mm trimshards, /bot mm reset.\nKeybindings: Esc -> Options -> Keybindings -> Bag of Tricks: Macromind.")

    container:SetScript("OnShow", function()
        local cdb = BOT:GetModuleCharDB("macromind")
        cbLock:SetChecked(cdb and cdb.window and cdb.window.locked == true)
        cbShard:SetChecked(cdb and cdb.shardTrimmer and cdb.shardTrimmer.enabled == true)
    end)
end

-- Register /mm compatibility alias if standalone Macromind is not loaded
if SlashCmdList and not SlashCmdList["MACROMIND"] and not (hash_SlashCmdList and hash_SlashCmdList["/MM"]) then
    SLASH_BOT_MACROMIND1 = "/mm"
    SLASH_BOT_MACROMIND2 = "/macromind"
    SlashCmdList["BOT_MACROMIND"] = function(msg)
        MM:OnSlash(msg)
    end
end

BOT:RegisterModule("macromind", MM)
