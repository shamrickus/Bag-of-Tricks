local _, BOT = ...
local CB = BOT.CampfireBuddy

CB.Scanner = {}

-- Cross-version WoW API helpers (supports modern Retail/Forever 16001 C_* APIs with Classic fallbacks)

local function GetSpellInfoSafe(spellIDOrName)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellIDOrName)
        if info then
            return info.name, info.spellID, info.iconID
        end
    elseif GetSpellInfo then
        local name, _, icon, _, _, _, spellID = GetSpellInfo(spellIDOrName)
        if name then
            return name, spellID, icon
        end
    end
    return nil
end

local function GetSpellCooldownSafe(spellIDOrName)
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(spellIDOrName)
        if info and info.startTime and info.duration then
            return info.startTime, info.duration
        end
    elseif GetSpellCooldown then
        local startTime, duration = GetSpellCooldown(spellIDOrName)
        if startTime and duration then
            return startTime, duration
        end
    end
    return 0, 0
end

local function IsSpellKnownSafe(spellIDOrName)
    if type(spellIDOrName) == "number" then
        if IsPlayerSpell and IsPlayerSpell(spellIDOrName) then return true, spellIDOrName end
        if IsSpellKnownOrOverridesKnown and IsSpellKnownOrOverridesKnown(spellIDOrName) then return true, spellIDOrName end
        if IsSpellKnown and IsSpellKnown(spellIDOrName) then return true, spellIDOrName end
        if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellIDOrName) then return true, spellIDOrName end
        if C_SpellBook and C_SpellBook.IsSpellInSpellBook and C_SpellBook.IsSpellInSpellBook(spellIDOrName) then return true, spellIDOrName end
        return false, nil, nil
    end
    local name, spellID = GetSpellInfoSafe(spellIDOrName)
    if spellID then
        if IsSpellKnownSafe(spellID) then
            return true, spellID, name
        end
        if C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell then
            local slot = C_SpellBook.FindSpellBookSlotForSpell(spellID)
            if slot then return true, spellID, name end
        end
    end
    return false, nil, nil
end

local function BuildSpellbookIndex()
    local index = {}

    local function indexFlyout(flyoutID)
        if not flyoutID or not GetFlyoutInfo or not GetFlyoutSlotInfo then return end
        local _, _, numSlots, isKnown = GetFlyoutInfo(flyoutID)
        if not isKnown or not numSlots then return end
        for j = 1, numSlots do
            local spellID, overrideSpellID, slotKnown, spellName = GetFlyoutSlotInfo(flyoutID, j)
            if slotKnown then
                local effectiveID = overrideSpellID or spellID
                local resolvedName = spellName or (effectiveID and GetSpellInfoSafe(effectiveID))
                if resolvedName then
                    index[resolvedName:lower()] = { name = resolvedName, spellID = effectiveID }
                end
            end
        end
    end

    local function indexModernSlot(slot)
        if not (C_SpellBook and C_SpellBook.GetSpellBookItemInfo) then return end
        local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
        local ok, item = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
        if not ok or not item then return end

        local isFlyout = (Enum and Enum.SpellBookItemType and item.itemType == Enum.SpellBookItemType.Flyout)
        if isFlyout then
            indexFlyout(item.actionID or item.spellID)
            return
        end

        local sID = item.spellID or item.actionID
        local sName = item.name or (sID and GetSpellInfoSafe(sID))
        if sName and sID then
            index[sName:lower()] = { name = sName, spellID = sID }
        end
    end

    local function indexLegacySlot(slot)
        if not GetSpellBookItemName then return end
        local bookType = BOOKTYPE_SPELL or "spell"
        local spellType, actionID
        if GetSpellBookItemInfo then
            spellType, actionID = GetSpellBookItemInfo(slot, bookType)
        end
        if spellType == "FLYOUT" then
            indexFlyout(actionID)
            return
        end
        local spellName = GetSpellBookItemName(slot, bookType)
        if spellName then
            local _, spellID = GetSpellInfoSafe(spellName)
            index[spellName:lower()] = { name = spellName, spellID = spellID or actionID }
        end
    end

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
        local numLines = C_SpellBook.GetNumSpellBookSkillLines() or 0
        for i = 1, numLines do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line and line.itemIndexOffset and line.numSpellBookItems then
                for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    indexModernSlot(slot)
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo then
        local numTabs = GetNumSpellTabs() or 0
        for t = 1, numTabs do
            local _, _, offset, numSlots = GetSpellTabInfo(t)
            for slot = offset + 1, offset + numSlots do
                indexLegacySlot(slot)
            end
        end
    end

    if GetProfessions and GetProfessionInfo then
        local profs = { GetProfessions() }
        for _, profIndex in ipairs(profs) do
            if profIndex then
                local _, _, _, _, numSpells, spellOffset = GetProfessionInfo(profIndex)
                if numSpells and spellOffset and numSpells > 0 then
                    for slot = spellOffset + 1, spellOffset + numSpells do
                        if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
                            indexModernSlot(slot)
                        else
                            indexLegacySlot(slot)
                        end
                    end
                end
            end
        end
    end

    return index
end

local function BuildBagItemIndex()
    local counts = {}
    local maxBag = NUM_BAG_SLOTS or 4
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then
        if Enum.BagIndex.ReagentBag > maxBag then
            maxBag = Enum.BagIndex.ReagentBag
        end
    end

    local getNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local getItemInfo = C_Container and C_Container.GetContainerItemInfo
    local getItemInfoLegacy = GetContainerItemInfo

    if not getNumSlots then return counts end

    for bag = 0, maxBag do
        local slots = getNumSlots(bag) or 0
        for slot = 1, slots do
            local itemID, stackCount, itemLink
            if getItemInfo then
                local info = getItemInfo(bag, slot)
                if info then
                    itemID = info.itemID
                    stackCount = info.stackCount or 1
                    itemLink = info.hyperlink
                end
            elseif getItemInfoLegacy then
                local _, count, _, _, _, _, link, _, _, id = getItemInfoLegacy(bag, slot)
                itemID = id
                stackCount = count or 1
                itemLink = link
            end

            if itemID then
                counts[itemID] = (counts[itemID] or 0) + (stackCount or 1)
                local itemName = itemLink and itemLink:match("%[(.-)%]")
                if not itemName and C_Item and C_Item.GetItemNameByID then
                    itemName = C_Item.GetItemNameByID(itemID)
                elseif not itemName and GetItemInfo then
                    itemName = GetItemInfo(itemID)
                end
                if itemName then
                    local key = itemName:lower()
                    counts[key] = (counts[key] or 0) + (stackCount or 1)
                end
            end
        end
    end

    return counts
end

function CB.Scanner.ScanBank()
    local charDB = CB.GetCharDB()
    if not charDB then return end
    local cache = {}

    local getNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local getItemInfo = C_Container and C_Container.GetContainerItemInfo
    local getItemInfoLegacy = GetContainerItemInfo
    if not getNumSlots then return end

    local containers = {}
    local bankContainer = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
    table.insert(containers, bankContainer)

    local reagentBank = (Enum and Enum.BagIndex and Enum.BagIndex.Reagentbank) or REAGENTBANK_CONTAINER or -3
    table.insert(containers, reagentBank)

    local firstBankBag = (NUM_BAG_SLOTS or 4) + 1
    local numBankBags = NUM_BANKBAGSLOTS or 7
    for bag = firstBankBag, firstBankBag + numBankBags - 1 do
        table.insert(containers, bag)
    end

    local foundAnySlot = false
    for _, bag in ipairs(containers) do
        local slots = getNumSlots(bag) or 0
        if slots > 0 then
            foundAnySlot = true
            for slot = 1, slots do
                local itemID, stackCount, itemLink
                if getItemInfo then
                    local info = getItemInfo(bag, slot)
                    if info then
                        itemID = info.itemID
                        stackCount = info.stackCount or 1
                        itemLink = info.hyperlink
                    end
                elseif getItemInfoLegacy then
                    local _, count, _, _, _, _, link, _, _, id = getItemInfoLegacy(bag, slot)
                    itemID = id
                    stackCount = count or 1
                    itemLink = link
                end

                if itemID then
                    cache[itemID] = (cache[itemID] or 0) + (stackCount or 1)
                    local itemName = itemLink and itemLink:match("%[(.-)%]")
                    if not itemName and C_Item and C_Item.GetItemNameByID then
                        itemName = C_Item.GetItemNameByID(itemID)
                    elseif not itemName and GetItemInfo then
                        itemName = GetItemInfo(itemID)
                    end
                    if itemName then
                        local key = itemName:lower()
                        cache[key] = (cache[key] or 0) + (stackCount or 1)
                    end
                end
            end
        end
    end

    if foundAnySlot then
        charDB.bankCache = cache
        charDB.lastBankScanAt = time()
    end
end

local function GetMaterialCounts(reagent, bagIndex)
    local bagCount = 0
    local totalCount = 0
    local lookupKey = reagent.itemID or (reagent.name and reagent.name:lower())

    if reagent.itemID then
        if C_Item and C_Item.GetItemCount then
            bagCount = C_Item.GetItemCount(reagent.itemID, false) or 0
            totalCount = C_Item.GetItemCount(reagent.itemID, true, false, true) or bagCount
        elseif GetItemCount then
            bagCount = GetItemCount(reagent.itemID, false) or 0
            totalCount = GetItemCount(reagent.itemID, true) or bagCount
        end
    end

    if bagCount == 0 and lookupKey and bagIndex[lookupKey] then
        bagCount = bagIndex[lookupKey]
    end
    if totalCount < bagCount then
        totalCount = bagCount
    end

    local charDB = CB.GetCharDB()
    local bankCache = charDB and charDB.bankCache
    if bankCache and lookupKey then
        local cachedBank = bankCache[lookupKey] or (reagent.name and bankCache[reagent.name:lower()]) or 0
        if bagCount + cachedBank > totalCount then
            totalCount = bagCount + cachedBank
        end
    end

    return bagCount, totalCount
end

local function EvaluateReagents(reagents, bagIndex)
    if not reagents or #reagents == 0 then
        return CB.Data.STATUS.READY_BAGS, {}
    end

    local allInBags = true
    local allWithStash = true
    local details = {}

    for _, r in ipairs(reagents) do
        local needed = r.count or 1
        local bagCount, totalCount = GetMaterialCounts(r, bagIndex)
        local bankCount = math.max(0, totalCount - bagCount)
        if bagCount < needed then
            allInBags = false
        end
        if totalCount < needed then
            allWithStash = false
        end
        table.insert(details, {
            name = r.name or (r.itemID and ("Item #" .. r.itemID)) or "Reagent",
            needed = needed,
            bagCount = bagCount,
            bankCount = bankCount,
            totalCount = totalCount,
        })
    end

    if allInBags then
        return CB.Data.STATUS.READY_BAGS, details
    elseif allWithStash then
        return CB.Data.STATUS.READY_STASH, details
    else
        return CB.Data.STATUS.NO_MATS, details
    end
end

function CB.Scanner.ScanTradeSkill()
    local charDB = CB.GetCharDB()
    if not charDB then return end
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo) then
        return
    end

    local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()
    if not recipeIDs then return end

    local nameToCampfire = {}
    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        for _, n in ipairs(cf.spellNames) do
            nameToCampfire[n:lower()] = cf
        end
    end

    local nameToFixture = {}
    for _, fam in ipairs(CB.Data.FIXTURES) do
        for tier, tInfo in pairs(fam.tiers) do
            for _, n in ipairs(tInfo.spellNames) do
                nameToFixture[n:lower()] = { family = fam.key, tier = tier }
            end
        end
    end

    local function extractReagents(recipeID)
        if not C_TradeSkillUI.GetRecipeSchematic then return nil end
        local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
        if not schematic or not schematic.reagentSlotSchematics then return nil end
        local list = {}
        for _, slot in ipairs(schematic.reagentSlotSchematics) do
            if slot.reagents and slot.reagents[1] and slot.reagents[1].itemID then
                local itemID = slot.reagents[1].itemID
                local itemName = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)) or (GetItemInfo and GetItemInfo(itemID))
                table.insert(list, {
                    itemID = itemID,
                    name = itemName,
                    count = slot.quantityRequired or 1,
                })
            end
        end
        return #list > 0 and list or nil
    end

    for _, recipeID in ipairs(recipeIDs) do
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if info and info.learned and info.name then
            local lname = info.name:lower()
            local cf = nameToCampfire[lname]
            if cf then
                charDB.knownCampfires[cf.key] = {
                    spellName = info.name,
                    spellID = recipeID,
                    reagents = extractReagents(recipeID) or cf.reagents,
                }
            end
            local fx = nameToFixture[lname]
            if fx then
                charDB.knownFixtures[fx.family] = charDB.knownFixtures[fx.family] or {}
                charDB.knownFixtures[fx.family][fx.tier] = {
                    spellName = info.name,
                    spellID = recipeID,
                    reagents = extractReagents(recipeID),
                }
            end
        end
    end

    if #recipeIDs > 0 then
        charDB.lastProfScanAt = time()
    end
end

local function GetUnitFullNameSafe(unit)
    if unit == "player" then
        return CB.GetPlayerFullName()
    end
    local name, realm = UnitFullName and UnitFullName(unit) or (UnitName and UnitName(unit))
    if not name then return "Unknown" end
    if realm and realm ~= "" then
        return name .. "-" .. realm
    end
    local ownRealm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName and GetRealmName()
    if ownRealm and ownRealm ~= "" then
        return name .. "-" .. ownRealm:gsub("%s+", "")
    end
    return name
end

local function IsSecret(v)
    return issecretvalue and issecretvalue(v)
end

local function HandleDetectedCast(casterName, spellName, isLocalPlayer)
    if IsSecret(casterName) or IsSecret(spellName) then return end
    if type(spellName) ~= "string" or spellName == "" then return end
    local match = CB.Data.MatchWorldObject and CB.Data.MatchWorldObject(spellName)
    if not match then return end

    if match.kind == "CAMPFIRE" and not match.generic then
        CB.RecordCampfirePlaced(match.key, casterName, 0)
        if isLocalPlayer and CB.Comm and CB.Comm.BroadcastFirePlaced then
            CB.Comm.BroadcastFirePlaced(match.key, 0)
        end
    elseif match.kind == "FIXTURE" then
        local charDB = CB.GetCharDB()
        if isLocalPlayer and charDB then
            charDB.lastFixturePlacedAt = time()
        end
        CB.RecordFixturePlaced(match.family, casterName, match.tier or 1, 0)
        if isLocalPlayer then
            if CB.Comm and CB.Comm.BroadcastPlaced then
                CB.Comm.BroadcastPlaced(match.family, match.tier or 1, 0)
            end
            CB.ScheduleRescan(true)
        end
    end
end

function CB.Scanner.OnSpellCastSucceeded(unit, spellID)
    if not spellID or IsSecret(unit) or IsSecret(spellID) then return end
    local spellName = GetSpellInfoSafe(spellID)
    if not spellName or IsSecret(spellName) then return end
    local casterName = GetUnitFullNameSafe(unit or "player")
    HandleDetectedCast(casterName, spellName, unit == "player")
end

function CB.Scanner.OnCombatLogEvent()
    if not CombatLogGetCurrentEventInfo then return end
    local _, subEvent, _, _, sourceName, _, _, _, _, _, _, _, spellName = CombatLogGetCurrentEventInfo()
    if IsSecret(subEvent) or IsSecret(sourceName) or IsSecret(spellName) then return end
    if subEvent ~= "SPELL_CAST_SUCCESS" and subEvent ~= "SPELL_SUMMON" and subEvent ~= "SPELL_CREATE" then
        return
    end
    if not spellName or not sourceName then return end
    local me = CB.GetPlayerFullName()
    if sourceName == me or CB.ShortName(sourceName) == CB.ShortName(me) then
        return
    end
    HandleDetectedCast(sourceName, spellName, false)
end

local function GetFixtureCooldownRemaining(spellbookIndex)
    local now = GetTime and GetTime() or 0
    local maxRem = 0

    for _, fam in ipairs(CB.Data.FIXTURES) do
        for _, tInfo in pairs(fam.tiers) do
            for _, n in ipairs(tInfo.spellNames) do
                local entry = spellbookIndex[n:lower()]
                if entry and entry.spellID then
                    local startTime, duration = GetSpellCooldownSafe(entry.spellID)
                    if startTime and startTime > 0 and duration and duration > 10 then
                        local rem = math.floor((startTime + duration) - now)
                        if rem > maxRem then maxRem = rem end
                    end
                end
            end
        end
    end

    local charDB = CB.GetCharDB()
    if maxRem == 0 and charDB and charDB.lastFixturePlacedAt and charDB.lastFixturePlacedAt > 0 then
        local elapsed = time() - charDB.lastFixturePlacedAt
        local rem = CB.Data.FIXTURE_COOLDOWN_SECONDS - elapsed
        if rem > 0 then
            maxRem = rem
        else
            charDB.lastFixturePlacedAt = 0
        end
    end

    return maxRem
end

function CB.Scanner.ScanLocal()
    local spellbookIndex = BuildSpellbookIndex()
    local bagIndex = BuildBagItemIndex()
    local cdRemaining = GetFixtureCooldownRemaining(spellbookIndex)
    local _, classFile = UnitClass and UnitClass("player")

    local cap = {
        name = CB.GetPlayerFullName(),
        classFile = classFile or "UNKNOWN",
        version = CB.PROTOCOL_VERSION,
        cdRemaining = cdRemaining,
        campfires = {},
        fixtures = {},
        lastSeen = time(),
    }

    local charDB = CB.GetCharDB()
    local savedCampfires = (charDB and charDB.knownCampfires) or {}
    local savedFixtures = (charDB and charDB.knownFixtures) or {}

    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        local known = false
        local resolvedSpellName = cf.spellNames[1]
        local resolvedSpellID = nil
        local reagents = cf.reagents

        for _, n in ipairs(cf.spellNames) do
            local sb = spellbookIndex[n:lower()]
            if sb then
                known = true
                resolvedSpellName = sb.name
                resolvedSpellID = sb.spellID
                break
            end
            local isKnown, sID, sName = IsSpellKnownSafe(n)
            if isKnown then
                known = true
                resolvedSpellName = sName or n
                resolvedSpellID = sID
                break
            end
        end

        if savedCampfires[cf.key] then
            known = true
            resolvedSpellName = savedCampfires[cf.key].spellName or resolvedSpellName
            resolvedSpellID = savedCampfires[cf.key].spellID or resolvedSpellID
            if savedCampfires[cf.key].reagents then
                reagents = savedCampfires[cf.key].reagents
            end
        end

        local kitInBags, kitInTotal = 0, 0
        if cf.itemNames then
            for _, itemName in ipairs(cf.itemNames) do
                local b, t = GetMaterialCounts({ name = itemName }, bagIndex)
                if b > kitInBags then kitInBags = b end
                if t > kitInTotal then kitInTotal = t end
            end
        end

        if known or kitInTotal > 0 then
            local status, details = EvaluateReagents(reagents, bagIndex)
            if kitInBags > 0 then
                status = CB.Data.STATUS.READY_BAGS
            elseif known then
                if status == CB.Data.STATUS.NO_MATS and kitInTotal > 0 then
                    status = CB.Data.STATUS.READY_STASH
                end
            elseif kitInTotal > 0 then
                status = CB.Data.STATUS.READY_STASH
            end

            cap.campfires[cf.key] = {
                status = status,
                spellName = resolvedSpellName,
                spellID = resolvedSpellID,
                useItem = (kitInBags > 0) and cf.itemNames and cf.itemNames[1] or nil,
                kitInBags = kitInBags,
                kitInTotal = kitInTotal,
                reagentDetails = details,
            }
        end
    end

    for _, fam in ipairs(CB.Data.FIXTURES) do
        local bestTier = nil
        local bestStatus = nil
        local bestMatStatus = nil
        local bestSpellName = nil
        local bestSpellID = nil
        local bestDetails = nil

        for tier = 3, 1, -1 do
            local tInfo = fam.tiers[tier]
            if tInfo then
                local known = false
                local sName = tInfo.spellNames[1]
                local sID = nil
                local reagents = tInfo.reagents

                if tInfo.spellIDs then
                    for _, id in ipairs(tInfo.spellIDs) do
                        if IsSpellKnownSafe(id) then
                            known = true
                            sID = id
                            sName = GetSpellInfoSafe(id) or sName
                            break
                        end
                    end
                end

                if not known then
                    for _, n in ipairs(tInfo.spellNames) do
                        local sb = spellbookIndex[n:lower()]
                        if sb then
                            known = true
                            sName = sb.name
                            sID = sb.spellID
                            break
                        end
                        local isKnown, foundID, foundName = IsSpellKnownSafe(n)
                        if isKnown then
                            known = true
                            sName = foundName or n
                            sID = foundID
                            break
                        end
                    end
                end

                local savedTier = savedFixtures[fam.key] and savedFixtures[fam.key][tier]
                if savedTier then
                    known = true
                    sName = savedTier.spellName or sName
                    sID = savedTier.spellID or sID
                    if savedTier.reagents then
                        reagents = savedTier.reagents
                    end
                end

                if known then
                    local matStatus, details = EvaluateReagents(reagents, bagIndex)
                    local status = (cdRemaining > 0) and CB.Data.STATUS.ON_COOLDOWN or matStatus

                    local rank = { B = 4, S = 3, C = 2, N = 1 }
                    if not bestTier or (rank[status] or 0) > (rank[bestStatus] or 0) then
                        bestTier = tier
                        bestStatus = status
                        bestMatStatus = matStatus
                        bestSpellName = sName
                        bestSpellID = sID
                        bestDetails = details
                    end
                end
            end
        end

        if bestTier then
            cap.fixtures[fam.key] = {
                tier = bestTier,
                status = bestStatus,
                matStatus = bestMatStatus,
                spellName = bestSpellName,
                spellID = bestSpellID,
                reagentDetails = bestDetails,
            }
        end
    end

    return cap
end

function CB.Scanner.DumpDebug()
    local cap = CB.Scanner.ScanLocal()
    CB.Print(string.format("Local Scan (%s) - Fixture CD: %ds", cap.name, cap.cdRemaining))
    local cfParts = {}
    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        local c = cap.campfires[cf.key]
        if c then
            table.insert(cfParts, string.format("%s=%s", cf.key, CB.Data.STATUS_LABELS[c.status] or c.status))
        end
    end
    CB.Print("Campfires: " .. (#cfParts > 0 and table.concat(cfParts, ", ") or "None detected"))

    local fxParts = {}
    for _, fam in ipairs(CB.Data.FIXTURES) do
        local f = cap.fixtures[fam.key]
        if f then
            table.insert(fxParts, string.format("%s(T%d)=%s", fam.shortName, f.tier, CB.Data.STATUS_LABELS[f.status] or f.status))
        end
    end
    CB.Print("Fixtures: " .. (#fxParts > 0 and table.concat(fxParts, ", ") or "None detected"))
    if #fxParts == 0 then
        CB.Print("Tip: Open your Profession/Cooking window once so Campfire Buddy can cache any trade-skill-only camp recipes.")
    end
end
