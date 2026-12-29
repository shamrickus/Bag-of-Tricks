local _, BOT = ...

-- Campfire Buddy module folded into Bag of Tricks.
-- Coordinates WoW: Forever 3/5/10-slot campfires and profession fixtures across party/raid.

local CB = {
    name = "Campfire Buddy",
    settingsTitle = "Campfire Buddy",
    description = "Coordinates 3/5/10-slot campfires, profession fixtures, mats, and group sync (/bot cb).",
    defaultEnabled = false, -- Opt-in by default
    openOnBareSlash = true,
    schemaVersion = 1,
    charSchemaVersion = 1,
    VERSION = BOT.VERSION,
    PROTOCOL_VERSION = 1,
    defaults = {
        fireSize = "AUTO", -- "AUTO", 3, 5, 10
        skipClassBuffs = true,
        includeStash = true,
        announceMultiLine = true,
        campfireDuration = 900, -- 15 minutes default
        fixtureDuration = 900,  -- 15 minutes default
        priorityOrder = nil,    -- populated from CB.Data.DEFAULT_PRIORITY_ORDER
        disabledFixtures = {},
        windowPos = nil,
    },
    charDefaults = {
        knownCampfires = {},     -- [fireKey] = { spellName, spellID, reagents }
        knownFixtures = {},      -- [familyKey] = { [tier] = { spellName, spellID, reagents } }
        bankCache = {},          -- [lowerItemName] = count, [itemID] = count
        lastFixturePlacedAt = 0, -- epoch timestamp
        lastProfScanAt = 0,      -- epoch timestamp of last profession window sync
        lastBankScanAt = 0,      -- epoch timestamp of last bank/reagent bank sync
    },
}

BOT.CampfireBuddy = CB

CB.State = {
    peers = {},           -- [playerName] = capability snapshot
    activeFire = nil,     -- { key, name, placer, placedAt, expiresAt }
    placed = {},          -- [familyKey] = { player, tier, placedAt, expiresAt }
    manualOverrides = {}, -- [slotIndex] = { player = name, family = key }
    plan = nil,           -- latest plan from CB.Coordinator.ComputePlan
    localCap = nil,       -- local player's latest capability snapshot
    bankOpen = false,
}

local enabled = false

function CB.IsEnabled()
    return enabled
end

function CB.GetDB()
    return BOT:GetModuleDB("campfirebuddy")
end

function CB.GetCharDB()
    return BOT:GetModuleCharDB("campfirebuddy")
end

-- Schema migrations (idempotent, versioned)
function CB:MigrateDB(db, fromVersion, toVersion)
    if fromVersion < 1 then
        -- Opportunistically import settings from legacy standalone CampfireBuddyDB if present
        local legacy = _G.CampfireBuddyDB
        if type(legacy) == "table" then
            local keys = {
                "fireSize", "skipClassBuffs", "includeStash", "announceMultiLine",
                "campfireDuration", "fixtureDuration", "priorityOrder", "disabledFixtures", "windowPos",
            }
            for _, k in ipairs(keys) do
                if db[k] == nil and legacy[k] ~= nil then
                    db[k] = legacy[k]
                end
            end
        end
    end
end

function CB:MigrateCharDB(charDB, fromVersion, toVersion)
    if fromVersion < 1 then
        local legacy = _G.CampfireBuddyCharDB
        if type(legacy) == "table" then
            local keys = {
                "knownCampfires", "knownFixtures", "bankCache",
                "lastFixturePlacedAt", "lastProfScanAt", "lastBankScanAt",
            }
            for _, k in ipairs(keys) do
                if charDB[k] == nil and legacy[k] ~= nil then
                    charDB[k] = legacy[k]
                end
            end
        end
    end
end

function CB.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffFF9933[Campfire Buddy]|r " .. tostring(msg))
    end
end

function CB.GetPlayerFullName()
    local name, realm = UnitFullName and UnitFullName("player") or UnitName("player")
    if not name then return "Unknown" end
    if realm and realm ~= "" then
        return name .. "-" .. realm
    end
    local ownRealm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName and GetRealmName()
    if ownRealm and ownRealm ~= "" then
        ownRealm = ownRealm:gsub("%s+", "")
        return name .. "-" .. ownRealm
    end
    return name
end

function CB.ShortName(fullName)
    if not fullName then return "" end
    return fullName:match("^([^%-]+)") or fullName
end

function CB.FormatCountdown(seconds)
    local s = math.floor(tonumber(seconds) or 0)
    if s <= 0 then return "Expired" end
    if s >= 3600 then
        local h = math.floor(s / 3600)
        local m = math.floor((s % 3600) / 60)
        return string.format("%dh %dm", h, m)
    elseif s >= 60 then
        local m = math.floor(s / 60)
        local rem = s % 60
        return string.format("%dm %02ds", m, rem)
    else
        return string.format("%ds", s)
    end
end

function CB.PruneExpiredTimers()
    local now = time and time() or 0
    local changed = false
    if CB.State.activeFire and CB.State.activeFire.expiresAt and CB.State.activeFire.expiresAt <= now then
        CB.State.activeFire = nil
        changed = true
    end
    for famKey, entry in pairs(CB.State.placed) do
        if type(entry) == "table" and entry.expiresAt and entry.expiresAt <= now then
            CB.State.placed[famKey] = nil
            changed = true
        end
    end
    return changed
end

function CB.RecordCampfirePlaced(fireKey, placerName, elapsedSec)
    local db = CB.GetDB()
    local cf = CB.Data.CAMPFIRE_BY_KEY[fireKey] or CB.Data.CAMPFIRE_BY_KEY.BASIC
    local duration = (db and db.campfireDuration) or CB.Data.CAMPFIRE_DURATION_SECONDS or 900
    local now = time and time() or 0
    local elapsed = math.max(0, math.floor(tonumber(elapsedSec) or 0))
    if elapsed >= duration then return end

    local newPlacedAt = now - elapsed
    for famKey, entry in pairs(CB.State.placed) do
        if type(entry) == "table" and entry.placedAt and entry.placedAt < (newPlacedAt - 5) then
            CB.State.placed[famKey] = nil
        end
    end

    CB.State.activeFire = {
        key = cf.key,
        name = cf.name,
        slots = cf.slots,
        placer = placerName or "Unknown",
        placedAt = newPlacedAt,
        expiresAt = newPlacedAt + duration,
    }
    CB.RecomputePlan()
end

function CB.RecordFixturePlaced(familyKey, playerName, tier, elapsedSec)
    if not CB.Data.FIXTURE_BY_KEY[familyKey] then return end
    local db = CB.GetDB()
    local duration = (db and db.fixtureDuration) or CB.Data.FIXTURE_DURATION_SECONDS or 900
    local now = time and time() or 0
    local elapsed = math.max(0, math.floor(tonumber(elapsedSec) or 0))
    if elapsed >= duration then return end

    CB.State.placed[familyKey] = {
        player = playerName or "Unknown",
        tier = tonumber(tier) or 1,
        placedAt = now - elapsed,
        expiresAt = (now - elapsed) + duration,
    }
    CB.RecomputePlan()
end

function CB.GetActiveCampfireSummary()
    CB.PruneExpiredTimers()
    local now = time and time() or 0
    local placedCount = 0
    local activeKeys = {}

    for famKey, entry in pairs(CB.State.placed) do
        local isLive = (type(entry) ~= "table") or (not entry.expiresAt) or (entry.expiresAt > now)
        if isLive and CB.Data.FIXTURE_BY_KEY[famKey] then
            placedCount = placedCount + 1
            activeKeys[famKey] = true
        end
    end

    local db = CB.GetDB()
    local buffs = {}
    local order = (db and db.priorityOrder) or CB.Data.DEFAULT_PRIORITY_ORDER
    for _, famKey in ipairs(order) do
        if activeKeys[famKey] then
            local fam = CB.Data.FIXTURE_BY_KEY[famKey]
            if fam and fam.buffName then
                table.insert(buffs, fam.buffName)
            end
        end
    end

    return placedCount, buffs
end

function CB.GetGroupRoster()
    local roster = {}
    local function addUnit(unit)
        if not UnitExists or not UnitExists(unit) then return end
        local name, realm = UnitFullName and UnitFullName(unit) or UnitName(unit)
        if not name then return end
        if realm and realm ~= "" then
            name = name .. "-" .. realm
        else
            local ownRealm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName and GetRealmName()
            if ownRealm and ownRealm ~= "" then
                name = name .. "-" .. ownRealm:gsub("%s+", "")
            end
        end
        local _, classFile = UnitClass(unit)
        local isLeader = UnitIsGroupLeader and UnitIsGroupLeader(unit) or false
        local isOnline = UnitIsConnected and UnitIsConnected(unit)
        if isOnline == nil then isOnline = true end
        roster[name] = {
            name = name,
            shortName = CB.ShortName(name),
            unit = unit,
            classFile = classFile or "UNKNOWN",
            isLeader = isLeader,
            isOnline = isOnline,
        }
    end

    addUnit("player")
    if IsInRaid and IsInRaid() then
        local n = GetNumGroupMembers and GetNumGroupMembers() or 0
        for i = 1, n do
            addUnit("raid" .. i)
        end
    elseif IsInGroup and IsInGroup() then
        local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or (GetNumGroupMembers and GetNumGroupMembers() - 1) or 0
        for i = 1, n do
            addUnit("party" .. i)
        end
    end
    return roster
end

function CB.IsLocalPlayerCoordinator()
    if not (IsInGroup and IsInGroup()) and not (IsInRaid and IsInRaid()) then
        return true
    end
    if UnitIsGroupLeader and UnitIsGroupLeader("player") then
        return true
    end
    if UnitIsGroupAssistant and UnitIsGroupAssistant("player") then
        return true
    end
    return false
end

function CB.EnsurePriorityOrder()
    local db = CB.GetDB()
    if not db or not CB.Data then return end
    if not db.priorityOrder or #db.priorityOrder == 0 then
        db.priorityOrder = {}
        for i, key in ipairs(CB.Data.DEFAULT_PRIORITY_ORDER) do
            db.priorityOrder[i] = key
        end
    else
        local seen = {}
        for _, key in ipairs(db.priorityOrder) do
            seen[key] = true
        end
        for _, key in ipairs(CB.Data.DEFAULT_PRIORITY_ORDER) do
            if not seen[key] then
                table.insert(db.priorityOrder, key)
            end
        end
    end
end

function CB.RecomputePlan()
    if not enabled then return end
    local db = CB.GetDB()
    if not db then return end
    CB.EnsurePriorityOrder()

    local roster = CB.GetGroupRoster()
    for peerName in pairs(CB.State.peers) do
        if not roster[peerName] then
            CB.State.peers[peerName] = nil
        end
    end
    local me = CB.GetPlayerFullName()
    if CB.State.localCap then
        CB.State.peers[me] = CB.State.localCap
    end

    if CB.Coordinator and CB.Coordinator.ComputePlan then
        CB.State.plan = CB.Coordinator.ComputePlan({
            roster = roster,
            peers = CB.State.peers,
            placed = CB.State.placed,
            manualOverrides = CB.State.manualOverrides,
            fireSize = db.fireSize,
            skipClassBuffs = db.skipClassBuffs,
            includeStash = db.includeStash,
            priorityOrder = db.priorityOrder,
            disabledFixtures = db.disabledFixtures,
        })
    end

    if CB.UI and CB.UI.Refresh then
        CB.UI.Refresh()
    end
    if CB.UI and CB.UI.RefreshMyBuffs then
        CB.UI.RefreshMyBuffs()
    end
end

local rescanPending = false
function CB.ScheduleRescan(broadcast)
    if not enabled then return end
    if rescanPending then return end
    rescanPending = true
    local function doScan()
        rescanPending = false
        if not enabled then return end
        if CB.Scanner and CB.Scanner.ScanLocal then
            CB.State.localCap = CB.Scanner.ScanLocal()
        end
        CB.RecomputePlan()
        if broadcast and CB.Comm and CB.Comm.BroadcastCapabilities then
            CB.Comm.BroadcastCapabilities()
        end
    end

    if C_Timer and C_Timer.After then
        C_Timer.After(0.75, doScan)
    else
        doScan()
    end
end

local function IsValidChatLink(str)
    return type(str) == "string" and str:find("|H", 1, true) ~= nil and str:find("|h", 1, true) ~= nil
end

local function TrySpellLink(spellIDOrName)
    if not spellIDOrName then return nil end
    local link
    if C_Spell and C_Spell.GetSpellLink then
        local ok, res = pcall(C_Spell.GetSpellLink, spellIDOrName)
        if ok and IsValidChatLink(res) then link = res end
    end
    if not link and GetSpellLink then
        local ok, res = pcall(GetSpellLink, spellIDOrName)
        if ok and IsValidChatLink(res) then link = res end
    end
    if not link and type(spellIDOrName) == "number" and C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink then
        local ok, res = pcall(C_TradeSkillUI.GetRecipeLink, spellIDOrName)
        if ok and IsValidChatLink(res) then link = res end
    end
    return link
end

local function TryItemLink(itemIDOrName)
    if not itemIDOrName then return nil end
    local link
    if C_Item and C_Item.GetItemInfo then
        local ok, _, res = pcall(C_Item.GetItemInfo, itemIDOrName)
        if ok and IsValidChatLink(res) then link = res end
    end
    if not link and GetItemInfo then
        local ok, _, res = pcall(GetItemInfo, itemIDOrName)
        if ok and IsValidChatLink(res) then link = res end
    end
    return link
end

local function GetCampfireChatDisplay(fireDef)
    if not fireDef then return "Campfire" end
    local charDB = CB.GetCharDB()
    local localCf = CB.State.localCap and CB.State.localCap.campfires and CB.State.localCap.campfires[fireDef.key]
    local savedCf = charDB and charDB.knownCampfires and charDB.knownCampfires[fireDef.key]

    local spellID = (localCf and localCf.spellID) or (savedCf and savedCf.spellID)
    local link = TrySpellLink(spellID)
    if not link and fireDef.spellNames then
        for _, n in ipairs(fireDef.spellNames) do
            link = TrySpellLink(n)
            if link then break end
        end
    end
    if not link and fireDef.itemNames then
        for _, n in ipairs(fireDef.itemNames) do
            link = TryItemLink(n)
            if link then break end
        end
    end
    return link or fireDef.name:gsub("|", "/")
end

local function GetFixtureChatDisplay(familyKey, tier)
    local charDB = CB.GetCharDB()
    local fam = CB.Data.FIXTURE_BY_KEY[familyKey]
    local tierInfo = CB.Data.GetFixtureTierInfo(familyKey, tier or 1)
    local fallback = (tierInfo and tierInfo.name) or (fam and fam.shortName) or tostring(familyKey)

    local localFx = CB.State.localCap and CB.State.localCap.fixtures and CB.State.localCap.fixtures[familyKey]
    local savedFx = charDB and charDB.knownFixtures and charDB.knownFixtures[familyKey]
    local savedTier = savedFx and savedFx[tier or 1]

    local spellID = (localFx and localFx.tier == (tier or 1) and localFx.spellID) or (savedTier and savedTier.spellID)
    local link = TrySpellLink(spellID)
    if not link and tierInfo and tierInfo.spellNames then
        for _, n in ipairs(tierInfo.spellNames) do
            link = TrySpellLink(n)
            if link then break end
        end
    end
    if not link then
        link = TryItemLink(fallback)
    end
    return link or fallback:gsub("|", "/")
end

function CB.AnnouncePlan()
    local db = CB.GetDB()
    local plan = CB.State.plan
    if not plan then
        CB.Print("No campfire plan computed yet.")
        return
    end

    local channel
    if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        channel = "INSTANCE_CHAT"
    elseif IsInRaid and IsInRaid() then
        channel = "RAID"
    elseif IsInGroup and IsInGroup() then
        channel = "PARTY"
    end

    local fireDisplay = plan.fireDef and GetCampfireChatDisplay(plan.fireDef) or (plan.slots .. "-Slot Fire")
    local fireLabel = plan.fireDef and (fireDisplay .. " (" .. plan.slots .. " slots)") or fireDisplay
    local placerStr = plan.placer and CB.ShortName(plan.placer.name) or "None"
    local header = string.format("[Campfire Buddy] %s - Fire: %s", fireLabel, placerStr)

    local assignedFamilies = {}
    for _, slot in ipairs(plan.assignments) do
        if slot.family then
            assignedFamilies[slot.family] = true
        end
    end
    local skippedSet = {}
    if plan.skippedByClass then
        for _, sk in ipairs(plan.skippedByClass) do
            skippedSet[sk.family] = true
        end
    end
    local neededQueue = {}
    local priorityOrder = (db and db.priorityOrder) or CB.Data.DEFAULT_PRIORITY_ORDER
    local disabled = (db and db.disabledFixtures) or {}
    for _, famKey in ipairs(priorityOrder) do
        if not assignedFamilies[famKey] and not skippedSet[famKey] and not disabled[famKey] then
            table.insert(neededQueue, famKey)
        end
    end
    local needIdx = 1

    local parts = {}
    for _, slot in ipairs(plan.assignments) do
        if slot.family then
            local fam = CB.Data.FIXTURE_BY_KEY[slot.family]
            local fixDisplay = GetFixtureChatDisplay(slot.family, slot.tier or 1)
            local tierTag = (slot.tier and slot.tier > 1) and (" [T" .. slot.tier .. "]") or ""
            local buffTag = (fam and fam.buffName) and (" (" .. fam.buffName .. ")") or ""
            local who = slot.player and CB.ShortName(slot.player) or "OPEN"
            local suffix = ""
            if slot.status == "PLACED" then
                suffix = " [Placed]"
            elseif slot.status == CB.Data.STATUS.READY_STASH then
                suffix = " [Stash]"
            end
            table.insert(parts, string.format("%d. %s%s%s: %s%s", slot.slotIndex, fixDisplay, tierTag, buffTag, who, suffix))
        else
            local needKey = neededQueue[needIdx]
            needIdx = needIdx + 1
            local needFam = needKey and CB.Data.FIXTURE_BY_KEY[needKey]
            if needFam then
                local needDisplay = GetFixtureChatDisplay(needKey, 1)
                table.insert(parts, string.format("%d. Need %s (%s)", slot.slotIndex, needDisplay, needFam.buffName))
            else
                table.insert(parts, string.format("%d. Open", slot.slotIndex))
            end
        end
    end

    local lines = { header }
    if not db or db.announceMultiLine ~= false then
        for _, p in ipairs(parts) do
            table.insert(lines, p)
        end
    else
        local current = ""
        for _, p in ipairs(parts) do
            local candidate = current == "" and p or (current .. " ; " .. p)
            if #candidate > 235 then
                table.insert(lines, current)
                current = p
            else
                current = candidate
            end
        end
        if current ~= "" then
            table.insert(lines, current)
        end
    end

    local sendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if channel and sendChat then
        for _, line in ipairs(lines) do
            sendChat(line, channel)
        end
    else
        for _, line in ipairs(lines) do
            CB.Print(line)
        end
    end
end

-- Event frame (registered only while module is enabled)
local EVENTS = {
    "PLAYER_LOGIN",
    "GROUP_ROSTER_UPDATE",
    "BAG_UPDATE_DELAYED",
    "BANKFRAME_OPENED",
    "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED",
    "PLAYERREAGENTBANKSLOTS_CHANGED",
    "SPELLS_CHANGED",
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE",
    "UNIT_SPELLCAST_SUCCEEDED",
    "CHAT_MSG_ADDON",
    "PLAYER_REGEN_ENABLED",
}

local eventFrame = CreateFrame and CreateFrame("Frame")
if eventFrame then
    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if not enabled then return end
        if event == "PLAYER_LOGIN" then
            CB.ScheduleRescan(true)
            if CB.Comm and CB.Comm.RequestSync then
                CB.Comm.RequestSync()
            end
        elseif event == "GROUP_ROSTER_UPDATE" then
            CB.ScheduleRescan(true)
            if CB.Comm and CB.Comm.RequestSync then
                CB.Comm.RequestSync()
            end
        elseif event == "BANKFRAME_OPENED" then
            CB.State.bankOpen = true
            if CB.Scanner and CB.Scanner.ScanBank then
                CB.Scanner.ScanBank()
            end
            CB.ScheduleRescan(true)
        elseif event == "BANKFRAME_CLOSED" then
            CB.State.bankOpen = false
        elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERREAGENTBANKSLOTS_CHANGED" then
            if CB.Scanner and CB.Scanner.ScanBank then
                CB.Scanner.ScanBank()
            end
            CB.ScheduleRescan(true)
        elseif event == "BAG_UPDATE_DELAYED" or event == "SPELLS_CHANGED" then
            CB.ScheduleRescan(true)
        elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
            if CB.Scanner and CB.Scanner.ScanTradeSkill then
                CB.Scanner.ScanTradeSkill()
            end
            CB.ScheduleRescan(true)
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local unit, _, spellID = ...
            if unit and CB.Scanner and CB.Scanner.OnSpellCastSucceeded then
                if unit == "player" or unit:match("^party%d+$") or unit:match("^raid%d+$") then
                    CB.Scanner.OnSpellCastSucceeded(unit, spellID)
                end
            end
        elseif event == "CHAT_MSG_ADDON" then
            local prefix, message, channel, sender = ...
            if CB.Comm and CB.Comm.OnAddonMessage then
                CB.Comm.OnAddonMessage(prefix, message, channel, sender)
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            if CB.UI and CB.UI.UpdateActionButton then
                CB.UI.UpdateActionButton()
            end
        end
    end)
end

-- Module lifecycle
function CB:OnEnable()
    enabled = true
    CB.EnsurePriorityOrder()

    if eventFrame then
        for _, ev in ipairs(EVENTS) do
            pcall(eventFrame.RegisterEvent, eventFrame, ev)
        end
    end
    if CB.Comm and CB.Comm.Init then
        CB.Comm.Init()
    end
    if CB.Tooltips and CB.Tooltips.Init then
        CB.Tooltips.Init()
    end

    CB.ScheduleRescan(true)
    if CB.Comm and CB.Comm.RequestSync then
        CB.Comm.RequestSync()
    end
end

function CB:OnDisable()
    enabled = false
    if eventFrame then
        eventFrame:UnregisterAllEvents()
    end
    if CB.UI and CB.UI.HideAll then
        CB.UI.HideAll()
    end
end

function CB.Toggle()
    if not enabled then
        BOT.Print("Campfire Buddy is disabled. Enable it in /bot Settings or run /bot enable campfirebuddy.")
        return
    end
    if CB.UI and CB.UI.Toggle then
        CB.UI.Toggle()
    end
end

function CB:OnSlash(msg)
    if not enabled then
        BOT.Print("Campfire Buddy is disabled. Enable it in /bot Settings or run /bot enable campfirebuddy.")
        return
    end

    local db = CB.GetDB()
    local cmd = (msg or ""):match("^%s*(%S*)"):lower()
    if cmd == "" or cmd == "show" or cmd == "toggle" then
        if CB.UI and CB.UI.Toggle then
            CB.UI.Toggle()
        end
    elseif cmd == "sync" then
        CB.ScheduleRescan(true)
        if CB.Comm and CB.Comm.RequestSync then
            CB.Comm.RequestSync()
        end
        CB.Print("Sync requested with group.")
    elseif cmd == "announce" then
        CB.AnnouncePlan()
    elseif cmd == "reset" then
        CB.State.activeFire = nil
        CB.State.placed = {}
        CB.State.manualOverrides = {}
        CB.RecomputePlan()
        CB.Print("Reset active campfire, placed fixtures, and manual overrides.")
    elseif cmd == "duration" then
        local mins = tonumber((msg or ""):match("^%s*%S+%s+(%d+)"))
        if mins and mins >= 1 and mins <= 120 then
            db.campfireDuration = mins * 60
            db.fixtureDuration = mins * 60
            CB.Print(string.format("Set tracked campfire & fixture duration to %d minutes.", mins))
        else
            local cur = math.floor(((db and db.campfireDuration) or 900) / 60)
            CB.Print(string.format("Current duration: %d min. Usage: /bot cb duration <minutes> (e.g. /bot cb duration 10)", cur))
        end
    elseif cmd == "mine" or cmd == "buffs" or cmd == "mats" then
        if CB.UI and CB.UI.ToggleMyBuffs then
            CB.UI.ToggleMyBuffs()
        end
    elseif cmd == "dump" then
        if CB.Scanner and CB.Scanner.DumpDebug then
            CB.Scanner.DumpDebug()
        end
    else
        CB.Print("Commands: /bot cb (toggle UI), /bot cb mine (my buffs & mats), /bot cb sync, /bot cb announce, /bot cb reset, /bot cb duration <min>, /bot cb dump")
    end
end

-- Bag of Tricks Settings sidebar section
function CB:BuildSettings(container)
    local title = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", container, "TOPLEFT", 12, -12)
    title:SetText("|cffFF9933Campfire Buddy|r")

    local line = container:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    line:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    line:SetColorTexture(0.85, 0.55, 0.20, 0.40)

    local desc = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -8)
    desc:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    desc:SetJustifyH("LEFT")
    desc:SetText("Coordinates 3/5/10-slot campfires, profession fixtures, reagent tracking, and party/raid sync.")

    local openPlanBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    openPlanBtn:SetSize(140, 24)
    openPlanBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -12)
    openPlanBtn:SetText("Open Campfire Plan")
    openPlanBtn:SetScript("OnClick", function()
        CB.Toggle()
    end)

    local openMineBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    openMineBtn:SetSize(140, 24)
    openMineBtn:SetPoint("LEFT", openPlanBtn, "RIGHT", 8, 0)
    openMineBtn:SetText("My Buffs & Mats")
    openMineBtn:SetScript("OnClick", function()
        if not enabled then
            BOT.Print("Campfire Buddy is disabled. Enable it in Global Settings first.")
            return
        end
        if CB.UI and CB.UI.ToggleMyBuffs then
            CB.UI.ToggleMyBuffs()
        end
    end)

    local function makeCheckbox(label, anchorTo, yOff, getter, setter)
        local cb = CreateFrame("CheckButton", nil, container, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, yOff)
        cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.label:SetPoint("LEFT", cb, "RIGHT", 6, 0)
        cb.label:SetText(label)
        cb:SetChecked(getter())
        cb:SetScript("OnClick", function(self)
            setter(self:GetChecked() and true or false)
            CB.RecomputePlan()
        end)
        return cb
    end

    local cbSkip = makeCheckbox("Skip class-covered buffs", openPlanBtn, -14,
        function() local db = CB.GetDB(); return db and db.skipClassBuffs ~= false end,
        function(val) local db = CB.GetDB(); if db then db.skipClassBuffs = val end end)

    local cbStash = makeCheckbox("Include Bank / Stash materials", cbSkip, -4,
        function() local db = CB.GetDB(); return db and db.includeStash ~= false end,
        function(val) local db = CB.GetDB(); if db then db.includeStash = val end end)

    local cbMulti = makeCheckbox("Announce 1 fixture per chat line", cbStash, -4,
        function() local db = CB.GetDB(); return db and db.announceMultiLine ~= false end,
        function(val) local db = CB.GetDB(); if db then db.announceMultiLine = val end end)

    local durLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    durLabel:SetPoint("TOPLEFT", cbMulti, "BOTTOMLEFT", 4, -14)
    durLabel:SetText("Tracked Campfire / Fixture Duration:")

    local durButtons = {}
    local function refreshDurButtons()
        local db = CB.GetDB()
        local curMin = math.floor(((db and db.campfireDuration) or 900) / 60)
        for mins, btn in pairs(durButtons) do
            if mins == curMin then
                btn:LockHighlight()
            else
                btn:UnlockHighlight()
            end
        end
    end

    local prevDur = durLabel
    for _, mins in ipairs({ 10, 15, 30, 60 }) do
        local b = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
        b:SetSize(52, 22)
        if prevDur == durLabel then
            b:SetPoint("TOPLEFT", durLabel, "BOTTOMLEFT", 0, -6)
        else
            b:SetPoint("LEFT", prevDur, "RIGHT", 6, 0)
        end
        b:SetText(mins .. "m")
        b:SetScript("OnClick", function()
            local db = CB.GetDB()
            if db then
                db.campfireDuration = mins * 60
                db.fixtureDuration = mins * 60
            end
            refreshDurButtons()
            CB.Print(string.format("Set tracked campfire & fixture duration to %d minutes.", mins))
        end)
        durButtons[mins] = b
        prevDur = b
    end
    refreshDurButtons()

    local hint = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", durButtons[10], "BOTTOMLEFT", 0, -14)
    hint:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText("Slash commands: /bot cb, /bot cb mine, /bot cb sync, /bot cb announce, /bot cb reset, /bot cb dump")

    container:SetScript("OnShow", function()
        local db = CB.GetDB()
        if db then
            cbSkip:SetChecked(db.skipClassBuffs ~= false)
            cbStash:SetChecked(db.includeStash ~= false)
            cbMulti:SetChecked(db.announceMultiLine ~= false)
        end
        refreshDurButtons()
    end)
end

BOT:RegisterModule("campfirebuddy", CB)
