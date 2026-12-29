local _, BOT = ...

-- Modular settings window for Bag of Tricks.
-- Starts with a "Global" section and automatically adds sidebar sections for
-- any registered module that defines a `BuildSettings(self, container)` method.

BOT.Settings = {}

local frame = nil
local activeSection = "global"
local navButtons = {}
local sectionPanels = {}
local globalModuleCheckboxes = {}
local blizzCategoryRegistered = false

local SIDEBAR_WIDTH = 150
local FRAME_WIDTH = 620
local FRAME_HEIGHT = 510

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
    f:SetBackdropBorderColor(borderR or 0.30, borderG or 0.55, borderB or 0.70, 0.95)
end

local function CreateSectionHeader(parent, text, anchorTo, yOffset)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if anchorTo then
        fs:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, yOffset or -16)
    else
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, yOffset or -12)
    end
    fs:SetText("|cff66CCFF" .. text .. "|r")

    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -4)
    line:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
    line:SetColorTexture(0.30, 0.55, 0.70, 0.35)

    return fs, line
end

local function BuildGlobalSection(container)
    local title, line = CreateSectionHeader(container, "Global Settings", nil, -12)

    local desc = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -8)
    desc:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    desc:SetJustifyH("LEFT")
    desc:SetText("Enable or disable Bag of Tricks modules. Changes take effect immediately and are saved account-wide.")

    -- Modules list header
    local modHeader, modLine = CreateSectionHeader(container, "Modules", desc, -16)
    local _ = modHeader

    local lastAnchor = modLine
    local firstModule = true
    wipe(globalModuleCheckboxes)

    for _, key in ipairs(BOT.ModuleOrder) do
        local mod = BOT.Modules[key]
        if mod then
            local row = CreateFrame("Frame", nil, container)
            row:SetHeight(40)
            row:SetPoint("TOPLEFT", lastAnchor, "BOTTOMLEFT", 0, firstModule and -8 or -4)
            row:SetPoint("RIGHT", container, "RIGHT", -12, 0)

            local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
            cb:SetChecked(BOT:IsModuleEnabled(key))
            cb:SetScript("OnClick", function(self)
                BOT:SetModuleEnabled(key, self:GetChecked() and true or false)
            end)
            globalModuleCheckboxes[key] = cb

            local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            nameText:SetPoint("LEFT", cb, "RIGHT", 6, 0)
            nameText:SetText(mod.name or key)

            local descText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            descText:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 30, 2)
            descText:SetPoint("RIGHT", row, "RIGHT", -76, 0)
            descText:SetJustifyH("LEFT")
            descText:SetWordWrap(true)
            descText:SetText(mod.description or "")

            -- If the module provides a UI toggle (e.g. Addon Commands), show an Open button
            if mod.Toggle then
                local openBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                openBtn:SetSize(64, 22)
                openBtn:SetPoint("RIGHT", row, "RIGHT", 0, 4)
                openBtn:SetText("Open")
                openBtn:SetScript("OnClick", function()
                    mod.Toggle()
                end)
            end

            lastAnchor = row
            firstModule = false
        end
    end

    -- Maintenance / Utilities
    local utilHeader, utilLine = CreateSectionHeader(container, "Utilities", lastAnchor, -16)
    local _2 = utilHeader

    local resetPosBtn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    resetPosBtn:SetSize(160, 24)
    resetPosBtn:SetPoint("TOPLEFT", utilLine, "BOTTOMLEFT", 0, -10)
    resetPosBtn:SetText("Reset Window Positions")
    resetPosBtn:SetScript("OnClick", function()
        if BagOfTricksDB then
            BagOfTricksDB.settingsWindowPos = nil
            if BagOfTricksDB.modules then
                for _, mdb in pairs(BagOfTricksDB.modules) do
                    if type(mdb) == "table" then
                        mdb.windowPos = nil
                    end
                end
            end
        end
        if frame then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER")
        end
        BOT.Print("Window positions reset to center.")
    end)

    local slashHint = container:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    slashHint:SetPoint("TOPLEFT", resetPosBtn, "BOTTOMLEFT", 0, -10)
    slashHint:SetPoint("RIGHT", container, "RIGHT", -12, 0)
    slashHint:SetJustifyH("LEFT")
    slashHint:SetText("Tip: Use /bot to toggle this window, /bot commands for Addon Slash Commands, or /bot help for all commands.")
end

local function GetSections()
    local sections = {
        {
            key = "global",
            label = "Global",
            build = BuildGlobalSection,
        },
    }

    -- Automatically include any module that provides its own BuildSettings(self, container)
    for _, key in ipairs(BOT.ModuleOrder) do
        local mod = BOT.Modules[key]
        if mod and type(mod.BuildSettings) == "function" then
            table.insert(sections, {
                key = key,
                label = mod.settingsTitle or mod.name or key,
                build = function(container)
                    mod:BuildSettings(container)
                end,
            })
        end
    end

    return sections
end

local function SelectSection(sectionKey)
    activeSection = sectionKey
    if not frame then return end

    for key, panel in pairs(sectionPanels) do
        panel:SetShown(key == sectionKey)
    end

    for key, btn in pairs(navButtons) do
        if key == sectionKey then
            btn.activeBg:Show()
            btn.label:SetTextColor(0.40, 0.85, 1.0)
        else
            btn.activeBg:Hide()
            btn.label:SetTextColor(0.85, 0.85, 0.85)
        end
    end
end

local function CreateNavButton(parent, label, index, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetHeight(28)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, -8 - ((index - 1) * 30))
    btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -6, -8 - ((index - 1) * 30))

    btn.activeBg = btn:CreateTexture(nil, "BACKGROUND")
    btn.activeBg:SetAllPoints()
    btn.activeBg:SetColorTexture(0.25, 0.50, 0.70, 0.35)
    btn.activeBg:Hide()

    btn.hl = btn:CreateTexture(nil, "HIGHLIGHT")
    btn.hl:SetAllPoints()
    btn.hl:SetColorTexture(1, 1, 1, 0.08)

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("LEFT", 10, 0)
    btn.label:SetPoint("RIGHT", -8, 0)
    btn.label:SetJustifyH("LEFT")
    btn.label:SetText(label)

    btn:SetScript("OnClick", onClick)
    return btn
end

local function BuildSettingsFrame()
    if frame then return frame end
    if not CreateFrame or not UIParent then return nil end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    frame = CreateFrame("Frame", "BagOfTricksSettingsFrame", UIParent, template)
    frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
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
        BagOfTricksDB = BagOfTricksDB or {}
        BagOfTricksDB.settingsWindowPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)

    if BagOfTricksDB and BagOfTricksDB.settingsWindowPos then
        local p = BagOfTricksDB.settingsWindowPos
        frame:ClearAllPoints()
        frame:SetPoint(p.point or "CENTER", UIParent, p.relPoint or "CENTER", p.x or 0, p.y or 0)
    end

    if UISpecialFrames then
        table.insert(UISpecialFrames, "BagOfTricksSettingsFrame")
    end

    -- Title bar
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 14, -12)
    frame.title:SetText("|cff66CCFFBag of Tricks|r — Settings")

    frame.versionText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.versionText:SetPoint("LEFT", frame.title, "RIGHT", 8, -1)
    frame.versionText:SetText("v" .. BOT.VERSION)

    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Sidebar container
    local sidebar = CreateFrame("Frame", nil, frame, template)
    sidebar:SetPoint("TOPLEFT", 12, -38)
    sidebar:SetPoint("BOTTOMLEFT", 12, 12)
    sidebar:SetWidth(SIDEBAR_WIDTH)
    ApplyBackdrop(sidebar, 0.65, 0.25, 0.35, 0.45)
    frame.sidebar = sidebar

    -- Right content container
    local contentHost = CreateFrame("Frame", nil, frame, template)
    contentHost:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 8, 0)
    contentHost:SetPoint("BOTTOMRIGHT", -12, 12)
    ApplyBackdrop(contentHost, 0.55, 0.25, 0.35, 0.45)
    frame.contentHost = contentHost

    -- Build sections
    local sections = GetSections()
    for i, sec in ipairs(sections) do
        local btn = CreateNavButton(sidebar, sec.label, i, function()
            SelectSection(sec.key)
        end)
        navButtons[sec.key] = btn

        local panel = CreateFrame("Frame", nil, contentHost)
        panel:SetAllPoints()
        panel:Hide()
        sec.build(panel)
        sectionPanels[sec.key] = panel
    end

    SelectSection(sectionPanels[activeSection] and activeSection or "global")
    frame:Hide()
    return frame
end

local function RegisterBlizzardOptionsPanel()
    if blizzCategoryRegistered then return end
    if not CreateFrame then return end

    local panel = CreateFrame("Frame")
    panel.name = "Bag of Tricks"

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cff66CCFFBag of Tricks|r  |cff888888v" .. BOT.VERSION .. "|r")

    local subtitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetText("Miscellaneous quality-of-life tweaks and utilities for World of Warcraft: Forever.")

    local openBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(200, 28)
    openBtn:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -16)
    openBtn:SetText("Open Bag of Tricks Settings")
    openBtn:SetScript("OnClick", function()
        BOT.Settings.Open()
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        blizzCategoryRegistered = true
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
        blizzCategoryRegistered = true
    end
end

function BOT.Settings.Init()
    RegisterBlizzardOptionsPanel()
end

function BOT.Settings.Refresh()
    if not frame then return end
    for key, cb in pairs(globalModuleCheckboxes) do
        cb:SetChecked(BOT:IsModuleEnabled(key))
    end
end

function BOT.Settings.Open(sectionKey)
    local f = BuildSettingsFrame()
    if not f then return false end
    if sectionKey and sectionPanels[sectionKey] then
        SelectSection(sectionKey)
    end
    BOT.Settings.Refresh()
    f:Show()
    return true
end

function BOT.Settings.Toggle(sectionKey)
    local f = BuildSettingsFrame()
    if not f then return false end
    if f:IsShown() and (not sectionKey or sectionKey == activeSection) then
        f:Hide()
    else
        if sectionKey and sectionPanels[sectionKey] then
            SelectSection(sectionKey)
        end
        BOT.Settings.Refresh()
        f:Show()
    end
    return true
end
