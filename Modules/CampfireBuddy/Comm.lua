local _, BOT = ...
local CB = BOT.CampfireBuddy

CB.Comm = {}

-- Preserves wire compatibility with standalone CampfireBuddy users in party/raid
CB.Comm.PREFIX = "CampfireBuddy"

local lastBroadcastTime = 0
local lastSyncReqTime = 0

local function GetAddonChannel()
    if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    elseif IsInRaid and IsInRaid() then
        return "RAID"
    elseif IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return nil
end

local function NormalizeSender(sender)
    if not sender then return "Unknown" end
    if sender:find("%-") then
        return sender
    end
    local ownRealm = GetNormalizedRealmName and GetNormalizedRealmName() or GetRealmName and GetRealmName()
    if ownRealm and ownRealm ~= "" then
        return sender .. "-" .. ownRealm:gsub("%s+", "")
    end
    return sender
end

local function SplitString(str, sep)
    local out = {}
    if not str or str == "" then return out end
    local pattern = "([^" .. sep .. "]+)"
    for part in str:gmatch(pattern) do
        table.insert(out, part)
    end
    return out
end

function CB.Comm.EncodeCapabilities(cap)
    if not cap then return nil end

    local fireParts = {}
    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        local info = cap.campfires and cap.campfires[cf.key]
        if info and info.status then
            table.insert(fireParts, cf.code .. ":" .. info.status)
        end
    end

    local fixParts = {}
    for _, fam in ipairs(CB.Data.FIXTURES) do
        local info = cap.fixtures and cap.fixtures[fam.key]
        if info and info.status then
            local tier = tonumber(info.tier) or 1
            table.insert(fixParts, fam.code .. tostring(tier) .. info.status)
        end
    end

    local cd = math.max(0, math.floor(tonumber(cap.cdRemaining) or 0))
    return table.concat({
        "CAP",
        tostring(CB.PROTOCOL_VERSION),
        table.concat(fireParts, ","),
        tostring(cd),
        table.concat(fixParts, ","),
    }, "|")
end

function CB.Comm.DecodeCapabilities(message, senderName)
    if not message then return nil end
    local msgType, verStr, fireStr, cdStr, fixStr = message:match("^([^|]+)|([^|]+)|([^|]*)|([^|]*)|([^|]*)$")
    if msgType ~= "CAP" then return nil end

    local codeToFireKey = {}
    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        codeToFireKey[cf.code] = cf.key
    end

    local campfires = {}
    for _, entry in ipairs(SplitString(fireStr, ",")) do
        local code, status = entry:match("^([^:]+):(.+)$")
        local key = code and codeToFireKey[code]
        if key and status then
            campfires[key] = { status = status }
        end
    end

    local fixtures = {}
    for _, entry in ipairs(SplitString(fixStr, ",")) do
        local code, tierStr, status = entry:match("^(%a%a)(%d)(%a)$")
        local fam = code and CB.Data.FIXTURE_BY_CODE[code]
        if fam and tierStr and status then
            fixtures[fam.key] = {
                tier = tonumber(tierStr) or 1,
                status = status,
            }
        end
    end

    return {
        name = senderName,
        version = tonumber(verStr) or 1,
        cdRemaining = tonumber(cdStr) or 0,
        campfires = campfires,
        fixtures = fixtures,
        lastSeen = time and time() or 0,
    }
end

function CB.Comm.EncodePlanOverrides(fireSize, overrides)
    local parts = {}
    if overrides then
        for slotIdx, ov in pairs(overrides) do
            local fam = ov.family and CB.Data.FIXTURE_BY_KEY[ov.family]
            if fam and ov.player then
                table.insert(parts, string.format("%d=%s:%s", slotIdx, ov.player, fam.code))
            end
        end
        table.sort(parts)
    end
    return table.concat({
        "OVR",
        tostring(CB.PROTOCOL_VERSION),
        tostring(fireSize or "AUTO"),
        table.concat(parts, ","),
    }, "|")
end

function CB.Comm.DecodePlanOverrides(message)
    if not message then return nil end
    local msgType, _, fireSizeStr, ovStr = message:match("^([^|]+)|([^|]+)|([^|]+)|([^|]*)$")
    if msgType ~= "OVR" then return nil end

    local fireSize = fireSizeStr
    if fireSizeStr == "3" or fireSizeStr == "5" or fireSizeStr == "10" then
        fireSize = tonumber(fireSizeStr)
    end

    local overrides = {}
    for _, entry in ipairs(SplitString(ovStr, ",")) do
        local slotStr, player, code = entry:match("^(%d+)=([^:]+):(%a%a)$")
        local fam = code and CB.Data.FIXTURE_BY_CODE[code]
        if slotStr and player and fam then
            overrides[tonumber(slotStr)] = {
                player = player,
                family = fam.key,
            }
        end
    end

    return fireSize, overrides
end

function CB.Comm.Init()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(CB.Comm.PREFIX)
    elseif RegisterAddonMessagePrefix then
        RegisterAddonMessagePrefix(CB.Comm.PREFIX)
    end
end

local function SendRaw(payload, targetChannel, whisperTarget)
    if not CB.IsEnabled or not CB.IsEnabled() then return end
    if not payload or #payload > 255 then return end
    local channel = targetChannel or GetAddonChannel()
    if not channel then return end

    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage(CB.Comm.PREFIX, payload, channel, whisperTarget)
    elseif SendAddonMessage then
        SendAddonMessage(CB.Comm.PREFIX, payload, channel, whisperTarget)
    end
end

function CB.Comm.RequestSync()
    local now = GetTime and GetTime() or 0
    if now - lastSyncReqTime < 2 then return end
    lastSyncReqTime = now
    SendRaw("REQ|" .. tostring(CB.PROTOCOL_VERSION))
end

function CB.Comm.BroadcastCapabilities(force)
    local now = GetTime and GetTime() or 0
    if not force and (now - lastBroadcastTime < 1.5) then return end
    lastBroadcastTime = now

    if not CB.State.localCap and CB.Scanner and CB.Scanner.ScanLocal then
        CB.State.localCap = CB.Scanner.ScanLocal()
    end
    local payload = CB.Comm.EncodeCapabilities(CB.State.localCap)
    if payload then
        SendRaw(payload)
    end
end

function CB.Comm.BroadcastPlanOverrides()
    local db = CB.GetDB()
    local payload = CB.Comm.EncodePlanOverrides(db and db.fireSize or "AUTO", CB.State.manualOverrides)
    SendRaw(payload)
end

function CB.Comm.EncodeFirePlaced(fireKey, elapsedSec)
    local cf = CB.Data.CAMPFIRE_BY_KEY[fireKey]
    if not cf then return nil end
    local el = math.max(0, math.floor(tonumber(elapsedSec) or 0))
    return table.concat({ "FIRE", tostring(CB.PROTOCOL_VERSION), cf.code, tostring(el) }, "|")
end

function CB.Comm.DecodeFirePlaced(message)
    if not message then return nil end
    local msgType, _, code, elStr = message:match("^([^|]+)|([^|]+)|([^|]+)|?(%d*)$")
    if msgType ~= "FIRE" then return nil end
    local cf = code and CB.Data.CAMPFIRE_BY_CODE and CB.Data.CAMPFIRE_BY_CODE[code]
    if not cf then return nil end
    return cf.key, tonumber(elStr) or 0
end

function CB.Comm.EncodeFixturePlaced(familyKey, tier, elapsedSec)
    local fam = CB.Data.FIXTURE_BY_KEY[familyKey]
    if not fam then return nil end
    local t = tonumber(tier) or 1
    local el = math.max(0, math.floor(tonumber(elapsedSec) or 0))
    return table.concat({ "PLC", tostring(CB.PROTOCOL_VERSION), fam.code, tostring(t), tostring(el) }, "|")
end

function CB.Comm.DecodeFixturePlaced(message)
    if not message then return nil end
    local code, tierStr, elStr = message:match("^PLC|[^|]+|(%a%a)|(%d+)|(%d+)$")
    if not code then
        code = message:match("^PLC|[^|]+|(%a%a)$")
    end
    local fam = code and CB.Data.FIXTURE_BY_CODE[code]
    if not fam then return nil end
    return fam.key, tonumber(tierStr) or 1, tonumber(elStr) or 0
end

function CB.Comm.BroadcastFirePlaced(fireKey, elapsedSec)
    local payload = CB.Comm.EncodeFirePlaced(fireKey, elapsedSec)
    if payload then SendRaw(payload) end
end

function CB.Comm.BroadcastPlaced(familyKey, tier, elapsedSec)
    local payload = CB.Comm.EncodeFixturePlaced(familyKey, tier, elapsedSec)
    if payload then SendRaw(payload) end
end

function CB.Comm.BroadcastActiveTimers()
    local now = time and time() or 0
    local me = CB.GetPlayerFullName()
    if CB.State.activeFire and CB.State.activeFire.expiresAt and CB.State.activeFire.expiresAt > now then
        if CB.State.activeFire.placer == me or CB.IsLocalPlayerCoordinator() then
            CB.Comm.BroadcastFirePlaced(CB.State.activeFire.key, now - (CB.State.activeFire.placedAt or now))
        end
    end
    for famKey, entry in pairs(CB.State.placed) do
        if type(entry) == "table" and entry.expiresAt and entry.expiresAt > now then
            if entry.player == me then
                CB.Comm.BroadcastPlaced(famKey, entry.tier or 1, now - (entry.placedAt or now))
            end
        end
    end
end

function CB.Comm.OnAddonMessage(prefix, message, channel, sender)
    if not CB.IsEnabled or not CB.IsEnabled() then return end
    if prefix ~= CB.Comm.PREFIX or not message then return end
    local fullSender = NormalizeSender(sender)
    local me = CB.GetPlayerFullName()
    if fullSender == me then return end

    local msgType = message:match("^([^|]+)")
    if msgType == "REQ" then
        CB.Comm.BroadcastCapabilities(true)
        CB.Comm.BroadcastActiveTimers()
    elseif msgType == "CAP" then
        local cap = CB.Comm.DecodeCapabilities(message, fullSender)
        if cap then
            CB.State.peers[fullSender] = cap
            CB.RecomputePlan()
        end
    elseif msgType == "OVR" then
        local fireSize, overrides = CB.Comm.DecodePlanOverrides(message)
        if fireSize then
            local db = CB.GetDB()
            if db then db.fireSize = fireSize end
            CB.State.manualOverrides = overrides or {}
            CB.RecomputePlan()
        end
    elseif msgType == "FIRE" then
        local fireKey, elapsedSec = CB.Comm.DecodeFirePlaced(message)
        if fireKey then
            CB.RecordCampfirePlaced(fireKey, fullSender, elapsedSec)
        end
    elseif msgType == "PLC" then
        local famKey, tier, elapsedSec = CB.Comm.DecodeFixturePlaced(message)
        if famKey then
            CB.RecordFixturePlaced(famKey, fullSender, tier, elapsedSec)
        end
    end
end
