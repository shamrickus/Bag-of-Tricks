-- Standalone Lua 5.1+ unit tests for BagOfTricks Core and StackSize module.
-- Run with: lua BagOfTricks/tests/test_bagoftricks.lua

local function loadAddonFile(path, ns)
    local chunk, err = loadfile(path)
    assert(chunk, "Failed to load " .. path .. ": " .. tostring(err))
    chunk("BagOfTricks", ns)
end

-- Mock WoW environment
local chatLog = {}
_G.DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, msg)
        table.insert(chatLog, msg)
    end,
}
_G.SlashCmdList = {}

local postCalls = {}
_G.Enum = {
    TooltipDataType = {
        Item = 0,
    },
}
_G.TooltipDataProcessor = {
    AddTooltipPostCall = function(dataType, fn)
        postCalls[dataType] = postCalls[dataType] or {}
        table.insert(postCalls[dataType], fn)
    end,
}

local mockItemStacks = {
    [1001] = 1,    -- non-stackable sword
    [1002] = 20,   -- potion
    [1003] = 200,  -- ore
    [1004] = 1000, -- reagent
}

_G.C_Item = {
    GetItemMaxStackSizeByID = function(itemID)
        return mockItemStacks[itemID]
    end,
    GetItemInfo = function(lookup)
        if lookup == "|Hitem:2001|h[Link Herb]|h" then
            return "Link Herb", lookup, 1, 1, 1, "Trade Goods", "Herb", 50
        end
        if lookup == "|Hitem:2002|h[Unique Ring]|h" then
            return "Unique Ring", lookup, 3, 50, 1, "Armor", "Miscellaneous", 1
        end
        return nil
    end,
}

local function makeMockTooltip(opts)
    opts = opts or {}
    local tt = {
        lines = {},
        hooks = {},
        _forbidden = opts.forbidden or false,
        _itemLink = opts.itemLink,
        _itemID = opts.itemID,
    }
    function tt:IsForbidden()
        return self._forbidden
    end
    function tt:GetItem()
        return nil, self._itemLink, self._itemID
    end
    function tt:AddDoubleLine(left, right)
        table.insert(self.lines, { left = left, right = right })
    end
    function tt:HookScript(event, fn)
        self.hooks[event] = self.hooks[event] or {}
        table.insert(self.hooks[event], fn)
    end
    function tt:Fire(event)
        if self.hooks[event] then
            for _, fn in ipairs(self.hooks[event]) do
                fn(self)
            end
        end
    end
    return tt
end

local baseDir = debug.getinfo(1, "S").source:match("^@?(.*)[/\\]tests[/\\]") or "BagOfTricks"
local BOT = {}
loadAddonFile(baseDir .. "/Core.lua", BOT)
loadAddonFile(baseDir .. "/Modules/StackSize.lua", BOT)
loadAddonFile(baseDir .. "/Modules/AddonCommands.lua", BOT)
loadAddonFile(baseDir .. "/Modules/DeathRoll.lua", BOT)
loadAddonFile(baseDir .. "/Modules/CampfireBuddy/Init.lua", BOT)
loadAddonFile(baseDir .. "/Modules/CampfireBuddy/Data.lua", BOT)
loadAddonFile(baseDir .. "/Modules/CampfireBuddy/Scanner.lua", BOT)
loadAddonFile(baseDir .. "/Modules/CampfireBuddy/Comm.lua", BOT)
loadAddonFile(baseDir .. "/Modules/CampfireBuddy/Coordinator.lua", BOT)
loadAddonFile(baseDir .. "/Modules/CampfireBuddy/Tooltips.lua", BOT)
loadAddonFile(baseDir .. "/Modules/Macromind/Init.lua", BOT)
loadAddonFile(baseDir .. "/Modules/Macromind/MacroSync.lua", BOT)
loadAddonFile(baseDir .. "/Modules/Macromind/Items.lua", BOT)
BOT:Init()

local passed = 0
local function test(name, fn)
    fn()
    passed = passed + 1
    print("[PASS] " .. name)
end

local function fireItemTooltip(tt, data)
    local callbacks = postCalls[_G.Enum.TooltipDataType.Item] or {}
    for _, cb in ipairs(callbacks) do
        cb(tt, data)
    end
end

test("Core registers stacksize module and enables it by default", function()
    assert(BOT.Modules.stacksize ~= nil, "stacksize module not registered")
    assert(BOT:IsModuleEnabled("stacksize") == true, "stacksize should be enabled by default")
    assert(#(postCalls[_G.Enum.TooltipDataType.Item] or {}) == 1, "expected 1 TooltipDataProcessor hook")
end)

test("Adds Stack Size line for items stacking above 1", function()
    local tt = makeMockTooltip()
    fireItemTooltip(tt, { id = 1002 })
    assert(#tt.lines == 1, "expected 1 line, got " .. #tt.lines)
    assert(tt.lines[1].left == "Stack Size:", "unexpected left text")
    assert(tt.lines[1].right == "20", "expected 20, got " .. tostring(tt.lines[1].right))
end)

test("Does not add Stack Size line for non-stackable items (stack == 1)", function()
    local tt = makeMockTooltip()
    fireItemTooltip(tt, { id = 1001 })
    assert(#tt.lines == 0, "expected 0 lines for stack == 1")
end)

test("Falls back to hyperlink via C_Item.GetItemInfo", function()
    local tt = makeMockTooltip()
    fireItemTooltip(tt, { hyperlink = "|Hitem:2001|h[Link Herb]|h" })
    assert(#tt.lines == 1, "expected 1 line for hyperlink item")
    assert(tt.lines[1].right == "50", "expected 50")

    local ttUnique = makeMockTooltip()
    fireItemTooltip(ttUnique, { hyperlink = "|Hitem:2002|h[Unique Ring]|h" })
    assert(#ttUnique.lines == 0, "expected 0 lines for stack == 1 hyperlink")
end)

test("Prevents duplicate lines until OnTooltipCleared or OnHide", function()
    local tt = makeMockTooltip()
    fireItemTooltip(tt, { id = 1003 })
    fireItemTooltip(tt, { id = 1003 })
    assert(#tt.lines == 1, "expected deduplicated line")

    tt:Fire("OnTooltipCleared")
    fireItemTooltip(tt, { id = 1004 })
    assert(#tt.lines == 2, "expected new line after OnTooltipCleared")
    assert(tt.lines[2].right == "1000", "expected 1000")

    tt:Fire("OnHide")
    fireItemTooltip(tt, { id = 1002 })
    assert(#tt.lines == 3, "expected new line after OnHide")
end)

test("Works across multiple tooltip frames (e.g. GameTooltip, ItemRefTooltip, ShoppingTooltip1)", function()
    local gameTT = makeMockTooltip()
    local itemRefTT = makeMockTooltip()
    local shoppingTT = makeMockTooltip()

    fireItemTooltip(gameTT, { id = 1002 })
    fireItemTooltip(itemRefTT, { id = 1003 })
    fireItemTooltip(shoppingTT, { id = 1004 })

    assert(#gameTT.lines == 1 and gameTT.lines[1].right == "20")
    assert(#itemRefTT.lines == 1 and itemRefTT.lines[1].right == "200")
    assert(#shoppingTT.lines == 1 and shoppingTT.lines[1].right == "1000")
end)

test("Skips forbidden tooltips", function()
    local tt = makeMockTooltip({ forbidden = true })
    fireItemTooltip(tt, { id = 1003 })
    assert(#tt.lines == 0, "should not modify forbidden tooltip")
end)

test("Slash commands /bot disable and /bot enable control stacksize", function()
    _G.SlashCmdList["BAGOFTRICKS"]("disable stacksize")
    assert(BOT:IsModuleEnabled("stacksize") == false, "should be disabled")

    local tt = makeMockTooltip()
    fireItemTooltip(tt, { id = 1003 })
    assert(#tt.lines == 0, "should not add line when disabled")

    _G.SlashCmdList["BAGOFTRICKS"]("enable stacksize")
    assert(BOT:IsModuleEnabled("stacksize") == true, "should be re-enabled")

    fireItemTooltip(tt, { id = 1003 })
    assert(#tt.lines == 1 and tt.lines[1].right == "200", "should add line once re-enabled")
end)

test("AddonCommands.Scan maps installed addons to their root slash commands", function()
    local mockAddOns = {
        { name = "BagOfTricks", title = "|cff66CCFFBag of Tricks|r", notes = "Misc QoL", loaded = true },
        { name = "CampfireBuddy", title = "Campfire Buddy", notes = "Campfire helper", loaded = true },
        { name = "DBM-Core", title = "Deadly Boss Mods", notes = "Boss timers", loaded = true },
        { name = "DBM-Raids", title = "DBM Raids", notes = "Raid module", loaded = true },
        { name = "WeakAuras", title = "WeakAuras", notes = "Auras", loaded = true },
        { name = "NoSlashAddon", title = "No Slash Addon", notes = "Passive", loaded = true },
    }
    _G.C_AddOns = {
        GetNumAddOns = function() return #mockAddOns end,
        GetAddOnInfo = function(i)
            local a = mockAddOns[i]
            return a.name, a.title, a.notes, true, nil
        end,
        IsAddOnLoaded = function(i) return mockAddOns[i].loaded, mockAddOns[i].loaded end,
    }

    _G.SLASH_CAMPFIREBUDDY1 = "/cb"
    _G.SLASH_CAMPFIREBUDDY2 = "/campfirebuddy"
    _G.SlashCmdList["CAMPFIREBUDDY"] = function() end

    _G.SLASH_DBM1 = "/dbm"
    _G.SlashCmdList["DBM"] = function() end

    _G.SLASH_WA1 = "/wa"
    _G.SLASH_WA2 = "/weakauras"
    _G.SlashCmdList["WA"] = function() end

    _G.SLASH_RELOAD1 = "/reload"
    _G.SlashCmdList["RELOAD"] = function() end

    local results = BOT.Modules.commands.Scan()
    local byName = {}
    for _, a in ipairs(results) do
        byName[a.name] = a
    end

    assert(byName["BagOfTricks"].rootCommand == "/bot", "BagOfTricks root should be /bot")
    assert(byName["CampfireBuddy"].rootCommand == "/cb", "CampfireBuddy root should be /cb")
    assert(byName["DBM-Core"].rootCommand == "/dbm", "DBM-Core root should be /dbm")
    assert(byName["DBM-Raids"].rootCommand == nil, "DBM-Raids should not steal /dbm from DBM-Core")
    assert(byName["WeakAuras"].rootCommand == "/wa", "WeakAuras root should be /wa")
    assert(byName["NoSlashAddon"].rootCommand == nil, "NoSlashAddon should have no command")
end)

test("AddonCommands.Scan still detects commands after Blizzard moves SlashCmdList into hash_SlashCmdList", function()
    -- Simulate ChatFrame_ImportListToHash clearing SlashCmdList and populating hash_SlashCmdList
    _G.hash_SlashCmdList = {}
    for key, fn in pairs(_G.SlashCmdList) do
        local idx = 1
        while true do
            local cmd = _G["SLASH_" .. key .. idx]
            if not cmd then break end
            _G.hash_SlashCmdList[cmd:upper()] = fn
            idx = idx + 1
        end
        _G.SlashCmdList[key] = nil
    end

    local results = BOT.Modules.commands.Scan()
    local byName = {}
    for _, a in ipairs(results) do
        byName[a.name] = a
    end

    assert(byName["BagOfTricks"].rootCommand == "/bot", "BagOfTricks root should still be /bot via hash_SlashCmdList")
    assert(byName["CampfireBuddy"].rootCommand == "/cb", "CampfireBuddy root should still be /cb via hash_SlashCmdList")
    assert(byName["DBM-Core"].rootCommand == "/dbm", "DBM-Core root should still be /dbm via hash_SlashCmdList")
    assert(byName["WeakAuras"].rootCommand == "/wa", "WeakAuras root should still be /wa via hash_SlashCmdList")
end)

test("CampfireBuddy module starts disabled by default and stores schemaVersion", function()
    assert(BOT.Modules.campfirebuddy ~= nil, "campfirebuddy module not registered")
    assert(BOT:IsModuleEnabled("campfirebuddy") == false, "campfirebuddy must be opt-in (disabled by default)")
    local db = BOT:GetModuleDB("campfirebuddy")
    local charDB = BOT:GetModuleCharDB("campfirebuddy")
    assert(db.schemaVersion == 1, "expected db.schemaVersion == 1")
    assert(charDB.schemaVersion == 1, "expected charDB.schemaVersion == 1")
end)

test("CampfireBuddy Comm codec and Coordinator work after enabling", function()
    BOT:SetModuleEnabled("campfirebuddy", true)
    assert(BOT:IsModuleEnabled("campfirebuddy") == true, "campfirebuddy should be enabled")

    local CB = BOT.CampfireBuddy
    local cap = {
        name = "Alice-Forever",
        cdRemaining = 0,
        campfires = { JOURNEYMAN = { status = "B" } },
        fixtures = { FISH = { tier = 1, status = "B" } },
    }
    local wire = CB.Comm.EncodeCapabilities(cap)
    assert(wire and #wire < 255, "encoded capability payload should be compact")
    local decoded = CB.Comm.DecodeCapabilities(wire, "Alice-Forever")
    assert(decoded.campfires.JOURNEYMAN.status == "B", "decoded campfire mismatch")
    assert(decoded.fixtures.FISH.status == "B", "decoded fixture mismatch")

    local plan = CB.Coordinator.ComputePlan({
        roster = { ["Alice-Forever"] = { classFile = "WARRIOR", isOnline = true } },
        peers = { ["Alice-Forever"] = decoded },
        fireSize = "AUTO",
    })
    assert(plan.slots == 5, "expected 5-slot Journeyman fire")
    assert(plan.placer and plan.placer.name == "Alice-Forever", "expected Alice as placer")
    assert(plan.assignments[1].family == "FISH", "expected FISH assigned to slot 1")

    BOT:SetModuleEnabled("campfirebuddy", false)
    assert(BOT:IsModuleEnabled("campfirebuddy") == false, "campfirebuddy should disable cleanly")
end)

test("Macromind module starts disabled by default, stores schemaVersion, and builds macro templates", function()
    assert(BOT.Modules.macromind ~= nil, "macromind module not registered")
    assert(BOT:IsModuleEnabled("macromind") == false, "macromind must be opt-in (disabled by default)")
    local charDB = BOT:GetModuleCharDB("macromind")
    assert(charDB.schemaVersion == 2, "expected macromind charDB.schemaVersion == 2")

    BOT:SetModuleEnabled("macromind", true)
    assert(BOT:IsModuleEnabled("macromind") == true, "macromind should be enabled")

    local MM = BOT.Macromind
    local defaultBody = MM:BuildMacroBody({}, "Ragnaros")
    assert(defaultBody == "/targetexact Ragnaros\n/tm !7\n/targetlasttarget [dead]\n/cleartarget [dead]",
        "unexpected default macro body: " .. tostring(defaultBody))

    local body = MM:BuildMacroBody({ customTemplate = "/targetexact <TargetName>\n<TargetMarker:Skull>" }, "Ragnaros")
    assert(body == "/targetexact Ragnaros\n/tm 8", "unexpected macro body: " .. tostring(body))

    assert(MM.ITEM_CATEGORY_BY_ID["poison"] ~= nil, "poison item category should exist")
    assert(MM:GetStatLabel("poison", "instant") == "Instant Poison", "expected Instant Poison label")

    BOT:SetModuleEnabled("macromind", false)
    assert(BOT:IsModuleEnabled("macromind") == false, "macromind should disable cleanly")
end)

test("DeathRoll module starts disabled, parses rolls, enforces turns, and tracks W/L", function()
    assert(BOT.Modules.deathroll ~= nil, "deathroll module not registered")
    assert(BOT:IsModuleEnabled("deathroll") == false, "deathroll must be opt-in (disabled by default)")
    local db = BOT:GetModuleDB("deathroll")
    assert(db.schemaVersion == 1, "expected deathroll schemaVersion == 1")

    BOT:SetModuleEnabled("deathroll", true)
    local DR = BOT.DeathRoll

    _G.UnitName = function(unit) return unit == "player" and "Alice" or nil end
    local r, res, lo, hi = DR.ParseRollMessage("Alice rolls 642 (1-1000)")
    assert(r == "Alice" and res == 642 and lo == 1 and hi == 1000, "failed to parse roll message")

    db.wagerGold = 100
    DR.StartWaiting(1000)
    assert(DR.ProcessRoll("Alice", 642, 1, 1000) == true)
    assert(DR.State.currentCeiling == 642, "ceiling should drop to 642")

    -- Alice cannot roll twice in a row
    assert(DR.ProcessRoll("Alice", 100, 1, 642) == false, "same player cannot roll twice")
    -- Wrong ceiling ignored
    assert(DR.ProcessRoll("Bob", 100, 1, 1000) == false, "wrong ceiling should be ignored")

    -- Bob joins and rolls valid ceiling
    assert(DR.ProcessRoll("Bob", 25, 1, 642) == true)
    assert(DR.State.player2 == "Bob" and DR.State.currentCeiling == 25)

    -- Unrelated bystander ignored
    assert(DR.ProcessRoll("Charlie", 12, 1, 25) == false, "bystander should be ignored")

    -- Alice rolls 2, then Bob hits 1 and loses
    assert(DR.ProcessRoll("Alice", 2, 1, 25) == true)
    assert(DR.ProcessRoll("Bob", 1, 1, 2) == true)
    assert(DR.State.phase == "FINISHED", "match should finish on 1")
    assert(DR.State.loser == "Bob" and DR.State.winner == "Alice", "Alice should win")
    assert(db.stats.wins == 1 and db.stats.losses == 0 and db.stats.netGold == 100, "stats mismatch")

    BOT:SetModuleEnabled("deathroll", false)
    assert(BOT:IsModuleEnabled("deathroll") == false, "deathroll should disable cleanly")
end)

print(string.format("\nAll %d tests passed!", passed))
