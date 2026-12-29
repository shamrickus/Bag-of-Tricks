local _, BOT = ...

-- Adds max stack size to all item tooltips for items that stack above 1.

local StackSize = {
    name = "Stack Size",
    description = "Shows max stack size on item tooltips when stackable (> 1).",
    defaultEnabled = true,
}

local enabled = false
local hooksInstalled = false
local hookedTooltips = setmetatable({}, { __mode = "k" })

local function IsSecret(val)
    return issecretvalue and issecretvalue(val)
end

local function EnsureTooltipResetHooks(tooltip)
    if hookedTooltips[tooltip] then return end
    if not tooltip.HookScript then return end

    hookedTooltips[tooltip] = true
    pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function(self)
        self._botStackSizeStamped = nil
    end)
    pcall(tooltip.HookScript, tooltip, "OnHide", function(self)
        self._botStackSizeStamped = nil
    end)
end

local function ExtractItemIdentifier(tooltip, data)
    if type(data) == "table" then
        if data.id and not IsSecret(data.id) and type(data.id) == "number" then
            return data.id, nil
        end
        if data.hyperlink and not IsSecret(data.hyperlink) and type(data.hyperlink) == "string" then
            return nil, data.hyperlink
        end
    end

    if tooltip and tooltip.GetItem then
        local ok, _, link, id = pcall(tooltip.GetItem, tooltip)
        if ok then
            if id and not IsSecret(id) and type(id) == "number" then
                return id, (link and not IsSecret(link)) and link or nil
            end
            if link and not IsSecret(link) and type(link) == "string" then
                return nil, link
            end
        end
    end

    return nil, nil
end

local function GetItemStackSize(itemID, itemLink)
    local stackCount

    if itemID and C_Item and C_Item.GetItemMaxStackSizeByID then
        local ok, maxStack = pcall(C_Item.GetItemMaxStackSizeByID, itemID)
        if ok and maxStack and not IsSecret(maxStack) and type(maxStack) == "number" then
            stackCount = maxStack
        end
    end

    if not stackCount then
        local lookup = itemLink or itemID
        if lookup then
            if C_Item and C_Item.GetItemInfo then
                local ok, _, _, _, _, _, _, _, count = pcall(C_Item.GetItemInfo, lookup)
                if ok and count and not IsSecret(count) and type(count) == "number" then
                    stackCount = count
                end
            elseif GetItemInfo then
                local ok, _, _, _, _, _, _, _, count = pcall(GetItemInfo, lookup)
                if ok and count and not IsSecret(count) and type(count) == "number" then
                    stackCount = count
                end
            end
        end
    end

    return stackCount
end

function StackSize.OnTooltipItem(tooltip, data)
    if not enabled then return end
    if not tooltip or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    if tooltip._botStackSizeStamped then return end

    local itemID, itemLink = ExtractItemIdentifier(tooltip, data)
    if not itemID and not itemLink then return end

    local stackCount = GetItemStackSize(itemID, itemLink)
    if not stackCount or stackCount <= 1 then return end

    EnsureTooltipResetHooks(tooltip)
    tooltip._botStackSizeStamped = true
    tooltip:AddDoubleLine("Stack Size:", tostring(stackCount), 0.75, 0.75, 0.75, 1.0, 1.0, 1.0)
end

local function InstallHooks()
    if hooksInstalled then return end
    hooksInstalled = true

    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, StackSize.OnTooltipItem)
        return
    end

    -- Legacy fallback for clients without TooltipDataProcessor
    local legacyTooltips = {
        GameTooltip,
        ItemRefTooltip,
        ShoppingTooltip1,
        ShoppingTooltip2,
        ItemRefShoppingTooltip1,
        ItemRefShoppingTooltip2,
    }
    for _, tt in ipairs(legacyTooltips) do
        if tt and tt.HookScript then
            EnsureTooltipResetHooks(tt)
            pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
                StackSize.OnTooltipItem(self, nil)
            end)
        end
    end
end

function StackSize:OnEnable()
    enabled = true
    InstallHooks()
end

function StackSize:OnDisable()
    enabled = false
end

BOT:RegisterModule("stacksize", StackSize)
