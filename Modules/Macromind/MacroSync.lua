local _, BOT = ...
local MM = BOT.Macromind

function MM:SanitizeMacroName(name, fallbackIndex)
    local cleaned = self:Trim(tostring(name or ""))
    if cleaned == "" then
        cleaned = "MM " .. tostring(fallbackIndex or 1)
    end
    if #cleaned > self.MAX_MACRO_NAME then
        cleaned = cleaned:sub(1, self.MAX_MACRO_NAME)
    end
    return cleaned
end

function MM:NormalizeIconForAPI(icon)
    if type(icon) == "number" then
        return icon
    end
    local cleaned = self:Trim(tostring(icon or ""))
    if cleaned == "" then
        return self:GetDefaultIcon()
    end
    local asNumber = tonumber(cleaned)
    if asNumber then
        return asNumber
    end
    -- Strip optional Interface\Icons\ prefix when passing a named icon to CreateMacro/EditMacro
    local stripped = cleaned:gsub("^[Ii][Nn][Tt][Ee][Rr][Ff][Aa][Cc][Ee][\\/][Ii][Cc][Oo][Nn][Ss][\\/]", "")
    return stripped
end

function MM:ResolveIconTexture(icon)
    if type(icon) == "number" then
        return icon
    end
    local cleaned = self:Trim(tostring(icon or ""))
    if cleaned == "" then
        return "Interface\\Icons\\" .. self:GetDefaultIcon()
    end
    local asNumber = tonumber(cleaned)
    if asNumber then
        return asNumber
    end
    if cleaned:find("\\") or cleaned:find("/") then
        return cleaned
    end
    return "Interface\\Icons\\" .. cleaned
end

function MM:FindCharacterMacroIndex(macroName)
    if type(macroName) ~= "string" or macroName == "" then
        return nil
    end

    local maxAccount = _G.MAX_ACCOUNT_MACROS or 120
    local _, numChar = GetNumMacros()
    numChar = numChar or 0

    for idx = maxAccount + 1, maxAccount + numChar do
        local name = GetMacroInfo(idx)
        if name == macroName then
            return idx
        end
    end

    return nil
end

function MM:SyncSlotMacro(slot, previousName)
    if not slot then
        return false, "invalid"
    end
    if InCombatLockdown() then
        return false, "combat"
    end

    local targetIndex = nil
    if previousName and previousName ~= "" then
        targetIndex = self:FindCharacterMacroIndex(previousName)
    end
    if not targetIndex then
        targetIndex = self:FindCharacterMacroIndex(slot.macroName)
    end

    local icon = self:NormalizeIconForAPI(slot.icon)
    local body = slot.body or ""

    self.isSyncingMacro = true
    local ok, err = pcall(function()
        if targetIndex then
            EditMacro(targetIndex, slot.macroName, icon, body)
        else
            local _, numChar = GetNumMacros()
            local maxChar = _G.MAX_CHARACTER_MACROS or self.MAX_SLOTS
            if (numChar or 0) >= maxChar then
                error("MACRO_LIMIT_REACHED")
            end
            CreateMacro(slot.macroName, icon, body, true)
        end
    end)
    self.isSyncingMacro = false

    if not ok then
        if tostring(err):find("MACRO_LIMIT_REACHED") then
            self:Print(
                "Character macro tab is full (" .. tostring(_G.MAX_CHARACTER_MACROS or self.MAX_SLOTS)
                .. "). '" .. slot.macroName .. "' still works from the Macromind window."
            )
            return false, "full"
        end
        self:Print("Failed to sync macro '" .. slot.macroName .. "': " .. tostring(err))
        return false, "error"
    end

    return true
end

function MM:DeleteSlotMacro(slot)
    if not slot or InCombatLockdown() then
        return false
    end

    local index = self:FindCharacterMacroIndex(slot.macroName)
    if not index then
        return false
    end

    self.isSyncingMacro = true
    local ok = pcall(DeleteMacro, index)
    self.isSyncingMacro = false
    return ok
end

function MM:SyncAllPopulatedSlots()
    if InCombatLockdown() or not self.db or not self.db.slots then
        return
    end

    for _, slot in ipairs(self.db.slots) do
        if (slot.body and slot.body ~= "") or self:FindCharacterMacroIndex(slot.macroName) then
            self:SyncSlotMacro(slot)
        end
    end
end

function MM:PickupSlotMacro(slot)
    if not slot then
        return
    end
    if InCombatLockdown() then
        self:Print("Cannot pick up macros while in combat.")
        return
    end

    local index = self:FindCharacterMacroIndex(slot.macroName)
    if not index then
        local synced = self:SyncSlotMacro(slot)
        if synced then
            index = self:FindCharacterMacroIndex(slot.macroName)
        end
    end

    if index then
        PickupMacro(index)
    else
        self:Print("Unable to pick up macro '" .. slot.macroName .. "' — character macro tab may be full.")
    end
end
