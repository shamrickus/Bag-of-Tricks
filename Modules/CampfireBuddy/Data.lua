local _, BOT = ...
local CB = BOT.CampfireBuddy

-- Static catalog of WoW: Forever Campfire Kits (Cooking) and Profession Camp Fixtures.
-- Spell/Item IDs can be populated or auto-resolved at runtime by name via Scanner.lua,
-- so the module works cleanly across Forever patches without hardcoded ID breakage.

CB.Data = {}

CB.Data.CAMPFIRES = {
    {
        key = "EXPERT",
        code = "E",
        slots = 10,
        tier = 3,
        name = "Expert Campfire",
        spellNames = { "Expert Campfire", "Expert Campfire Kit" },
        itemNames = { "Expert Campfire Kit" },
        skillReq = 220,
        reagents = {
            { name = "Thick Logs", count = 1 },
            { name = "Flint and Tinder", count = 1, isTool = true },
        },
    },
    {
        key = "JOURNEYMAN",
        code = "J",
        slots = 5,
        tier = 2,
        name = "Journeyman Campfire",
        spellNames = { "Journeyman Campfire", "Journeyman Campfire Kit" },
        itemNames = { "Journeyman Campfire Kit" },
        skillReq = 140,
        reagents = {
            { name = "Star Wood", count = 1 },
            { name = "Flint and Tinder", count = 1, isTool = true },
        },
    },
    {
        key = "BASIC",
        code = "B",
        slots = 3,
        tier = 1,
        name = "Basic Campfire",
        spellNames = { "Basic Campfire", "Basic Campfire Kit" },
        itemNames = { "Basic Campfire Kit" },
        skillReq = 1,
        reagents = {
            { name = "Simple Wood", count = 1 },
            { name = "Flint and Tinder", count = 1, isTool = true },
        },
    },
}

CB.Data.CAMPFIRE_BY_KEY = {}
CB.Data.CAMPFIRE_BY_SLOTS = {}
for _, cf in ipairs(CB.Data.CAMPFIRES) do
    CB.Data.CAMPFIRE_BY_KEY[cf.key] = cf
    CB.Data.CAMPFIRE_BY_SLOTS[cf.slots] = cf
end

CB.Data.FIXTURES = {
    {
        key = "FISH",
        code = "FI",
        profession = "Fishing",
        buffName = "+8% All Stats",
        shortName = "Fish Bowl",
        exclusiveClasses = { "PALADIN" },
        exclusiveBuff = "Blessing of Kings",
        softExclusive = false,
        defaultPriority = 1,
        tiers = {
            [1] = {
                name = "Fish Bowl",
                spellNames = { "Fish Bowl", "Fishing Bowl" },
                reagents = { { name = "Refreshing Spring Water", count = 1 } },
            },
        },
    },
    {
        key = "FIRSTAID",
        code = "FA",
        profession = "First Aid",
        buffName = "+Stamina",
        shortName = "First Aid Kit",
        exclusiveClasses = { "PRIEST" },
        exclusiveBuff = "Power Word: Fortitude",
        softExclusive = false,
        defaultPriority = 2,
        tiers = {
            [1] = {
                name = "First Aid Kit",
                spellNames = { "First Aid Kit" },
                reagents = { { name = "Linen Cloth", count = 2 } },
            },
        },
    },
    {
        key = "ENCHANT",
        code = "EN",
        profession = "Enchanting",
        buffName = "+Armor, Stats & Resists",
        shortName = "Enchanted Lute",
        exclusiveClasses = { "DRUID" },
        exclusiveBuff = "Mark of the Wild",
        softExclusive = false,
        defaultPriority = 3,
        tiers = {
            [1] = {
                name = "Enchanted Lute",
                spellNames = { "Enchanted Lute" },
                reagents = { { name = "Simple Wood", count = 1 }, { name = "Strange Dust", count = 1 } },
            },
            [2] = {
                name = "Arcane Salvager",
                spellNames = { "Arcane Salvager" },
                reagents = { { name = "Soul Dust", count = 2 } },
            },
            [3] = {
                name = "Arcane Forge",
                spellNames = { "Arcane Forge" },
                reagents = { { name = "Illusion Dust", count = 4 } },
            },
        },
    },
    {
        key = "SKINNING",
        code = "SK",
        profession = "Skinning",
        buffName = "+2% Crit Chance",
        shortName = "Camp Chair",
        exclusiveClasses = { "DRUID" },
        exclusiveBuff = "Moonkin Aura",
        softExclusive = true,
        defaultPriority = 4,
        tiers = {
            [1] = {
                name = "Camp Chair",
                spellIDs = { 1229517 },
                spellNames = { "Chair", "Camp Chair" },
                reagents = {
                    { name = "Light Leather", count = 3 },
                    { name = "Simple Wood", count = 2 },
                },
            },
            [2] = {
                name = "Field Guide",
                spellNames = { "Field Guide" },
                reagents = { { name = "Medium Leather", count = 2 } },
            },
            [3] = {
                name = "Trapper's Workbench",
                spellNames = { "Trapper's Workbench" },
                reagents = { { name = "Rugged Leather", count = 4 } },
            },
        },
    },
    {
        key = "HERB",
        code = "HB",
        profession = "Herbalism",
        buffName = "+Intellect",
        shortName = "Incense Candle",
        exclusiveClasses = { "MAGE" },
        exclusiveBuff = "Arcane Intellect",
        softExclusive = false,
        defaultPriority = 5,
        tiers = {
            [1] = {
                name = "Incense Candle",
                spellNames = { "Incense Candle" },
                reagents = { { name = "Silverleaf", count = 1 } },
            },
            [2] = {
                name = "Greenhouse",
                spellNames = { "Greenhouse" },
                reagents = { { name = "Kingsblood", count = 2 } },
            },
            [3] = {
                name = "Seed Hybridizer",
                spellNames = { "Seed Hybridizer" },
                reagents = { { name = "Dreamfoil", count = 2 } },
            },
        },
    },
    {
        key = "ALCH",
        code = "AL",
        profession = "Alchemy",
        buffName = "+Mana Regen (MP5)",
        shortName = "Mana Well",
        exclusiveClasses = { "PALADIN" },
        exclusiveBuff = "Blessing of Wisdom",
        softExclusive = false,
        defaultPriority = 6,
        tiers = {
            [1] = {
                name = "Mana Well",
                spellNames = { "Mana Well" },
                reagents = { { name = "Peacebloom", count = 1 }, { name = "Empty Vial", count = 1 } },
            },
            [2] = {
                name = "Fermenter",
                spellNames = { "Fermenter" },
                reagents = { { name = "Leaded Vial", count = 2 } },
            },
            [3] = {
                name = "Alchemy Laboratory",
                spellNames = { "Alchemy Laboratory" },
                reagents = { { name = "Crystal Vial", count = 2 } },
            },
        },
    },
    {
        key = "MINING",
        code = "MN",
        profession = "Mining",
        buffName = "+Melee Attack Power",
        shortName = "Lodestone",
        exclusiveClasses = { "PALADIN" },
        exclusiveBuff = "Blessing of Might",
        softExclusive = false,
        defaultPriority = 7,
        tiers = {
            [1] = {
                name = "Lodestone",
                spellNames = { "Lodestone" },
                reagents = { { name = "Rough Stone", count = 2 } },
            },
            [2] = {
                name = "Rock Garden",
                spellNames = { "Rock Garden" },
                reagents = { { name = "Heavy Stone", count = 2 } },
            },
            [3] = {
                name = "Molten Foundry",
                spellNames = { "Molten Foundry" },
                reagents = { { name = "Dense Stone", count = 4 } },
            },
        },
    },
    {
        key = "BS",
        code = "BS",
        profession = "Blacksmithing",
        buffName = "+Strength",
        shortName = "Sharpening Wheel",
        exclusiveClasses = { "SHAMAN" },
        exclusiveBuff = "Strength of Earth Totem",
        softExclusive = false,
        defaultPriority = 8,
        tiers = {
            [1] = {
                name = "Sharpening Wheel",
                spellNames = { "Sharpening Wheel" },
                reagents = { { name = "Rough Stone", count = 1 }, { name = "Copper Bar", count = 1 } },
            },
            [2] = {
                name = "Anvil",
                spellNames = { "Anvil", "Camp Anvil" },
                reagents = { { name = "Iron Bar", count = 2 } },
            },
            [3] = {
                name = "Master Forge",
                spellNames = { "Master Forge" },
                reagents = { { name = "Thorium Bar", count = 4 } },
            },
        },
    },
    {
        key = "TAILOR",
        code = "TL",
        profession = "Tailoring",
        buffName = "+Spirit",
        shortName = "Faction Banner",
        exclusiveClasses = { "PRIEST" },
        exclusiveBuff = "Divine Spirit",
        softExclusive = true,
        defaultPriority = 9,
        tiers = {
            [1] = {
                name = "Faction Banner",
                spellNames = { "Faction Banner", "Alliance Banner", "Horde Banner" },
                reagents = { { name = "Bolt of Linen Cloth", count = 1 } },
            },
            [2] = {
                name = "Library Shelf",
                spellNames = { "Library Shelf" },
                reagents = { { name = "Bolt of Silk Cloth", count = 2 } },
            },
            [3] = {
                name = "Loom",
                spellNames = { "Loom", "Camp Loom" },
                reagents = { { name = "Bolt of Runecloth", count = 4 } },
            },
        },
    },
    {
        key = "ENG",
        code = "EG",
        profession = "Engineering",
        buffName = "Vendor / Repair Bot",
        shortName = "Reagent Bot",
        exclusiveClasses = {},
        exclusiveBuff = nil,
        softExclusive = false,
        defaultPriority = 10,
        tiers = {
            [1] = {
                name = "Reagent Bot",
                spellNames = { "Reagent Bot" },
                reagents = { { name = "Copper Bar", count = 2 } },
            },
            [2] = {
                name = "Repair Bot",
                spellNames = { "Repair Bot" },
                reagents = { { name = "Iron Bar", count = 2 } },
            },
            [3] = {
                name = "Anarchist's Workbench",
                spellNames = { "Anarchist's Workbench" },
                reagents = { { name = "Thorium Bar", count = 4 } },
            },
        },
    },
    {
        key = "LW",
        code = "LW",
        profession = "Leatherworking",
        buffName = "+5% Rested XP Top-up",
        shortName = "Camp Tent",
        exclusiveClasses = {},
        exclusiveBuff = nil,
        softExclusive = false,
        defaultPriority = 11,
        tiers = {
            [1] = {
                name = "Camp Tent",
                spellNames = { "Camp Tent" },
                reagents = { { name = "Light Leather", count = 5 } },
            },
            [2] = {
                name = "Tanning Rack",
                spellNames = { "Tanning Rack" },
                reagents = { { name = "Medium Leather", count = 4 } },
            },
            [3] = {
                name = "Sewing Machine",
                spellNames = { "Sewing Machine" },
                reagents = { { name = "Rugged Leather", count = 4 } },
            },
        },
    },
    {
        key = "COOK_EXTRA",
        code = "CK",
        profession = "Cooking",
        buffName = "Feast / Oven",
        shortName = "Cookie's Feast",
        exclusiveClasses = {},
        exclusiveBuff = nil,
        softExclusive = false,
        defaultPriority = 12,
        tiers = {
            [1] = {
                name = "Cookie's Feast",
                spellNames = { "Cookie's Feast" },
                reagents = {
                    { name = "Mystery Meat", count = 2 },
                    { name = "Heavy Kodo Meat", count = 1 },
                    { name = "Soothing Spices", count = 1 },
                },
            },
            [2] = {
                name = "Iron Oven",
                spellNames = { "Iron Oven" },
                reagents = {
                    { name = "Simple Flour", count = 10 },
                    { name = "Refreshing Spring Water", count = 5 },
                    { name = "Soothing Spices", count = 4 },
                },
            },
        },
    },
}

CB.Data.FIXTURE_BY_KEY = {}
CB.Data.FIXTURE_BY_CODE = {}
CB.Data.DEFAULT_PRIORITY_ORDER = {}

for _, fix in ipairs(CB.Data.FIXTURES) do
    CB.Data.FIXTURE_BY_KEY[fix.key] = fix
    CB.Data.FIXTURE_BY_CODE[fix.code] = fix
    table.insert(CB.Data.DEFAULT_PRIORITY_ORDER, fix.key)
end

CB.Data.STATUS = {
    READY_BAGS  = "B",
    READY_STASH = "S",
    ON_COOLDOWN = "C",
    NO_MATS     = "N",
}

CB.Data.STATUS_LABELS = {
    B = "Ready (Bags)",
    S = "In Stash",
    C = "On Cooldown",
    N = "No Mats",
}

CB.Data.STATUS_COLORS = {
    B = { 0.20, 0.90, 0.35 },
    S = { 0.95, 0.78, 0.20 },
    C = { 0.90, 0.45, 0.20 },
    N = { 0.65, 0.65, 0.65 },
}

CB.Data.FIXTURE_COOLDOWN_SECONDS = 3600
CB.Data.CAMPFIRE_DURATION_SECONDS = 900
CB.Data.FIXTURE_DURATION_SECONDS = 900

CB.Data.CAMPFIRE_BY_CODE = {}
for _, cf in ipairs(CB.Data.CAMPFIRES) do
    CB.Data.CAMPFIRE_BY_CODE[cf.code] = cf
end

CB.Data.OBJECT_NAME_LOOKUP = {}
CB.Data.OBJECT_NAME_LIST = {}

local EXACT_ONLY_NAMES = {
    ["chair"] = true,
    ["anvil"] = true,
    ["loom"] = true,
}

local function RegisterObjectName(rawName, entry)
    if not rawName or rawName == "" then return end
    local lname = rawName:lower()
    if not CB.Data.OBJECT_NAME_LOOKUP[lname] then
        CB.Data.OBJECT_NAME_LOOKUP[lname] = entry
        if not EXACT_ONLY_NAMES[lname] then
            table.insert(CB.Data.OBJECT_NAME_LIST, { lname = lname, entry = entry })
        end
    end
end

for _, cf in ipairs(CB.Data.CAMPFIRES) do
    local entry = { kind = "CAMPFIRE", key = cf.key, fireDef = cf }
    RegisterObjectName(cf.name, entry)
    for _, n in ipairs(cf.spellNames or {}) do
        RegisterObjectName(n, entry)
    end
end
RegisterObjectName("Campfire", { kind = "CAMPFIRE", key = "BASIC", fireDef = CB.Data.CAMPFIRE_BY_KEY.BASIC, generic = true })

for _, fam in ipairs(CB.Data.FIXTURES) do
    for tier, tInfo in pairs(fam.tiers) do
        local entry = { kind = "FIXTURE", family = fam.key, tier = tier, famDef = fam, tierInfo = tInfo }
        RegisterObjectName(tInfo.name, entry)
        for _, n in ipairs(tInfo.spellNames or {}) do
            RegisterObjectName(n, entry)
        end
    end
end

table.sort(CB.Data.OBJECT_NAME_LIST, function(a, b)
    return #a.lname > #b.lname
end)

function CB.Data.MatchWorldObject(titleText)
    if not titleText or titleText == "" then return nil end
    local clean = titleText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
    if not clean or clean == "" then return nil end
    local lname = clean:lower()

    if CB.Data.OBJECT_NAME_LOOKUP[lname] then
        return CB.Data.OBJECT_NAME_LOOKUP[lname]
    end

    local stripped = lname:match("^[^']+'s%s+(.+)$")
    if stripped and CB.Data.OBJECT_NAME_LOOKUP[stripped] then
        return CB.Data.OBJECT_NAME_LOOKUP[stripped]
    end

    for _, item in ipairs(CB.Data.OBJECT_NAME_LIST) do
        if lname:find(item.lname, 1, true) then
            return item.entry
        end
    end
    return nil
end

function CB.Data.GetFixtureTierInfo(familyKey, tier)
    local family = CB.Data.FIXTURE_BY_KEY[familyKey]
    if not family then return nil end
    return family.tiers[tier] or family.tiers[1]
end
