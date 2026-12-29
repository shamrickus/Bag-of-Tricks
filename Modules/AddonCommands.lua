local _, BOT = ...

-- Scans currently installed addons and maps them to their registered root slash
-- command(s) from SlashCmdList, displaying them in a searchable in-game UI.

local AddonCommands = {
    name = "Addon Commands",
    description = "UI listing the root slash command of all installed addons (/bot commands).",
    defaultEnabled = true,
    openOnBareSlash = true,
    defaults = {
        onlyWithCommands = false,
        loadedOnly = true,
        windowPos = nil,
    },
}

-- Common Blizzard built-in SlashCmdList keys that should never be falsely
-- attributed to third-party addons via heuristic/acronym matching.
local BLIZZARD_BUILTIN_KEYS = {
    ASSIST = true,
    BENCHMARK = true,
    CALENDAR = true,
    CANCELFORM = true,
    CANCELQUEUEDSPELL = true,
    CAST = true,
    CASTRANDOM = true,
    CASTSEQUENCE = true,
    CHANGEACTIONBAR = true,
    CHAT_AFK = true,
    CHAT_ANNOUNCE = true,
    CHAT_BAN = true,
    CHAT_CINVITE = true,
    CHAT_CKICK = true,
    CHAT_DND = true,
    CHAT_HELP = true,
    CHAT_JOIN = true,
    CHAT_LEAVE = true,
    CHAT_MODERATE = true,
    CHAT_MODERATOR = true,
    CHAT_MUTE = true,
    CHAT_OWNER = true,
    CHAT_PASSWORD = true,
    CHAT_UNBAN = true,
    CHAT_UNMODERATOR = true,
    CHAT_UNMUTE = true,
    CLEAR = true,
    CLEARFOCUS = true,
    CLEARTARGET = true,
    CLICK = true,
    COMBATLOG = true,
    CONSOLE = true,
    DISABLE_ADDONS = true,
    DISMOUNT = true,
    DUEL = true,
    DUMP = true,
    EMOTE = true,
    ENABLE_ADDONS = true,
    EQUIP = true,
    EQUIP_SET = true,
    EQUIP_TO_SLOT = true,
    EVENTTRACE = true,
    FOCUS = true,
    FOLLOW = true,
    FRAMESTACK = true,
    FRIENDS = true,
    GM = true,
    GUILD = true,
    GUILD_DEMOTE = true,
    GUILD_DISBAND = true,
    GUILD_INFO = true,
    GUILD_INVITE = true,
    GUILD_LEADER = true,
    GUILD_LEAVE = true,
    GUILD_MOTD = true,
    GUILD_PROMOTE = true,
    GUILD_REMOVE = true,
    GUILD_ROSTER = true,
    HELP = true,
    IGNORE = true,
    INSPECT = true,
    INVITE = true,
    JOIN = true,
    LEAVE = true,
    LOGOUT = true,
    MACRO = true,
    MACROHELP = true,
    MAINASSIST = true,
    MAINTANK = true,
    PARTY = true,
    PET_AGGRESSIVE = true,
    PET_ASSIST = true,
    PET_ATTACK = true,
    PET_AUTOCASTOFF = true,
    PET_AUTOCASTON = true,
    PET_AUTOCASTTOGGLE = true,
    PET_DEFENSIVE = true,
    PET_FOLLOW = true,
    PET_MOVETO = true,
    PET_PASSIVE = true,
    PET_STAY = true,
    PLAYED = true,
    PROMOTE = true,
    PVP = true,
    QUIT = true,
    RAID = true,
    RAID_INFO = true,
    RAID_WARNING = true,
    RANDOM = true,
    READYCHECK = true,
    RELOAD = true,
    REPLY = true,
    SAY = true,
    SCRIPT = true,
    SET_TITLE = true,
    SHARE = true,
    STARTATTACK = true,
    STOPATTACK = true,
    STOPCASTING = true,
    STOPMACRO = true,
    STOPSPELLTARGETING = true,
    SWAPACTIONBAR = true,
    TARGET = true,
    TARGET_EXACT = true,
    TARGET_LAST_ENEMY = true,
    TARGET_LAST_FRIEND = true,
    TARGET_LAST_TARGET = true,
    TARGET_MARKER = true,
    TARGET_NEAREST_ENEMY = true,
    TARGET_NEAREST_ENEMY_PLAYER = true,
    TARGET_NEAREST_FRIEND = true,
    TARGET_NEAREST_FRIEND_PLAYER = true,
    TARGET_NEAREST_PARTY = true,
    TARGET_NEAREST_RAID = true,
    TIME = true,
    TRADE = true,
    UNIGNORE = true,
    UNINVITE = true,
    USE = true,
    USERANDOM = true,
    VOICE = true,
    WHISPER = true,
    WHO = true,
    WORLDMARKER = true,
    YELL = true,
}

local function StripColorCodes(str)
    if type(str) ~= "string" then return "" end
    local s = str:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|A.-|a", "")
    return (s:match("^%s*(.-)%s*$") or "")
end

local function Normalize(str)
    if type(str) ~= "string" then return "" end
    return str:lower():gsub("[^%w]", "")
end

local function BuildAcronym(str)
    if type(str) ~= "string" or str == "" then return "" end
    -- Split on spaces/punctuation and CamelCase transitions
    local spaced = str:gsub("(%l)(%u)", "%1 %2"):gsub("[^%w]+", " ")
    local letters = {}
    for word in spaced:gmatch("%S+") do
        table.insert(letters, word:sub(1, 1):lower())
    end
    return table.concat(letters)
end

local function GetInstalledAddOns()
    local addons = {}
    local num = (C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns())
        or (GetNumAddOns and GetNumAddOns())
        or 0

    for i = 1, num do
        local name, title, notes, loadable, reason
        if C_AddOns and C_AddOns.GetAddOnInfo then
            name, title, notes, loadable, reason = C_AddOns.GetAddOnInfo(i)
        elseif GetAddOnInfo then
            name, title, notes, loadable, reason = GetAddOnInfo(i)
        end

        if name then
            local isLoaded = false
            if C_AddOns and C_AddOns.IsAddOnLoaded then
                local loadedOrLoading, finished = C_AddOns.IsAddOnLoaded(i)
                isLoaded = (finished == true) or (loadedOrLoading == true)
            elseif IsAddOnLoaded then
                local loadedOrLoading, finished = IsAddOnLoaded(i)
                isLoaded = (finished == true) or (loadedOrLoading == true)
            end

            local cleanTitle = StripColorCodes(title or name)
            if cleanTitle == "" then cleanTitle = name end

            local normName = Normalize(name)
            local normTitle = Normalize(cleanTitle)
            local basePrefix = name:match("^([^_%-]+)[_%-]")
            local normPrefix = basePrefix and Normalize(basePrefix) or nil
            local isCoreSub = name:lower():find("core", 1, true) ~= nil

            table.insert(addons, {
                index = i,
                name = name,
                title = cleanTitle,
                rawTitle = title or name,
                notes = StripColorCodes(notes or ""),
                loaded = isLoaded,
                loadable = loadable,
                reason = reason,
                normName = normName,
                normTitle = normTitle,
                normPrefix = normPrefix,
                isCoreSub = isCoreSub,
                acronymName = BuildAcronym(name),
                acronymTitle = BuildAcronym(cleanTitle),
                commands = {},
                seenCommands = {},
            })
        end
    end

    return addons
end

local function CollectAceConsoleMap()
    local map = {}
    if not LibStub then return map end
    local ok, aceConsole = pcall(LibStub, "AceConsole-3.0", true)
    if not ok or type(aceConsole) ~= "table" or type(aceConsole.commands) ~= "table" then
        return map
    end
    for cmd, owner in pairs(aceConsole.commands) do
        if type(cmd) == "string" and type(owner) == "table" and type(owner.name) == "string" then
            map[cmd:lower()] = owner.name
        end
    end
    return map
end

local function CollectSlashEntries()
    local entries = {}
    local discoveredKeys = {}
    local seenCommands = {}

    local function isKeyRegistered(key, firstCmd)
        if type(SlashCmdList) == "table" and SlashCmdList[key] ~= nil then
            return true
        end
        if type(hash_SlashCmdList) == "table" and type(firstCmd) == "string" then
            if hash_SlashCmdList[firstCmd:upper()] ~= nil then
                return true
            end
        end
        return false
    end

    local function addKey(key)
        if type(key) ~= "string" or key == "" then return end
        if discoveredKeys[key] then return end

        local firstCmd = _G["SLASH_" .. key .. "1"]
        if type(firstCmd) ~= "string" or firstCmd == "" or firstCmd:sub(1, 1) ~= "/" then
            return
        end

        if BLIZZARD_BUILTIN_KEYS[key] then
            discoveredKeys[key] = true
            local idx = 1
            while true do
                local cmd = _G["SLASH_" .. key .. idx]
                if type(cmd) ~= "string" or cmd == "" then break end
                seenCommands[cmd:upper()] = true
                idx = idx + 1
            end
            return
        end

        if not isKeyRegistered(key, firstCmd) then
            return
        end

        discoveredKeys[key] = true

        local aliases = {}
        local idx = 1
        while true do
            local cmd = _G["SLASH_" .. key .. idx]
            if type(cmd) ~= "string" or cmd == "" then
                break
            end
            table.insert(aliases, cmd)
            seenCommands[cmd:upper()] = true
            idx = idx + 1
        end

        if #aliases > 0 then
            local strippedKey = key:gsub("^ACECONSOLE_", "")
            table.insert(entries, {
                key = key,
                normKey = Normalize(strippedKey),
                aliases = aliases,
            })
        end
    end

    -- 1. Any commands still sitting in SlashCmdList (not yet imported to hash_SlashCmdList)
    if type(SlashCmdList) == "table" then
        for key in pairs(SlashCmdList) do
            addKey(key)
        end
    end

    -- 2. Scan _G for SLASH_<KEY>1 globals (Blizzard's ChatFrame_ImportListToHash clears
    --    SlashCmdList once any slash command is executed and moves handlers into hash_SlashCmdList,
    --    while keeping the SLASH_<KEY><N> globals intact).
    for gKey, gVal in pairs(_G) do
        if type(gKey) == "string" and type(gVal) == "string" and gVal:sub(1, 1) == "/" then
            local key = gKey:match("^SLASH_(.+)1$")
            if key then
                -- Avoid treating SLASH_FOO11 as key "FOO1" when SLASH_FOO1 already exists
                local baseWithoutTrailingDigit = key:match("^(.+)%d$")
                if not (baseWithoutTrailingDigit and type(_G["SLASH_" .. baseWithoutTrailingDigit .. "1"]) == "string") then
                    addKey(key)
                end
            end
        end
    end

    -- 3. Fallback: any commands registered directly into hash_SlashCmdList without SLASH_<KEY>1 globals
    if type(hash_SlashCmdList) == "table" then
        local byHandler = {}
        for cmdUpper, handler in pairs(hash_SlashCmdList) do
            if type(cmdUpper) == "string" and cmdUpper:sub(1, 1) == "/" and not seenCommands[cmdUpper] then
                if type(handler) == "function" then
                    byHandler[handler] = byHandler[handler] or {}
                    table.insert(byHandler[handler], cmdUpper:lower())
                else
                    local bare = cmdUpper:gsub("^/", "")
                    table.insert(entries, {
                        key = bare,
                        normKey = Normalize(bare),
                        aliases = { cmdUpper:lower() },
                    })
                end
            end
        end
        for _, aliases in pairs(byHandler) do
            table.sort(aliases, function(a, b)
                if #a ~= #b then return #a < #b end
                return a < b
            end)
            local bare = aliases[1]:gsub("^/", "")
            table.insert(entries, {
                key = bare:upper(),
                normKey = Normalize(bare),
                aliases = aliases,
            })
        end
    end

    return entries
end

local function ScoreMatch(entry, addon, aceMap)
    local best = 0

    -- 1. AceConsole direct owner lookup (highest confidence)
    for _, alias in ipairs(entry.aliases) do
        local bare = alias:gsub("^/", ""):lower()
        local aceOwner = aceMap[bare]
        if aceOwner then
            local normOwner = Normalize(aceOwner)
            if normOwner == addon.normName or normOwner == addon.normTitle then
                return 100
            end
        end
    end

    -- 2. Exact normalized SlashCmdList key match
    if entry.normKey ~= "" then
        if entry.normKey == addon.normName or entry.normKey == addon.normTitle then
            return 95
        end
    end

    -- 3. Exact normalized alias match (e.g. /bagoftricks -> BagOfTricks)
    for _, alias in ipairs(entry.aliases) do
        local normAlias = Normalize(alias)
        if normAlias ~= "" and (normAlias == addon.normName or normAlias == addon.normTitle) then
            if best < 90 then best = 90 end
        end
    end
    if best >= 90 then return best end

    -- 4. Prefix / core-addon match (e.g. DBM -> DBM-Core, AUCTIONATOR_X -> Auctionator)
    if addon.normPrefix and #addon.normPrefix >= 3 then
        if entry.normKey == addon.normPrefix then
            local score = addon.isCoreSub and 80 or 72
            if score > best then best = score end
        else
            for _, alias in ipairs(entry.aliases) do
                if Normalize(alias) == addon.normPrefix then
                    local score = addon.isCoreSub and 78 or 70
                    if score > best then best = score end
                end
            end
        end
    end

    if #addon.normName >= 4 and entry.normKey:sub(1, #addon.normName) == addon.normName then
        if best < 74 then best = 74 end
    end

    -- 5. Acronym match (e.g. WA -> WeakAuras, CB -> CampfireBuddy, BOT -> BagOfTricks)
    local function matchesAcronym(token)
        if #token < 2 then return false end
        return (addon.acronymName == token) or (addon.acronymTitle == token)
    end

    if matchesAcronym(entry.normKey) then
        if best < 62 then best = 62 end
    end
    for _, alias in ipairs(entry.aliases) do
        local normAlias = Normalize(alias)
        if matchesAcronym(normAlias) then
            if best < 60 then best = 60 end
        end
    end

    return best
end

function AddonCommands.Scan()
    local addons = GetInstalledAddOns()
    local entries = CollectSlashEntries()
    local aceMap = CollectAceConsoleMap()

    for _, entry in ipairs(entries) do
        local bestAddon = nil
        local bestScore = 0

        for _, addon in ipairs(addons) do
            local score = ScoreMatch(entry, addon, aceMap)
            if score > 0 then
                -- Prefer loaded addons on ties, then shorter addon folder names (main addon over sub-modules)
                local better = false
                if score > bestScore then
                    better = true
                elseif score == bestScore and bestAddon then
                    if addon.loaded ~= bestAddon.loaded then
                        better = addon.loaded
                    elseif #addon.name < #bestAddon.name then
                        better = true
                    end
                end
                if better then
                    bestScore = score
                    bestAddon = addon
                end
            end
        end

        if bestAddon then
            for _, alias in ipairs(entry.aliases) do
                local lower = alias:lower()
                if not bestAddon.seenCommands[lower] then
                    bestAddon.seenCommands[lower] = true
                    table.insert(bestAddon.commands, alias)
                end
            end
        end
    end

    -- Sort addons alphabetically by display title
    table.sort(addons, function(a, b)
        return a.title:lower() < b.title:lower()
    end)

    -- Compute rootCommand & extra aliases for each addon
    for _, addon in ipairs(addons) do
        addon.rootCommand = addon.commands[1]
        if #addon.commands > 1 then
            local extras = {}
            for i = 2, #addon.commands do
                table.insert(extras, addon.commands[i])
            end
            addon.extraAliases = table.concat(extras, ", ")
        else
            addon.extraAliases = ""
        end
    end

    return addons
end

-- ============================================================================
-- UI
-- ============================================================================

local frame = nil
local rows = {}
local cachedAddons = {}
local searchText = ""

local ROW_HEIGHT = 24

local function ApplyBackdrop(f, bgAlpha)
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
    f:SetBackdropBorderColor(0.30, 0.55, 0.70, 0.95)
end

local function InsertSlashIntoChat(cmd)
    if not cmd or cmd == "" then return end
    if ChatEdit_OpenChat then
        ChatEdit_OpenChat(cmd .. " ")
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat(cmd .. " ")
    else
        BOT.Print("Command: " .. cmd)
    end
end

local function CreateRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    if index % 2 == 0 then
        row.bg:SetColorTexture(1, 1, 1, 0.05)
    else
        row.bg:SetColorTexture(1, 1, 1, 0.02)
    end

    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(0.40, 0.80, 1.0, 0.14)

    row.addonText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.addonText:SetPoint("LEFT", 8, 0)
    row.addonText:SetWidth(220)
    row.addonText:SetJustifyH("LEFT")
    row.addonText:SetWordWrap(false)

    row.cmdText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.cmdText:SetPoint("LEFT", row.addonText, "RIGHT", 8, 0)
    row.cmdText:SetWidth(120)
    row.cmdText:SetJustifyH("LEFT")
    row.cmdText:SetWordWrap(false)

    row.aliasText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.aliasText:SetPoint("LEFT", row.cmdText, "RIGHT", 8, 0)
    row.aliasText:SetPoint("RIGHT", -8, 0)
    row.aliasText:SetJustifyH("LEFT")
    row.aliasText:SetWordWrap(false)

    row:SetScript("OnClick", function(self)
        if self.data and self.data.rootCommand then
            InsertSlashIntoChat(self.data.rootCommand)
        end
    end)

    row:SetScript("OnEnter", function(self)
        if not self.data or not GameTooltip then return end
        local d = self.data
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(d.title, 1, 1, 1)
        if d.name ~= d.title then
            GameTooltip:AddLine("Folder: " .. d.name, 0.65, 0.65, 0.65)
        end
        GameTooltip:AddLine(d.loaded and "Status: Loaded" or "Status: Not Loaded",
            d.loaded and 0.25 or 0.75, d.loaded and 0.95 or 0.45, d.loaded and 0.45 or 0.45)
        if d.notes and d.notes ~= "" then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(d.notes, 0.85, 0.85, 0.85, true)
        end
        if #d.commands > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Root Command:", d.rootCommand, 0.80, 0.80, 0.80, 0.40, 0.80, 1.0)
            if d.extraAliases ~= "" then
                GameTooltip:AddDoubleLine("Aliases:", d.extraAliases, 0.80, 0.80, 0.80, 0.75, 0.75, 0.75)
            end
            GameTooltip:AddLine("Click to insert into chat", 0.35, 0.90, 0.50)
        else
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("No slash command detected", 0.60, 0.60, 0.60)
        end
        GameTooltip:Show()
    end)

    row:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    return row
end

function AddonCommands.RefreshList()
    if not frame then return end

    local db = BOT:GetModuleDB("commands") or {}
    local onlyWithCommands = db.onlyWithCommands == true
    local loadedOnly = (db.loadedOnly ~= false)
    local query = (searchText or ""):lower():match("^%s*(.-)%s*$") or ""

    local filtered = {}
    local withCmdCount = 0

    for _, addon in ipairs(cachedAddons) do
        local include = true
        if loadedOnly and not addon.loaded then
            include = false
        end
        if include and onlyWithCommands and not addon.rootCommand then
            include = false
        end
        if include and query ~= "" then
            local matched = addon.title:lower():find(query, 1, true)
                or addon.name:lower():find(query, 1, true)
            if not matched then
                for _, cmd in ipairs(addon.commands) do
                    if cmd:lower():find(query, 1, true) then
                        matched = true
                        break
                    end
                end
            end
            if not matched then include = false end
        end

        if include then
            table.insert(filtered, addon)
            if addon.rootCommand then
                withCmdCount = withCmdCount + 1
            end
        end
    end

    local content = frame.scrollChild
    local width = math.max(460, (frame.scrollFrame:GetWidth() or 480) - 4)
    content:SetWidth(width)

    for i, addon in ipairs(filtered) do
        local row = rows[i]
        if not row then
            row = CreateRow(content, i)
            rows[i] = row
        end
        row.data = addon
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((i - 1) * ROW_HEIGHT))
        row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -((i - 1) * ROW_HEIGHT))

        if addon.loaded then
            row.addonText:SetText(addon.title)
            row.addonText:SetTextColor(1, 1, 1)
        else
            row.addonText:SetText(addon.title .. " |cff888888(Unloaded)|r")
            row.addonText:SetTextColor(0.65, 0.65, 0.65)
        end

        if addon.rootCommand then
            row.cmdText:SetText(addon.rootCommand)
            row.cmdText:SetTextColor(0.40, 0.80, 1.0)
        else
            row.cmdText:SetText("—")
            row.cmdText:SetTextColor(0.45, 0.45, 0.45)
        end

        row.aliasText:SetText(addon.extraAliases or "")
        row:Show()
    end

    for i = #filtered + 1, #rows do
        rows[i]:Hide()
    end

    content:SetHeight(math.max(1, #filtered * ROW_HEIGHT))
    frame.footerText:SetText(string.format(
        "Showing %d addon%s (%d with slash commands) — click a row to insert into chat",
        #filtered,
        (#filtered == 1) and "" or "s",
        withCmdCount
    ))
end

local function BuildFrame()
    if frame then return frame end
    if not CreateFrame or not UIParent then return nil end

    local db = BOT:GetModuleDB("commands") or {}
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    frame = CreateFrame("Frame", "BagOfTricksSlashFrame", UIParent, template)
    frame:SetSize(540, 480)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("DIALOG")
    ApplyBackdrop(frame, 0.95)

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        local mdb = BOT:GetModuleDB("commands")
        if mdb then
            mdb.windowPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)

    if db.windowPos then
        local p = db.windowPos
        frame:ClearAllPoints()
        frame:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 0)
    end

    if UISpecialFrames then
        table.insert(UISpecialFrames, "BagOfTricksSlashFrame")
    end

    -- Title
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 14, -12)
    frame.title:SetText("|cff66CCFFBag of Tricks|r — Addon Slash Commands")

    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Search box
    local searchLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    searchLabel:SetPoint("TOPLEFT", 14, -44)
    searchLabel:SetText("Filter:")

    local searchBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    searchBox:SetSize(170, 22)
    searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 8, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnTextChanged", function(self)
        searchText = self:GetText() or ""
        AddonCommands.RefreshList()
    end)
    searchBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    frame.searchBox = searchBox

    -- Checkboxes
    local cbOnly = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    cbOnly:SetSize(22, 22)
    cbOnly:SetPoint("LEFT", searchBox, "RIGHT", 10, 0)
    cbOnly.label = cbOnly:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cbOnly.label:SetPoint("LEFT", cbOnly, "RIGHT", 2, 0)
    cbOnly.label:SetText("Commands only")
    cbOnly:SetChecked(db.onlyWithCommands == true)
    cbOnly:SetScript("OnClick", function(self)
        local mdb = BOT:GetModuleDB("commands")
        if mdb then mdb.onlyWithCommands = self:GetChecked() and true or false end
        AddonCommands.RefreshList()
    end)

    local cbLoaded = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    cbLoaded:SetSize(22, 22)
    cbLoaded:SetPoint("LEFT", cbOnly.label, "RIGHT", 10, 0)
    cbLoaded.label = cbLoaded:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cbLoaded.label:SetPoint("LEFT", cbLoaded, "RIGHT", 2, 0)
    cbLoaded.label:SetText("Loaded only")
    cbLoaded:SetChecked(db.loadedOnly ~= false)
    cbLoaded:SetScript("OnClick", function(self)
        local mdb = BOT:GetModuleDB("commands")
        if mdb then mdb.loadedOnly = self:GetChecked() and true or false end
        AddonCommands.RefreshList()
    end)

    -- Refresh button
    local refreshBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    refreshBtn:SetSize(64, 22)
    refreshBtn:SetPoint("TOPRIGHT", -14, -40)
    refreshBtn:SetText("Refresh")
    refreshBtn:SetScript("OnClick", function()
        cachedAddons = AddonCommands.Scan()
        AddonCommands.RefreshList()
    end)

    -- Column headers
    local headerBar = CreateFrame("Frame", nil, frame)
    headerBar:SetPoint("TOPLEFT", 14, -70)
    headerBar:SetPoint("TOPRIGHT", -34, -70)
    headerBar:SetHeight(20)

    local headerBg = headerBar:CreateTexture(nil, "BACKGROUND")
    headerBg:SetAllPoints()
    headerBg:SetColorTexture(0.20, 0.30, 0.40, 0.45)

    local hAddon = headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hAddon:SetPoint("LEFT", 8, 0)
    hAddon:SetWidth(220)
    hAddon:SetJustifyH("LEFT")
    hAddon:SetText("Addon")

    local hCmd = headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hCmd:SetPoint("LEFT", hAddon, "RIGHT", 8, 0)
    hCmd:SetWidth(120)
    hCmd:SetJustifyH("LEFT")
    hCmd:SetText("Root Command")

    local hAlias = headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hAlias:SetPoint("LEFT", hCmd, "RIGHT", 8, 0)
    hAlias:SetPoint("RIGHT", -8, 0)
    hAlias:SetJustifyH("LEFT")
    hAlias:SetText("Aliases")

    -- Scroll frame
    local scrollFrame = CreateFrame("ScrollFrame", "BagOfTricksSlashScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 14, -92)
    scrollFrame:SetPoint("BOTTOMRIGHT", -34, 34)
    frame.scrollFrame = scrollFrame

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(480, 1)
    scrollFrame:SetScrollChild(scrollChild)
    frame.scrollChild = scrollChild

    -- Footer
    frame.footerText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.footerText:SetPoint("BOTTOMLEFT", 14, 12)
    frame.footerText:SetPoint("BOTTOMRIGHT", -14, 12)
    frame.footerText:SetJustifyH("LEFT")

    frame:Hide()
    return frame
end

function AddonCommands.Toggle()
    if not BOT:IsModuleEnabled("commands") then
        BOT.Print("Addon Commands module is disabled. Run /bot enable commands first.")
        return
    end
    local f = BuildFrame()
    if not f then return end
    if f:IsShown() then
        f:Hide()
    else
        cachedAddons = AddonCommands.Scan()
        AddonCommands.RefreshList()
        f:Show()
    end
end

function AddonCommands:OnDisable()
    if frame and frame:IsShown() then
        frame:Hide()
    end
end

function AddonCommands:OnSlash()
    AddonCommands.Toggle()
end

BOT:RegisterModule("commands", AddonCommands)
