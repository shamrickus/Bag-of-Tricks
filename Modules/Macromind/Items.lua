local _, BOT = ...
local MM = BOT.Macromind

MM.MAX_ITEM_RULES = 18

MM.ITEM_CLASS_GROUPS = {
    { id = "GENERAL",     label = "General",       color = { 0.82, 0.86, 0.92 } },
    { id = "WELL_FED",    label = "Well Fed Food", color = { 0.95, 0.78, 0.35 } },
    { id = "SCROLLS",     label = "Scrolls",       color = { 0.90, 0.80, 0.50 } },
    { id = "ELIXIRS",     label = "Elixirs",       color = { 0.82, 0.52, 0.92 } },
    { id = "ENCHANTING",  label = "Enchanting",    color = { 0.78, 0.50, 0.98 } },
    { id = "ENGINEERING", label = "Engineering",   color = { 0.95, 0.65, 0.25 } },
    { id = "MAGE",        label = "Mage",          color = { 0.25, 0.78, 0.92 } },
    { id = "ROGUE",       label = "Rogue",         color = { 1.00, 0.96, 0.41 } },
    { id = "WARLOCK",     label = "Warlock",       color = { 0.53, 0.53, 0.93 } },
}

MM.ITEM_CATEGORIES = {
    { id = "health_potion",     label = "Health Potion",     classGroup = "GENERAL",     defaultName = "MM Health",     defaultIcon = "INV_Potion_54",            accent = { 0.19, 0.09, 0.10, 0.55, 0.25, 0.28 }, hasStat = false },
    { id = "mana_potion",       label = "Mana Potion",       classGroup = "GENERAL",     defaultName = "MM Mana",       defaultIcon = "INV_Potion_76",            accent = { 0.10, 0.13, 0.22, 0.30, 0.45, 0.68 }, hasStat = false },
    { id = "healthstone",       label = "Healthstone",       classGroup = "WARLOCK",     defaultName = "MM HStone",     defaultIcon = "INV_Stone_04",             accent = { 0.10, 0.18, 0.12, 0.28, 0.62, 0.36 }, hasStat = false },
    { id = "soulstone",         label = "Soulstone",         classGroup = "WARLOCK",     defaultName = "MM SStone",     defaultIcon = "Spell_Shadow_SoulGem",     accent = { 0.16, 0.09, 0.22, 0.62, 0.32, 0.80 }, hasStat = false },
    { id = "mana_gem",          label = "Mana Gem",          classGroup = "MAGE",        defaultName = "MM ManaGem",    defaultIcon = "INV_Misc_Gem_Sapphire_02", accent = { 0.10, 0.15, 0.24, 0.35, 0.58, 0.85 }, hasStat = false },
    { id = "scroll",            label = "Scroll",            classGroup = "SCROLLS",     defaultName = "MM Scroll",     defaultIcon = "INV_Scroll_02",            accent = { 0.20, 0.16, 0.09, 0.72, 0.58, 0.25 }, hasStat = true  },
    { id = "comprehend_scroll", label = "Comprehend Scroll", classGroup = "MAGE",        defaultName = "MM Comprehend", defaultIcon = "INV_Scroll_07",            accent = { 0.14, 0.12, 0.24, 0.48, 0.42, 0.88 }, hasStat = false },
    { id = "bandage",           label = "Bandage",           classGroup = "GENERAL",     defaultName = "MM Bandage",    defaultIcon = "INV_Misc_Bandage_12",      accent = { 0.18, 0.14, 0.14, 0.65, 0.42, 0.42 }, hasStat = false },
    { id = "food",              label = "Food",              classGroup = "GENERAL",     defaultName = "MM Food",       defaultIcon = "INV_Misc_Food_14",         accent = { 0.13, 0.17, 0.10, 0.42, 0.58, 0.28 }, hasStat = false },
    { id = "buff_food",         label = "Well Fed Food",     classGroup = "WELL_FED",    defaultName = "MM BuffFood",   defaultIcon = "INV_Misc_Food_64",         accent = { 0.19, 0.16, 0.09, 0.72, 0.55, 0.22 }, hasStat = true  },
    { id = "water",             label = "Water",             classGroup = "GENERAL",     defaultName = "MM Water",      defaultIcon = "INV_Drink_18",             accent = { 0.09, 0.16, 0.21, 0.28, 0.55, 0.72 }, hasStat = false },
    { id = "elixir",            label = "Elixir",            classGroup = "ELIXIRS",     defaultName = "MM Elixir",     defaultIcon = "INV_Potion_32",            accent = { 0.17, 0.10, 0.21, 0.58, 0.34, 0.72 }, hasStat = true  },
    { id = "poison",            label = "Poison",            classGroup = "ROGUE",       defaultName = "MM Poison",     defaultIcon = "Ability_Poisons",          accent = { 0.09, 0.19, 0.11, 0.25, 0.68, 0.30 }, hasStat = true  },
    { id = "dynamite",          label = "Dynamite",          classGroup = "ENGINEERING", defaultName = "MM Dynamite",   defaultIcon = "INV_Misc_Bomb_06",         accent = { 0.22, 0.14, 0.08, 0.85, 0.50, 0.18 }, hasStat = true  },
    { id = "bomb",              label = "Bomb",              classGroup = "ENGINEERING", defaultName = "MM Bomb",       defaultIcon = "INV_Misc_Bomb_09",         accent = { 0.22, 0.12, 0.08, 0.88, 0.42, 0.18 }, hasStat = true  },
    { id = "weapon_oil",        label = "Weapon Oil",        classGroup = "ENCHANTING",  defaultName = "MM Oil",        defaultIcon = "INV_Potion_105",           accent = { 0.16, 0.11, 0.24, 0.62, 0.36, 0.88 }, hasStat = true  },
    { id = "custom",            label = "Custom Filter",     classGroup = "GENERAL",     defaultName = "MM Item",       defaultIcon = "INV_Misc_Bag_08",          accent = { 0.10, 0.17, 0.18, 0.32, 0.60, 0.64 }, hasStat = false },
}

MM.ITEM_CATEGORY_BY_ID = {}
for _, cat in ipairs(MM.ITEM_CATEGORIES) do
    MM.ITEM_CATEGORY_BY_ID[cat.id] = cat
end

MM.SCROLL_STATS = {
    { id = "agility",    label = "Agility" },
    { id = "strength",   label = "Strength" },
    { id = "stamina",    label = "Stamina" },
    { id = "intellect",  label = "Intellect" },
    { id = "spirit",     label = "Spirit" },
    { id = "protection", label = "Protection (Armor)" },
    { id = "any",        label = "Any Stat" },
}

MM.ELIXIR_STATS = {
    { id = "agility",      label = "Agility" },
    { id = "strength",     label = "Strength" },
    { id = "stamina",      label = "Stamina" },
    { id = "intellect",    label = "Intellect" },
    { id = "spirit",       label = "Spirit" },
    { id = "protection",   label = "Armor / Defense" },
    { id = "spell_power",  label = "Spell Power" },
    { id = "attack_power", label = "Attack Power" },
    { id = "any",          label = "Any Stat" },
}

MM.POISON_TYPES = {
    { id = "instant",      label = "Instant Poison" },
    { id = "deadly",       label = "Deadly Poison" },
    { id = "crippling",    label = "Crippling Poison" },
    { id = "mind_numbing", label = "Mind-numbing Poison" },
    { id = "wound",        label = "Wound Poison" },
    { id = "any",          label = "Any Poison" },
}

MM.DYNAMITE_MODES = {
    { id = "reticle", label = "Targeting Reticle" },
    { id = "cursor",  label = "Cast at Cursor (@cursor)" },
}

MM.OIL_TYPES = {
    { id = "wizard", label = "Wizard Oil" },
    { id = "mana",   label = "Mana Oil" },
    { id = "any",    label = "Any Oil" },
}

MM.BUFF_FOOD_TYPES = {
    { id = "stats",        label = "Stats",        short = "Stats" },
    { id = "attack_power", label = "Attack Power", short = "AP" },
    { id = "spell_power",  label = "Spell Power",  short = "SP" },
    { id = "healing",      label = "Healing",      short = "Heal" },
    { id = "mp5",          label = "Mana Regen (MP5)", short = "MP5" },
    { id = "profession",   label = "Profession Skill", short = "Prof" },
}

MM.itemState = {}
MM.pendingItemScan = false

-- Curated Classic item database (average restore / stat values for least-to-max sorting)
local KNOWN_ITEMS = {
    -- Health Potions
    [118]   = { category = "health_potion", value = 80,   reqLevel = 1 },
    [858]   = { category = "health_potion", value = 160,  reqLevel = 3 },
    [4596]  = { category = "health_potion", value = 160,  reqLevel = 5 },
    [929]   = { category = "health_potion", value = 310,  reqLevel = 12 },
    [1710]  = { category = "health_potion", value = 520,  reqLevel = 21 },
    [17349] = { category = "health_potion", value = 600,  reqLevel = 35, bgOnly = true },
    [3928]  = { category = "health_potion", value = 800,  reqLevel = 35 },
    [17348] = { category = "health_potion", value = 1100, reqLevel = 45, bgOnly = true },
    [13446] = { category = "health_potion", value = 1400, reqLevel = 45 },
    [18839] = { category = "health_potion", value = 1400, reqLevel = 45, bgOnly = true },

    -- Mana Potions
    [2455]  = { category = "mana_potion", value = 160,  reqLevel = 5 },
    [3385]  = { category = "mana_potion", value = 320,  reqLevel = 14 },
    [3827]  = { category = "mana_potion", value = 520,  reqLevel = 22 },
    [6149]  = { category = "mana_potion", value = 800,  reqLevel = 31 },
    [17352] = { category = "mana_potion", value = 800,  reqLevel = 35, bgOnly = true },
    [13443] = { category = "mana_potion", value = 1200, reqLevel = 41 },
    [17351] = { category = "mana_potion", value = 1400, reqLevel = 45, bgOnly = true },
    [13444] = { category = "mana_potion", value = 1800, reqLevel = 49 },
    [18841] = { category = "mana_potion", value = 1800, reqLevel = 49, bgOnly = true },

    -- Warlock Healthstones (all ranks + Improved Healthstone 1/2 variants)
    [5512]  = { category = "healthstone", value = 100,  reqLevel = 1 },
    [19004] = { category = "healthstone", value = 110,  reqLevel = 1 },
    [19005] = { category = "healthstone", value = 120,  reqLevel = 1 },
    [5511]  = { category = "healthstone", value = 250,  reqLevel = 12 },
    [19006] = { category = "healthstone", value = 275,  reqLevel = 12 },
    [19007] = { category = "healthstone", value = 300,  reqLevel = 12 },
    [5509]  = { category = "healthstone", value = 500,  reqLevel = 24 },
    [19008] = { category = "healthstone", value = 550,  reqLevel = 24 },
    [19009] = { category = "healthstone", value = 600,  reqLevel = 24 },
    [5510]  = { category = "healthstone", value = 800,  reqLevel = 36 },
    [19010] = { category = "healthstone", value = 880,  reqLevel = 36 },
    [19011] = { category = "healthstone", value = 960,  reqLevel = 36 },
    [9421]  = { category = "healthstone", value = 1200, reqLevel = 48 },
    [19012] = { category = "healthstone", value = 1320, reqLevel = 48 },
    [19013] = { category = "healthstone", value = 1440, reqLevel = 48 },

    -- Warlock Soulstones
    [5232]  = { category = "soulstone", value = 400,  reqLevel = 18 }, -- Minor Soulstone
    [16892] = { category = "soulstone", value = 750,  reqLevel = 30 }, -- Lesser Soulstone
    [16893] = { category = "soulstone", value = 1100, reqLevel = 40 }, -- Soulstone
    [16895] = { category = "soulstone", value = 1600, reqLevel = 50 }, -- Greater Soulstone
    [16896] = { category = "soulstone", value = 2200, reqLevel = 60 }, -- Major Soulstone

    -- Mage Mana Gems
    [5514]  = { category = "mana_gem", value = 400,  reqLevel = 28 }, -- Mana Agate
    [5513]  = { category = "mana_gem", value = 600,  reqLevel = 38 }, -- Mana Jade
    [8007]  = { category = "mana_gem", value = 850,  reqLevel = 48 }, -- Mana Citrine
    [8008]  = { category = "mana_gem", value = 1100, reqLevel = 58 }, -- Mana Ruby

    -- Rogue Poisons (Instant, Deadly, Crippling, Mind-numbing, Wound)
    [6947]  = { category = "poison", stat = "instant",      value = 100, reqLevel = 20 }, -- Instant Poison
    [6949]  = { category = "poison", stat = "instant",      value = 200, reqLevel = 28 }, -- Instant Poison II
    [6950]  = { category = "poison", stat = "instant",      value = 300, reqLevel = 36 }, -- Instant Poison III
    [8926]  = { category = "poison", stat = "instant",      value = 400, reqLevel = 44 }, -- Instant Poison IV
    [8927]  = { category = "poison", stat = "instant",      value = 500, reqLevel = 52 }, -- Instant Poison V
    [8928]  = { category = "poison", stat = "instant",      value = 600, reqLevel = 60 }, -- Instant Poison VI

    [2892]  = { category = "poison", stat = "deadly",       value = 100, reqLevel = 30 }, -- Deadly Poison
    [2893]  = { category = "poison", stat = "deadly",       value = 200, reqLevel = 38 }, -- Deadly Poison II
    [8984]  = { category = "poison", stat = "deadly",       value = 300, reqLevel = 46 }, -- Deadly Poison III
    [8985]  = { category = "poison", stat = "deadly",       value = 400, reqLevel = 54 }, -- Deadly Poison IV
    [20844] = { category = "poison", stat = "deadly",       value = 500, reqLevel = 60 }, -- Deadly Poison V

    [3775]  = { category = "poison", stat = "crippling",    value = 100, reqLevel = 20 }, -- Crippling Poison
    [3776]  = { category = "poison", stat = "crippling",    value = 200, reqLevel = 50 }, -- Crippling Poison II

    [5237]  = { category = "poison", stat = "mind_numbing", value = 100, reqLevel = 24 }, -- Mind-numbing Poison
    [6951]  = { category = "poison", stat = "mind_numbing", value = 200, reqLevel = 38 }, -- Mind-numbing Poison II
    [9186]  = { category = "poison", stat = "mind_numbing", value = 300, reqLevel = 52 }, -- Mind-numbing Poison III

    [10918] = { category = "poison", stat = "wound",        value = 100, reqLevel = 32 }, -- Wound Poison
    [10920] = { category = "poison", stat = "wound",        value = 200, reqLevel = 40 }, -- Wound Poison II
    [10921] = { category = "poison", stat = "wound",        value = 300, reqLevel = 48 }, -- Wound Poison III
    [10922] = { category = "poison", stat = "wound",        value = 400, reqLevel = 56 }, -- Wound Poison IV

    -- Engineering Dynamites
    [4358]  = { category = "dynamite", value = 35,  reqLevel = 1, reqSkill = 1   }, -- Rough Dynamite
    [6714]  = { category = "dynamite", value = 50,  reqLevel = 1, reqSkill = 0   }, -- Ez-Thro Dynamite
    [4365]  = { category = "dynamite", value = 75,  reqLevel = 1, reqSkill = 75  }, -- Coarse Dynamite
    [4378]  = { category = "dynamite", value = 140, reqLevel = 1, reqSkill = 125 }, -- Heavy Dynamite
    [10507] = { category = "dynamite", value = 250, reqLevel = 1, reqSkill = 175 }, -- Solid Dynamite
    [18588] = { category = "dynamite", value = 250, reqLevel = 1, reqSkill = 0   }, -- Ez-Thro Dynamite II
    [18641] = { category = "dynamite", value = 400, reqLevel = 1, reqSkill = 250 }, -- Dense Dynamite

    -- Engineering Bombs
    [4360]  = { category = "bomb", value = 35,  reqLevel = 1, reqSkill = 30  }, -- Rough Copper Bomb
    [4370]  = { category = "bomb", value = 50,  reqLevel = 1, reqSkill = 105 }, -- Large Copper Bomb
    [4374]  = { category = "bomb", value = 75,  reqLevel = 1, reqSkill = 120 }, -- Small Bronze Bomb
    [4380]  = { category = "bomb", value = 100, reqLevel = 1, reqSkill = 140 }, -- Big Bronze Bomb
    [4394]  = { category = "bomb", value = 185, reqLevel = 1, reqSkill = 190 }, -- Big Iron Bomb
    [10514] = { category = "bomb", value = 190, reqLevel = 1, reqSkill = 215 }, -- Mithril Frag Bomb
    [10562] = { category = "bomb", value = 300, reqLevel = 1, reqSkill = 235 }, -- Hi-Explosive Bomb
    [16040] = { category = "bomb", value = 350, reqLevel = 1, reqSkill = 275 }, -- Arcane Bomb
    [16005] = { category = "bomb", value = 260, reqLevel = 1, reqSkill = 285 }, -- Dark Iron Bomb

    -- Enchanting Weapon Oils (Wizard Oil & Mana Oil)
    [20744] = { category = "weapon_oil", stat = "wizard", value = 8,  reqLevel = 5  }, -- Minor Wizard Oil
    [20746] = { category = "weapon_oil", stat = "wizard", value = 16, reqLevel = 30 }, -- Lesser Wizard Oil
    [20750] = { category = "weapon_oil", stat = "wizard", value = 24, reqLevel = 40 }, -- Wizard Oil
    [20749] = { category = "weapon_oil", stat = "wizard", value = 36, reqLevel = 45 }, -- Brilliant Wizard Oil
    [22522] = { category = "weapon_oil", stat = "wizard", value = 42, reqLevel = 58 }, -- Superior Wizard Oil
    [23123] = { category = "weapon_oil", stat = "wizard", value = 60, reqLevel = 45 }, -- Blessed Wizard Oil

    [20745] = { category = "weapon_oil", stat = "mana",   value = 4,  reqLevel = 20 }, -- Minor Mana Oil
    [20747] = { category = "weapon_oil", stat = "mana",   value = 8,  reqLevel = 35 }, -- Lesser Mana Oil
    [20748] = { category = "weapon_oil", stat = "mana",   value = 12, reqLevel = 45 }, -- Brilliant Mana Oil
    [22521] = { category = "weapon_oil", stat = "mana",   value = 14, reqLevel = 58 }, -- Superior Mana Oil

    -- Scrolls (Agility, Strength, Stamina, Intellect, Spirit, Protection)
    [3012]  = { category = "scroll", stat = "agility",    value = 5,   reqLevel = 1 },
    [1477]  = { category = "scroll", stat = "agility",    value = 9,   reqLevel = 15 },
    [4425]  = { category = "scroll", stat = "agility",    value = 13,  reqLevel = 30 },
    [10309] = { category = "scroll", stat = "agility",    value = 17,  reqLevel = 45 },

    [954]   = { category = "scroll", stat = "strength",   value = 5,   reqLevel = 1 },
    [2289]  = { category = "scroll", stat = "strength",   value = 9,   reqLevel = 15 },
    [4426]  = { category = "scroll", stat = "strength",   value = 13,  reqLevel = 30 },
    [10310] = { category = "scroll", stat = "strength",   value = 17,  reqLevel = 45 },

    [1180]  = { category = "scroll", stat = "stamina",    value = 4,   reqLevel = 1 },
    [1711]  = { category = "scroll", stat = "stamina",    value = 8,   reqLevel = 15 },
    [4422]  = { category = "scroll", stat = "stamina",    value = 12,  reqLevel = 30 },
    [10307] = { category = "scroll", stat = "stamina",    value = 16,  reqLevel = 45 },

    [955]   = { category = "scroll", stat = "intellect",  value = 4,   reqLevel = 1 },
    [2290]  = { category = "scroll", stat = "intellect",  value = 8,   reqLevel = 15 },
    [4419]  = { category = "scroll", stat = "intellect",  value = 12,  reqLevel = 30 },
    [10308] = { category = "scroll", stat = "intellect",  value = 16,  reqLevel = 45 },

    [1181]  = { category = "scroll", stat = "spirit",     value = 3,   reqLevel = 1 },
    [1712]  = { category = "scroll", stat = "spirit",     value = 7,   reqLevel = 15 },
    [4424]  = { category = "scroll", stat = "spirit",     value = 11,  reqLevel = 30 },
    [10306] = { category = "scroll", stat = "spirit",     value = 15,  reqLevel = 45 },

    [3013]  = { category = "scroll", stat = "protection", value = 60,  reqLevel = 1 },
    [1478]  = { category = "scroll", stat = "protection", value = 120, reqLevel = 15 },
    [4421]  = { category = "scroll", stat = "protection", value = 180, reqLevel = 30 },
    [10305] = { category = "scroll", stat = "protection", value = 240, reqLevel = 45 },

    -- First Aid Bandages
    [1251]  = { category = "bandage", value = 66,   reqLevel = 1 },
    [2581]  = { category = "bandage", value = 114,  reqLevel = 1 },
    [3530]  = { category = "bandage", value = 161,  reqLevel = 1 },
    [3531]  = { category = "bandage", value = 301,  reqLevel = 1 },
    [6450]  = { category = "bandage", value = 400,  reqLevel = 1 },
    [6451]  = { category = "bandage", value = 640,  reqLevel = 1 },
    [8544]  = { category = "bandage", value = 800,  reqLevel = 1 },
    [8545]  = { category = "bandage", value = 1104, reqLevel = 1 },
    [14529] = { category = "bandage", value = 1360, reqLevel = 1 },
    [14530] = { category = "bandage", value = 2000, reqLevel = 1 },
    [19068] = { category = "bandage", value = 640,  reqLevel = 1, bgOnly = true },
    [19067] = { category = "bandage", value = 1104, reqLevel = 1, bgOnly = true },
    [19066] = { category = "bandage", value = 2000, reqLevel = 1, bgOnly = true },
    [19307] = { category = "bandage", value = 2000, reqLevel = 1, bgOnly = true },
    [20067] = { category = "bandage", value = 640,  reqLevel = 1, bgOnly = true },
    [20065] = { category = "bandage", value = 1104, reqLevel = 1, bgOnly = true },
    [20066] = { category = "bandage", value = 2000, reqLevel = 1, bgOnly = true },

    -- Common Classic Elixirs
    [2457]  = { category = "elixir", stat = "agility",      value = 4,   reqLevel = 2 },
    [3390]  = { category = "elixir", stat = "agility",      value = 8,   reqLevel = 18 },
    [8949]  = { category = "elixir", stat = "agility",      value = 15,  reqLevel = 27 },
    [9187]  = { category = "elixir", stat = "agility",      value = 25,  reqLevel = 38 },
    [13452] = { category = "elixir", stat = "agility",      value = 25,  reqLevel = 46 }, -- Mongoose
    [2454]  = { category = "elixir", stat = "strength",     value = 4,   reqLevel = 1 },
    [3391]  = { category = "elixir", stat = "strength",     value = 8,   reqLevel = 20 },
    [9206]  = { category = "elixir", stat = "strength",     value = 25,  reqLevel = 46 }, -- Giants
    [3825]  = { category = "elixir", stat = "stamina",      value = 120, reqLevel = 25 }, -- Fortitude
    [9179]  = { category = "elixir", stat = "intellect",    value = 25,  reqLevel = 37 },
    [9197]  = { category = "elixir", stat = "spirit",       value = 18,  reqLevel = 44 }, -- Sages
    [5997]  = { category = "elixir", stat = "protection",   value = 50,  reqLevel = 1 },
    [3389]  = { category = "elixir", stat = "protection",   value = 150, reqLevel = 16 },
    [8951]  = { category = "elixir", stat = "protection",   value = 250, reqLevel = 29 },
    [13445] = { category = "elixir", stat = "protection",   value = 450, reqLevel = 43 },
    [6373]  = { category = "elixir", stat = "spell_power",  value = 10,  reqLevel = 18 },
    [17708] = { category = "elixir", stat = "spell_power",  value = 15,  reqLevel = 28 },
    [13454] = { category = "elixir", stat = "spell_power",  value = 35,  reqLevel = 47 },
    [9264]  = { category = "elixir", stat = "spell_power",  value = 40,  reqLevel = 40 },
    [21546] = { category = "elixir", stat = "spell_power",  value = 40,  reqLevel = 40 },

    -- Common Classic Vendor & Conjured Food
    [117]   = { category = "food", value = 61,   reqLevel = 1 },  -- Tough Jerky
    [787]   = { category = "food", value = 61,   reqLevel = 1 },  -- Slitherskin Mackerel
    [2070]  = { category = "food", value = 61,   reqLevel = 1 },  -- Darnassian Bleu
    [4536]  = { category = "food", value = 61,   reqLevel = 1 },  -- Shiny Red Apple
    [4540]  = { category = "food", value = 61,   reqLevel = 1 },  -- Tough Hunk of Bread
    [4604]  = { category = "food", value = 61,   reqLevel = 1 },  -- Forest Mushroom Cap
    [5349]  = { category = "food", value = 61,   reqLevel = 1 },  -- Conjured Muffin
    [414]   = { category = "food", value = 243,  reqLevel = 5 },  -- Dalaran Sharp
    [2287]  = { category = "food", value = 243,  reqLevel = 5 },  -- Haunch of Meat
    [4537]  = { category = "food", value = 243,  reqLevel = 5 },  -- Tel'Abim Banana
    [4541]  = { category = "food", value = 243,  reqLevel = 5 },  -- Freshly Baked Bread
    [4605]  = { category = "food", value = 243,  reqLevel = 5 },  -- Red-speckled Mushroom
    [1113]  = { category = "food", value = 243,  reqLevel = 5 },  -- Conjured Bread
    [422]   = { category = "food", value = 552,  reqLevel = 15 }, -- Dwarven Mild
    [3770]  = { category = "food", value = 552,  reqLevel = 15 }, -- Mutton Chop
    [4538]  = { category = "food", value = 552,  reqLevel = 15 }, -- Snapvine Watermelon
    [4542]  = { category = "food", value = 552,  reqLevel = 15 }, -- Moist Cornbread
    [4606]  = { category = "food", value = 552,  reqLevel = 15 }, -- Spongy Morel
    [1114]  = { category = "food", value = 552,  reqLevel = 15 }, -- Conjured Rye
    [1707]  = { category = "food", value = 874,  reqLevel = 25 }, -- Stormwind Brie
    [3771]  = { category = "food", value = 874,  reqLevel = 25 }, -- Wild Hog Shank
    [4539]  = { category = "food", value = 874,  reqLevel = 25 }, -- Goldenbark Apple
    [4544]  = { category = "food", value = 874,  reqLevel = 25 }, -- Mulgore Spice Bread
    [4607]  = { category = "food", value = 874,  reqLevel = 25 }, -- Delicious Cave Mold
    [1487]  = { category = "food", value = 874,  reqLevel = 25 }, -- Conjured Pumpernickel
    [3927]  = { category = "food", value = 1392, reqLevel = 35 }, -- Fine Aged Cheddar
    [4599]  = { category = "food", value = 1392, reqLevel = 35 }, -- Cured Ham Steak
    [4601]  = { category = "food", value = 1392, reqLevel = 35 }, -- Soft Banana Bread
    [4602]  = { category = "food", value = 1392, reqLevel = 35 }, -- Moon Harvest Pumpkin
    [4608]  = { category = "food", value = 1392, reqLevel = 35 }, -- Raw Black Truffle
    [8075]  = { category = "food", value = 1392, reqLevel = 35 }, -- Conjured Sourdough
    [8932]  = { category = "food", value = 2148, reqLevel = 45 }, -- Alterac Swiss
    [8950]  = { category = "food", value = 2148, reqLevel = 45 }, -- Homemade Cherry Pie
    [8952]  = { category = "food", value = 2148, reqLevel = 45 }, -- Roasted Quail
    [8953]  = { category = "food", value = 2148, reqLevel = 45 }, -- Deep Fried Plantains
    [8948]  = { category = "food", value = 2148, reqLevel = 45 }, -- Dried King Bolete
    [8076]  = { category = "food", value = 2148, reqLevel = 45 }, -- Conjured Sweet Roll
    [22895] = { category = "food", value = 2148, reqLevel = 55 }, -- Conjured Cinnamon Roll

    -- Common Classic Vendor & Conjured Water
    [159]   = { category = "water", value = 151,  reqLevel = 1 },  -- Refreshing Spring Water
    [5350]  = { category = "water", value = 151,  reqLevel = 1 },  -- Conjured Water
    [1179]  = { category = "water", value = 436,  reqLevel = 5 },  -- Ice Cold Milk
    [2288]  = { category = "water", value = 436,  reqLevel = 5 },  -- Conjured Fresh Water
    [1205]  = { category = "water", value = 835,  reqLevel = 15 }, -- Melon Juice
    [2136]  = { category = "water", value = 835,  reqLevel = 15 }, -- Conjured Purified Water
    [1708]  = { category = "water", value = 1344, reqLevel = 25 }, -- Sweet Nectar
    [3772]  = { category = "water", value = 1344, reqLevel = 25 }, -- Conjured Spring Water
    [1645]  = { category = "water", value = 1992, reqLevel = 35 }, -- Moonberry Juice
    [8077]  = { category = "water", value = 1992, reqLevel = 35 }, -- Conjured Mineral Water
    [8766]  = { category = "water", value = 2934, reqLevel = 45 }, -- Morning Glory Dew
    [8078]  = { category = "water", value = 2934, reqLevel = 45 }, -- Conjured Sparkling Water
    [8079]  = { category = "water", value = 4200, reqLevel = 55 }, -- Conjured Crystal Water
}

local dynamicItemCache = {}
local scanTooltip = nil

local function GetBagNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function GetBagItemIdAndCount(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
            return info.itemID, info.stackCount or 1, info.iconFileID
        end
        return nil, 0, nil
    elseif GetContainerItemInfo then
        local texture, count, _, _, _, _, _, _, _, itemID = GetContainerItemInfo(bag, slot)
        return itemID, count or 1, texture
    end
    return nil, 0, nil
end

local function GetItemDetails(itemID)
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(itemID)
    elseif GetItemInfo then
        return GetItemInfo(itemID)
    end
    return nil
end

local function GetBagTooltipLines(bag, slot)
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local data = C_TooltipInfo.GetBagItem(bag, slot)
        if data and data.lines then
            for i = 1, #data.lines do
                local text = data.lines[i] and data.lines[i].leftText
                if type(text) == "string" and text ~= "" then
                    lines[#lines + 1] = text
                end
            end
        end
        if #lines > 1 then
            return lines
        end
    end

    if not scanTooltip then
        scanTooltip = CreateFrame("GameTooltip", "MacromindItemScanTooltip", nil, "GameTooltipTemplate")
        scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanTooltip:ClearLines()
    scanTooltip:SetBagItem(bag, slot)
    local fallbackLines = {}
    for i = 1, scanTooltip:NumLines() do
        local left = _G["MacromindItemScanTooltipTextLeft" .. i]
        local text = left and left:GetText()
        if type(text) == "string" and text ~= "" then
            fallbackLines[#fallbackLines + 1] = text
        end
    end
    return (#fallbackLines >= #lines) and fallbackLines or lines
end

local function ParseStatFromText(lower)
    local val = lower:match("agility by (%d+)") or lower:match("%+(%d+) agility")
    if val then return "agility", tonumber(val) end

    val = lower:match("strength by (%d+)") or lower:match("%+(%d+) strength")
    if val then return "strength", tonumber(val) end

    val = lower:match("stamina by (%d+)") or lower:match("%+(%d+) stamina")
    if val then return "stamina", tonumber(val) end

    val = lower:match("intellect by (%d+)") or lower:match("%+(%d+) intellect")
    if val then return "intellect", tonumber(val) end

    val = lower:match("spirit by (%d+)") or lower:match("%+(%d+) spirit")
    if val then return "spirit", tonumber(val) end

    val = lower:match("armor by (%d+)") or lower:match("%+(%d+) armor")
    if val then return "protection", tonumber(val) end

    val = lower:match("spell damage.-by up to (%d+)") or lower:match("spell power by (%d+)") or lower:match("magical spells and effects by up to (%d+)")
    if val then return "spell_power", tonumber(val) end

    val = lower:match("attack power by (%d+)")
    if val then return "attack_power", tonumber(val) end

    return nil, nil
end

local function StripFormatting(text)
    if type(text) ~= "string" then
        return ""
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    return MM:Trim(text)
end

local function ParseNumber(str)
    if type(str) ~= "string" then
        return nil
    end
    return tonumber((str:gsub(",", "")))
end

local function ParseDynamicItem(itemID, bag, slot, name, classID, subClassID)
    if dynamicItemCache[itemID] ~= nil then
        return dynamicItemCache[itemID] or nil
    end

    local lines = GetBagTooltipLines(bag, slot)
    if #lines == 0 or not name then
        -- Item/tooltip data may not be cached yet; retry on next scan
        return nil
    end

    local lowerName = name:lower()

    -- Never classify recipes, plans, patterns, schematics, formulas, or non-consumable profession items
    local recipeClassID = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9
    if classID == recipeClassID
        or lowerName:find("^recipe:")
        or lowerName:find("^cooking:")
        or lowerName:find("^alchemy:")
        or lowerName:find("^plans:")
        or lowerName:find("^pattern:")
        or lowerName:find("^schematic:")
        or lowerName:find("^formula:")
        or lowerName:find("^design:")
        or lowerName:find("^technique:") then
        dynamicItemCache[itemID] = {}
        return dynamicItemCache[itemID]
    end

    local bgOnly = false
    local useLines = {}
    local allCleanedLines = {}
    local tooltipNumber = nil
    local isComprehendScroll = lowerName:find("^scroll:") ~= nil
    local comprehendReqSkill = nil
    local engineeringReqSkill = nil

    for i = 1, #lines do
        local cleaned = StripFormatting(lines[i])
        local lower = cleaned:lower()
        allCleanedLines[#allCleanedLines + 1] = lower
        if lower:find("retrieving item information") then
            -- Tooltip still loading from server; do not cache incomplete data
            return nil
        end
        if lower:find("teaches you") then
            dynamicItemCache[itemID] = {}
            return dynamicItemCache[itemID]
        end
        if lower:find("battleground") then
            bgOnly = true
        end
        if lower:find("comprehension") or lower:find("comprehend") or lower:find("untranslated") or lower:find("undeciphered") then
            isComprehendScroll = true
            local req = lower:match("comprehension%s*%((%d+)%)") or lower:match("comprehension%s*(%d+)")
            if req then
                comprehendReqSkill = tonumber(req)
            end
        end
        if lower:find("requires engineering") then
            local req = lower:match("requires engineering%s*%((%d+)%)") or lower:match("requires engineering%s*(%d+)")
            if req then
                engineeringReqSkill = tonumber(req)
            end
        end
        if lower:find("use:") or lower:find("restores [%d%.,]+%%? .*health") or lower:find("restores [%d%.,]+%%? .*mana") then
            local noCommas = lower:gsub("(%d),(%d)", "%1%2")
            useLines[#useLines + 1] = noCommas
            local a, b = noCommas:match("([%d%.]+) to ([%d%.]+)")
            if a and b then
                tooltipNumber = (tonumber(a) + tonumber(b)) / 2
            else
                local single = noCommas:match("([%d%.]+)")
                if single then
                    tooltipNumber = tonumber(single)
                end
            end
        end
    end

    local useLine = (#useLines > 0) and table.concat(useLines, " ") or nil
    local fullTooltipText = table.concat(allCleanedLines, " ")
    local result = { bgOnly = bgOnly, tooltipValue = tooltipNumber }

    -- Mage Comprehend Scroll (WoW: Forever untranslated world-drop scrolls)
    if isComprehendScroll and not lowerName:find("^scroll of ") then
        result.category = "comprehend_scroll"
        result.value = comprehendReqSkill or 1
        result.reqSkill = comprehendReqSkill or 1
        dynamicItemCache[itemID] = result
        return result
    end

    local consumableClassID = (Enum and Enum.ItemClass and Enum.ItemClass.Consumable) or 0
    if useLine and classID == consumableClassID then
        local isFoodOrDrink = (subClassID == 5)
            or useLine:find("must remain seated")
            or useLine:find("while eating")
            or useLine:find("while drinking")

        -- Bandages (First Aid)
        if lowerName:find("bandage") or useLine:find("heals ([%d%.]+) damage over") then
            local heal = useLine:match("heals ([%d%.]+) damage")
            if heal then
                result.category = "bandage"
                result.value = ParseNumber(heal)
            end
        -- Engineering Dynamites
        elseif lowerName:find("dynamite") then
            result.category = "dynamite"
            result.value = tooltipNumber or 100
            result.reqSkill = engineeringReqSkill or 0
        -- Engineering Bombs
        elseif lowerName:find("bomb") then
            result.category = "bomb"
            result.value = tooltipNumber or 100
            result.reqSkill = engineeringReqSkill or 0
        -- Enchanting Weapon Oils (Wizard Oil / Mana Oil)
        elseif lowerName:find("wizard oil") or lowerName:find("mana oil") then
            result.category = "weapon_oil"
            result.stat = lowerName:find("wizard oil") and "wizard" or "mana"
            if tooltipNumber and tooltipNumber > 0 then
                result.value = tooltipNumber
            elseif lowerName:find("blessed") then
                result.value = 60
            elseif lowerName:find("superior") then
                result.value = 50
            elseif lowerName:find("brilliant") then
                result.value = 40
            elseif lowerName:find("lesser") then
                result.value = 20
            elseif lowerName:find("minor") then
                result.value = 10
            else
                result.value = 30
            end
        -- Rogue Poisons (Instant, Deadly, Crippling, Mind-numbing, Wound, or custom Forever poisons)
        elseif lowerName:find("poison") and (useLine:find("coat") or useLine:find("weapon")) then
            result.category = "poison"
            if lowerName:find("instant") then
                result.stat = "instant"
            elseif lowerName:find("deadly") then
                result.stat = "deadly"
            elseif lowerName:find("crippling") then
                result.stat = "crippling"
            elseif lowerName:find("mind%-numbing") or lowerName:find("mind numbing") then
                result.stat = "mind_numbing"
            elseif lowerName:find("wound") then
                result.stat = "wound"
            else
                result.stat = "any"
            end
            local romanRanks = {
                x = 1000, ix = 900, viii = 800, vii = 700, vi = 600,
                v = 500, iv = 400, iii = 300, ii = 200, i = 100,
            }
            local suffix = lowerName:match("%s+([ivx]+)$")
            result.value = (suffix and romanRanks[suffix]) or tooltipNumber or 100
        -- Healthstones
        elseif lowerName:find("healthstone") then
            local hMin, hMax = useLine:match("restores ([%d%.]+) to ([%d%.]+) health")
            local hSingle = not hMin and useLine:match("restores ([%d%.]+) health")
            if hMin and hMax then
                result.category = "healthstone"
                result.value = (tonumber(hMin) + tonumber(hMax)) / 2
            elseif hSingle then
                result.category = "healthstone"
                result.value = tonumber(hSingle)
            end
        -- Soulstones
        elseif lowerName:find("soulstone") then
            result.category = "soulstone"
            result.value = tooltipNumber or 1
        -- Mana Gems
        elseif lowerName:find("mana agate") or lowerName:find("mana jade") or lowerName:find("mana citrine") or lowerName:find("mana ruby") or lowerName:find("mana emerald") then
            local mMin, mMax = useLine:match("restores ([%d%.]+) to ([%d%.]+) mana")
            local mSingle = not mMin and useLine:match("restores ([%d%.]+) mana")
            if mMin and mMax then
                result.category = "mana_gem"
                result.value = (tonumber(mMin) + tonumber(mMax)) / 2
            elseif mSingle then
                result.category = "mana_gem"
                result.value = tonumber(mSingle)
            end
        -- Scrolls
        elseif lowerName:find("^scroll of ") or (classID == 0 and subClassID == 4) then
            local stat, val = ParseStatFromText(useLine)
            if stat and val then
                result.category = "scroll"
                result.stat = stat
                result.value = val
            end
        -- Food & Water (consumables restoring health/mana over time or while seated)
        elseif isFoodOrDrink or (useLine:find("over [%d%.]+ sec") and classID == 0 and subClassID ~= 1) then
            local fVal = useLine:match("restores ([%d%.]+) health")
                or useLine:match("restores ([%d%.]+)%% of your health")
                or useLine:match("restores ([%d%.]+)%% health")
            local wVal = useLine:match("restores ([%d%.]+) mana")
                or useLine:match("restores ([%d%.]+)%% of your mana")
                or useLine:match("restores ([%d%.]+)%% mana")

            if fVal and wVal then
                result.category = "food"
                result.value = tonumber(fVal)
                result.alsoWater = true
                result.waterValue = tonumber(wVal)
            elseif fVal then
                result.category = "food"
                result.value = tonumber(fVal)
            elseif wVal then
                result.category = "water"
                result.value = tonumber(wVal)
            elseif useLine:find("eating") then
                result.category = "food"
                result.value = tooltipNumber or 1
            elseif useLine:find("drinking") then
                result.category = "water"
                result.value = tooltipNumber or 1
            end
            if result.category == "food" or result.category == "water" then
                result.hasBuff = MM.TooltipGrantsBuff(fullTooltipText)
                if result.hasBuff then
                    result.buffTypes = MM.ParseBuffFoodType(fullTooltipText)
                end
            end
        -- Elixirs & Flasks
        elseif lowerName:find("elixir") or lowerName:find("flask") or (classID == 0 and (subClassID == 2 or subClassID == 3)) then
            local stat, val = ParseStatFromText(useLine)
            if stat and val then
                result.category = "elixir"
                result.stat = stat
                result.value = val
            end
        -- Instant Health / Mana Potions (Consumable -> Potion)
        elseif classID == 0 and subClassID == 1 and not useLine:find("over [%d%.]+") then
            local hMin, hMax = useLine:match("restores ([%d%.]+) to ([%d%.]+) health")
            local hSingle = not hMin and useLine:match("restores ([%d%.]+) health")
            local mMin, mMax = useLine:match("restores ([%d%.]+) to ([%d%.]+) mana")
            local mSingle = not mMin and useLine:match("restores ([%d%.]+) mana")
            local hasHealth = (hMin or hSingle) ~= nil
            local hasMana = (mMin or mSingle) ~= nil
            if hasHealth and not hasMana then
                result.category = "health_potion"
                result.value = hMin and ((tonumber(hMin) + tonumber(hMax)) / 2) or tonumber(hSingle)
            elseif hasMana and not hasHealth then
                result.category = "mana_potion"
                result.value = mMin and ((tonumber(mMin) + tonumber(mMax)) / 2) or tonumber(mSingle)
            end
        end
    end

    -- Don't negatively cache a consumable if its Use: tooltip hasn't finished loading yet
    if result.category ~= nil or classID ~= 0 or useLine ~= nil then
        dynamicItemCache[itemID] = result
    end
    return result
end

function MM.TooltipGrantsBuff(text)
    if type(text) ~= "string" or text == "" then
        return false
    end
    local lower = text:lower()
    if lower:find("well fed", 1, true)
        or lower:find("spend at least", 1, true)
        or lower:find("increases your", 1, true)
        or lower:find("increasing your", 1, true)
        or lower:find("also restores", 1, true)
        or lower:find("for %d+ min")
        or lower:find("for %d+ hr")
        or lower:find("for 1 hour", 1, true)
        or lower:find("bonus to", 1, true)
        or lower:find("spell power", 1, true)
        or lower:find("attack power", 1, true)
        or lower:find("critical strike", 1, true)
        or lower:find("every 5 sec", 1, true)
        or lower:find("profession", 1, true) then
        return true
    end
    return false
end

function MM.ParseBuffFoodType(text)
    local types = {}
    if type(text) ~= "string" or text == "" then
        return types
    end
    local lower = text:lower()

    if lower:find("fishing", 1, true)
        or lower:find("herbalism", 1, true)
        or lower:find("mining", 1, true)
        or lower:find("skinning", 1, true)
        or lower:find("cooking", 1, true)
        or lower:find("alchemy", 1, true)
        or lower:find("enchanting", 1, true)
        or lower:find("engineering", 1, true)
        or lower:find("blacksmithing", 1, true)
        or lower:find("leatherworking", 1, true)
        or lower:find("tailoring", 1, true)
        or lower:find("first aid", 1, true)
        or lower:find("profession", 1, true)
        or lower:find("gathering", 1, true)
        or lower:find("crafting", 1, true) then
        types.profession = true
    end

    if lower:find("attack power", 1, true)
        or lower:find("melee attack", 1, true)
        or lower:find("ranged attack", 1, true) then
        types.attack_power = true
    end

    if lower:find("spell power", 1, true)
        or lower:find("spell damage", 1, true)
        or lower:find("damage and healing", 1, true)
        or lower:find("magical spells", 1, true) then
        types.spell_power = true
    end

    if lower:find("healing done", 1, true)
        or lower:find("increases healing", 1, true)
        or lower:find("bonus healing", 1, true)
        or lower:find("healing power", 1, true)
        or lower:find("healing spells", 1, true)
        or lower:find("damage and healing", 1, true) then
        types.healing = true
    end

    if lower:find("mana every 5", 1, true)
        or lower:find("mana per 5", 1, true)
        or lower:find("mp5", 1, true)
        or lower:find("mana regeneration", 1, true) then
        types.mp5 = true
    end

    if lower:find("stamina", 1, true)
        or lower:find("spirit", 1, true)
        or lower:find("agility", 1, true)
        or lower:find("strength", 1, true)
        or lower:find("intellect", 1, true)
        or lower:find("all stats", 1, true)
        or lower:find("attributes", 1, true) then
        types.stats = true
    end

    return types
end

function MM:GetDefaultItemRules()
    return {
        { id = "health_potion", builtin = true, enabled = true,  label = "Health Potion", macroName = "MM Health",  category = "health_potion", stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "mana_potion",   builtin = true, enabled = true,  label = "Mana Potion",   macroName = "MM Mana",    category = "mana_potion",   stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "healthstone",   builtin = true, enabled = false, label = "Healthstone",   macroName = "MM HStone",  category = "healthstone",   stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "soulstone",     builtin = true, enabled = false, label = "Soulstone",     macroName = "MM SStone",  category = "soulstone",     stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "mana_gem",      builtin = true, enabled = false, label = "Mana Gem",      macroName = "MM ManaGem", category = "mana_gem",      stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll",            builtin = true, enabled = false, label = "Scroll",            macroName = "MM Scroll",     category = "scroll",            stat = "any",        customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll_agility",    builtin = true, enabled = false, label = "Scroll",            macroName = "MM ScrAgi",     category = "scroll",            stat = "agility",    customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll_strength",   builtin = true, enabled = false, label = "Scroll",            macroName = "MM ScrStr",     category = "scroll",            stat = "strength",   customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll_stamina",    builtin = true, enabled = false, label = "Scroll",            macroName = "MM ScrStam",    category = "scroll",            stat = "stamina",    customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll_intellect",  builtin = true, enabled = false, label = "Scroll",            macroName = "MM ScrInt",     category = "scroll",            stat = "intellect",  customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll_spirit",     builtin = true, enabled = false, label = "Scroll",            macroName = "MM ScrSpi",     category = "scroll",            stat = "spirit",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "scroll_protection", builtin = true, enabled = false, label = "Scroll",            macroName = "MM ScrArmor",   category = "scroll",            stat = "protection", customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "comprehend_scroll", builtin = true, enabled = false, label = "Comprehend Scroll", macroName = "MM Comprehend", category = "comprehend_scroll", stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "bandage",           builtin = true, enabled = false, label = "Bandage",           macroName = "MM Bandage",    category = "bandage",           stat = "any",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "food",            builtin = true, enabled = false, label = "Food",            macroName = "MM Food",       category = "food",       stat = "any",          customFilter = "", highestFirst = false, excludeBuffItems = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "water",           builtin = true, enabled = false, label = "Water",           macroName = "MM Water",      category = "water",      stat = "any",          customFilter = "", highestFirst = false, excludeBuffItems = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food",       builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM BuffFood",   category = "buff_food",  stat = "any",          buffFoodTypes = {},                     customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food_stats", builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM FoodStats",  category = "buff_food",  stat = "stats",        buffFoodTypes = { stats = true },       customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food_ap",    builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM FoodAP",     category = "buff_food",  stat = "attack_power", buffFoodTypes = { attack_power = true }, customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food_sp",    builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM FoodSP",     category = "buff_food",  stat = "spell_power",  buffFoodTypes = { spell_power = true }, customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food_heal",  builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM FoodHeal",   category = "buff_food",  stat = "healing",      buffFoodTypes = { healing = true },     customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food_mp5",   builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM FoodMP5",    category = "buff_food",  stat = "mp5",          buffFoodTypes = { mp5 = true },         customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "buff_food_prof",  builtin = true, enabled = false, label = "Well Fed Food",   macroName = "MM FoodProf",   category = "buff_food",  stat = "profession",   buffFoodTypes = { profession = true },  customFilter = "", highestFirst = true, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir",              builtin = true, enabled = false, label = "Elixir",          macroName = "MM Elixir",    category = "elixir",     stat = "any",          customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_agility",      builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixAgi",   category = "elixir",     stat = "agility",      customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_strength",     builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixStr",   category = "elixir",     stat = "strength",     customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_stamina",      builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixStam",  category = "elixir",     stat = "stamina",      customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_intellect",    builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixInt",   category = "elixir",     stat = "intellect",    customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_spirit",       builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixSpi",   category = "elixir",     stat = "spirit",       customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_protection",   builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixArmor", category = "elixir",     stat = "protection",   customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_spell_power",  builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixSP",    category = "elixir",     stat = "spell_power",  customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "elixir_attack_power", builtin = true, enabled = false, label = "Elixir",          macroName = "MM ElixAP",    category = "elixir",     stat = "attack_power", customFilter = "", highestFirst = false, icon = "INV_MISC_QUESTIONMARK" },
        { id = "poison",          builtin = true, enabled = false, label = "Poison",          macroName = "MM Poison",    category = "poison",   stat = "instant", customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
        { id = "dynamite",        builtin = true, enabled = false, label = "Dynamite",        macroName = "MM Dynamite",   category = "dynamite", stat = "reticle", customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
        { id = "dynamite_cursor", builtin = true, enabled = false, label = "Dynamite",        macroName = "MM DynCursor",  category = "dynamite", stat = "cursor",  customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
        { id = "bomb",            builtin = true, enabled = false, label = "Bomb",            macroName = "MM Bomb",       category = "bomb",       stat = "reticle", customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
        { id = "bomb_cursor",     builtin = true, enabled = false, label = "Bomb",            macroName = "MM BombCursor", category = "bomb",       stat = "cursor",  customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
        { id = "wizard_oil",      builtin = true, enabled = false, label = "Wizard Oil",      macroName = "MM WizOil",     category = "weapon_oil", stat = "wizard",  customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
        { id = "mana_oil",        builtin = true, enabled = false, label = "Mana Oil",        macroName = "MM ManaOil",    category = "weapon_oil", stat = "mana",    customFilter = "", highestFirst = true,  icon = "INV_MISC_QUESTIONMARK" },
    }
end

function MM:GetStatLabel(category, statId)
    local list
    if category == "elixir" then
        list = self.ELIXIR_STATS
    elseif category == "poison" then
        list = self.POISON_TYPES
    elseif category == "dynamite" or category == "bomb" then
        list = self.DYNAMITE_MODES
    elseif category == "weapon_oil" then
        list = self.OIL_TYPES
    elseif category == "buff_food" then
        list = self.BUFF_FOOD_TYPES
    else
        list = self.SCROLL_STATS
    end
    for _, s in ipairs(list) do
        if s.id == statId then
            return s.label
        end
    end
    if category == "poison" then
        return "Any Poison"
    elseif category == "dynamite" or category == "bomb" then
        return "Targeting Reticle"
    elseif category == "weapon_oil" then
        return "Any Oil"
    elseif category == "buff_food" then
        return "Any Buff"
    end
    return "Any Stat"
end

function MM:GetBuffFoodSummary(rule)
    local selected = rule and rule.buffFoodTypes
    if type(selected) == "table" then
        local labels = {}
        for _, t in ipairs(self.BUFF_FOOD_TYPES) do
            if selected[t.id] then
                labels[#labels + 1] = t.short or t.label
            end
        end
        if #labels > 0 then
            return table.concat(labels, ", ")
        end
    end
    if rule and type(rule.stat) == "string" and rule.stat ~= "" and rule.stat ~= "any" then
        return self:GetStatLabel("buff_food", rule.stat)
    end
    return "Any Buff"
end

function MM:GetRuleSummaryLabel(rule)
    if not rule then
        return ""
    end
    local cat = self.ITEM_CATEGORY_BY_ID[rule.category]
    local base = rule.label or (cat and cat.label) or "Item"
    if rule.category == "buff_food" then
        return base .. " (" .. self:GetBuffFoodSummary(rule) .. ")"
    elseif rule.category == "scroll" or rule.category == "elixir" or rule.category == "poison" or rule.category == "dynamite" or rule.category == "bomb" then
        return base .. " (" .. self:GetStatLabel(rule.category, rule.stat or "any") .. ")"
    elseif rule.category == "weapon_oil" then
        local oilLabel = self:GetStatLabel(rule.category, rule.stat or "any")
        if base:lower() == oilLabel:lower() then
            return base
        end
        return base .. " (" .. oilLabel .. ")"
    elseif (rule.category == "food" or rule.category == "water") and rule.excludeBuffItems then
        return base .. " (No Buffs)"
    elseif rule.category == "custom" and rule.customFilter and self:Trim(rule.customFilter) ~= "" then
        return base .. " [" .. self:Trim(rule.customFilter) .. "]"
    end
    return base
end

function MM:GetItemRuleClassGroup(rule)
    local cat = rule and self.ITEM_CATEGORY_BY_ID[rule.category]
    return (cat and cat.classGroup) or "GENERAL"
end

function MM:GetItemRuleIcon(rule)
    if rule and type(rule.icon) == "string" and self:Trim(rule.icon) ~= "" then
        return rule.icon
    end
    return "INV_MISC_QUESTIONMARK"
end

function MM:AddCustomItemRule()
    if InCombatLockdown() then
        self:Print("Cannot add item rules while in combat.")
        return nil
    end
    if not self.db or not self.db.items then
        return nil
    end

    local customCount = 0
    for _, r in ipairs(self.db.items) do
        if not r.builtin then
            customCount = customCount + 1
        end
    end

    local nextNum = customCount + 1
    local rule = {
        id = "custom_" .. tostring(time()) .. "_" .. tostring(nextNum),
        builtin = false,
        enabled = true,
        label = "Custom Item " .. nextNum,
        macroName = self:SanitizeMacroName("MM Item " .. nextNum, nextNum),
        category = "custom",
        stat = "agility",
        customFilter = "",
        highestFirst = false,
        icon = "INV_MISC_QUESTIONMARK",
    }

    self.db.items[#self.db.items + 1] = rule
    self:SyncItemMacros()
    self:RefreshUI()
    return rule
end

function MM:RemoveCustomItemRule(ruleId)
    if InCombatLockdown() then
        self:Print("Cannot remove item rules while in combat.")
        return false
    end
    if not self.db or not self.db.items then
        return false
    end

    for i, rule in ipairs(self.db.items) do
        if rule.id == ruleId and not rule.builtin then
            self:DeleteSlotMacro({ macroName = rule.macroName })
            table.remove(self.db.items, i)
            self.itemState[ruleId] = nil
            self:SyncItemMacros()
            self:RefreshUI()
            self:Print("Removed custom item rule '" .. rule.macroName .. "'.")
            return true
        end
    end
    return false
end

local function MatchesCustomFilter(filterStr, itemID, itemName)
    local trimmed = MM:Trim(filterStr or "")
    if trimmed == "" then
        return false
    end

    local lowerName = (itemName or ""):lower()
    for part in trimmed:gmatch("[^,]+") do
        local token = MM:Trim(part)
        if token ~= "" then
            local asNum = tonumber(token)
            if asNum and asNum == itemID then
                return true
            elseif lowerName:find(token:lower(), 1, true) then
                return true
            end
        end
    end
    return false
end

local function GetPlayerComprehensionSkill()
    if type(_G.GetNumSkillLines) ~= "function" or type(_G.GetSkillLineInfo) ~= "function" then
        return nil
    end
    for i = 1, _G.GetNumSkillLines() do
        local skillName, isHeader, _, skillRank = _G.GetSkillLineInfo(i)
        if not isHeader and type(skillName) == "string" and skillName:lower() == "comprehension" then
            return tonumber(skillRank)
        end
    end
    return nil
end

local function GetPlayerProfessionSkill(targetProfLower)
    if type(_G.GetProfessions) == "function" and type(_G.GetProfessionInfo) == "function" then
        local profs = { _G.GetProfessions() }
        for _, profIdx in ipairs(profs) do
            if profIdx then
                local name, _, rank = _G.GetProfessionInfo(profIdx)
                if type(name) == "string" and name:lower() == targetProfLower then
                    return tonumber(rank) or 0
                end
            end
        end
    end
    if type(_G.GetNumSkillLines) == "function" and type(_G.GetSkillLineInfo) == "function" then
        for i = 1, _G.GetNumSkillLines() do
            local skillName, isHeader, _, skillRank = _G.GetSkillLineInfo(i)
            if not isHeader and type(skillName) == "string" and skillName:lower() == targetProfLower then
                return tonumber(skillRank) or 0
            end
        end
    end
    return nil
end

local function GetPlayerEngineeringSkill()
    return GetPlayerProfessionSkill("engineering")
end

function MM:PlayerHasEngineering()
    local rank = GetPlayerEngineeringSkill()
    return rank ~= nil and rank > 0
end

function MM:PlayerHasEnchanting()
    local rank = GetPlayerProfessionSkill("enchanting")
    return rank ~= nil and rank > 0
end

local function BuildItemMacroBody(entries, category, stat)
    if not entries or #entries == 0 then
        return ""
    end

    if category == "comprehend_scroll" then
        local first = entries[1]
        if first.bag ~= nil and first.slot ~= nil then
            return "#showtooltip Comprehend Scroll\n/cast Comprehend Scroll\n/use " .. tostring(first.bag) .. " " .. tostring(first.slot)
        end
        return "#showtooltip Comprehend Scroll\n/cast Comprehend Scroll\n/use item:" .. tostring(first.itemID)
    end

    local usePrefix = ((category == "dynamite" or category == "bomb") and stat == "cursor") and "\n/use [@cursor] item:" or "\n/use item:"
    local body = "#showtooltip item:" .. tostring(entries[1].itemID)
    for i = 1, #entries do
        local line = usePrefix .. tostring(entries[i].itemID)
        if #body + #line <= MM.MAX_MACRO_BODY then
            body = body .. line
        else
            break
        end
    end
    return body
end

function MM:ScanInventoryItems()
    local playerLevel = UnitLevel("player") or 1
    local comprehensionSkill = GetPlayerComprehensionSkill()
    local engineeringSkill = GetPlayerEngineeringSkill()
    local _, instanceType = IsInInstance()
    local inBG = (instanceType == "pvp")

    -- Pass 1: Aggregate every usable item in bags once
    local bagItems = {}
    local maxBag = _G.NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local numSlots = GetBagNumSlots(bag)
        for slot = 1, numSlots do
            local itemID, count, bagIcon = GetBagItemIdAndCount(bag, slot)
            if itemID and count > 0 then
                local existing = bagItems[itemID]
                if existing then
                    existing.count = existing.count + count
                else
                    local name, _, _, iLevel, reqLevel, _, _, _, _, texture, _, classID, subClassID = GetItemDetails(itemID)
                    local known = KNOWN_ITEMS[itemID]
                    local dynamic = nil

                    if not known then
                        dynamic = ParseDynamicItem(itemID, bag, slot, name, classID, subClassID)
                    end

                    local minLevel = reqLevel or (known and known.reqLevel) or 1
                    local bgOnly = (known and known.bgOnly) or (dynamic and dynamic.bgOnly) or false
                    local catId = (known and known.category) or (dynamic and dynamic.category) or nil
                    local reqSkill = (known and known.reqSkill) or (dynamic and dynamic.reqSkill) or nil
                    local skillOk = true
                    if catId == "comprehend_scroll" and comprehensionSkill and reqSkill then
                        skillOk = (reqSkill <= comprehensionSkill)
                    elseif (catId == "dynamite" or catId == "bomb") and reqSkill and reqSkill > 0 and engineeringSkill ~= nil then
                        skillOk = (reqSkill <= engineeringSkill)
                    end

                    if minLevel <= playerLevel and (not bgOnly or inBG) and skillOk then
                        bagItems[itemID] = {
                            itemID = itemID,
                            bag = bag,
                            slot = slot,
                            count = count,
                            name = name or ("Item " .. tostring(itemID)),
                            icon = texture or bagIcon or "INV_MISC_QUESTIONMARK",
                            iLevel = iLevel or 0,
                            category = catId,
                            alsoWater = (dynamic and dynamic.alsoWater) or false,
                            waterValue = (dynamic and dynamic.waterValue) or nil,
                            hasBuff = (known and known.hasBuff) or (dynamic and dynamic.hasBuff) or false,
                            buffTypes = (known and known.buffTypes) or (dynamic and dynamic.buffTypes) or nil,
                            stat = (known and known.stat) or (dynamic and dynamic.stat) or nil,
                            value = (known and known.value) or (dynamic and dynamic.value) or (dynamic and dynamic.tooltipValue) or iLevel or 0,
                        }
                    end
                end
            end
        end
    end

    -- Pass 2: Evaluate each configured rule
    for _, rule in ipairs(self.db.items or {}) do
        local list = {}
        local totalCount = 0

        for _, item in pairs(bagItems) do
            local matched = false
            if rule.category == "custom" then
                matched = MatchesCustomFilter(rule.customFilter, item.itemID, item.name)
            elseif rule.category == "buff_food" then
                if ((item.category == "food") or (item.category == "water") or item.alsoWater) and (item.hasBuff == true) then
                    local selected = rule.buffFoodTypes
                    local hasAnySelected = false
                    if type(selected) == "table" then
                        for _, isOn in pairs(selected) do
                            if isOn then
                                hasAnySelected = true
                                break
                            end
                        end
                    end
                    if hasAnySelected then
                        if type(item.buffTypes) == "table" then
                            for buffId, isOn in pairs(selected) do
                                if isOn and item.buffTypes[buffId] then
                                    matched = true
                                    break
                                end
                            end
                        end
                    else
                        local wantBuff = rule.stat or "any"
                        matched = (wantBuff == "any") or (item.buffTypes and item.buffTypes[wantBuff] == true)
                    end
                end
            elseif item.category == rule.category or (rule.category == "water" and item.alsoWater) then
                if rule.category == "scroll" or rule.category == "elixir" or rule.category == "poison" or rule.category == "weapon_oil" then
                    local wantStat = rule.stat or "any"
                    matched = (wantStat == "any") or (item.stat == wantStat)
                elseif (rule.category == "food" or rule.category == "water") and rule.excludeBuffItems and item.hasBuff then
                    matched = false
                else
                    matched = true
                end
            end

            if matched then
                list[#list + 1] = item
                totalCount = totalCount + item.count
            end
        end

        table.sort(list, function(a, b)
            if a.value ~= b.value then
                if rule.highestFirst then
                    return a.value > b.value
                end
                return a.value < b.value
            end
            return a.itemID < b.itemID
        end)

        self.itemState[rule.id] = {
            rule = rule,
            list = list,
            totalCount = totalCount,
            body = BuildItemMacroBody(list, rule.category, rule.stat),
            macroName = rule.macroName,
        }
    end
end

function MM:SyncItemRuleMacro(rule, forceSync, previousName)
    if not rule or InCombatLockdown() then
        return false
    end
    local state = self.itemState[rule.id]
    if not state then
        return false
    end

    local macroName = rule.macroName
    local body = state.body or ""
    local icon = self:GetItemRuleIcon(rule)
    local existingIdx = (previousName and previousName ~= "" and self:FindCharacterMacroIndex(previousName))
        or self:FindCharacterMacroIndex(macroName)

    if existingIdx then
        local _, _, currentBody = GetMacroInfo(existingIdx)
        if not forceSync and currentBody == body and (not previousName or previousName == macroName) then
            return true
        end
    elseif body == "" then
        return false
    end

    return self:SyncSlotMacro({
        macroName = macroName,
        body = body,
        icon = icon,
    }, previousName)
end

function MM:SyncItemMacros(announce, forceSync)
    if not self.db or not self.db.items then
        return
    end

    if InCombatLockdown() then
        self.pendingItemScan = true
        return
    end

    if announce then
        wipe(dynamicItemCache)
    end

    self.pendingItemScan = false
    self:ScanInventoryItems()

    local enabledCount = 0
    local totalItemsFound = 0
    for _, rule in ipairs(self.db.items) do
        if rule.enabled then
            enabledCount = enabledCount + 1
            self:SyncItemRuleMacro(rule, forceSync)
            local st = self.itemState[rule.id]
            if st then
                totalItemsFound = totalItemsFound + st.totalCount
            end
        end
    end

    if self.RefreshItemUI then
        self:RefreshItemUI()
    end

    if announce then
        self:Print("Bag scan complete — " .. enabledCount .. " active item rule(s), " .. totalItemsFound .. " matching item(s).")
    end
end

function MM:PickupItemRuleMacro(rule)
    if not rule then
        return
    end
    if InCombatLockdown() then
        self:Print("Cannot pick up macros while in combat.")
        return
    end

    local state = self.itemState[rule.id]
    local body = (state and state.body) or ""
    local idx = self:FindCharacterMacroIndex(rule.macroName)
    if not idx then
        local synced = self:SyncSlotMacro({
            macroName = rule.macroName,
            body = body,
            icon = self:GetItemRuleIcon(rule),
        })
        if synced then
            idx = self:FindCharacterMacroIndex(rule.macroName)
        end
    end

    if idx then
        PickupMacro(idx)
    else
        self:Print("Unable to pick up '" .. rule.macroName .. "' — character macro tab may be full.")
    end
end

-- ============================================================
-- Warlock Soul Shard Trimmer (Hardware-Event Triggered)
-- ============================================================
local SOUL_SHARD_ITEM_ID = 6265

local function GetBagFreeSlotsAndFamily(bag)
    if C_Container and C_Container.GetContainerNumFreeSlots then
        return C_Container.GetContainerNumFreeSlots(bag)
    elseif GetContainerNumFreeSlots then
        return GetContainerNumFreeSlots(bag)
    end
    return 0, 0
end

local function PickupBagSlot(bag, slot)
    if C_Container and C_Container.PickupContainerItem then
        C_Container.PickupContainerItem(bag, slot)
    elseif PickupContainerItem then
        PickupContainerItem(bag, slot)
    end
end

function MM:GetSoulShardStats()
    local maxBag = _G.NUM_BAG_SLOTS or 4
    local reagentBagIdx = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag or nil

    local bagIndices = {}
    for bag = 0, maxBag do
        bagIndices[#bagIndices + 1] = bag
    end
    if reagentBagIdx and reagentBagIdx > maxBag then
        bagIndices[#bagIndices + 1] = reagentBagIdx
    end

    local soulBagSlots = 0
    local reagentBagSlots = 0
    local dedicatedBags = {}

    for _, bag in ipairs(bagIndices) do
        local numSlots = GetBagNumSlots(bag)
        if numSlots > 0 then
            local _, bagFamily = GetBagFreeSlotsAndFamily(bag)
            local isSoulBag = (type(bagFamily) == "number" and bagFamily > 0 and ((bit and bit.band(bagFamily, 4) ~= 0) or bagFamily == 4))
            if isSoulBag then
                soulBagSlots = soulBagSlots + numSlots
                dedicatedBags[bag] = true
            elseif reagentBagIdx and bag == reagentBagIdx then
                reagentBagSlots = reagentBagSlots + numSlots
            end
        end
    end

    local capacity = 0
    local bagKindLabel = "Soul/Reagent Bag"
    if soulBagSlots > 0 then
        capacity = soulBagSlots
        bagKindLabel = "Soul Bag"
    elseif reagentBagSlots > 0 then
        capacity = reagentBagSlots
        bagKindLabel = "Reagent Bag"
        if reagentBagIdx then
            dedicatedBags[reagentBagIdx] = true
        end
    end

    local spillShards = {}
    local dedicatedShards = {}
    local totalShards = 0

    for _, bag in ipairs(bagIndices) do
        local numSlots = GetBagNumSlots(bag)
        for slot = 1, numSlots do
            local itemID, count = GetBagItemIdAndCount(bag, slot)
            if itemID == SOUL_SHARD_ITEM_ID and count > 0 then
                totalShards = totalShards + count
                if dedicatedBags[bag] then
                    dedicatedShards[#dedicatedShards + 1] = { bag = bag, slot = slot }
                else
                    spillShards[#spillShards + 1] = { bag = bag, slot = slot }
                end
            end
        end
    end

    local excessCount = (capacity > 0) and math.max(0, totalShards - capacity) or 0
    return {
        totalShards = totalShards,
        capacity = capacity,
        excessCount = excessCount,
        bagKindLabel = bagKindLabel,
        spillShards = spillShards,
        dedicatedShards = dedicatedShards,
    }
end

function MM:TrimExcessSoulShard(silentIfNone)
    if CursorHasItem() then
        self:Print("Cursor is busy — clear your cursor before trimming Soul Shards.")
        return false
    end

    local stats = self:GetSoulShardStats()
    if stats.capacity <= 0 then
        if not silentIfNone then
            self:Print("No Soul Bag or Reagent Bag detected.")
        end
        return false
    end

    if stats.excessCount <= 0 then
        if not silentIfNone then
            self:Print("Soul Shards: " .. stats.totalShards .. " / " .. stats.capacity .. " (no excess shards).")
        end
        return false
    end

    -- Prefer deleting shards that spilled into normal bags (from last bag/slot backward)
    local target = nil
    if #stats.spillShards > 0 then
        target = stats.spillShards[#stats.spillShards]
    elseif #stats.dedicatedShards > 0 then
        target = stats.dedicatedShards[#stats.dedicatedShards]
    end

    if not target then
        return false
    end

    PickupBagSlot(target.bag, target.slot)
    if CursorHasItem() then
        DeleteCursorItem()
        self:Print(
            "Trimmed 1 excess Soul Shard ("
            .. tostring(math.max(0, stats.totalShards - 1)) .. " / " .. tostring(stats.capacity) .. " remaining)."
        )
        return true
    end

    return false
end
