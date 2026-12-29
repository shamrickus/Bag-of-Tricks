local _, BOT = ...

-- Death Roll module for Bag of Tricks.
-- Two players alternate rolling using the previous roll as the new ceiling
-- until one player rolls 1 and loses.

local DR = {
    name = "Death Roll",
    settingsTitle = "Death Roll",
    description = "Two-player Death Roll tracker with one-click rolling, turn tracking, and W/L stats (/bot dr).",
    defaultEnabled = false, -- Opt-in by default
    openOnBareSlash = true,
    schemaVersion = 1,
    defaults = {
        startCeiling = 1000,
        wagerGold = 0,
        autoAnnounce = false,
        practiceMode = false,
        windowPos = nil,
        stats = {
            wins = 0,
            losses = 0,
            streak = 0,
            bestCeiling = 0,
            netGold = 0,
        },
    },
}

BOT.DeathRoll = DR

local enabled = false
local frame = nil
local historyRows = {}

-- Match state: "IDLE" | "WAITING" | "ACTIVE" | "FINISHED"
DR.State = {
    phase = "IDLE",
    startCeiling = 1000,
    currentCeiling = 1000,
    wagerGold = 0,
    player1 = nil,
    player2 = nil,
    expectedRoller = nil, -- nil means any second player can join
    winner = nil,
    loser = nil,
    history = {}, -- newest first: { turn, roller, result, max }
}

local function IsSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function ShortName(name)
    if type(name) ~= "string" then return "" end
    return name:match("^([^%-]+)") or name
end

local function GetLocalPlayerShortName()
    local name = UnitName and UnitName("player")
    return ShortName(name or "Player")
end

local function NamesMatch(a, b)
    if not a or not b then return false end
    return ShortName(a):lower() == ShortName(b):lower()
end

function DR.IsEnabled()
    return enabled
end

function DR.GetDB()
    return BOT:GetModuleDB("deathroll")
end

function DR.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffE066FF[Death Roll]|r " .. tostring(msg))
    end
end

function DR:MigrateDB(db, fromVersion, toVersion)
    -- Version 1 initial schema; future migrations go here sequentially.
end

-- Build a Lua pattern from Blizzard's localized RANDOM_ROLL_RESULT ("%s rolls %d (%d-%d)")
local function BuildRollPattern()
    local fmt = _G.RANDOM_ROLL_RESULT
    if type(fmt) == "string" and fmt ~= "" then
        local pat = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        pat = pat:gsub("%%%%s", "(.+)")
        pat = pat:gsub("%%%%d", "(%%d+)")
        return "^" .. pat .. "$"
    end
    return "^(.+) rolls (%d+) %((%d+)%-(%d+)%)$"
end

function DR.ParseRollMessage(msg)
    if not msg or IsSecret(msg) or type(msg) ~= "string" then
        return nil
    end
    local pat = BuildRollPattern()
    local roller, resultStr, minStr, maxStr = msg:match(pat)
    if not roller then
        -- Fallback to standard English pattern
        roller, resultStr, minStr, maxStr = msg:match("^(.+) rolls (%d+) %((%d+)%-(%d+)%)$")
    end
    if not roller then return nil end

    local result = tonumber(resultStr)
    local minVal = tonumber(minStr)
    local maxVal = tonumber(maxStr)
    if not result or not minVal or not maxVal then
        return nil
    end

    return ShortName(roller), result, minVal, maxVal
end

local function GetAnnounceChannel()
    if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    elseif IsInRaid and IsInRaid() then
        return "RAID"
    elseif IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return "SAY"
end

function DR.AnnounceText(text)
    if not text or text == "" then return end
    local channel = GetAnnounceChannel()
    local sendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if sendChat and channel then
        sendChat(text, channel)
    else
        DR.Print(text)
    end
end

function DR.AnnounceResult()
    local st = DR.State
    if st.phase ~= "FINISHED" or not st.loser then
        DR.Print("No finished Death Roll to announce.")
        return
    end
    local wagerPart = (st.wagerGold and st.wagerGold > 0) and string.format(" (%dg)", st.wagerGold) or ""
    local text
    if st.winner and not NamesMatch(st.winner, st.loser) then
        text = string.format("[Death Roll] %s rolled 1! %s wins%s! (%d rolls, started at %d)",
            st.loser, st.winner, wagerPart, #st.history, st.startCeiling)
    else
        text = string.format("[Death Roll] %s rolled 1 and lost! (%d rolls, started at %d)",
            st.loser, #st.history, st.startCeiling)
    end
    DR.AnnounceText(text)
end

local function RecordMatchStats(winner, loser, startCeiling, wagerGold, isPractice)
    if isPractice then return end
    local db = DR.GetDB()
    if not db or not db.stats then return end

    local me = GetLocalPlayerShortName()
    local iWon = winner and NamesMatch(winner, me)
    local iLost = loser and NamesMatch(loser, me)
    if not iWon and not iLost then return end

    local stats = db.stats
    if startCeiling and startCeiling > (stats.bestCeiling or 0) then
        stats.bestCeiling = startCeiling
    end

    if iWon then
        stats.wins = (stats.wins or 0) + 1
        stats.streak = (stats.streak or 0) >= 0 and ((stats.streak or 0) + 1) or 1
        stats.netGold = (stats.netGold or 0) + (wagerGold or 0)
    elseif iLost then
        stats.losses = (stats.losses or 0) + 1
        stats.streak = (stats.streak or 0) <= 0 and ((stats.streak or 0) - 1) or -1
        stats.netGold = (stats.netGold or 0) - (wagerGold or 0)
    end
end

function DR.ResetMatch(newStartCeiling)
    local db = DR.GetDB()
    local startCeil = tonumber(newStartCeiling) or (db and db.startCeiling) or 1000
    startCeil = math.max(2, math.floor(startCeil))
    if db then db.startCeiling = startCeil end

    DR.State.phase = "IDLE"
    DR.State.startCeiling = startCeil
    DR.State.currentCeiling = startCeil
    DR.State.wagerGold = (db and db.wagerGold) or 0
    DR.State.player1 = nil
    DR.State.player2 = nil
    DR.State.expectedRoller = nil
    DR.State.winner = nil
    DR.State.loser = nil
    DR.State.history = {}

    if DR.RefreshUI then DR.RefreshUI() end
end

function DR.StartWaiting(startCeiling, opponentName)
    DR.ResetMatch(startCeiling)
    DR.State.phase = "WAITING"
    if opponentName and opponentName ~= "" then
        DR.State.player2 = ShortName(opponentName)
    end
    if DR.RefreshUI then DR.RefreshUI() end
end

function DR.StartAndRoll(startCeiling, opponentName)
    DR.ResetMatch(startCeiling)
    DR.State.phase = "WAITING"
    DR.State.player1 = GetLocalPlayerShortName()
    if opponentName and opponentName ~= "" and not NamesMatch(opponentName, DR.State.player1) then
        DR.State.player2 = ShortName(opponentName)
    end
    DR.State.expectedRoller = DR.State.player1
    if DR.RefreshUI then DR.RefreshUI() end

    if RandomRoll then
        RandomRoll(1, DR.State.currentCeiling)
    end
end

function DR.RollCurrent()
    local st = DR.State
    if st.phase == "IDLE" or st.phase == "FINISHED" then
        DR.StartAndRoll(st.startCeiling, st.player2)
        return
    end
    if st.phase == "WAITING" or st.phase == "ACTIVE" then
        if RandomRoll then
            RandomRoll(1, st.currentCeiling)
        end
    end
end

-- Core roll state machine (pure-Lua testable)
function DR.ProcessRoll(roller, result, minVal, maxVal)
    local st = DR.State
    if st.phase ~= "WAITING" and st.phase ~= "ACTIVE" then
        return false
    end
    if minVal ~= 1 or maxVal ~= st.currentCeiling then
        return false
    end

    local db = DR.GetDB()
    local practice = db and db.practiceMode == true

    if st.phase == "WAITING" then
        -- First roll of the match
        if st.expectedRoller and not NamesMatch(roller, st.expectedRoller) then
            return false
        end
        st.player1 = roller
        st.phase = "ACTIVE"
        if practice then
            st.player2 = roller
            st.expectedRoller = roller
        else
            -- If opponent was pre-selected, it's their turn; otherwise next distinct roller becomes player2
            st.expectedRoller = st.player2
        end
    else
        -- ACTIVE phase: enforce alternating turns (unless practiceMode)
        if not practice then
            if st.expectedRoller then
                if not NamesMatch(roller, st.expectedRoller) then
                    return false
                end
            else
                -- Waiting for player2 to join: cannot be player1 rolling twice
                if NamesMatch(roller, st.player1) then
                    return false
                end
                st.player2 = roller
            end
        end

        -- Flip expected roller for the next turn
        if practice then
            st.expectedRoller = roller
        elseif NamesMatch(roller, st.player1) then
            st.expectedRoller = st.player2
        else
            st.expectedRoller = st.player1
        end
    end

    table.insert(st.history, 1, {
        turn = #st.history + 1,
        roller = roller,
        result = result,
        max = maxVal,
    })

    st.currentCeiling = result

    if result == 1 then
        st.phase = "FINISHED"
        st.loser = roller
        if practice then
            st.winner = nil
        elseif NamesMatch(roller, st.player1) then
            st.winner = st.player2
        else
            st.winner = st.player1
        end
        st.expectedRoller = nil

        RecordMatchStats(st.winner, st.loser, st.startCeiling, st.wagerGold, practice)

        if st.winner then
            DR.Print(string.format("|cffff5555%s rolled 1!|r |cff33ff66%s wins!|r", st.loser, st.winner))
        else
            DR.Print(string.format("|cffff5555%s rolled 1!|r Match over in %d rolls.", st.loser, #st.history))
        end

        if db and db.autoAnnounce and not practice then
            DR.AnnounceResult()
        end
    end

    if DR.RefreshUI then DR.RefreshUI() end
    return true
end

-- Event frame (registered only while enabled)
local eventFrame = CreateFrame and CreateFrame("Frame")
if eventFrame then
    eventFrame:SetScript("OnEvent", function(_, event, msg)
        if not enabled then return end
        if event == "CHAT_MSG_SYSTEM" then
            local roller, result, minVal, maxVal = DR.ParseRollMessage(msg)
            if roller then
                DR.ProcessRoll(roller, result, minVal, maxVal)
            end
        end
    end)
end

-- ============================================================================
-- UI
-- ============================================================================

local function ApplyBackdrop(f, bgAlpha, borderR, borderG, borderB)
    if not f.SetBackdrop then return end
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0.08, 0.08, 0.10, bgAlpha or 0.95)
    f:SetBackdropBorderColor(borderR or 0.65, borderG or 0.35, borderB or 0.75, 0.95)
end

local function CreateHistoryRow(parent, idx)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(20)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    if idx % 2 == 0 then
        row.bg:SetColorTexture(1, 1, 1, 0.04)
    else
        row.bg:SetColorTexture(1, 1, 1, 0.015)
    end

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 6, 0)
    row.text:SetPoint("RIGHT", -6, 0)
    row.text:SetJustifyH("LEFT")
    return row
end

function DR.RefreshUI()
    if not frame or not frame:IsShown() then return end

    local st = DR.State
    local db = DR.GetDB()
    local me = GetLocalPlayerShortName()
    local practice = db and db.practiceMode == true

    -- Sync inputs when idle
    if not frame.ceilBox:HasFocus() then
        frame.ceilBox:SetText(tostring(st.startCeiling))
    end
    if not frame.wagerBox:HasFocus() then
        frame.wagerBox:SetText(tostring(st.wagerGold or 0))
    end

    local oppDisplay = st.player2
    if st.player1 and not NamesMatch(st.player1, me) then
        oppDisplay = st.player1
    end
    frame.oppText:SetText("Opponent: " .. (oppDisplay and ("|cffffffff" .. oppDisplay .. "|r") or "|cff888888Auto-detect|r"))

    -- Banner
    if st.phase == "IDLE" then
        frame.ceilingText:SetText("|cffffffff" .. tostring(st.startCeiling) .. "|r")
        frame.statusText:SetText("|cffaaaaaaReady to start a Death Roll|r")
        frame.rollBtn:SetText("Start & Roll (1-" .. tostring(st.startCeiling) .. ")")
        frame.rollBtn:Enable()
        frame.waitBtn:Show()
        frame.announceBtn:Hide()
    elseif st.phase == "WAITING" then
        frame.ceilingText:SetText("|cffFFCC331 - " .. tostring(st.currentCeiling) .. "|r")
        if st.expectedRoller and NamesMatch(st.expectedRoller, me) then
            frame.statusText:SetText("|cff33ff66Your turn to open!|r")
            frame.rollBtn:SetText("Roll 1-" .. tostring(st.currentCeiling))
            frame.rollBtn:Enable()
        else
            frame.statusText:SetText("|cffFFCC33Waiting for opening roll (1-" .. tostring(st.currentCeiling) .. ")...|r")
            frame.rollBtn:SetText("Roll 1-" .. tostring(st.currentCeiling))
            frame.rollBtn:Enable()
        end
        frame.waitBtn:Hide()
        frame.announceBtn:Hide()
    elseif st.phase == "ACTIVE" then
        frame.ceilingText:SetText("|cff66CCFF1 - " .. tostring(st.currentCeiling) .. "|r")
        local myTurn = practice
            or (st.expectedRoller and NamesMatch(st.expectedRoller, me))
            or (not st.expectedRoller and st.player1 and not NamesMatch(st.player1, me))

        if myTurn then
            frame.statusText:SetText("|cff33ff66YOUR TURN! Roll 1-" .. tostring(st.currentCeiling) .. "|r")
            frame.rollBtn:SetText("Roll 1-" .. tostring(st.currentCeiling))
            frame.rollBtn:Enable()
        else
            local who = st.expectedRoller or "Opponent"
            frame.statusText:SetText("|cffFFCC33Waiting for " .. who .. "...|r")
            frame.rollBtn:SetText("Waiting (" .. who .. ")")
            frame.rollBtn:Disable()
        end
        frame.waitBtn:Hide()
        frame.announceBtn:Hide()
    elseif st.phase == "FINISHED" then
        frame.ceilingText:SetText("|cffff44441|r")
        if st.winner then
            local iWon = NamesMatch(st.winner, me)
            local color = iWon and "|cff33ff66" or "|cffff5555"
            frame.statusText:SetText(string.format("%s%s wins!|r (%s hit 1)", color, st.winner, st.loser or "?"))
        else
            frame.statusText:SetText("|cffff5555" .. tostring(st.loser or "Player") .. " hit 1!|r")
        end
        frame.rollBtn:SetText("Rematch (1-" .. tostring(st.startCeiling) .. ")")
        frame.rollBtn:Enable()
        frame.waitBtn:Hide()
        frame.announceBtn:Show()
    end

    -- History list
    local child = frame.histChild
    for i, entry in ipairs(st.history) do
        local row = historyRows[i]
        if not row then
            row = CreateHistoryRow(child, i)
            historyRows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -((i - 1) * 20))
        row:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -((i - 1) * 20))

        local resColor = (entry.result == 1) and "|cffff4444" or "|cff66CCFF"
        row.text:SetText(string.format("|cff888888#%d|r  %s rolled %s%d|r |cff888888(1-%d)|r",
            entry.turn, entry.roller, resColor, entry.result, entry.max))
        row:Show()
    end
    for i = #st.history + 1, #historyRows do
        historyRows[i]:Hide()
    end
    child:SetHeight(math.max(1, #st.history * 20))

    -- Footer stats
    local stats = db and db.stats or {}
    local wins = stats.wins or 0
    local losses = stats.losses or 0
    local streak = stats.streak or 0
    local streakStr = streak > 0 and ("|cff33ff66+" .. streak .. "|r")
        or (streak < 0 and ("|cffff5555" .. streak .. "|r") or "0")
    local goldStr = ""
    if (stats.netGold or 0) ~= 0 then
        local g = stats.netGold
        goldStr = string.format("  |  Net: %s%dg|r", g > 0 and "|cff33ff66+" or "|cffff5555", g)
    end
    frame.statsText:SetText(string.format("Record: %dW - %dL  |  Streak: %s%s", wins, losses, streakStr, goldStr))
end

local function BuildFrame()
    if frame then return frame end
    if not CreateFrame or not UIParent then return nil end

    local db = DR.GetDB()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    frame = CreateFrame("Frame", "BagOfTricksDeathRollFrame", UIParent, template)
    frame:SetSize(370, 420)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("DIALOG")
    ApplyBackdrop(frame, 0.96)

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        local mdb = DR.GetDB()
        if mdb then
            mdb.windowPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)

    if db and db.windowPos then
        local p = db.windowPos
        frame:ClearAllPoints()
        frame:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 0)
    end

    if UISpecialFrames then
        table.insert(UISpecialFrames, "BagOfTricksDeathRollFrame")
    end

    -- Title
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 14, -12)
    frame.title:SetText("|cffE066FFDeath Roll|r")

    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Row 1: Starting ceiling + presets
    local ceilLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ceilLabel:SetPoint("TOPLEFT", 14, -42)
    ceilLabel:SetText("Start:")

    local ceilBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    ceilBox:SetSize(64, 20)
    ceilBox:SetPoint("LEFT", ceilLabel, "RIGHT", 8, 0)
    ceilBox:SetAutoFocus(false)
    ceilBox:SetNumeric(true)
    ceilBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local val = tonumber(self:GetText())
        if val and val >= 2 then
            DR.ResetMatch(val)
        end
    end)
    ceilBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    frame.ceilBox = ceilBox

    local prevPreset = ceilBox
    for _, preset in ipairs({ 100, 500, 1000, 10000 }) do
        local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        b:SetSize(preset >= 10000 and 48 or 40, 20)
        b:SetPoint("LEFT", prevPreset, "RIGHT", 4, 0)
        b:SetText(tostring(preset))
        b:SetScript("OnClick", function()
            DR.ResetMatch(preset)
        end)
        prevPreset = b
    end

    -- Row 2: Wager + Opponent
    local wagerLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    wagerLabel:SetPoint("TOPLEFT", 14, -68)
    wagerLabel:SetText("Gold:")

    local wagerBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    wagerBox:SetSize(52, 20)
    wagerBox:SetPoint("LEFT", wagerLabel, "RIGHT", 8, 0)
    wagerBox:SetAutoFocus(false)
    wagerBox:SetNumeric(true)
    wagerBox:SetScript("OnTextChanged", function(self)
        local val = tonumber(self:GetText()) or 0
        local mdb = DR.GetDB()
        if mdb then mdb.wagerGold = val end
        DR.State.wagerGold = val
    end)
    wagerBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    wagerBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    frame.wagerBox = wagerBox

    frame.oppText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.oppText:SetPoint("LEFT", wagerBox, "RIGHT", 10, 0)
    frame.oppText:SetWidth(140)
    frame.oppText:SetJustifyH("LEFT")

    local targetBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    targetBtn:SetSize(68, 20)
    targetBtn:SetPoint("TOPRIGHT", -14, -65)
    targetBtn:SetText("Target")
    targetBtn:SetScript("OnClick", function()
        if UnitExists and UnitExists("target") and UnitIsPlayer and UnitIsPlayer("target") then
            local tName = UnitName("target")
            if tName and not IsSecret(tName) then
                DR.State.player2 = ShortName(tName)
                DR.RefreshUI()
                return
            end
        end
        DR.State.player2 = nil
        DR.RefreshUI()
    end)

    -- Center Banner
    local banner = CreateFrame("Frame", nil, frame, template)
    banner:SetPoint("TOPLEFT", 14, -94)
    banner:SetPoint("TOPRIGHT", -14, -94)
    banner:SetHeight(68)
    ApplyBackdrop(banner, 0.70, 0.45, 0.25, 0.55)

    frame.ceilingText = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    frame.ceilingText:SetPoint("TOP", banner, "TOP", 0, -10)

    frame.statusText = banner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.statusText:SetPoint("BOTTOM", banner, "BOTTOM", 0, 10)

    -- Action Buttons
    local rollBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    rollBtn:SetSize(190, 28)
    rollBtn:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -8)
    rollBtn:SetScript("OnClick", function()
        local val = tonumber(frame.ceilBox:GetText())
        if DR.State.phase == "IDLE" and val and val >= 2 then
            DR.State.startCeiling = math.floor(val)
        end
        DR.RollCurrent()
    end)
    frame.rollBtn = rollBtn

    local waitBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    waitBtn:SetSize(144, 28)
    waitBtn:SetPoint("LEFT", rollBtn, "RIGHT", 8, 0)
    waitBtn:SetText("Wait for Opponent")
    waitBtn:SetScript("OnClick", function()
        local val = tonumber(frame.ceilBox:GetText()) or DR.State.startCeiling
        DR.StartWaiting(val, DR.State.player2)
    end)
    frame.waitBtn = waitBtn

    local announceBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    announceBtn:SetSize(144, 28)
    announceBtn:SetPoint("LEFT", rollBtn, "RIGHT", 8, 0)
    announceBtn:SetText("Announce Result")
    announceBtn:SetScript("OnClick", function()
        DR.AnnounceResult()
    end)
    announceBtn:Hide()
    frame.announceBtn = announceBtn

    -- Roll History box
    local histBox = CreateFrame("Frame", nil, frame, template)
    histBox:SetPoint("TOPLEFT", rollBtn, "BOTTOMLEFT", 0, -10)
    histBox:SetPoint("BOTTOMRIGHT", -14, 38)
    ApplyBackdrop(histBox, 0.55, 0.30, 0.30, 0.40)

    local histScroll = CreateFrame("ScrollFrame", "BagOfTricksDeathRollScrollFrame", histBox, "UIPanelScrollFrameTemplate")
    histScroll:SetPoint("TOPLEFT", 6, -6)
    histScroll:SetPoint("BOTTOMRIGHT", -26, 6)

    local histChild = CreateFrame("Frame", nil, histScroll)
    histChild:SetSize(300, 1)
    histScroll:SetScrollChild(histChild)
    frame.histChild = histChild

    -- Footer: Stats + Reset
    frame.statsText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.statsText:SetPoint("BOTTOMLEFT", 14, 14)
    frame.statsText:SetJustifyH("LEFT")

    local resetBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    resetBtn:SetSize(56, 20)
    resetBtn:SetPoint("BOTTOMRIGHT", -14, 10)
    resetBtn:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        DR.ResetMatch()
    end)

    frame:Hide()
    return frame
end

-- Module lifecycle
function DR:OnEnable()
    enabled = true
    local db = DR.GetDB()
    DR.ResetMatch(db and db.startCeiling or 1000)

    if eventFrame then
        pcall(eventFrame.RegisterEvent, eventFrame, "CHAT_MSG_SYSTEM")
    end
end

function DR:OnDisable()
    enabled = false
    if eventFrame then
        eventFrame:UnregisterAllEvents()
    end
    if frame and frame:IsShown() then
        frame:Hide()
    end
end

function DR.Toggle()
    if not enabled then
        BOT.Print("Death Roll is disabled. Enable it in /bot Settings or run /bot enable deathroll.")
        return
    end
    local f = BuildFrame()
    if not f then return end
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        DR.RefreshUI()
    end
end

function DR:OnSlash(msg)
    if not enabled then
        BOT.Print("Death Roll is disabled. Enable it in /bot Settings or run /bot enable deathroll.")
        return
    end

    local trimmed = (msg or ""):match("^%s*(.-)%s*$")
    local sub, rest = trimmed:match("^(%S+)%s*(.-)$")
    sub = sub and sub:lower() or ""

    if sub == "" or sub == "toggle" or sub == "show" then
        DR.Toggle()
    elseif tonumber(sub) then
        local f = BuildFrame()
        if f then f:Show() end
        DR.StartAndRoll(tonumber(sub))
    elseif sub == "start" then
        local amount = tonumber(rest) or (DR.GetDB() and DR.GetDB().startCeiling) or 1000
        local f = BuildFrame()
        if f then f:Show() end
        DR.StartAndRoll(amount)
    elseif sub == "roll" then
        DR.RollCurrent()
    elseif sub == "reset" then
        DR.ResetMatch()
        DR.Print("Death Roll reset.")
    elseif sub == "stats" then
        local stats = (DR.GetDB() and DR.GetDB().stats) or {}
        DR.Print(string.format("Record: %dW - %dL | Streak: %d | Highest Start: %d | Net Gold: %dg",
            stats.wins or 0, stats.losses or 0, stats.streak or 0, stats.bestCeiling or 0, stats.netGold or 0))
    else
        DR.Print("Commands: /bot dr (toggle UI), /bot dr <amount> (start & roll), /bot dr roll, /bot dr reset, /bot dr stats")
    end
end

-- Bag of Tricks Settings sidebar section
function DR:BuildSettings(container)
    local title = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", container, "TOPLEFT", 12, -12)
    title:SetText("|cffE066FFDeath Roll|r")

    local line = container:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    line:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    line:SetColorTexture(0.75, 0.35, 0.85, 0.40)

    local desc = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -8)
    desc:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetText("Tracks two-player Death Rolls from CHAT_MSG_SYSTEM with one-click ceiling rolls, turn enforcement, and win/loss stats.")

    local openBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    openBtn:SetSize(160, 24)
    openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -14)
    openBtn:SetText("Open Death Roll Window")
    openBtn:SetScript("OnClick", function()
        DR.Toggle()
    end)

    local cbAnnounce = CreateFrame("CheckButton", nil, container, "UICheckButtonTemplate")
    cbAnnounce:SetSize(24, 24)
    cbAnnounce:SetPoint("TOPLEFT", openBtn, "BOTTOMLEFT", 0, -14)
    cbAnnounce.label = cbAnnounce:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbAnnounce.label:SetPoint("LEFT", cbAnnounce, "RIGHT", 6, 0)
    cbAnnounce.label:SetText("Auto-announce match result to Party/Raid/Say")
    cbAnnounce:SetScript("OnClick", function(self)
        local db = DR.GetDB()
        if db then db.autoAnnounce = self:GetChecked() and true or false end
    end)

    local cbPractice = CreateFrame("CheckButton", nil, container, "UICheckButtonTemplate")
    cbPractice:SetSize(24, 24)
    cbPractice:SetPoint("TOPLEFT", cbAnnounce, "BOTTOMLEFT", 0, -4)
    cbPractice.label = cbPractice:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cbPractice.label:SetPoint("LEFT", cbPractice, "RIGHT", 6, 0)
    cbPractice.label:SetText("Solo practice mode (allow rolling against yourself; no stats recorded)")
    cbPractice:SetScript("OnClick", function(self)
        local db = DR.GetDB()
        if db then db.practiceMode = self:GetChecked() and true or false end
        DR.RefreshUI()
    end)

    local clearStatsBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    clearStatsBtn:SetSize(150, 22)
    clearStatsBtn:SetPoint("TOPLEFT", cbPractice, "BOTTOMLEFT", 0, -14)
    clearStatsBtn:SetText("Reset W/L Statistics")
    clearStatsBtn:SetScript("OnClick", function()
        local db = DR.GetDB()
        if db then
            db.stats = { wins = 0, losses = 0, streak = 0, bestCeiling = 0, netGold = 0 }
        end
        DR.RefreshUI()
        DR.Print("Statistics reset.")
    end)

    local hint = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", clearStatsBtn, "BOTTOMLEFT", 4, -14)
    hint:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(true)
    hint:SetText("Slash commands: /bot dr (toggle UI), /bot dr 1000 (start & roll 1-1000), /bot dr roll, /bot dr reset, /bot dr stats.")

    container:SetScript("OnShow", function()
        local db = DR.GetDB()
        cbAnnounce:SetChecked(db and db.autoAnnounce == true)
        cbPractice:SetChecked(db and db.practiceMode == true)
    end)
end

BOT:RegisterModule("deathroll", DR)
