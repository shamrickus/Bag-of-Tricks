local _, BOT = ...
local CB = BOT.CampfireBuddy

-- Augments native WoW world-object and NPC tooltips (GameTooltip) for placed
-- Campfires and Profession Fixtures with buff info and tracked time remaining.

CB.Tooltips = {}

local function GetTooltipTitle(tooltip, data)
    if data and data.lines and data.lines[1] and data.lines[1].leftText then
        return data.lines[1].leftText
    end
    local name = tooltip and tooltip.GetName and tooltip:GetName()
    if name then
        local left1 = _G[name .. "TextLeft1"]
        if left1 and left1.GetText then
            return left1:GetText()
        end
    end
    return nil
end

local function AppendCampfireInfo(tooltip, match)
    if CB.PruneExpiredTimers then CB.PruneExpiredTimers() end
    local now = time and time() or 0
    local active = CB.State.activeFire
    local hasActive = active and active.expiresAt and active.expiresAt > now

    local fireDef = match.fireDef
    if match.generic and hasActive and active.key and CB.Data.CAMPFIRE_BY_KEY[active.key] then
        fireDef = CB.Data.CAMPFIRE_BY_KEY[active.key]
    end

    local placedCount, statBuffs = 0, {}
    if CB.GetActiveCampfireSummary then
        placedCount, statBuffs = CB.GetActiveCampfireSummary()
    end

    tooltip:AddLine(" ")
    tooltip:AddLine("|cffFF9933Campfire Buddy|r")
    if fireDef then
        local countColor = (placedCount >= fireDef.slots) and { 0.95, 0.78, 0.20 } or { 1, 1, 1 }
        tooltip:AddDoubleLine(
            "Fixtures Used:",
            string.format("%d / %d (%s)", placedCount, fireDef.slots, fireDef.name),
            0.85, 0.85, 0.85,
            countColor[1], countColor[2], countColor[3]
        )
    end

    if hasActive then
        local rem = active.expiresAt - now
        local byStr = active.placer and (" (" .. CB.ShortName(active.placer) .. ")") or ""
        tooltip:AddDoubleLine("Time Left:", CB.FormatCountdown(rem) .. byStr, 0.85, 0.85, 0.85, 0.35, 0.90, 1.0)
    else
        tooltip:AddDoubleLine("Time Left:", "Unknown (not tracked)", 0.85, 0.85, 0.85, 0.65, 0.65, 0.65)
    end

    if #statBuffs > 0 then
        tooltip:AddLine("Active Buffs:", 0.85, 0.85, 0.85)
        for _, buff in ipairs(statBuffs) do
            tooltip:AddLine("  " .. buff, 0.25, 0.95, 0.45)
        end
    else
        tooltip:AddDoubleLine("Active Buffs:", "None tracked", 0.85, 0.85, 0.85, 0.65, 0.65, 0.65)
    end
end

local function AppendFixtureInfo(tooltip, match)
    if CB.PruneExpiredTimers then CB.PruneExpiredTimers() end
    local now = time and time() or 0
    local fam = match.famDef
    if not fam then return end

    tooltip:AddLine(" ")
    tooltip:AddLine("|cffFF9933Campfire Buddy|r")
    tooltip:AddDoubleLine("Buff:", fam.buffName or fam.shortName, 0.85, 0.85, 0.85, 0.25, 0.95, 0.45)

    if match.tier and match.tier > 1 then
        tooltip:AddDoubleLine("Tier:", string.format("Tier %d (%s)", match.tier, fam.profession), 0.85, 0.85, 0.85, 0.55, 0.80, 1.0)
    else
        tooltip:AddDoubleLine("Profession:", fam.profession, 0.85, 0.85, 0.85, 0.90, 0.90, 0.90)
    end

    if fam.exclusiveBuff then
        tooltip:AddDoubleLine("Exclusive with:", fam.exclusiveBuff, 0.70, 0.70, 0.70, 0.85, 0.70, 0.40)
    end

    local placedEntry = CB.State.placed and CB.State.placed[match.family]
    if type(placedEntry) == "table" and placedEntry.expiresAt and placedEntry.expiresAt > now then
        local rem = placedEntry.expiresAt - now
        local byStr = placedEntry.player and (" (" .. CB.ShortName(placedEntry.player) .. ")") or ""
        tooltip:AddDoubleLine("Time Left:", CB.FormatCountdown(rem) .. byStr, 0.85, 0.85, 0.85, 0.35, 0.90, 1.0)
    else
        local activeFire = CB.State.activeFire
        if activeFire and activeFire.expiresAt and activeFire.expiresAt > now then
            local fireRem = activeFire.expiresAt - now
            tooltip:AddDoubleLine("Time Left:", "Unknown (Fire: " .. CB.FormatCountdown(fireRem) .. ")", 0.85, 0.85, 0.85, 0.75, 0.75, 0.75)
        else
            tooltip:AddDoubleLine("Time Left:", "Unknown (not tracked)", 0.85, 0.85, 0.85, 0.65, 0.65, 0.65)
        end
    end
end

local function DecorateTooltip(tooltip, data)
    if not CB.IsEnabled or not CB.IsEnabled() then return end
    if not tooltip or tooltip ~= GameTooltip then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    if tooltip._botCbStamped then return end

    local title = GetTooltipTitle(tooltip, data)
    if not title or (issecretvalue and issecretvalue(title)) or type(title) ~= "string" then return end

    local match = CB.Data.MatchWorldObject and CB.Data.MatchWorldObject(title)
    if not match then return end

    tooltip._botCbStamped = true
    if match.kind == "CAMPFIRE" then
        AppendCampfireInfo(tooltip, match)
    elseif match.kind == "FIXTURE" then
        AppendFixtureInfo(tooltip, match)
    end
    tooltip:Show()
end

local initialized = false
function CB.Tooltips.Init()
    if initialized then return end
    if not GameTooltip then return end
    initialized = true

    GameTooltip:HookScript("OnTooltipCleared", function(self)
        self._botCbStamped = nil
    end)
    GameTooltip:HookScript("OnHide", function(self)
        self._botCbStamped = nil
    end)

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        if Enum.TooltipDataType.Object then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, DecorateTooltip)
        end
        if Enum.TooltipDataType.Unit then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, DecorateTooltip)
        end
    end

    GameTooltip:HookScript("OnShow", function(self)
        DecorateTooltip(self, nil)
    end)
end
