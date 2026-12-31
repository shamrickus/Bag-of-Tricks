local _, BOT = ...
local MM = BOT.Macromind

local WINDOW_WIDTH = 418
local ROW_HEIGHT = 38
local ROW_SPACING = 4
local HEADER_HEIGHT = 30
local POTION_BAR_HEIGHT = 44
local FOOTER_HEIGHT = 34
local MAX_VISIBLE_ROWS = 7

local BACKDROP_MAIN = {
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local BACKDROP_INSET = {
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local function ApplyBackdrop(frame, r, g, b, a, br, bg, bb, ba, inset)
    frame:SetBackdrop(inset and BACKDROP_INSET or BACKDROP_MAIN)
    frame:SetBackdropColor(r or 0.08, g or 0.09, b or 0.11, a or 0.93)
    frame:SetBackdropBorderColor(br or 0.35, bg or 0.39, bb or 0.46, ba or 0.9)
end

local function CreateMultilineBox(parent, width, height, maxLetters)
    local container = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    container:SetSize(width, height)
    ApplyBackdrop(container, 0.04, 0.05, 0.06, 0.95, 0.28, 0.32, 0.38, 0.9, true)

    local scrollFrame = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 6, -6)
    scrollFrame:SetPoint("BOTTOMRIGHT", -26, 6)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetWidth(width - 36)
    editBox:SetTextInsets(2, 2, 2, 2)
    if maxLetters and maxLetters > 0 then
        editBox:SetMaxLetters(maxLetters)
    end

    editBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    editBox:SetScript("OnTextChanged", function(self)
        scrollFrame:UpdateScrollChildRect()
    end)

    scrollFrame:SetScrollChild(editBox)

    container:EnableMouse(true)
    container:SetScript("OnMouseDown", function()
        editBox:SetFocus()
    end)

    return container, editBox
end

local function FormatKeybindText(slotIndex)
    local key = GetBindingKey("MACROMIND_SET_" .. slotIndex)
    if not key or key == "" then
        return "Unbound", false
    end
    local formatted = GetBindingText(key, "KEY_", true) or key
    return formatted, true
end

function MM:SaveWindowPosition()
    if not self.mainFrame or not self.db then
        return
    end
    local point, _, relativePoint, x, y = self.mainFrame:GetPoint(1)
    if point then
        self.db.window.point = point
        self.db.window.relativePoint = relativePoint or point
        self.db.window.x = math.floor((x or 0) + 0.5)
        self.db.window.y = math.floor((y or 0) + 0.5)
    end
end

function MM:RestoreWindowPosition()
    if not self.mainFrame or not self.db then
        return
    end
    self.mainFrame:ClearAllPoints()
    self.mainFrame:SetPoint(
        self.db.window.point or "CENTER",
        UIParent,
        self.db.window.relativePoint or "CENTER",
        self.db.window.x or 0,
        self.db.window.y or 0
    )
end

function MM:ResetWindowPosition()
    if InCombatLockdown() then
        self:Print("Cannot reposition the window while in combat.")
        return
    end
    self.db.window.point = "CENTER"
    self.db.window.relativePoint = "CENTER"
    self.db.window.x = 0
    self.db.window.y = 0
    self:RestoreWindowPosition()
    self:SetMainFrameShown(true)
    self:Print("Window position reset to center.")
end

function MM:SetMainFrameShown(shown)
    if not self.mainFrame then
        return
    end
    if InCombatLockdown() then
        self:Print("Cannot show or hide the Macromind window while in combat.")
        return
    end

    self.db.window.shown = shown and true or false
    if self.db.window.shown then
        self.mainFrame:Show()
        self:RefreshUI()
    else
        self.mainFrame:Hide()
    end
end

function MM:ToggleMainFrame()
    if not self.mainFrame then
        return
    end
    self:SetMainFrameShown(not self.mainFrame:IsShown())
end

function MM:UpdateLockButton()
    if not self.lockBtn or not self.db then
        return
    end
    if self.db.window.locked then
        self.lockBtn:SetText("Locked")
    else
        self.lockBtn:SetText("Move")
    end
end

function MM:UpdateKeybindLabels()
    if not self.rows or not self.db then
        return
    end
    for i = 1, self.MAX_SLOTS do
        local row = self.rows[i]
        if row and row.bindBtn then
            local keyText, isBound = FormatKeybindText(i)
            if isBound then
                row.bindBtn:SetText(keyText)
                row.bindBtn:GetFontString():SetTextColor(1.0, 0.82, 0.0)
            else
                row.bindBtn:SetText("Bind")
                row.bindBtn:GetFontString():SetTextColor(0.65, 0.68, 0.74)
            end
        end
    end
end

function MM:CreateSlotRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("LEFT", parent, "LEFT", 0, 0)
    row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    row.slotIndex = index

    -- Secure button to execute the macro (works in combat) and drag to action bars (out of combat)
    local btn = CreateFrame("Button", "MacromindSlotButton" .. index, row, "SecureActionButtonTemplate,BackdropTemplate")
    btn:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    btn:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -167, 0)
    ApplyBackdrop(btn, 0.13, 0.15, 0.19, 0.95, 0.30, 0.34, 0.42, 0.85, true)
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:RegisterForDrag("LeftButton")
    btn:SetAttribute("useOnKeyDown", false)

    local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(btn)
    highlight:SetColorTexture(0.35, 0.65, 1.0, 0.16)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(26, 26)
    icon:SetPoint("LEFT", btn, "LEFT", 6, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local titleText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    titleText:SetPoint("TOPLEFT", icon, "TOPRIGHT", 7, -1)
    titleText:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    titleText:SetJustifyH("LEFT")
    titleText:SetWordWrap(false)
    row.titleText = titleText

    local subText = btn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    subText:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 7, 1)
    subText:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    subText:SetJustifyH("LEFT")
    subText:SetWordWrap(false)
    row.subText = subText

    btn:SetScript("OnDragStart", function()
        local slot = MM.db and MM.db.slots and MM.db.slots[index]
        if slot then
            MM:PickupSlotMacro(slot)
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        local slot = MM.db and MM.db.slots and MM.db.slots[index]
        if not slot then
            return
        end
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        if slot.targetName and slot.targetName ~= "" then
            GameTooltip:AddLine(slot.targetName, 1, 1, 1)
            GameTooltip:AddDoubleLine("Slot " .. index .. ":", slot.macroName or ("MM " .. index), 0.7, 0.7, 0.7, 0.55, 0.80, 1.0)
        else
            GameTooltip:AddLine("Slot " .. index .. ": " .. (slot.macroName or ("MM " .. index)), 1, 1, 1)
        end

        local keyText, isBound = FormatKeybindText(index)
        if isBound then
            GameTooltip:AddDoubleLine("Capture Keybind:", keyText, 0.7, 0.7, 0.7, 1, 0.82, 0)
        else
            GameTooltip:AddDoubleLine("Capture Keybind:", "Unbound", 0.7, 0.7, 0.7, 0.55, 0.55, 0.55)
        end

        if slot.targetName and slot.targetName ~= "" then
            GameTooltip:AddDoubleLine("Target:", slot.targetName, 0.7, 0.7, 0.7, 0.4, 0.9, 0.5)
        else
            GameTooltip:AddDoubleLine("Target:", "(None)", 0.7, 0.7, 0.7, 0.55, 0.55, 0.55)
        end

        GameTooltip:AddLine(" ")
        if slot.body and slot.body ~= "" then
            GameTooltip:AddLine(slot.body, 0.85, 0.92, 1.0, true)
        else
            GameTooltip:AddLine("(Empty macro — press your capture keybind while targeting a unit)", 0.6, 0.6, 0.6, true)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-Click: Execute macro", 0.3, 0.85, 1.0)
        GameTooltip:AddLine("Drag: Place onto WoW action bar", 0.3, 0.85, 1.0)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    row.execBtn = btn

    -- Keybind button (Left-click to bind key, Right-click to clear)
    local bindBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    bindBtn:SetSize(54, 24)
    bindBtn:SetPoint("LEFT", btn, "RIGHT", 4, 0)
    bindBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bindBtn:SetText("Bind")
    bindBtn:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            MM:ClearSlotCaptureKeybind(index)
        else
            MM:OpenKeybindCapture(index)
        end
    end)
    bindBtn:SetScript("OnEnter", function(selfBtn)
        local keyText, isBound = FormatKeybindText(index)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("Slot " .. index .. " Capture Keybind", 1, 1, 1)
        if isBound then
            GameTooltip:AddDoubleLine("Current:", keyText, 0.7, 0.7, 0.7, 1, 0.82, 0)
        else
            GameTooltip:AddDoubleLine("Current:", "Unbound", 0.7, 0.7, 0.7, 0.55, 0.55, 0.55)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-Click: Press a key to bind", 0.3, 0.85, 1.0)
        GameTooltip:AddLine("Right-Click: Clear keybind", 1, 0.45, 0.45)
        GameTooltip:Show()
    end)
    bindBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.bindBtn = bindBtn

    -- Edit button
    local editBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    editBtn:SetSize(36, 24)
    editBtn:SetPoint("LEFT", bindBtn, "RIGHT", 3, 0)
    editBtn:SetText("Edit")
    editBtn:SetScript("OnClick", function()
        MM:OpenEditDialog(index)
    end)
    editBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Modify macro name, template, icon, or body", 1, 1, 1)
        GameTooltip:Show()
    end)
    editBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.editBtn = editBtn

    -- Clear button (clears target & macro body while keeping slot & keybind)
    local clearBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    clearBtn:SetSize(42, 24)
    clearBtn:SetPoint("LEFT", editBtn, "RIGHT", 3, 0)
    clearBtn:SetText("Clear")
    clearBtn:SetScript("OnClick", function()
        MM:ClearSlot(index)
    end)
    clearBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Clear target and macro body (keeps slot & keybind)", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    clearBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.clearBtn = clearBtn

    -- Remove button
    local removeBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    removeBtn:SetSize(22, 24)
    removeBtn:SetPoint("LEFT", clearBtn, "RIGHT", 3, 0)
    removeBtn:SetText("X")
    removeBtn:SetScript("OnClick", function()
        MM:RemoveSlot(index)
    end)
    removeBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Remove slot and delete its Character Macro", 1, 0.35, 0.35)
        GameTooltip:Show()
    end)
    removeBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row.removeBtn = removeBtn

    row:Hide()
    return row
end

function MM:RefreshUI()
    if not self.mainFrame or not self.db then
        return
    end

    local slots = self.db.slots or {}
    local slotCount = #slots
    local inCombat = InCombatLockdown()

    if inCombat then
        self.pendingUIRefresh = true
    end

    for i = 1, self.MAX_SLOTS do
        local row = self.rows[i]
        local slot = slots[i]

        if slot then
            -- Update non-protected visuals safely even in combat
            row.icon:SetTexture(self:ResolveIconTexture(slot.icon))

            if slot.targetName and slot.targetName ~= "" then
                row.titleText:SetText("|cff88ccff#" .. i .. "|r " .. slot.targetName)
                row.titleText:SetTextColor(1, 1, 1)
                row.subText:SetText(slot.macroName)
            elseif slot.body and slot.body ~= "" then
                row.titleText:SetText("|cff88ccff#" .. i .. "|r " .. slot.macroName)
                row.titleText:SetTextColor(1, 1, 1)
                row.subText:SetText("Custom macro")
            else
                row.titleText:SetText("|cff667788#" .. i .. "|r " .. slot.macroName)
                row.titleText:SetTextColor(0.6, 0.63, 0.68)
                row.subText:SetText("Empty — press keybind to capture")
            end

            -- Update protected layout and secure attributes only out of combat
            if not inCombat then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 0, -((i - 1) * (ROW_HEIGHT + ROW_SPACING)))
                row:SetPoint("RIGHT", self.scrollChild, "RIGHT", 0, 0)
                row:Show()

                row.execBtn:SetAttribute("type", "macro")
                local macroIdx = self:FindCharacterMacroIndex(slot.macroName)
                if macroIdx then
                    row.execBtn:SetAttribute("macro", slot.macroName)
                    row.execBtn:SetAttribute("macrotext", nil)
                else
                    row.execBtn:SetAttribute("macro", nil)
                    row.execBtn:SetAttribute("macrotext", slot.body or "")
                end
            end
        else
            if not inCombat then
                row:Hide()
                row.execBtn:SetAttribute("macro", nil)
                row.execBtn:SetAttribute("macrotext", nil)
            end
        end
    end

    self:UpdateKeybindLabels()
    self:UpdateLockButton()

    if self.countText then
        self.countText:SetText(slotCount .. " / " .. self.MAX_SLOTS)
    end

    if self.emptyHint then
        if slotCount == 0 then
            self.emptyHint:Show()
        else
            self.emptyHint:Hide()
        end
    end

    if not inCombat then
        local enabledItems = 0
        for _, rule in ipairs(self.db.items or {}) do
            if rule.enabled then
                enabledItems = enabledItems + 1
            end
        end
        enabledItems = math.min(enabledItems, self.MAX_ITEM_RULES or 12)

        local itemGridHeight = 0
        if enabledItems > 0 then
            local itemRows = math.ceil(enabledItems / 2)
            itemGridHeight = itemRows * 36 + math.max(0, itemRows - 1) * 4 + 8
        end
        local itemOffset = (itemGridHeight > 0) and (itemGridHeight + 4) or 0

        if self.itemBar then
            self.itemBar:SetHeight(math.max(1, itemGridHeight))
        end

        local showShardBar = self.db.shardTrimmer and self.db.shardTrimmer.enabled and true or false
        local shardBarHeight = showShardBar and 28 or 0
        local shardOffset = (shardBarHeight > 0) and (shardBarHeight + 4) or 0

        if self.shardBar then
            self.shardBar:ClearAllPoints()
            self.shardBar:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 8, -(HEADER_HEIGHT + 6 + itemOffset))
            self.shardBar:SetPoint("TOPRIGHT", self.mainFrame, "TOPRIGHT", -8, -(HEADER_HEIGHT + 6 + itemOffset))
            if showShardBar then
                self.shardBar:Show()
            else
                self.shardBar:Hide()
            end
        end

        if self.scrollFrame then
            self.scrollFrame:ClearAllPoints()
            self.scrollFrame:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", 8, -(HEADER_HEIGHT + 6 + itemOffset + shardOffset))
            self.scrollFrame:SetPoint("BOTTOMRIGHT", self.mainFrame, "BOTTOMRIGHT", -28, FOOTER_HEIGHT + 6)
        end

        local visibleRows = math.max(1, math.min(slotCount, MAX_VISIBLE_ROWS))
        local listHeight = visibleRows * ROW_HEIGHT + math.max(0, visibleRows - 1) * ROW_SPACING
        local totalContentHeight = math.max(1, slotCount * ROW_HEIGHT + math.max(0, slotCount - 1) * ROW_SPACING)

        self.scrollChild:SetHeight(totalContentHeight)
        self.mainFrame:SetHeight(HEADER_HEIGHT + itemOffset + shardOffset + listHeight + FOOTER_HEIGHT + 16)

        if self.addBtn then
            if slotCount >= self.MAX_SLOTS then
                self.addBtn:Disable()
            else
                self.addBtn:Enable()
            end
        end
    end

    if self.RefreshItemUI then
        self:RefreshItemUI()
    end
end

-- ============================================================
-- Slot Editor Dialog
-- ============================================================
function MM:InitEditDialog()
    local f = CreateFrame("Frame", "MacromindEditFrame", UIParent, "BackdropTemplate")
    f:SetSize(390, 415)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBackdrop(f, 0.08, 0.09, 0.11, 0.97, 0.42, 0.48, 0.58, 0.95)
    f:Hide()
    table.insert(UISpecialFrames, "MacromindEditFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Edit Slot")
    f.title = title

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Macro Name
    local nameLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameLabel:SetPoint("TOPLEFT", 14, -42)
    nameLabel:SetText("Macro Name (max 16 chars, synced to /macro):")

    local nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    nameBox:SetSize(220, 22)
    nameBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 4, -4)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(MM.MAX_MACRO_NAME)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.nameBox = nameBox

    -- Icon
    local iconLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    iconLabel:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -4, -10)
    iconLabel:SetText("Icon (name or FileID, e.g. INV_Misc_Spyglass_02):")

    local iconPreview = f:CreateTexture(nil, "ARTWORK")
    iconPreview:SetSize(26, 26)
    iconPreview:SetPoint("TOPLEFT", iconLabel, "BOTTOMLEFT", 0, -4)
    iconPreview:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.iconPreview = iconPreview

    local iconBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    iconBox:SetSize(192, 22)
    iconBox:SetPoint("LEFT", iconPreview, "RIGHT", 8, 0)
    iconBox:SetAutoFocus(false)
    iconBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    iconBox:SetScript("OnTextChanged", function(self)
        iconPreview:SetTexture(MM:ResolveIconTexture(self:GetText()))
    end)
    f.iconBox = iconBox

    local iconPickBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    iconPickBtn:SetSize(52, 22)
    iconPickBtn:SetPoint("LEFT", iconBox, "RIGHT", 6, 0)
    iconPickBtn:SetText("Pick...")
    iconPickBtn:SetScript("OnClick", function()
        MM:OpenIconPicker(f, function(chosenIcon)
            iconBox:SetText(tostring(chosenIcon))
        end)
    end)

    local iconResetBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    iconResetBtn:SetSize(56, 22)
    iconResetBtn:SetPoint("LEFT", iconPickBtn, "RIGHT", 6, 0)
    iconResetBtn:SetText("Default")
    iconResetBtn:SetScript("OnClick", function()
        iconBox:SetText(MM:GetDefaultIcon())
    end)

    -- Per-Slot Template
    local tplLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tplLabel:SetPoint("TOPLEFT", iconPreview, "BOTTOMLEFT", 0, -12)
    tplLabel:SetText("Per-Slot Template (blank = use Global; placeholder: <TargetName>):")

    local tplContainer, tplBox = CreateMultilineBox(f, 362, 68, 255)
    tplContainer:SetPoint("TOPLEFT", tplLabel, "BOTTOMLEFT", 0, -4)
    f.tplBox = tplBox

    -- Macro Body
    local bodyLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bodyLabel:SetPoint("TOPLEFT", tplContainer, "BOTTOMLEFT", 0, -12)
    bodyLabel:SetText("Macro Body:")

    local charCount = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    charCount:SetPoint("TOPRIGHT", tplContainer, "BOTTOMRIGHT", 0, -12)
    charCount:SetText("0 / 255")
    f.charCount = charCount

    local bodyContainer, bodyBox = CreateMultilineBox(f, 362, 108, MM.MAX_MACRO_BODY)
    bodyContainer:SetPoint("TOPLEFT", bodyLabel, "BOTTOMLEFT", 0, -4)
    bodyBox:HookScript("OnTextChanged", function(self)
        local len = #(self:GetText() or "")
        charCount:SetText(len .. " / " .. MM.MAX_MACRO_BODY)
    end)
    f.bodyBox = bodyBox

    -- Footer Buttons
    local applyTplBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    applyTplBtn:SetSize(102, 24)
    applyTplBtn:SetPoint("BOTTOMLEFT", 14, 14)
    applyTplBtn:SetText("Apply Template")
    applyTplBtn:SetScript("OnClick", function()
        local idx = f.editingSlotIndex
        local slot = idx and MM.db.slots[idx]
        if not slot then
            return
        end
        local tempSlot = { customTemplate = f.tplBox:GetText() or "" }
        local targetName = f.pendingTargetName or slot.targetName or ""
        if targetName == "" then
            MM:Print("No target stored in this slot yet; placeholder left blank.")
        end
        local generated = MM:BuildMacroBody(tempSlot, targetName)
        f.bodyBox:SetText(generated)
    end)

    local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearBtn:SetSize(64, 24)
    clearBtn:SetPoint("LEFT", applyTplBtn, "RIGHT", 6, 0)
    clearBtn:SetText("Clear")
    clearBtn:SetScript("OnClick", function()
        f.pendingTargetName = ""
        f.bodyBox:SetText("")
    end)

    local cancelBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancelBtn:SetSize(74, 24)
    cancelBtn:SetPoint("BOTTOMRIGHT", -14, 14)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    local saveBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    saveBtn:SetSize(74, 24)
    saveBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -6, 0)
    saveBtn:SetText("Save")
    saveBtn:SetScript("OnClick", function()
        local idx = f.editingSlotIndex
        if not idx then
            f:Hide()
            return
        end
        local ok = MM:UpdateSlot(idx, {
            macroName = f.nameBox:GetText(),
            icon = f.iconBox:GetText(),
            customTemplate = f.tplBox:GetText(),
            targetName = f.pendingTargetName,
            body = f.bodyBox:GetText(),
        })
        if ok then
            f:Hide()
        end
    end)

    self.editFrame = f
end

function MM:OpenEditDialog(slotIndex)
    if InCombatLockdown() then
        self:Print("Cannot edit macro slots while in combat.")
        return
    end
    local slot = self.db and self.db.slots and self.db.slots[slotIndex]
    if not slot or not self.editFrame then
        return
    end

    local f = self.editFrame
    f.editingSlotIndex = slotIndex
    f.pendingTargetName = slot.targetName or ""
    f.title:SetText("Edit Slot " .. slotIndex)
    f.nameBox:SetText(slot.macroName or ("MM " .. slotIndex))
    f.iconBox:SetText(tostring(slot.icon or self:GetDefaultIcon()))
    f.iconPreview:SetTexture(self:ResolveIconTexture(slot.icon))
    f.tplBox:SetText(slot.customTemplate or "")
    f.bodyBox:SetText(slot.body or "")
    f.charCount:SetText(#(slot.body or "") .. " / " .. self.MAX_MACRO_BODY)
    f:Show()
end

function MM:CloseEditDialogIfEditing(removedIndex)
    if not self.editFrame or not self.editFrame:IsShown() then
        return
    end
    if self.editFrame.editingSlotIndex == removedIndex then
        self.editFrame:Hide()
    elseif self.editFrame.editingSlotIndex and self.editFrame.editingSlotIndex > removedIndex then
        self.editFrame.editingSlotIndex = self.editFrame.editingSlotIndex - 1
        self.editFrame.title:SetText("Edit Slot " .. self.editFrame.editingSlotIndex)
    end
end

-- ============================================================
-- Settings Dialog
-- ============================================================
function MM:InitSettingsDialog()
    local f = CreateFrame("Frame", "MacromindSettingsFrame", UIParent, "BackdropTemplate")
    f:SetSize(566, 410)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBackdrop(f, 0.08, 0.09, 0.11, 0.97, 0.42, 0.48, 0.58, 0.95)
    f:Hide()
    table.insert(UISpecialFrames, "MacromindSettingsFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Macromind Settings")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Left Tab Sidebar
    local sidebar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    sidebar:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -40)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 46)
    sidebar:SetWidth(122)
    ApplyBackdrop(sidebar, 0.05, 0.06, 0.08, 0.95, 0.26, 0.30, 0.38, 0.9, true)

    -- Right Content Container
    local contentArea = CreateFrame("Frame", nil, f, "BackdropTemplate")
    contentArea:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 8, 0)
    contentArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 46)
    ApplyBackdrop(contentArea, 0.06, 0.07, 0.09, 0.85, 0.26, 0.30, 0.38, 0.85, true)

    -- Panels (one per tab)
    local targetPanel = CreateFrame("Frame", nil, contentArea)
    targetPanel:SetAllPoints(contentArea)

    local potionPanel = CreateFrame("Frame", nil, contentArea)
    potionPanel:SetAllPoints(contentArea)
    potionPanel:Hide()

    local macroPanel = CreateFrame("Frame", nil, contentArea)
    macroPanel:SetAllPoints(contentArea)
    macroPanel:Hide()

    local graphicsPanel = CreateFrame("Frame", nil, contentArea)
    graphicsPanel:SetAllPoints(contentArea)
    graphicsPanel:Hide()

    local tabDefs = {
        { id = "target",   label = "Target Helper",   panel = targetPanel },
        { id = "items",    label = "Item Helper",     panel = potionPanel },
        { id = "macro",    label = "Macro Helper",    panel = macroPanel },
        { id = "graphics", label = "Graphics Helper", panel = graphicsPanel },
    }
    local tabButtons = {}

    local function SetActiveTab(tabId)
        f.activeTab = tabId
        for _, tab in ipairs(tabDefs) do
            local isActive = (tab.id == tabId)
            if isActive then
                tab.panel:Show()
            else
                tab.panel:Hide()
            end
            local btn = tabButtons[tab.id]
            if btn then
                if isActive then
                    btn:SetBackdropColor(0.18, 0.24, 0.34, 1.0)
                    btn:SetBackdropBorderColor(0.35, 0.72, 1.0, 1.0)
                    btn.label:SetTextColor(1.0, 1.0, 1.0)
                else
                    btn:SetBackdropColor(0.09, 0.10, 0.13, 0.9)
                    btn:SetBackdropBorderColor(0.24, 0.28, 0.34, 0.75)
                    btn.label:SetTextColor(0.68, 0.72, 0.78)
                end
            end
        end

        if MM.placeholderPopupFrame and MM.placeholderPopupFrame:IsShown()
            and MM.placeholderPopupFrame.anchorFrame == f then
            MM.placeholderPopupFrame:Hide()
        end

        if tabId == "macro" and MM.RefreshMacroHelperList then
            MM:RefreshMacroHelperList()
        elseif tabId == "items" and MM.RefreshItemSettingsList then
            MM:RefreshItemSettingsList()
        elseif tabId == "graphics" and MM.RefreshGraphicsHelperUI then
            MM:RefreshGraphicsHelperUI()
        end
    end

    for i, tab in ipairs(tabDefs) do
        local tb = CreateFrame("Button", nil, sidebar, "BackdropTemplate")
        tb:SetHeight(28)
        tb:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 6, -(8 + (i - 1) * 34))
        tb:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -6, -(8 + (i - 1) * 34))
        ApplyBackdrop(tb, 0.09, 0.10, 0.13, 0.9, 0.24, 0.28, 0.34, 0.75, true)

        local hl = tb:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(tb)
        hl:SetColorTexture(0.35, 0.65, 1.0, 0.16)

        local lbl = tb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", tb, "LEFT", 10, 0)
        lbl:SetText(tab.label)
        tb.label = lbl

        tb:SetScript("OnClick", function()
            SetActiveTab(tab.id)
        end)

        tabButtons[tab.id] = tb
    end

    f.SetActiveTab = SetActiveTab

    f:HookScript("OnHide", function()
        if MM.placeholderPopupFrame and MM.placeholderPopupFrame:IsShown() and MM.placeholderPopupFrame.anchorFrame == f then
            MM.placeholderPopupFrame:Hide()
        end
    end)

    -- ========================================================
    -- Tab 1: Target Helper
    -- ========================================================
    local tplLabel = targetPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tplLabel:SetPoint("TOPLEFT", targetPanel, "TOPLEFT", 12, -14)
    tplLabel:SetText("Global Default Template:")

    local tplContainer, tplBox = CreateMultilineBox(targetPanel, 346, 102, 255)
    tplContainer:SetPoint("TOPLEFT", tplLabel, "BOTTOMLEFT", 0, -6)
    tplBox:HookScript("OnCursorChanged", function(self)
        self.lastCursorPos = self:GetCursorPosition()
    end)
    tplBox:HookScript("OnEditFocusLost", function(self)
        self.lastCursorPos = self:GetCursorPosition()
    end)
    f.tplBox = tplBox

    local macroBuilderBtn = CreateFrame("Button", nil, targetPanel, "UIPanelButtonTemplate")
    macroBuilderBtn:SetSize(112, 20)
    macroBuilderBtn:SetPoint("BOTTOMRIGHT", tplContainer, "TOPRIGHT", 0, 3)
    macroBuilderBtn:SetText("Macro Builder >")
    macroBuilderBtn:SetScript("OnClick", function()
        MM:TogglePlaceholderPopup(f, tplBox, "target")
    end)
    macroBuilderBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Open Macro Builder (double-click items to insert at cursor)", 1, 1, 1)
        GameTooltip:Show()
    end)
    macroBuilderBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Default Macro Icon
    local iconLabel = targetPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    iconLabel:SetPoint("TOPLEFT", tplContainer, "BOTTOMLEFT", 0, -14)
    iconLabel:SetText("Default Macro Icon (name or FileID):")

    local iconPreview = targetPanel:CreateTexture(nil, "ARTWORK")
    iconPreview:SetSize(26, 26)
    iconPreview:SetPoint("TOPLEFT", iconLabel, "BOTTOMLEFT", 0, -5)
    iconPreview:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.iconPreview = iconPreview

    local iconBox = CreateFrame("EditBox", nil, targetPanel, "InputBoxTemplate")
    iconBox:SetSize(166, 22)
    iconBox:SetPoint("LEFT", iconPreview, "RIGHT", 8, 0)
    iconBox:SetAutoFocus(false)
    iconBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    iconBox:SetScript("OnTextChanged", function(self)
        iconPreview:SetTexture(MM:ResolveIconTexture(self:GetText()))
    end)
    f.iconBox = iconBox

    local iconPickBtn = CreateFrame("Button", nil, targetPanel, "UIPanelButtonTemplate")
    iconPickBtn:SetSize(52, 22)
    iconPickBtn:SetPoint("LEFT", iconBox, "RIGHT", 6, 0)
    iconPickBtn:SetText("Pick...")
    iconPickBtn:SetScript("OnClick", function()
        MM:OpenIconPicker(f, function(chosenIcon)
            iconBox:SetText(tostring(chosenIcon))
        end, "target")
    end)

    local applyAllBtn = CreateFrame("Button", nil, targetPanel, "UIPanelButtonTemplate")
    applyAllBtn:SetSize(72, 22)
    applyAllBtn:SetPoint("LEFT", iconPickBtn, "RIGHT", 6, 0)
    applyAllBtn:SetText("Apply All")
    applyAllBtn:SetScript("OnClick", function()
        local newIcon = MM:Trim(f.iconBox:GetText() or "")
        if newIcon == "" then
            newIcon = MM.DEFAULT_ICON
            f.iconBox:SetText(newIcon)
        end
        MM.db.defaultIcon = newIcon
        MM:ApplyDefaultIconToAllSlots()
    end)
    applyAllBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Save this default icon and apply it to every existing slot", 1, 1, 1)
        GameTooltip:Show()
    end)
    applyAllBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local lockCheck = CreateFrame("CheckButton", nil, targetPanel, "UICheckButtonTemplate")
    lockCheck:SetPoint("TOPLEFT", iconPreview, "BOTTOMLEFT", -2, -16)
    local lockLabel = lockCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lockLabel:SetPoint("LEFT", lockCheck, "RIGHT", 4, 0)
    lockLabel:SetText("Lock floating window position")
    f.lockCheck = lockCheck

    local resetPosBtn = CreateFrame("Button", nil, targetPanel, "UIPanelButtonTemplate")
    resetPosBtn:SetSize(84, 22)
    resetPosBtn:SetPoint("RIGHT", targetPanel, "RIGHT", -12, 0)
    resetPosBtn:SetPoint("TOP", lockCheck, "TOP", 0, -2)
    resetPosBtn:SetText("Reset Pos")
    resetPosBtn:SetScript("OnClick", function()
        MM:ResetWindowPosition()
    end)

    local tip = targetPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tip:SetPoint("BOTTOMLEFT", targetPanel, "BOTTOMLEFT", 12, 12)
    tip:SetText("Bind keys via each slot's Bind button or Keybindings -> Macromind")

    -- ========================================================
    -- Tab 2: Item Helper
    -- ========================================================
    local itemHeader = potionPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    itemHeader:SetPoint("TOPLEFT", potionPanel, "TOPLEFT", 12, -14)
    itemHeader:SetText("Auto Item Macros (Min/Max per macro):")

    local rescanBtn = CreateFrame("Button", nil, potionPanel, "UIPanelButtonTemplate")
    rescanBtn:SetSize(84, 20)
    rescanBtn:SetPoint("TOPRIGHT", potionPanel, "TOPRIGHT", -10, -11)
    rescanBtn:SetText("Rescan")
    rescanBtn:SetScript("OnClick", function()
        if MM.SyncItemMacros then
            MM:SyncItemMacros(true)
        end
    end)

    local addRuleBtn = CreateFrame("Button", nil, potionPanel, "UIPanelButtonTemplate")
    addRuleBtn:SetSize(96, 20)
    addRuleBtn:SetPoint("RIGHT", rescanBtn, "LEFT", -4, 0)
    addRuleBtn:SetText("+ Custom Rule")
    addRuleBtn:SetScript("OnClick", function()
        local newRule = MM:AddCustomItemRule()
        if newRule then
            MM:RefreshItemSettingsList()
            MM:OpenItemRuleDialog(newRule)
        end
    end)

    local itemScroll = CreateFrame("ScrollFrame", "MacromindItemRulesScrollFrame", potionPanel, "UIPanelScrollFrameTemplate")
    itemScroll:SetPoint("TOPLEFT", potionPanel, "TOPLEFT", 10, -36)
    itemScroll:SetPoint("BOTTOMRIGHT", potionPanel, "BOTTOMRIGHT", -30, 10)

    local itemScrollChild = CreateFrame("Frame", nil, itemScroll)
    itemScrollChild:SetWidth(328)
    itemScrollChild:SetHeight(1)
    itemScroll:SetScrollChild(itemScrollChild)

    f.itemScroll = itemScroll
    f.itemScrollChild = itemScrollChild
    f.itemRuleRows = {}

    -- ========================================================
    -- Tab 3: Macro Helper (Full WoW Macro Editor + Builder)
    -- ========================================================
    f.mhScope = "character"
    f.mhSelectedIndex = nil
    f.mhMacroRows = {}

    local mhAccountBtn = CreateFrame("Button", nil, macroPanel, "UIPanelButtonTemplate")
    mhAccountBtn:SetSize(84, 20)
    mhAccountBtn:SetPoint("TOPLEFT", macroPanel, "TOPLEFT", 10, -10)
    mhAccountBtn:SetText("Account")
    f.mhAccountBtn = mhAccountBtn

    local mhCharBtn = CreateFrame("Button", nil, macroPanel, "UIPanelButtonTemplate")
    mhCharBtn:SetSize(84, 20)
    mhCharBtn:SetPoint("LEFT", mhAccountBtn, "RIGHT", 4, 0)
    mhCharBtn:SetText("Character")
    f.mhCharBtn = mhCharBtn

    local mhNewBtn = CreateFrame("Button", nil, macroPanel, "UIPanelButtonTemplate")
    mhNewBtn:SetSize(56, 20)
    mhNewBtn:SetPoint("LEFT", mhCharBtn, "RIGHT", 6, 0)
    mhNewBtn:SetText("+ New")

    local mhBuilderBtn = CreateFrame("Button", nil, macroPanel, "UIPanelButtonTemplate")
    mhBuilderBtn:SetSize(112, 20)
    mhBuilderBtn:SetPoint("TOPRIGHT", macroPanel, "TOPRIGHT", -10, -10)
    mhBuilderBtn:SetText("Macro Builder >")

    -- Left list of existing WoW macros
    local mhListBg = CreateFrame("Frame", nil, macroPanel, "BackdropTemplate")
    mhListBg:SetPoint("TOPLEFT", macroPanel, "TOPLEFT", 10, -36)
    mhListBg:SetPoint("BOTTOMLEFT", macroPanel, "BOTTOMLEFT", 10, 10)
    mhListBg:SetWidth(148)
    ApplyBackdrop(mhListBg, 0.04, 0.05, 0.06, 0.95, 0.25, 0.30, 0.36, 0.9, true)

    local mhScroll = CreateFrame("ScrollFrame", "MacromindMacroListScrollFrame", mhListBg, "UIPanelScrollFrameTemplate")
    mhScroll:SetPoint("TOPLEFT", mhListBg, "TOPLEFT", 4, -4)
    mhScroll:SetPoint("BOTTOMRIGHT", mhListBg, "BOTTOMRIGHT", -24, 4)

    local mhScrollChild = CreateFrame("Frame", nil, mhScroll)
    mhScrollChild:SetWidth(116)
    mhScrollChild:SetHeight(1)
    mhScroll:SetScrollChild(mhScrollChild)
    f.mhScroll = mhScroll
    f.mhScrollChild = mhScrollChild

    -- Right editor pane
    local mhEditor = CreateFrame("Frame", nil, macroPanel)
    mhEditor:SetPoint("TOPLEFT", mhListBg, "TOPRIGHT", 10, 0)
    mhEditor:SetPoint("BOTTOMRIGHT", macroPanel, "BOTTOMRIGHT", -10, 10)

    local mhNameLabel = mhEditor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mhNameLabel:SetPoint("TOPLEFT", mhEditor, "TOPLEFT", 0, -2)
    mhNameLabel:SetText("Macro Name (max 16):")

    local mhNameBox = CreateFrame("EditBox", nil, mhEditor, "InputBoxTemplate")
    mhNameBox:SetSize(232, 20)
    mhNameBox:SetPoint("TOPLEFT", mhNameLabel, "BOTTOMLEFT", 4, -3)
    mhNameBox:SetAutoFocus(false)
    mhNameBox:SetMaxLetters(MM.MAX_MACRO_NAME)
    mhNameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.mhNameBox = mhNameBox

    local mhIconLabel = mhEditor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mhIconLabel:SetPoint("TOPLEFT", mhNameBox, "BOTTOMLEFT", -4, -8)
    mhIconLabel:SetText("Icon:")

    local mhIconPreview = mhEditor:CreateTexture(nil, "ARTWORK")
    mhIconPreview:SetSize(22, 22)
    mhIconPreview:SetPoint("TOPLEFT", mhIconLabel, "BOTTOMLEFT", 0, -4)
    mhIconPreview:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.mhIconPreview = mhIconPreview

    local mhIconBox = CreateFrame("EditBox", nil, mhEditor, "InputBoxTemplate")
    mhIconBox:SetSize(126, 20)
    mhIconBox:SetPoint("LEFT", mhIconPreview, "RIGHT", 8, 0)
    mhIconBox:SetAutoFocus(false)
    mhIconBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    mhIconBox:SetScript("OnTextChanged", function(self)
        mhIconPreview:SetTexture(MM:ResolveIconTexture(self:GetText()))
    end)
    f.mhIconBox = mhIconBox

    local mhIconPickBtn = CreateFrame("Button", nil, mhEditor, "UIPanelButtonTemplate")
    mhIconPickBtn:SetSize(48, 20)
    mhIconPickBtn:SetPoint("LEFT", mhIconBox, "RIGHT", 5, 0)
    mhIconPickBtn:SetText("Pick...")
    mhIconPickBtn:SetScript("OnClick", function()
        MM:OpenIconPicker(f, function(chosenIcon)
            mhIconBox:SetText(tostring(chosenIcon))
        end, "item")
    end)

    local mhIconAutoBtn = CreateFrame("Button", nil, mhEditor, "UIPanelButtonTemplate")
    mhIconAutoBtn:SetSize(24, 20)
    mhIconAutoBtn:SetPoint("LEFT", mhIconPickBtn, "RIGHT", 4, 0)
    mhIconAutoBtn:SetText("?")
    mhIconAutoBtn:SetScript("OnClick", function()
        mhIconBox:SetText("INV_MISC_QUESTIONMARK")
    end)

    local mhBodyLabel = mhEditor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mhBodyLabel:SetPoint("TOPLEFT", mhIconPreview, "BOTTOMLEFT", 0, -8)
    mhBodyLabel:SetText("Macro Body:")

    local mhCharCount = mhEditor:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    mhCharCount:SetPoint("TOPRIGHT", mhEditor, "TOPRIGHT", -2, -98)
    mhCharCount:SetText("0 / 255")
    f.mhCharCount = mhCharCount

    local mhBodyContainer, mhBodyBox = CreateMultilineBox(mhEditor, 238, 128, MM.MAX_MACRO_BODY)
    mhBodyContainer:SetPoint("TOPLEFT", mhBodyLabel, "BOTTOMLEFT", 0, -4)
    mhBodyBox:HookScript("OnCursorChanged", function(self)
        self.lastCursorPos = self:GetCursorPosition()
    end)
    mhBodyBox:HookScript("OnEditFocusLost", function(self)
        self.lastCursorPos = self:GetCursorPosition()
    end)
    mhBodyBox:HookScript("OnTextChanged", function(self)
        local len = #(self:GetText() or "")
        mhCharCount:SetText(len .. " / " .. MM.MAX_MACRO_BODY)
    end)
    f.mhBodyBox = mhBodyBox

    mhBuilderBtn:SetScript("OnClick", function()
        MM:TogglePlaceholderPopup(f, mhBodyBox, "macro")
    end)
    mhBuilderBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Open Macro Builder with Quick Templates, Commands, & Conditionals", 1, 1, 1)
        GameTooltip:Show()
    end)
    mhBuilderBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Editor Action Buttons
    local mhSaveBtn = CreateFrame("Button", nil, mhEditor, "UIPanelButtonTemplate")
    mhSaveBtn:SetSize(86, 22)
    mhSaveBtn:SetPoint("BOTTOMLEFT", mhEditor, "BOTTOMLEFT", 0, 2)
    mhSaveBtn:SetText("Save Macro")

    local mhDragBtn = CreateFrame("Button", nil, mhEditor, "UIPanelButtonTemplate")
    mhDragBtn:SetSize(64, 22)
    mhDragBtn:SetPoint("LEFT", mhSaveBtn, "RIGHT", 6, 0)
    mhDragBtn:SetText("Pickup")
    mhDragBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText("Pick up this macro to place it onto a WoW action bar", 1, 1, 1)
        GameTooltip:Show()
    end)
    mhDragBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    f.mhDragBtn = mhDragBtn

    local mhDeleteBtn = CreateFrame("Button", nil, mhEditor, "UIPanelButtonTemplate")
    mhDeleteBtn:SetSize(68, 22)
    mhDeleteBtn:SetPoint("BOTTOMRIGHT", mhEditor, "BOTTOMRIGHT", -2, 2)
    mhDeleteBtn:SetText("Delete")
    f.mhDeleteBtn = mhDeleteBtn

    local function ClearMacroHelperEditor()
        f.mhSelectedIndex = nil
        mhNameBox:SetText("")
        mhIconBox:SetText("INV_MISC_QUESTIONMARK")
        mhIconPreview:SetTexture(MM:ResolveIconTexture("INV_MISC_QUESTIONMARK"))
        mhBodyBox:SetText("")
        mhBodyBox.lastCursorPos = nil
        mhCharCount:SetText("0 / " .. MM.MAX_MACRO_BODY)
        mhDeleteBtn:Disable()
        mhDragBtn:Disable()
    end
    f.ClearMacroHelperEditor = ClearMacroHelperEditor

    local function LoadMacroIntoEditor(macroIndex)
        local name, iconTex, body = GetMacroInfo(macroIndex)
        if not name then
            ClearMacroHelperEditor()
            return
        end
        f.mhSelectedIndex = macroIndex
        mhNameBox:SetText(name or "")
        mhIconBox:SetText(tostring(iconTex or "INV_MISC_QUESTIONMARK"))
        mhIconPreview:SetTexture(MM:ResolveIconTexture(iconTex or "INV_MISC_QUESTIONMARK"))
        mhBodyBox:SetText(body or "")
        mhBodyBox.lastCursorPos = nil
        mhCharCount:SetText(#(body or "") .. " / " .. MM.MAX_MACRO_BODY)
        mhDeleteBtn:Enable()
        mhDragBtn:Enable()
    end
    f.LoadMacroIntoEditor = LoadMacroIntoEditor

    mhAccountBtn:SetScript("OnClick", function()
        f.mhScope = "account"
        ClearMacroHelperEditor()
        MM:RefreshMacroHelperList()
    end)

    mhCharBtn:SetScript("OnClick", function()
        f.mhScope = "character"
        ClearMacroHelperEditor()
        MM:RefreshMacroHelperList()
    end)

    mhNewBtn:SetScript("OnClick", function()
        ClearMacroHelperEditor()
        MM:RefreshMacroHelperList()
        mhNameBox:SetFocus()
    end)

    mhDragBtn:SetScript("OnClick", function()
        if InCombatLockdown() then
            MM:Print("Cannot pick up macros while in combat.")
            return
        end
        if f.mhSelectedIndex then
            PickupMacro(f.mhSelectedIndex)
        end
    end)

    mhDeleteBtn:SetScript("OnClick", function()
        if InCombatLockdown() then
            MM:Print("Cannot delete macros while in combat.")
            return
        end
        if not f.mhSelectedIndex then
            return
        end
        local name = GetMacroInfo(f.mhSelectedIndex)
        MM.isSyncingMacro = true
        pcall(DeleteMacro, f.mhSelectedIndex)
        MM.isSyncingMacro = false
        ClearMacroHelperEditor()
        MM:RefreshMacroHelperList()
        MM:RefreshUI()
        if name then
            MM:Print("Deleted macro '" .. name .. "'.")
        end
    end)

    mhSaveBtn:SetScript("OnClick", function()
        if InCombatLockdown() then
            MM:Print("Cannot save macros while in combat.")
            return
        end
        local name = MM:Trim(mhNameBox:GetText() or "")
        if name == "" then
            MM:Print("Please enter a macro name first.")
            mhNameBox:SetFocus()
            return
        end
        if #name > MM.MAX_MACRO_NAME then
            name = name:sub(1, MM.MAX_MACRO_NAME)
        end
        local icon = MM:NormalizeIconForAPI(mhIconBox:GetText())
        local body = mhBodyBox:GetText() or ""
        if #body > MM.MAX_MACRO_BODY then
            body = body:sub(1, MM.MAX_MACRO_BODY)
        end

        MM.isSyncingMacro = true
        local ok, resultOrErr = pcall(function()
            if f.mhSelectedIndex and GetMacroInfo(f.mhSelectedIndex) then
                return EditMacro(f.mhSelectedIndex, name, icon, body)
            else
                local perChar = (f.mhScope == "character")
                local numGlobal, numChar = GetNumMacros()
                local maxGlobal = _G.MAX_ACCOUNT_MACROS or 120
                local maxChar = _G.MAX_CHARACTER_MACROS or 18
                if perChar and (numChar or 0) >= maxChar then
                    error("Character macro tab is full (" .. maxChar .. "/" .. maxChar .. ").")
                elseif not perChar and (numGlobal or 0) >= maxGlobal then
                    error("Account macro tab is full (" .. maxGlobal .. "/" .. maxGlobal .. ").")
                end
                return CreateMacro(name, icon, body, perChar)
            end
        end)
        MM.isSyncingMacro = false

        if not ok then
            MM:Print("Failed to save macro: " .. tostring(resultOrErr))
            return
        end

        if type(resultOrErr) == "number" then
            f.mhSelectedIndex = resultOrErr
        end
        MM:RefreshMacroHelperList()
        if f.mhSelectedIndex then
            LoadMacroIntoEditor(f.mhSelectedIndex)
        end
        MM:RefreshUI()
        MM:Print("Saved macro '" .. name .. "'.")
    end)

    ClearMacroHelperEditor()

    -- ========================================================
    -- Shared Footer Buttons
    -- ========================================================
    local resetDefaultsBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    resetDefaultsBtn:SetSize(112, 24)
    resetDefaultsBtn:SetPoint("BOTTOMLEFT", 12, 12)
    resetDefaultsBtn:SetText("Reset Defaults")
    resetDefaultsBtn:SetScript("OnClick", function()
        f.tplBox:SetText(MM.DEFAULT_TEMPLATE)
        f.iconBox:SetText(MM.DEFAULT_ICON)
    end)

    local cancelBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancelBtn:SetSize(74, 24)
    cancelBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    local saveBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    saveBtn:SetSize(74, 24)
    saveBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -6, 0)
    saveBtn:SetText("Save")
    saveBtn:SetScript("OnClick", function()
        local newTpl = MM:Trim(f.tplBox:GetText() or "")
        if newTpl == "" then
            newTpl = MM.DEFAULT_TEMPLATE
        end
        local newIcon = MM:Trim(f.iconBox:GetText() or "")
        if newIcon == "" then
            newIcon = MM.DEFAULT_ICON
        end
        MM.db.globalTemplate = newTpl
        MM.db.defaultIcon = newIcon
        MM.db.window.locked = f.lockCheck:GetChecked() and true or false
        MM:UpdateLockButton()
        if MM.SyncItemMacros then
            MM:SyncItemMacros(false, true)
        end
        MM:RefreshUI()
        MM:Print("Settings saved.")
        f:Hide()
    end)

    -- ========================================================
    -- Tab 4: Graphics Helper
    -- ========================================================
    local gfxHeader = graphicsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    gfxHeader:SetPoint("TOPLEFT", graphicsPanel, "TOPLEFT", 12, -12)
    gfxHeader:SetText("Graphics Helper Macros")

    local gfxSub = graphicsPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    gfxSub:SetPoint("TOPLEFT", gfxHeader, "BOTTOMLEFT", 0, -4)
    gfxSub:SetPoint("RIGHT", graphicsPanel, "RIGHT", -12, 0)
    gfxSub:SetJustifyH("LEFT")
    gfxSub:SetText("Create ready-to-use graphics macros or pick them up directly onto your action bars.")

    -- Card 1: Ground Clutter Toggle
    local clutterCard = CreateFrame("Frame", nil, graphicsPanel, "BackdropTemplate")
    clutterCard:SetPoint("TOPLEFT", gfxSub, "BOTTOMLEFT", 0, -10)
    clutterCard:SetPoint("RIGHT", graphicsPanel, "RIGHT", -12, 0)
    clutterCard:SetHeight(112)
    ApplyBackdrop(clutterCard, 0.09, 0.11, 0.14, 0.95, 0.28, 0.34, 0.42, 0.9, true)

    local clutterTitle = clutterCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    clutterTitle:SetPoint("TOPLEFT", clutterCard, "TOPLEFT", 10, -8)
    clutterTitle:SetText("|cff66CCFFGround Clutter Toggle|r  |cff888888(" .. MM.GRAPHICS_CLUTTER_MACRO_NAME .. ")|r")

    local clutterStatus = clutterCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    clutterStatus:SetPoint("TOPRIGHT", clutterCard, "TOPRIGHT", -10, -9)
    clutterStatus:SetJustifyH("RIGHT")
    f.gfxClutterStatus = clutterStatus

    local clutterDesc = clutterCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    clutterDesc:SetPoint("TOPLEFT", clutterTitle, "BOTTOMLEFT", 0, -6)
    clutterDesc:SetPoint("RIGHT", clutterCard, "RIGHT", -10, 0)
    clutterDesc:SetJustifyH("LEFT")
    clutterDesc:SetWordWrap(true)
    clutterDesc:SetText("Toggles groundEffectDensity and groundEffectDist between your current values and minimum (16 / 1) to make herbs, ores, and ground objects easier to spot.")

    local clutterSyncBtn = CreateFrame("Button", nil, clutterCard, "UIPanelButtonTemplate")
    clutterSyncBtn:SetSize(116, 22)
    clutterSyncBtn:SetPoint("BOTTOMLEFT", clutterCard, "BOTTOMLEFT", 10, 10)
    clutterSyncBtn:SetText("Create / Sync")
    clutterSyncBtn:SetScript("OnClick", function()
        MM:SyncGraphicsMacro("clutter")
        if MM.RefreshGraphicsHelperUI then MM:RefreshGraphicsHelperUI() end
    end)

    local clutterPickupBtn = CreateFrame("Button", nil, clutterCard, "UIPanelButtonTemplate")
    clutterPickupBtn:SetSize(80, 22)
    clutterPickupBtn:SetPoint("LEFT", clutterSyncBtn, "RIGHT", 6, 0)
    clutterPickupBtn:SetText("Pick Up")
    clutterPickupBtn:SetScript("OnClick", function()
        MM:PickupGraphicsMacro("clutter")
    end)

    local clutterToggleBtn = CreateFrame("Button", nil, clutterCard, "UIPanelButtonTemplate")
    clutterToggleBtn:SetSize(92, 22)
    clutterToggleBtn:SetPoint("LEFT", clutterPickupBtn, "RIGHT", 6, 0)
    clutterToggleBtn:SetText("Toggle Now")
    clutterToggleBtn:SetScript("OnClick", function()
        MM:ToggleGroundClutter()
    end)

    -- Card 2: Above-Max Graphics
    local ultraCard = CreateFrame("Frame", nil, graphicsPanel, "BackdropTemplate")
    ultraCard:SetPoint("TOPLEFT", clutterCard, "BOTTOMLEFT", 0, -10)
    ultraCard:SetPoint("RIGHT", graphicsPanel, "RIGHT", -12, 0)
    ultraCard:SetHeight(128)
    ApplyBackdrop(ultraCard, 0.09, 0.11, 0.14, 0.95, 0.28, 0.34, 0.42, 0.9, true)

    local ultraTitle = ultraCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ultraTitle:SetPoint("TOPLEFT", ultraCard, "TOPLEFT", 10, -8)
    ultraTitle:SetText("|cffFFCC44Above-Max Graphics|r  |cff888888(" .. MM.GRAPHICS_ULTRA_MACRO_NAME .. ")|r")

    local ultraDesc = ultraCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ultraDesc:SetPoint("TOPLEFT", ultraTitle, "BOTTOMLEFT", 0, -6)
    ultraDesc:SetPoint("RIGHT", ultraCard, "RIGHT", -10, 0)
    ultraDesc:SetJustifyH("LEFT")
    ultraDesc:SetWordWrap(true)
    ultraDesc:SetText("Pushes graphics CVars above UI maximums: groundEffectDensity=256, groundEffectFade=370, groundEffectDist=500, lodObjectFadeScale=200, lodObjectCullSize=8, terrainLodDist=1000, ResampleAlwaysSharpen=1, reflectionMode=3, weatherdensity=3.")

    local ultraSyncBtn = CreateFrame("Button", nil, ultraCard, "UIPanelButtonTemplate")
    ultraSyncBtn:SetSize(116, 22)
    ultraSyncBtn:SetPoint("BOTTOMLEFT", ultraCard, "BOTTOMLEFT", 10, 10)
    ultraSyncBtn:SetText("Create / Sync")
    ultraSyncBtn:SetScript("OnClick", function()
        MM:SyncGraphicsMacro("ultra")
        if MM.RefreshGraphicsHelperUI then MM:RefreshGraphicsHelperUI() end
    end)

    local ultraPickupBtn = CreateFrame("Button", nil, ultraCard, "UIPanelButtonTemplate")
    ultraPickupBtn:SetSize(80, 22)
    ultraPickupBtn:SetPoint("LEFT", ultraSyncBtn, "RIGHT", 6, 0)
    ultraPickupBtn:SetText("Pick Up")
    ultraPickupBtn:SetScript("OnClick", function()
        MM:PickupGraphicsMacro("ultra")
    end)

    local ultraApplyBtn = CreateFrame("Button", nil, ultraCard, "UIPanelButtonTemplate")
    ultraApplyBtn:SetSize(92, 22)
    ultraApplyBtn:SetPoint("LEFT", ultraPickupBtn, "RIGHT", 6, 0)
    ultraApplyBtn:SetText("Apply Now")
    ultraApplyBtn:SetScript("OnClick", function()
        MM:ApplyAboveMaxGraphics()
    end)

    -- Live CVar readout
    local gfxReadout = graphicsPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    gfxReadout:SetPoint("TOPLEFT", ultraCard, "BOTTOMLEFT", 4, -10)
    gfxReadout:SetPoint("RIGHT", graphicsPanel, "RIGHT", -12, 0)
    gfxReadout:SetJustifyH("LEFT")
    f.gfxReadout = gfxReadout

    SetActiveTab("target")
    self.settingsFrame = f
end

function MM:RefreshGraphicsHelperUI()
    local f = self.settingsFrame
    if not f then return end

    local density, dist = self:GetCurrentGroundClutterCVars()
    local isMin = self.db and self.db.graphics and self.db.graphics.groundClutterMinimized

    if f.gfxClutterStatus then
        if isMin then
            f.gfxClutterStatus:SetText("|cffFFCC33Minimized|r")
        else
            f.gfxClutterStatus:SetText("|cff33FF66Normal|r")
        end
    end

    if f.gfxReadout then
        f.gfxReadout:SetText(string.format(
            "Current CVars:  groundEffectDensity = %d   |   groundEffectDist = %d",
            density, dist
        ))
    end
end

function MM:RefreshItemSettingsList()
    local f = self.settingsFrame
    if not f or not f.itemScrollChild or not self.db or not self.db.items then
        return
    end

    local child = f.itemScrollChild
    f.itemGroupHeaders = f.itemGroupHeaders or {}
    local headers = f.itemGroupHeaders
    local rows = f.itemRuleRows
    local rules = self.db.items

    local collapsedMap = self.db.itemGroupCollapsed
    if type(collapsedMap) ~= "table" then
        collapsedMap = {}
        self.db.itemGroupCollapsed = collapsedMap
    end

    local _, playerClass = UnitClass and UnitClass("player")

    -- Group rules by class subcategory
    local grouped = {}
    for _, rule in ipairs(rules) do
        local gid = self.GetItemRuleClassGroup and self:GetItemRuleClassGroup(rule) or "GENERAL"
        grouped[gid] = grouped[gid] or {}
        grouped[gid][#grouped[gid] + 1] = rule
    end

    -- Include Soul Shard Trimmer as a Warlock subcategory entry
    grouped["WARLOCK"] = grouped["WARLOCK"] or {}
    grouped["WARLOCK"][#grouped["WARLOCK"] + 1] = {
        isShardTrimmer = true,
        enabled = self.db.shardTrimmer and self.db.shardTrimmer.enabled and true or false,
    }

    local groups = self.ITEM_CLASS_GROUPS or {
        { id = "GENERAL", label = "General", color = { 0.82, 0.86, 0.92 } },
    }

    local headerH = 22
    local rowH = 28
    local rowGap = 4
    local groupGap = 6
    local yOffset = 0
    local headerIdx = 0
    local rowIdx = 0

    for _, grp in ipairs(groups) do
        local grpRules = grouped[grp.id]
        if grpRules and #grpRules > 0 then
            headerIdx = headerIdx + 1
            local hdr = headers[headerIdx]
            if not hdr then
                hdr = CreateFrame("Button", nil, child, "BackdropTemplate")
                hdr:SetHeight(headerH)
                ApplyBackdrop(hdr, 0.14, 0.17, 0.22, 0.95, 0.30, 0.35, 0.42, 0.9, true)

                local hl = hdr:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints(hdr)
                hl:SetColorTexture(1, 1, 1, 0.08)

                local toggleText = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                toggleText:SetPoint("LEFT", hdr, "LEFT", 6, 0)
                toggleText:SetWidth(18)
                toggleText:SetJustifyH("LEFT")
                hdr.toggleText = toggleText

                local titleText = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                titleText:SetPoint("LEFT", toggleText, "RIGHT", 2, 0)
                titleText:SetJustifyH("LEFT")
                hdr.titleText = titleText

                local countText = hdr:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                countText:SetPoint("RIGHT", hdr, "RIGHT", -8, 0)
                countText:SetJustifyH("RIGHT")
                hdr.countText = countText

                headers[headerIdx] = hdr
            end

            -- Default: General, the player's own class, and learned professions start expanded
            local isCollapsed = collapsedMap[grp.id]
            if isCollapsed == nil then
                local isOwnEng = (grp.id == "ENGINEERING") and self.PlayerHasEngineering and self:PlayerHasEngineering()
                local isOwnEnch = (grp.id == "ENCHANTING") and self.PlayerHasEnchanting and self:PlayerHasEnchanting()
                isCollapsed = (grp.id ~= "GENERAL") and (grp.id ~= playerClass) and (not isOwnEng) and (not isOwnEnch)
            end

            local activeCount = 0
            for _, r in ipairs(grpRules) do
                if r.enabled then
                    activeCount = activeCount + 1
                end
            end

            hdr:ClearAllPoints()
            hdr:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -yOffset)
            hdr:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -yOffset)
            hdr.toggleText:SetText(isCollapsed and "[+]" or "[-]")
            hdr.toggleText:SetTextColor(0.75, 0.80, 0.88)

            local c = grp.color or { 0.85, 0.85, 0.85 }
            hdr.titleText:SetText(grp.label)
            hdr.titleText:SetTextColor(c[1], c[2], c[3])

            if activeCount > 0 then
                hdr.countText:SetText(string.format("|cff33ff66%d|r / %d active", activeCount, #grpRules))
            else
                hdr.countText:SetText(string.format("0 / %d active", #grpRules))
            end

            local groupId = grp.id
            hdr:SetScript("OnClick", function()
                collapsedMap[groupId] = not isCollapsed
                MM:RefreshItemSettingsList()
            end)
            hdr:Show()

            yOffset = yOffset + headerH + rowGap

            if not isCollapsed then
                for _, rule in ipairs(grpRules) do
                    rowIdx = rowIdx + 1
                    local row = rows[rowIdx]
                    if not row then
                        row = CreateFrame("Frame", nil, child, "BackdropTemplate")
                        row:SetHeight(rowH)
                        ApplyBackdrop(row, 0.10, 0.12, 0.16, 0.95, 0.25, 0.30, 0.36, 0.85, true)

                        local chk = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
                        chk:SetSize(22, 22)
                        chk:SetPoint("LEFT", row, "LEFT", 4, 0)
                        row.chk = chk

                        local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        label:SetPoint("LEFT", chk, "RIGHT", 4, 0)
                        label:SetJustifyH("LEFT")
                        label:SetWordWrap(false)
                        row.label = label

                        local delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                        delBtn:SetSize(22, 20)
                        delBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                        delBtn:SetText("X")
                        row.delBtn = delBtn

                        local editBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                        editBtn:SetSize(38, 20)
                        editBtn:SetText("Edit")
                        row.editBtn = editBtn

                        local orderBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
                        orderBtn:SetSize(36, 20)
                        row.orderBtn = orderBtn

                        local macroText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                        macroText:SetJustifyH("RIGHT")
                        macroText:SetWordWrap(false)
                        row.macroText = macroText

                        rows[rowIdx] = row
                    end

                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", child, "TOPLEFT", 8, -yOffset)
                    row:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -yOffset)

                    if rule.isShardTrimmer then
                        row.chk:SetChecked(self.db.shardTrimmer and self.db.shardTrimmer.enabled and true or false)
                        row.chk:SetScript("OnClick", function(selfChk)
                            if InCombatLockdown() then
                                selfChk:SetChecked(MM.db.shardTrimmer.enabled and true or false)
                                MM:Print("Cannot toggle the Soul Shard Trimmer while in combat.")
                                return
                            end
                            MM.db.shardTrimmer.enabled = selfChk:GetChecked() and true or false
                            MM:RefreshUI()
                            MM:RefreshItemSettingsList()
                        end)

                        row.label:SetText("Soul Shard Trimmer")
                        row.macroText:SetText("/mm trimshards")

                        row.delBtn:Hide()
                        row.orderBtn:Hide()
                        row.editBtn:ClearAllPoints()
                        row.editBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                        row.editBtn:SetText("Trim")
                        row.editBtn:SetScript("OnClick", function()
                            if MM.TrimExcessSoulShard then
                                MM:TrimExcessSoulShard(false)
                            end
                        end)

                        row.macroText:ClearAllPoints()
                        row.macroText:SetPoint("RIGHT", row.editBtn, "LEFT", -6, 0)
                        row.label:SetPoint("RIGHT", row.macroText, "LEFT", -6, 0)
                    else
                        row.chk:SetChecked(rule.enabled and true or false)
                        row.chk:SetScript("OnClick", function(selfChk)
                            if InCombatLockdown() then
                                selfChk:SetChecked(rule.enabled and true or false)
                                MM:Print("Cannot toggle item macros while in combat.")
                                return
                            end
                            rule.enabled = selfChk:GetChecked() and true or false
                            MM:SyncItemMacros()
                            MM:RefreshUI()
                            MM:RefreshItemSettingsList()
                        end)

                        row.label:SetText(self:GetRuleSummaryLabel(rule))
                        row.macroText:SetText(rule.macroName or "")

                        row.editBtn:ClearAllPoints()
                        row.editBtn:SetText("Edit")
                        if rule.builtin then
                            row.delBtn:Hide()
                            row.editBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                        else
                            row.delBtn:Show()
                            row.delBtn:SetScript("OnClick", function()
                                if MM:RemoveCustomItemRule(rule.id) then
                                    MM:RefreshItemSettingsList()
                                end
                            end)
                            row.editBtn:SetPoint("RIGHT", row.delBtn, "LEFT", -3, 0)
                        end

                        row.editBtn:SetScript("OnClick", function()
                            MM:OpenItemRuleDialog(rule)
                        end)

                        row.orderBtn:ClearAllPoints()
                        row.orderBtn:SetPoint("RIGHT", row.editBtn, "LEFT", -3, 0)
                        row.orderBtn:SetText(rule.highestFirst and "|cffFFCC44Max|r" or "|cff66CCFFMin|r")
                        row.orderBtn:SetScript("OnClick", function()
                            if InCombatLockdown() then
                                MM:Print("Cannot change item sort order while in combat.")
                                return
                            end
                            rule.highestFirst = not (rule.highestFirst and true or false)
                            MM:SyncItemMacros()
                            MM:RefreshUI()
                            MM:RefreshItemSettingsList()
                        end)
                        row.orderBtn:SetScript("OnEnter", function(selfBtn)
                            if not GameTooltip then return end
                            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                            if rule.highestFirst then
                                GameTooltip:AddLine("Sort Order: Most -> Least (Max First)", 1, 0.82, 0.25)
                                GameTooltip:AddLine("Uses the strongest/highest-rank item first.", 0.85, 0.85, 0.85)
                            else
                                GameTooltip:AddLine("Sort Order: Least -> Most (Min First)", 0.4, 0.82, 1)
                                GameTooltip:AddLine("Uses the weakest/lowest-rank item first.", 0.85, 0.85, 0.85)
                            end
                            GameTooltip:AddLine("Click to toggle for this macro.", 0.35, 0.95, 0.5)
                            GameTooltip:Show()
                        end)
                        row.orderBtn:SetScript("OnLeave", function()
                            if GameTooltip then GameTooltip:Hide() end
                        end)
                        row.orderBtn:Show()

                        row.macroText:ClearAllPoints()
                        row.macroText:SetPoint("RIGHT", row.orderBtn, "LEFT", -6, 0)
                        row.label:SetPoint("RIGHT", row.macroText, "LEFT", -6, 0)
                    end

                    row:Show()
                    yOffset = yOffset + rowH + rowGap
                end
            end

            yOffset = yOffset + groupGap
        end
    end

    for i = headerIdx + 1, #headers do
        headers[i]:Hide()
    end
    for i = rowIdx + 1, #rows do
        rows[i]:Hide()
    end

    child:SetHeight(math.max(1, yOffset + 4))
    f.itemScroll:UpdateScrollChildRect()
end

function MM:OpenSettingsDialog()
    if not self.settingsFrame or not self.db then
        return
    end
    local icon = self:GetDefaultIcon()
    self.settingsFrame.tplBox:SetText(self.db.globalTemplate or self.DEFAULT_TEMPLATE)
    self.settingsFrame.tplBox.lastCursorPos = nil
    self.settingsFrame.iconBox:SetText(icon)
    self.settingsFrame.iconPreview:SetTexture(self:ResolveIconTexture(icon))
    self.settingsFrame.lockCheck:SetChecked(self.db.window.locked)
    self:RefreshItemSettingsList()
    if self.RefreshGraphicsHelperUI then
        self:RefreshGraphicsHelperUI()
    end
    if self.RefreshMacroHelperList then
        self:RefreshMacroHelperList()
    end
    self.settingsFrame:Show()
end

function MM:RefreshMacroHelperList()
    local f = self.settingsFrame
    if not f or not f.mhScrollChild then
        return
    end

    local numGlobal, numChar = GetNumMacros()
    numGlobal = numGlobal or 0
    numChar = numChar or 0
    local maxAccount = _G.MAX_ACCOUNT_MACROS or 120

    local isChar = (f.mhScope == "character")
    if isChar then
        f.mhAccountBtn:Enable()
        f.mhCharBtn:Disable()
    else
        f.mhAccountBtn:Disable()
        f.mhCharBtn:Enable()
    end
    f.mhAccountBtn:SetText("Acct (" .. numGlobal .. ")")
    f.mhCharBtn:SetText("Char (" .. numChar .. ")")

    local startIdx = isChar and (maxAccount + 1) or 1
    local count = isChar and numChar or numGlobal

    local child = f.mhScrollChild
    local rows = f.mhMacroRows
    local rowH = 22
    local rowGap = 2

    for i = 1, math.max(#rows, count) do
        local row = rows[i]
        if i <= count then
            local macroIdx = startIdx + i - 1
            local name, iconTex = GetMacroInfo(macroIdx)
            if not row then
                row = CreateFrame("Button", nil, child, "BackdropTemplate")
                row:SetHeight(rowH)
                row:RegisterForDrag("LeftButton")
                ApplyBackdrop(row, 0.09, 0.11, 0.14, 0.95, 0.22, 0.26, 0.32, 0.75, true)

                local hl = row:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints(row)
                hl:SetColorTexture(0.35, 0.65, 1.0, 0.20)

                local ic = row:CreateTexture(nil, "ARTWORK")
                ic:SetSize(16, 16)
                ic:SetPoint("LEFT", row, "LEFT", 4, 0)
                ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.ic = ic

                local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                lbl:SetPoint("LEFT", ic, "RIGHT", 5, 0)
                lbl:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                lbl:SetJustifyH("LEFT")
                lbl:SetWordWrap(false)
                row.lbl = lbl

                rows[i] = row
            end

            row.macroIdx = macroIdx
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -((i - 1) * (rowH + rowGap)))
            row:SetPoint("TOPRIGHT", child, "TOPRIGHT", 0, -((i - 1) * (rowH + rowGap)))

            row.ic:SetTexture(self:ResolveIconTexture(iconTex or "INV_MISC_QUESTIONMARK"))
            row.lbl:SetText(name or ("Macro " .. macroIdx))

            if f.mhSelectedIndex == macroIdx then
                row:SetBackdropColor(0.18, 0.26, 0.38, 1.0)
                row:SetBackdropBorderColor(0.35, 0.75, 1.0, 1.0)
            else
                row:SetBackdropColor(0.09, 0.11, 0.14, 0.95)
                row:SetBackdropBorderColor(0.22, 0.26, 0.32, 0.75)
            end

            row:SetScript("OnClick", function()
                f.LoadMacroIntoEditor(macroIdx)
                MM:RefreshMacroHelperList()
            end)
            row:SetScript("OnDragStart", function()
                if not InCombatLockdown() then
                    PickupMacro(macroIdx)
                end
            end)
            row:Show()
        elseif row then
            row:Hide()
        end
    end

    child:SetHeight(math.max(1, count * rowH + math.max(0, count - 1) * rowGap + 4))
    f.mhScroll:UpdateScrollChildRect()
end

-- ============================================================
-- Item Rule Editor Dialog
-- ============================================================
function MM:InitItemRuleDialog()
    local f = CreateFrame("Frame", "MacromindItemRuleFrame", UIParent, "BackdropTemplate")
    f:SetSize(380, 348)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBackdrop(f, 0.07, 0.08, 0.10, 0.98, 0.42, 0.50, 0.62, 0.95)
    f:Hide()
    table.insert(UISpecialFrames, "MacromindItemRuleFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Configure Item Rule")
    f.title = title

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Macro Name
    local nameLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameLabel:SetPoint("TOPLEFT", 14, -42)
    nameLabel:SetText("Macro Name (max 16 chars, synced to /macro):")

    local nameBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    nameBox:SetSize(210, 22)
    nameBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 4, -4)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(MM.MAX_MACRO_NAME)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.nameBox = nameBox

    -- Category selector (clickable cycle button for custom rules; disabled for built-in)
    local catLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    catLabel:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -4, -12)
    catLabel:SetText("Category:")

    local catBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    catBtn:SetSize(160, 22)
    catBtn:SetPoint("LEFT", catLabel, "RIGHT", 10, 0)
    f.catBtn = catBtn

    -- Stat Filter selector (shown for Scroll / Elixir)
    local statLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statLabel:SetPoint("TOPLEFT", catLabel, "BOTTOMLEFT", 0, -16)
    statLabel:SetText("Stat Filter:")
    f.statLabel = statLabel

    local statBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    statBtn:SetSize(160, 22)
    statBtn:SetPoint("LEFT", statLabel, "RIGHT", 10, 0)
    f.statBtn = statBtn

    -- Custom Filter input (shown for Custom category)
    local filterLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    filterLabel:SetPoint("TOPLEFT", catLabel, "BOTTOMLEFT", 0, -14)
    filterLabel:SetText("Name keyword or comma-separated ItemIDs:")
    f.filterLabel = filterLabel

    local filterBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    filterBox:SetSize(344, 22)
    filterBox:SetPoint("TOPLEFT", filterLabel, "BOTTOMLEFT", 4, -4)
    filterBox:SetAutoFocus(false)
    filterBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.filterBox = filterBox

    -- Exclude buff food/drink checkbox (shown for Food / Water)
    local excludeBuffCheck = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    excludeBuffCheck:SetPoint("TOPLEFT", catLabel, "BOTTOMLEFT", -2, -12)
    local excludeBuffLabel = excludeBuffCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    excludeBuffLabel:SetPoint("LEFT", excludeBuffCheck, "RIGHT", 4, 0)
    excludeBuffLabel:SetText("Exclude food/drink that grants buffs (e.g. Well Fed)")
    f.excludeBuffCheck = excludeBuffCheck

    -- Multi-select Well Fed buff type checkboxes (shown for Well Fed Food)
    local buffTypesContainer = CreateFrame("Frame", nil, f)
    buffTypesContainer:SetPoint("TOPLEFT", catLabel, "BOTTOMLEFT", 0, -10)
    buffTypesContainer:SetSize(352, 74)
    buffTypesContainer:Hide()

    local buffTypesHeader = buffTypesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    buffTypesHeader:SetPoint("TOPLEFT", buffTypesContainer, "TOPLEFT", 0, 0)
    buffTypesHeader:SetText("Buff Types (leave all unchecked for Any Buff):")

    f.buffTypeChecks = {}
    for i, bt in ipairs(MM.BUFF_FOOD_TYPES or {}) do
        local col = (i - 1) % 2
        local rowIdx = math.floor((i - 1) / 2)
        local cb = CreateFrame("CheckButton", nil, buffTypesContainer, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("TOPLEFT", buffTypesContainer, "TOPLEFT", col * 172, -(14 + rowIdx * 20))
        local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        lbl:SetText(bt.label)
        f.buffTypeChecks[bt.id] = cb
    end
    f.buffTypesContainer = buffTypesContainer

    -- Sort order checkbox
    local highCheck = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    highCheck:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -196)
    local highLabel = highCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    highLabel:SetPoint("LEFT", highCheck, "RIGHT", 4, 0)
    highLabel:SetText("Use highest-value item first (unchecked = least to max)")
    f.highCheck = highCheck

    -- Icon selector
    local iconLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    iconLabel:SetPoint("TOPLEFT", highCheck, "BOTTOMLEFT", 2, -10)
    iconLabel:SetText("Macro Icon (Auto = active item icon via #showtooltip):")

    local iconPreview = f:CreateTexture(nil, "ARTWORK")
    iconPreview:SetSize(24, 24)
    iconPreview:SetPoint("TOPLEFT", iconLabel, "BOTTOMLEFT", 0, -5)
    iconPreview:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.iconPreview = iconPreview

    local iconBox = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    iconBox:SetSize(192, 22)
    iconBox:SetPoint("LEFT", iconPreview, "RIGHT", 8, 0)
    iconBox:SetAutoFocus(false)
    iconBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    iconBox:SetScript("OnTextChanged", function(self)
        iconPreview:SetTexture(MM:ResolveIconTexture(self:GetText()))
    end)
    f.iconBox = iconBox

    local pickBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    pickBtn:SetSize(52, 22)
    pickBtn:SetPoint("LEFT", iconBox, "RIGHT", 6, 0)
    pickBtn:SetText("Pick...")
    pickBtn:SetScript("OnClick", function()
        local presetType = "item"
        if f.selectedCategory == "health_potion" or f.selectedCategory == "healthstone" then
            presetType = "health"
        elseif f.selectedCategory == "mana_potion" or f.selectedCategory == "mana_gem" then
            presetType = "mana"
        end
        MM:OpenIconPicker(f, function(chosenIcon)
            iconBox:SetText(tostring(chosenIcon))
        end, presetType)
    end)

    local autoBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    autoBtn:SetSize(52, 22)
    autoBtn:SetPoint("LEFT", pickBtn, "RIGHT", 6, 0)
    autoBtn:SetText("Auto")
    autoBtn:SetScript("OnClick", function()
        iconBox:SetText("INV_MISC_QUESTIONMARK")
    end)

    local function RefreshDynamicFields()
        local cat = MM.ITEM_CATEGORY_BY_ID[f.selectedCategory] or MM.ITEM_CATEGORIES[1]
        catBtn:SetText(cat.label)
        if f.editingRule and f.editingRule.builtin then
            catBtn:Disable()
        else
            catBtn:Enable()
        end

        if f.selectedCategory == "scroll" or f.selectedCategory == "elixir" or f.selectedCategory == "poison" or f.selectedCategory == "dynamite" or f.selectedCategory == "bomb" or f.selectedCategory == "weapon_oil" then
            if f.selectedCategory == "poison" then
                statLabel:SetText("Poison Type:")
            elseif f.selectedCategory == "dynamite" or f.selectedCategory == "bomb" then
                statLabel:SetText("Cast Mode:")
            elseif f.selectedCategory == "weapon_oil" then
                statLabel:SetText("Oil Type:")
            else
                statLabel:SetText("Stat Filter:")
            end
            statLabel:Show()
            statBtn:Show()
            statBtn:SetText(MM:GetStatLabel(f.selectedCategory, f.selectedStat or "any"))
            filterLabel:Hide()
            filterBox:Hide()
            excludeBuffCheck:Hide()
            buffTypesContainer:Hide()
        elseif f.selectedCategory == "buff_food" then
            statLabel:Hide()
            statBtn:Hide()
            filterLabel:Hide()
            filterBox:Hide()
            excludeBuffCheck:Hide()
            buffTypesContainer:Show()
        elseif f.selectedCategory == "food" or f.selectedCategory == "water" then
            statLabel:Hide()
            statBtn:Hide()
            filterLabel:Hide()
            filterBox:Hide()
            excludeBuffCheck:Show()
            buffTypesContainer:Hide()
        elseif f.selectedCategory == "custom" then
            statLabel:Hide()
            statBtn:Hide()
            filterLabel:Show()
            filterBox:Show()
            excludeBuffCheck:Hide()
            buffTypesContainer:Hide()
        else
            statLabel:Hide()
            statBtn:Hide()
            filterLabel:Hide()
            filterBox:Hide()
            excludeBuffCheck:Hide()
            buffTypesContainer:Hide()
        end
    end
    f.RefreshDynamicFields = RefreshDynamicFields

    catBtn:SetScript("OnClick", function()
        if f.editingRule and f.editingRule.builtin then
            return
        end
        local nextIdx = 1
        for i, cat in ipairs(MM.ITEM_CATEGORIES) do
            if cat.id == f.selectedCategory then
                nextIdx = (i % #MM.ITEM_CATEGORIES) + 1
                break
            end
        end
        f.selectedCategory = MM.ITEM_CATEGORIES[nextIdx].id
        if f.selectedCategory == "scroll" or f.selectedCategory == "elixir" then
            f.selectedStat = "agility"
        elseif f.selectedCategory == "poison" then
            f.selectedStat = "instant"
        elseif f.selectedCategory == "dynamite" or f.selectedCategory == "bomb" then
            f.selectedStat = "reticle"
        elseif f.selectedCategory == "weapon_oil" then
            f.selectedStat = "wizard"
        elseif f.selectedCategory == "buff_food" then
            f.selectedStat = "any"
        end
        RefreshDynamicFields()
    end)

    statBtn:SetScript("OnClick", function()
        local list
        if f.selectedCategory == "elixir" then
            list = MM.ELIXIR_STATS
        elseif f.selectedCategory == "poison" then
            list = MM.POISON_TYPES
        elseif f.selectedCategory == "dynamite" or f.selectedCategory == "bomb" then
            list = MM.DYNAMITE_MODES
        elseif f.selectedCategory == "weapon_oil" then
            list = MM.OIL_TYPES
        elseif f.selectedCategory == "buff_food" then
            list = MM.BUFF_FOOD_TYPES
        else
            list = MM.SCROLL_STATS
        end
        local nextIdx = 1
        for i, s in ipairs(list) do
            if s.id == f.selectedStat then
                nextIdx = (i % #list) + 1
                break
            end
        end
        f.selectedStat = list[nextIdx].id
        RefreshDynamicFields()
    end)

    local cancelBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancelBtn:SetSize(74, 24)
    cancelBtn:SetPoint("BOTTOMRIGHT", -14, 14)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    local saveBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    saveBtn:SetSize(74, 24)
    saveBtn:SetPoint("RIGHT", cancelBtn, "LEFT", -6, 0)
    saveBtn:SetText("Save")
    saveBtn:SetScript("OnClick", function()
        if InCombatLockdown() then
            MM:Print("Cannot edit item rules while in combat.")
            return
        end
        local rule = f.editingRule
        if not rule then
            f:Hide()
            return
        end

        local prevName = rule.macroName
        rule.macroName = MM:SanitizeMacroName(f.nameBox:GetText(), 1)
        if not rule.builtin then
            rule.category = f.selectedCategory or "custom"
            local cat = MM.ITEM_CATEGORY_BY_ID[rule.category]
            rule.label = (rule.category == "custom") and rule.macroName or (cat and cat.label or rule.macroName)
        end
        rule.stat = f.selectedStat or "any"
        rule.customFilter = MM:Trim(f.filterBox:GetText() or "")
        rule.highestFirst = f.highCheck:GetChecked() and true or false
        rule.excludeBuffItems = (rule.category == "food" or rule.category == "water")
            and (f.excludeBuffCheck:GetChecked() and true or false)
            or false
        if rule.category == "buff_food" then
            local selected = {}
            for buffId, cb in pairs(f.buffTypeChecks or {}) do
                if cb:GetChecked() then
                    selected[buffId] = true
                end
            end
            rule.buffFoodTypes = selected
            rule.stat = "any"
        end
        local newIcon = MM:Trim(f.iconBox:GetText() or "")
        rule.icon = (newIcon ~= "") and newIcon or "INV_MISC_QUESTIONMARK"

        MM:ScanInventoryItems()
        if rule.enabled then
            MM:SyncItemRuleMacro(rule, true, prevName)
        end
        MM:RefreshItemSettingsList()
        MM:RefreshUI()
        f:Hide()
    end)

    self.itemRuleFrame = f
end

function MM:OpenItemRuleDialog(rule)
    if InCombatLockdown() then
        self:Print("Cannot edit item rules while in combat.")
        return
    end
    if not rule or not self.itemRuleFrame then
        return
    end

    local f = self.itemRuleFrame
    f.editingRule = rule
    f.selectedCategory = rule.category or "custom"
    f.selectedStat = rule.stat or "any"
    f.title:SetText("Configure: " .. (rule.label or rule.macroName or "Item Rule"))
    f.nameBox:SetText(rule.macroName or "MM Item")
    f.filterBox:SetText(rule.customFilter or "")
    f.highCheck:SetChecked(rule.highestFirst and true or false)
    f.excludeBuffCheck:SetChecked(rule.excludeBuffItems and true or false)
    local savedTypes = (type(rule.buffFoodTypes) == "table") and rule.buffFoodTypes or {}
    for buffId, cb in pairs(f.buffTypeChecks or {}) do
        cb:SetChecked((savedTypes[buffId] == true) or (rule.stat == buffId))
    end
    local icon = self:GetItemRuleIcon(rule)
    f.iconBox:SetText(icon)
    f.iconPreview:SetTexture(self:ResolveIconTexture(icon))
    f.RefreshDynamicFields()
    f:Show()
end

-- ============================================================
-- Template Placeholders Side Popup
-- ============================================================
local TEMPLATE_PLACEHOLDERS = {
    {
        token = "<TargetName>",
        description = "Replaced with the name of your current target when captured.",
    },
}

local RAID_MARKERS = {
    { id = 8, name = "Skull",    tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
    { id = 7, name = "Cross",    tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_7" },
    { id = 6, name = "Square",   tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_6" },
    { id = 5, name = "Moon",     tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_5" },
    { id = 4, name = "Triangle", tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4" },
    { id = 3, name = "Diamond",  tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3" },
    { id = 2, name = "Circle",   tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_2" },
    { id = 1, name = "Star",     tex = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" },
    { id = 0, name = "Clear",    tex = nil },
}

local MACRO_CONDITIONALS = {
    { key = "exists",     canNegate = true,  desc = "Target exists",              negDesc = "No target selected" },
    { key = "dead",       canNegate = true,  desc = "Target is dead",             negDesc = "Target is alive" },
    { key = "combat",     canNegate = true,  desc = "You are in combat",          negDesc = "You are out of combat" },
    { key = "harm",       canNegate = true,  desc = "Target is hostile",          negDesc = "Target is not hostile" },
    { key = "help",       canNegate = true,  desc = "Target is friendly",         negDesc = "Target is not friendly" },
    { key = "mounted",    canNegate = true,  desc = "You are mounted",            negDesc = "You are not mounted" },
    { key = "stealth",    canNegate = true,  desc = "You are stealthed",          negDesc = "You are not stealthed" },
    { key = "pet",        canNegate = true,  desc = "You have an active pet",     negDesc = "You do not have a pet" },
    { key = "mod:shift",  canNegate = true,  desc = "Shift key is held",          negDesc = "Shift key is not held" },
    { key = "@mouseover", canNegate = false, desc = "Act on your mouseover unit", negDesc = "Act on your mouseover unit" },
    { key = "@focus",     canNegate = false, desc = "Act on your focus target",   negDesc = "Act on your focus target" },
    { key = "@player",    canNegate = false, desc = "Act on yourself",            negDesc = "Act on yourself" },
}

local CONSTANT_COMMAND_GROUPS = {
    {
        name = "Targeting",
        items = {
            { cmd = "/target ",          label = "/target",          desc = "Target nearest unit starting with name" },
            { cmd = "/targetexact ",     label = "/targetexact",     desc = "Target unit matching exact name" },
            { cmd = "/cleartarget",      label = "/cleartarget",     desc = "Clear your current target" },
            { cmd = "/targetlasttarget", label = "/targetlasttarget",desc = "Re-target your previous target" },
            { cmd = "/targetenemy",      label = "/targetenemy",     desc = "Cycle to nearest enemy" },
            { cmd = "/targetfriend",     label = "/targetfriend",    desc = "Cycle to nearest friendly unit" },
            { cmd = "/assist ",          label = "/assist",          desc = "Target your target's target (or <name>)" },
            { cmd = "/focus",            label = "/focus",           desc = "Set your focus target" },
            { cmd = "/clearfocus",       label = "/clearfocus",      desc = "Clear your focus target" },
        },
    },
    {
        name = "Spells & Combat",
        items = {
            { cmd = "/cast ",         label = "/cast",         desc = "Cast a spell (supports conditionals & !Toggle)" },
            { cmd = "/castsequence ", label = "/castsequence", desc = "Cast spells in sequence on repeated presses" },
            { cmd = "/stopcasting",   label = "/stopcasting",  desc = "Interrupt your current spell cast" },
            { cmd = "/startattack",   label = "/startattack",  desc = "Start auto-attacking your target" },
            { cmd = "/stopattack",    label = "/stopattack",   desc = "Stop auto-attacking" },
            { cmd = "/cancelaura ",   label = "/cancelaura",   desc = "Remove a buff or form by name" },
            { cmd = "/cancelform",    label = "/cancelform",   desc = "Leave shapeshift form" },
            { cmd = "/dismount",      label = "/dismount",     desc = "Dismount" },
        },
    },
    {
        name = "Items & Equipment",
        items = {
            { cmd = "/use ",       label = "/use",       desc = "Use item by name, item:<id>, or slot# (13/14)" },
            { cmd = "/equip ",     label = "/equip",     desc = "Equip an item by name" },
            { cmd = "/equipslot ", label = "/equipslot", desc = "Equip an item into a specific slot#" },
        },
    },
    {
        name = "Pet Control",
        items = {
            { cmd = "/petattack",       label = "/petattack",      desc = "Send pet to attack your target" },
            { cmd = "/petfollow",       label = "/petfollow",      desc = "Order pet to follow you" },
            { cmd = "/petstay",         label = "/petstay",        desc = "Order pet to stay in place" },
            { cmd = "/petpassive",      label = "/petpassive",     desc = "Set pet stance to Passive" },
            { cmd = "/petdefensive",    label = "/petdefensive",   desc = "Set pet stance to Defensive" },
            { cmd = "/petaggressive",   label = "/petaggressive",  desc = "Set pet stance to Aggressive" },
            { cmd = "/petautocaston ",  label = "/petautocaston",  desc = "Enable autocast on a pet spell" },
            { cmd = "/petautocastoff ", label = "/petautocastoff", desc = "Disable autocast on a pet spell" },
        },
    },
    {
        name = "Markers, Chat & Utility",
        items = {
            { cmd = "/tm ",        label = "/tm",        desc = "Set (1-8) or clear (0) raid target marker" },
            { cmd = "/wm ",        label = "/wm",        desc = "Place a world marker (1-8)" },
            { cmd = "/cwm ",       label = "/cwm",       desc = "Clear world marker (1-8 or all)" },
            { cmd = "/s ",         label = "/s",         desc = "Send message to Say chat (%t = target)" },
            { cmd = "/y ",         label = "/y",         desc = "Send message to Yell chat" },
            { cmd = "/p ",         label = "/p",         desc = "Send message to Party chat" },
            { cmd = "/ra ",        label = "/ra",        desc = "Send message to Raid chat" },
            { cmd = "/rw ",        label = "/rw",        desc = "Send Raid Warning" },
            { cmd = "/ping",       label = "/ping",      desc = "Ping target or location" },
            { cmd = "/stopmacro ", label = "/stopmacro", desc = "Stop running macro if conditional is true" },
        },
    },
    {
        name = "Display / Meta",
        items = {
            { cmd = "#showtooltip", label = "#showtooltip", desc = "Dynamic icon, cooldown, count, & tooltip" },
            { cmd = "#show",        label = "#show",        desc = "Dynamic icon & cooldown only" },
        },
    },
}

local QUICK_MACRO_TEMPLATES = {
    {
        name = "Mouseover Cast",
        desc = "Cast on mouseover if alive, otherwise current target",
        body = "#showtooltip\n/cast [@mouseover,exists,nodead][] SpellName",
    },
    {
        name = "Stopcast Interrupt",
        desc = "Cancel current cast immediately and cast interrupt",
        body = "#showtooltip\n/stopcasting\n/cast SpellName",
    },
    {
        name = "Focus Cast",
        desc = "Cast on focus target if alive, otherwise current target",
        body = "#showtooltip\n/cast [@focus,exists,nodead][] SpellName",
    },
    {
        name = "Trinket + Spell",
        desc = "Use trinket slots 13 & 14 before casting a spell",
        body = "#showtooltip\n/use 13\n/use 14\n/cast SpellName",
    },
    {
        name = "Harm / Help Hybrid",
        desc = "Damage enemy target or heal friendly target",
        body = "#showtooltip\n/cast [harm,nodead] DamageSpell; [help,nodead] HealSpell",
    },
    {
        name = "Pet Attack + Cast",
        desc = "Send pet to attack and cast a spell",
        body = "#showtooltip\n/petattack\n/cast SpellName",
    },
}

local function InsertTokenIntoEditBox(editBox, token)
    if not editBox or not token then
        return
    end
    local currentText = editBox:GetText() or ""
    local cursorPos = editBox.lastCursorPos
    if type(cursorPos) ~= "number" or cursorPos < 0 or cursorPos > #currentText then
        cursorPos = #currentText
    end
    editBox:SetFocus()
    editBox:SetCursorPosition(cursorPos)
    editBox:Insert(token)
    editBox.lastCursorPos = editBox:GetCursorPosition()
end

function MM:InitPlaceholderPopup()
    local f = CreateFrame("Frame", "MacromindPlaceholderPopupFrame", UIParent, "BackdropTemplate")
    f:SetSize(324, 410)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    ApplyBackdrop(f, 0.07, 0.08, 0.10, 0.98, 0.42, 0.48, 0.58, 0.95)
    f:Hide()
    table.insert(UISpecialFrames, "MacromindPlaceholderPopupFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("|cff33ccffMacro Builder|r")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -2, -2)

    local scrollFrame = CreateFrame("ScrollFrame", "MacromindBuilderScrollFrame", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -32)
    scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 26)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(276)
    content:SetHeight(1)
    scrollFrame:SetScrollChild(content)

    local rowGap = 6
    f.mode = "target"

    -- Section 1A: Placeholders (Target Helper mode)
    local phHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    phHeader:SetText("Placeholders")
    phHeader:SetTextColor(0.65, 0.78, 0.95)

    local phRows = {}
    local phRowHeight = 52
    for _, entry in ipairs(TEMPLATE_PLACEHOLDERS) do
        local row = CreateFrame("Button", nil, content, "BackdropTemplate")
        row:SetHeight(phRowHeight)
        ApplyBackdrop(row, 0.11, 0.13, 0.17, 0.95, 0.28, 0.33, 0.40, 0.9, true)

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(row)
        hl:SetColorTexture(0.35, 0.65, 1.0, 0.18)

        local tokenText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tokenText:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -7)
        tokenText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        tokenText:SetJustifyH("LEFT")
        tokenText:SetText("|cffffd100" .. entry.token .. "|r")

        local descText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        descText:SetPoint("TOPLEFT", tokenText, "BOTTOMLEFT", 0, -3)
        descText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        descText:SetJustifyH("LEFT")
        descText:SetWordWrap(true)
        descText:SetTextColor(0.78, 0.82, 0.88)
        descText:SetText(entry.description)

        row:SetScript("OnDoubleClick", function()
            InsertTokenIntoEditBox(f.targetEditBox, entry.token)
        end)

        phRows[#phRows + 1] = row
    end

    -- Section 1B: Quick Templates (Macro Helper mode)
    local qtHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qtHeader:SetText("Quick Templates")
    qtHeader:SetTextColor(0.65, 0.78, 0.95)

    local qtRows = {}
    local qtRowHeight = 36
    for _, tpl in ipairs(QUICK_MACRO_TEMPLATES) do
        local row = CreateFrame("Button", nil, content, "BackdropTemplate")
        row:SetHeight(qtRowHeight)
        ApplyBackdrop(row, 0.11, 0.13, 0.17, 0.95, 0.28, 0.33, 0.40, 0.9, true)

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(row)
        hl:SetColorTexture(0.35, 0.65, 1.0, 0.18)

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameText:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -5)
        nameText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetText("|cffffd100" .. tpl.name .. "|r")

        local descText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        descText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -2)
        descText:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        descText:SetJustifyH("LEFT")
        descText:SetWordWrap(false)
        descText:SetText(tpl.desc)

        row:SetScript("OnDoubleClick", function()
            InsertTokenIntoEditBox(f.targetEditBox, tpl.body)
        end)

        row:SetScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(tpl.name, 1, 0.82, 0)
            GameTooltip:AddLine(tpl.desc, 1, 1, 1, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(tpl.body, 0.75, 0.90, 1.0, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Double-Click: Insert at cursor", 0.3, 0.85, 1.0)
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        qtRows[#qtRows + 1] = row
    end

    -- Separator 1: Placeholders -> Constants
    local sep1 = content:CreateTexture(nil, "ARTWORK")
    sep1:SetHeight(1)
    sep1:SetColorTexture(0.35, 0.40, 0.48, 0.85)

    -- Section 2: Constants
    local constHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    constHeader:SetText("Constants")
    constHeader:SetTextColor(0.65, 0.78, 0.95)

    -- Target Marker Constant Card (inserts /tm command directly)
    local markerCardHeight = 114
    local markerCard = CreateFrame("Button", nil, content, "BackdropTemplate")
    markerCard:SetHeight(markerCardHeight)
    ApplyBackdrop(markerCard, 0.11, 0.13, 0.17, 0.95, 0.28, 0.33, 0.40, 0.9, true)

    local markerHL = markerCard:CreateTexture(nil, "HIGHLIGHT")
    markerHL:SetAllPoints(markerCard)
    markerHL:SetColorTexture(0.35, 0.65, 1.0, 0.12)

    local markerCmdText = markerCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    markerCmdText:SetPoint("TOPLEFT", markerCard, "TOPLEFT", 8, -7)
    markerCmdText:SetPoint("RIGHT", markerCard, "RIGHT", -8, 0)
    markerCmdText:SetJustifyH("LEFT")

    local markerDescText = markerCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    markerDescText:SetPoint("TOPLEFT", markerCmdText, "BOTTOMLEFT", 0, -2)
    markerDescText:SetPoint("RIGHT", markerCard, "RIGHT", -8, 0)
    markerDescText:SetJustifyH("LEFT")
    markerDescText:SetWordWrap(true)
    markerDescText:SetTextColor(0.78, 0.82, 0.88)

    local bangCheck = CreateFrame("CheckButton", nil, markerCard, "UICheckButtonTemplate")
    bangCheck:SetSize(22, 22)
    bangCheck:SetPoint("TOPLEFT", markerDescText, "BOTTOMLEFT", -2, -4)
    local bangLabel = bangCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bangLabel:SetPoint("LEFT", bangCheck, "RIGHT", 3, 0)
    bangLabel:SetText("Prefix number with !")

    f.selectedMarker = RAID_MARKERS[1] -- Default: Skull (8)
    local markerBtns = {}

    local function GetMarkerCommand(marker)
        local m = marker or f.selectedMarker or RAID_MARKERS[1]
        local prefix = bangCheck:GetChecked() and "!" or ""
        return "/tm " .. prefix .. tostring(m.id)
    end

    local function UpdateSelectedMarker(marker)
        f.selectedMarker = marker or f.selectedMarker or RAID_MARKERS[1]
        local cmd = GetMarkerCommand(f.selectedMarker)
        markerCmdText:SetText("|cffffd100" .. cmd .. "|r  |cff8899aa(" .. f.selectedMarker.name .. ")|r")
        markerDescText:SetText("Inserts target marker command directly:")
        for _, mb in ipairs(markerBtns) do
            if mb.marker == f.selectedMarker then
                mb:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                mb:SetBackdropColor(0.22, 0.24, 0.30, 1.0)
            else
                mb:SetBackdropBorderColor(0.28, 0.33, 0.40, 0.85)
                mb:SetBackdropColor(0.08, 0.09, 0.12, 0.95)
            end
        end
    end

    bangCheck:SetScript("OnClick", function()
        UpdateSelectedMarker(f.selectedMarker)
    end)

    local btnSize = 26
    local btnGap = 3
    for i, marker in ipairs(RAID_MARKERS) do
        local mb = CreateFrame("Button", nil, markerCard, "BackdropTemplate")
        mb:SetSize(btnSize, btnSize)
        mb:SetPoint("BOTTOMLEFT", markerCard, "BOTTOMLEFT", 8 + (i - 1) * (btnSize + btnGap), 8)
        ApplyBackdrop(mb, 0.08, 0.09, 0.12, 0.95, 0.28, 0.33, 0.40, 0.85, true)
        mb.marker = marker

        if marker.tex then
            local tex = mb:CreateTexture(nil, "ARTWORK")
            tex:SetSize(18, 18)
            tex:SetPoint("CENTER")
            tex:SetTexture(marker.tex)
        else
            local clearLbl = mb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            clearLbl:SetPoint("CENTER")
            clearLbl:SetText("0")
            clearLbl:SetTextColor(0.85, 0.35, 0.35)
        end

        local mbHL = mb:CreateTexture(nil, "HIGHLIGHT")
        mbHL:SetAllPoints(mb)
        mbHL:SetColorTexture(1.0, 0.85, 0.2, 0.25)

        mb:SetScript("OnClick", function()
            UpdateSelectedMarker(marker)
        end)
        mb:SetScript("OnDoubleClick", function()
            UpdateSelectedMarker(marker)
            InsertTokenIntoEditBox(f.targetEditBox, GetMarkerCommand(marker))
        end)
        mb:SetScript("OnEnter", function(selfBtn)
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(marker.name .. " (" .. GetMarkerCommand(marker) .. ")", 1, 1, 1)
            GameTooltip:AddLine("Click: Select | Double-Click: Insert", 0.3, 0.85, 1.0)
            GameTooltip:Show()
        end)
        mb:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        markerBtns[#markerBtns + 1] = mb
    end

    markerCard:SetScript("OnDoubleClick", function()
        InsertTokenIntoEditBox(f.targetEditBox, GetMarkerCommand(f.selectedMarker))
    end)

    UpdateSelectedMarker(f.selectedMarker)

    -- Collapsible Constant Command Sublists
    local LayoutContent -- forward declaration
    local commandGroupWidgets = {}
    local cmdHeaderH = 24
    local cmdRowH = 22
    local cmdRowGap = 2

    for _, group in ipairs(CONSTANT_COMMAND_GROUPS) do
        local g = {
            expanded = false,
            items = {},
        }

        local headerBtn = CreateFrame("Button", nil, content, "BackdropTemplate")
        headerBtn:SetHeight(cmdHeaderH)
        ApplyBackdrop(headerBtn, 0.12, 0.15, 0.20, 0.95, 0.30, 0.36, 0.44, 0.9, true)

        local hHL = headerBtn:CreateTexture(nil, "HIGHLIGHT")
        hHL:SetAllPoints(headerBtn)
        hHL:SetColorTexture(0.35, 0.65, 1.0, 0.16)

        local toggleIcon = headerBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        toggleIcon:SetPoint("LEFT", headerBtn, "LEFT", 8, 0)
        toggleIcon:SetText("[+]")
        toggleIcon:SetTextColor(0.55, 0.80, 1.0)
        g.toggleIcon = toggleIcon

        local nameText = headerBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", toggleIcon, "RIGHT", 6, 0)
        nameText:SetText(group.name)

        local countText = headerBtn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        countText:SetPoint("RIGHT", headerBtn, "RIGHT", -8, 0)
        countText:SetText(tostring(#group.items))

        headerBtn:SetScript("OnClick", function()
            g.expanded = not g.expanded
            g.toggleIcon:SetText(g.expanded and "[-]" or "[+]")
            LayoutContent()
        end)

        g.headerBtn = headerBtn

        local listBox = CreateFrame("Frame", nil, content, "BackdropTemplate")
        ApplyBackdrop(listBox, 0.06, 0.07, 0.09, 0.95, 0.24, 0.28, 0.34, 0.85, true)
        listBox:Hide()

        local listH = 6 + #group.items * cmdRowH + math.max(0, #group.items - 1) * cmdRowGap + 6
        listBox:SetHeight(listH)

        for idx, item in ipairs(group.items) do
            local row = CreateFrame("Button", nil, listBox)
            row:SetHeight(cmdRowH)
            row:SetPoint("TOPLEFT", listBox, "TOPLEFT", 6, -(6 + (idx - 1) * (cmdRowH + cmdRowGap)))
            row:SetPoint("TOPRIGHT", listBox, "TOPRIGHT", -6, -(6 + (idx - 1) * (cmdRowH + cmdRowGap)))

            local rHL = row:CreateTexture(nil, "HIGHLIGHT")
            rHL:SetAllPoints(row)
            rHL:SetColorTexture(0.35, 0.65, 1.0, 0.20)

            local cmdText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            cmdText:SetPoint("LEFT", row, "LEFT", 4, 0)
            cmdText:SetText("|cffffd100" .. item.label .. "|r")

            local descText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            descText:SetPoint("LEFT", cmdText, "RIGHT", 6, 0)
            descText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            descText:SetJustifyH("RIGHT")
            descText:SetWordWrap(false)
            descText:SetText(item.desc)

            row:SetScript("OnDoubleClick", function()
                InsertTokenIntoEditBox(f.targetEditBox, item.cmd)
            end)

            row:SetScript("OnEnter", function(selfBtn)
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(item.label, 1, 0.82, 0)
                GameTooltip:AddLine(item.desc, 1, 1, 1, true)
                GameTooltip:AddLine("Double-Click: Insert at cursor", 0.3, 0.85, 1.0)
                GameTooltip:Show()
            end)

            row:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
        end

        g.listBox = listBox
        g.listHeight = listH
        commandGroupWidgets[#commandGroupWidgets + 1] = g
    end

    -- Separator 2: Constants -> Conditionals
    local sep2 = content:CreateTexture(nil, "ARTWORK")
    sep2:SetHeight(1)
    sep2:SetColorTexture(0.35, 0.40, 0.48, 0.85)

    -- Section 3: Conditionals
    local condHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    condHeader:SetText("Conditionals")
    condHeader:SetTextColor(0.65, 0.78, 0.95)

    local condCols = 3
    local condRows = math.ceil(#MACRO_CONDITIONALS / condCols)
    local condBtnW = 84
    local condBtnH = 22
    local condGap = 4
    local condCardHeight = 32 + condRows * condBtnH + math.max(0, condRows - 1) * condGap + 8

    local condCard = CreateFrame("Frame", nil, content, "BackdropTemplate")
    condCard:SetHeight(condCardHeight)
    ApplyBackdrop(condCard, 0.11, 0.13, 0.17, 0.95, 0.28, 0.33, 0.40, 0.9, true)

    local invertCheck = CreateFrame("CheckButton", nil, condCard, "UICheckButtonTemplate")
    invertCheck:SetSize(22, 22)
    invertCheck:SetPoint("TOPLEFT", condCard, "TOPLEFT", 6, -5)
    local invertLabel = invertCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    invertLabel:SetPoint("LEFT", invertCheck, "RIGHT", 3, 0)
    invertLabel:SetText("Invert with 'no' (e.g. [nodead])")

    local condBtns = {}

    local function GetConditionalToken(entry)
        if invertCheck:GetChecked() and entry.canNegate then
            return "[no" .. entry.key .. "]"
        end
        return "[" .. entry.key .. "]"
    end

    local function UpdateConditionalLabels()
        for _, cb in ipairs(condBtns) do
            cb.label:SetText(GetConditionalToken(cb.entry))
            if invertCheck:GetChecked() and cb.entry.canNegate then
                cb.label:SetTextColor(1.0, 0.65, 0.55)
            else
                cb.label:SetTextColor(1.0, 0.85, 0.35)
            end
        end
    end

    invertCheck:SetScript("OnClick", function()
        UpdateConditionalLabels()
    end)

    for i, entry in ipairs(MACRO_CONDITIONALS) do
        local col = (i - 1) % condCols
        local rowIdx = math.floor((i - 1) / condCols)

        local cb = CreateFrame("Button", nil, condCard, "BackdropTemplate")
        cb:SetSize(condBtnW, condBtnH)
        cb:SetPoint(
            "TOPLEFT",
            condCard,
            "TOPLEFT",
            8 + col * (condBtnW + condGap),
            -(32 + rowIdx * (condBtnH + condGap))
        )
        ApplyBackdrop(cb, 0.08, 0.09, 0.12, 0.95, 0.28, 0.33, 0.40, 0.85, true)
        cb.entry = entry

        local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("CENTER")
        cb.label = lbl

        local cbHL = cb:CreateTexture(nil, "HIGHLIGHT")
        cbHL:SetAllPoints(cb)
        cbHL:SetColorTexture(0.35, 0.65, 1.0, 0.22)

        cb:SetScript("OnDoubleClick", function()
            InsertTokenIntoEditBox(f.targetEditBox, GetConditionalToken(entry))
        end)

        cb:SetScript("OnEnter", function(selfBtn)
            local inverted = invertCheck:GetChecked() and entry.canNegate
            GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(GetConditionalToken(entry), 1, 0.82, 0)
            GameTooltip:AddLine(inverted and entry.negDesc or entry.desc, 1, 1, 1)
            GameTooltip:AddLine("Double-Click: Insert at cursor", 0.3, 0.85, 1.0)
            GameTooltip:Show()
        end)

        cb:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        condBtns[#condBtns + 1] = cb
    end

    UpdateConditionalLabels()

    LayoutContent = function()
        local y = -2
        local isMacroMode = (f.mode == "macro")

        if isMacroMode then
            phHeader:Hide()
            for _, row in ipairs(phRows) do
                row:Hide()
            end

            qtHeader:Show()
            qtHeader:ClearAllPoints()
            qtHeader:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
            y = y - 16

            for _, row in ipairs(qtRows) do
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
                row:Show()
                y = y - (qtRowHeight + 4)
            end
        else
            qtHeader:Hide()
            for _, row in ipairs(qtRows) do
                row:Hide()
            end

            phHeader:Show()
            phHeader:ClearAllPoints()
            phHeader:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
            y = y - 16

            for _, row in ipairs(phRows) do
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
                row:Show()
                y = y - (phRowHeight + rowGap)
            end
        end

        y = y - 2
        sep1:ClearAllPoints()
        sep1:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        sep1:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
        y = y - 8

        constHeader:ClearAllPoints()
        constHeader:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
        y = y - 16

        markerCard:ClearAllPoints()
        markerCard:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        markerCard:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
        y = y - (markerCardHeight + rowGap)

        for _, g in ipairs(commandGroupWidgets) do
            g.headerBtn:ClearAllPoints()
            g.headerBtn:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
            g.headerBtn:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
            y = y - (cmdHeaderH + 3)

            if g.expanded then
                g.listBox:ClearAllPoints()
                g.listBox:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                g.listBox:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
                g.listBox:Show()
                y = y - (g.listHeight + 5)
            else
                g.listBox:Hide()
                y = y - 1
            end
        end

        y = y - 4
        sep2:ClearAllPoints()
        sep2:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        sep2:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
        y = y - 8

        condHeader:ClearAllPoints()
        condHeader:SetPoint("TOPLEFT", content, "TOPLEFT", 2, y)
        y = y - 16

        condCard:ClearAllPoints()
        condCard:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        condCard:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
        y = y - (condCardHeight + 8)

        content:SetHeight(math.max(1, math.abs(y)))
        scrollFrame:UpdateScrollChildRect()
    end

    f.LayoutContent = LayoutContent
    LayoutContent()

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 12, 8)
    hint:SetPoint("BOTTOMRIGHT", -12, 8)
    hint:SetJustifyH("LEFT")
    hint:SetText("Click category to expand | Double-click item to insert.")

    self.placeholderPopupFrame = f
end

function MM:TogglePlaceholderPopup(anchorFrame, targetEditBox, mode)
    local f = self.placeholderPopupFrame
    if not f then
        return
    end
    local nextMode = mode or "target"
    if f:IsShown() and f.anchorFrame == anchorFrame and f.targetEditBox == targetEditBox and f.mode == nextMode then
        f:Hide()
        return
    end
    f.anchorFrame = anchorFrame
    f.targetEditBox = targetEditBox
    f.mode = nextMode
    if f.LayoutContent then
        f.LayoutContent()
    end
    f:ClearAllPoints()
    if anchorFrame then
        f:SetPoint("TOPLEFT", anchorFrame, "TOPRIGHT", 6, 0)
    else
        f:SetPoint("CENTER")
    end
    f:Show()
end

-- ============================================================
-- Icon Picker Popup (Presets + All WoW Macro Icons)
-- ============================================================
local PRESET_ICONS = {
    { icon = "INV_Misc_Spyglass_02", label = "Spyglass 2 (Default)" },
    { icon = "INV_Misc_Spyglass_01", label = "Spyglass 1" },
    { icon = "INV_Misc_Spyglass_03", label = "Spyglass 3" },
    { icon = "Ability_Hunter_SniperShot", label = "Hunter's Mark / Bullseye" },
    { icon = "Ability_Hunter_AimedShot", label = "Aimed Shot Reticle" },
    { icon = "Ability_Marksmanship", label = "Marksmanship Target" },
    { icon = "Ability_Hunter_MasterMarksman", label = "Master Marksman" },
    { icon = "Ability_Hunter_Quickshot", label = "Quick Shot" },
    { icon = "Ability_Hunter_EagleEye", label = "Eagle Eye" },
    { icon = "Spell_Holy_MindVision", label = "Mind Vision" },
    { icon = "Spell_Shadow_EvilEye", label = "Evil Eye" },
    { icon = "Spell_Shadow_DetectLesserInvisibility", label = "Detection Eye" },
    { icon = "Ability_Tracking", label = "Tracking" },
    { icon = "Spell_Shadow_DeathScream", label = "Skull" },
    { icon = "Ability_Rogue_FindWeakness", label = "Find Weakness" },
    { icon = "Ability_Warrior_SavageBlow", label = "Savage Blow" },
    { icon = "Ability_Stealth", label = "Stealth" },
    { icon = "INV_Misc_QuestionMark", label = "Dynamic Question Mark (?)" },
}

local HEALTH_POTION_ICONS = {
    { icon = "INV_MISC_QUESTIONMARK", label = "Auto (Active Potion Icon)" },
    { icon = "INV_Potion_49", label = "Minor Healing Potion" },
    { icon = "INV_Potion_50", label = "Lesser Healing Potion" },
    { icon = "INV_Potion_51", label = "Healing Potion" },
    { icon = "INV_Potion_52", label = "Greater Healing Potion" },
    { icon = "INV_Potion_53", label = "Superior Healing Potion" },
    { icon = "INV_Potion_54", label = "Major Healing Potion" },
    { icon = "INV_Potion_38", label = "Crimson Vial" },
    { icon = "INV_Potion_39", label = "Ruby Potion" },
    { icon = "INV_Potion_41", label = "Bright Red Vial" },
    { icon = "INV_Potion_43", label = "Round Red Flask" },
    { icon = "INV_Potion_44", label = "Tall Red Potion" },
    { icon = "INV_Potion_131", label = "Glowing Red Potion" },
    { icon = "Spell_Holy_Heal", label = "Holy Heal" },
    { icon = "Spell_Holy_FlashHeal", label = "Flash Heal" },
    { icon = "Spell_Nature_HealingTouch", label = "Healing Touch" },
    { icon = "Spell_Nature_Rejuvenation", label = "Rejuvenation" },
    { icon = "INV_Stone_04", label = "Healthstone" },
}

local MANA_POTION_ICONS = {
    { icon = "INV_MISC_QUESTIONMARK", label = "Auto (Active Potion Icon)" },
    { icon = "INV_Potion_70", label = "Minor Mana Potion" },
    { icon = "INV_Potion_71", label = "Lesser Mana Potion" },
    { icon = "INV_Potion_72", label = "Mana Potion" },
    { icon = "INV_Potion_73", label = "Greater Mana Potion" },
    { icon = "INV_Potion_74", label = "Superior Mana Potion" },
    { icon = "INV_Potion_76", label = "Major Mana Potion" },
    { icon = "INV_Potion_75", label = "Deep Blue Potion" },
    { icon = "INV_Potion_02", label = "Light Blue Vial" },
    { icon = "INV_Potion_29", label = "Sapphire Flask" },
    { icon = "INV_Potion_77", label = "Bright Mana Vial" },
    { icon = "INV_Potion_137", label = "Glowing Blue Potion" },
    { icon = "Spell_Nature_ManaRegenTotem", label = "Mana Regen" },
    { icon = "Spell_Holy_MagicalSentry", label = "Arcane Intellect" },
    { icon = "Spell_Frost_ManaBurn", label = "Mana Surge" },
    { icon = "INV_Misc_Gem_Sapphire_02", label = "Mana Gem" },
    { icon = "Spell_Nature_Lightning", label = "Energy / Surge" },
    { icon = "Ability_Mage_Evocation", label = "Evocation" },
}

local ITEM_PRESET_ICONS = {
    { icon = "INV_MISC_QUESTIONMARK", label = "Auto (Active Item Icon)" },
    { icon = "INV_Stone_04", label = "Healthstone" },
    { icon = "Spell_Shadow_SoulGem", label = "Soulstone" },
    { icon = "INV_Misc_Gem_Sapphire_02", label = "Mana Gem" },
    { icon = "INV_Scroll_02", label = "Scroll (Parchment)" },
    { icon = "INV_Scroll_01", label = "Scroll (Rolled)" },
    { icon = "INV_Scroll_07", label = "Scroll (Glowing)" },
    { icon = "INV_Misc_Bandage_12", label = "Runecloth Bandage" },
    { icon = "INV_Misc_Bandage_15", label = "Linen Bandage" },
    { icon = "INV_Misc_Food_14", label = "Food (Meat)" },
    { icon = "INV_Misc_Food_11", label = "Food (Bread)" },
    { icon = "INV_Drink_18", label = "Water (Flask)" },
    { icon = "INV_Drink_07", label = "Water (Bottle)" },
    { icon = "INV_Potion_32", label = "Elixir (Mongoose / Green)" },
    { icon = "INV_Potion_61", label = "Elixir (Purple)" },
    { icon = "INV_Potion_93", label = "Elixir (Gold)" },
    { icon = "Ability_Poisons", label = "Poison (Instant / Green)" },
    { icon = "Ability_Rogue_DualWeild", label = "Poison (Deadly)" },
    { icon = "INV_Misc_Bomb_06", label = "Dynamite (Dense / Solid)" },
    { icon = "INV_Misc_Bomb_03", label = "Dynamite (Ez-Thro / Heavy)" },
    { icon = "INV_Misc_Bomb_09", label = "Bomb (Copper / Bronze / Iron)" },
    { icon = "INV_Potion_105", label = "Wizard Oil (Purple)" },
    { icon = "INV_Potion_100", label = "Mana Oil (Blue)" },
    { icon = "INV_Potion_41", label = "Flask (Red)" },
    { icon = "INV_Potion_24", label = "Protection Potion" },
    { icon = "INV_Misc_Bag_08", label = "Bag / Custom Item" },
}

local PRESET_SETS = {
    target = { list = PRESET_ICONS, buttonText = "Target Presets" },
    health = { list = HEALTH_POTION_ICONS, buttonText = "Health Presets" },
    mana = { list = MANA_POTION_ICONS, buttonText = "Mana Presets" },
    item = { list = ITEM_PRESET_ICONS, buttonText = "Item Presets" },
}

local PICKER_COLS = 8
local PICKER_ROWS = 6
local PICKER_BTN_SIZE = 36
local PICKER_BTN_GAP = 4

function MM:LoadAllWoWIcons()
    if self.allWoWIcons then
        return self.allWoWIcons
    end

    local list = {}
    local seen = {}

    local function AddIcon(val)
        if val ~= nil and val ~= "" and not seen[val] then
            seen[val] = true
            list[#list + 1] = { icon = val, label = tostring(val) }
        end
    end

    -- Put curated presets first so common target icons are at the top
    for _, entry in ipairs(PRESET_ICONS) do
        AddIcon(entry.icon)
    end

    local raw = {}
    if type(_G.GetMacroIcons) == "function" then
        pcall(_G.GetMacroIcons, raw)
    end
    if type(_G.GetMacroItemIcons) == "function" then
        pcall(_G.GetMacroItemIcons, raw)
    end
    for i = 1, #raw do
        AddIcon(raw[i])
    end

    if type(_G.GetLooseMacroIcons) == "function" then
        local ok, loose = pcall(_G.GetLooseMacroIcons)
        if ok and type(loose) == "table" then
            for i = 1, #loose do
                AddIcon(loose[i])
            end
        end
    end
    if type(_G.GetLooseMacroItemIcons) == "function" then
        local ok, looseItems = pcall(_G.GetLooseMacroItemIcons)
        if ok and type(looseItems) == "table" then
            for i = 1, #looseItems do
                AddIcon(looseItems[i])
            end
        end
    end

    self.allWoWIcons = list
    return list
end

function MM:InitIconPicker()
    local f = CreateFrame("Frame", "MacromindIconPickerFrame", UIParent, "BackdropTemplate")
    f:SetSize(376, 344)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBackdrop(f, 0.07, 0.08, 0.10, 0.98, 0.45, 0.52, 0.62, 0.95)
    f:Hide()
    table.insert(UISpecialFrames, "MacromindIconPickerFrame")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Choose Icon")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Mode buttons: Presets | All WoW Icons
    local presetsBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    presetsBtn:SetSize(116, 22)
    presetsBtn:SetPoint("TOPLEFT", 14, -40)
    presetsBtn:SetText("Target Presets")

    local allIconsBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    allIconsBtn:SetSize(116, 22)
    allIconsBtn:SetPoint("LEFT", presetsBtn, "RIGHT", 6, 0)
    allIconsBtn:SetText("All WoW Icons")

    local countLabel = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countLabel:SetPoint("RIGHT", f, "TOPRIGHT", -16, -51)
    f.countLabel = countLabel

    -- Grid backdrop
    local gridBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
    gridBg:SetPoint("TOPLEFT", 14, -68)
    gridBg:SetSize(PICKER_COLS * (PICKER_BTN_SIZE + PICKER_BTN_GAP) + 8, PICKER_ROWS * (PICKER_BTN_SIZE + PICKER_BTN_GAP) + 8)
    ApplyBackdrop(gridBg, 0.04, 0.05, 0.06, 0.95, 0.28, 0.32, 0.38, 0.9, true)

    -- Scrollbar slider
    local slider = CreateFrame("Slider", nil, f, "BackdropTemplate")
    slider:SetOrientation("VERTICAL")
    slider:SetPoint("TOPLEFT", gridBg, "TOPRIGHT", 6, -4)
    slider:SetPoint("BOTTOMLEFT", gridBg, "BOTTOMRIGHT", 6, 4)
    slider:SetWidth(16)
    slider:SetMinMaxValues(0, 0)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(0)
    ApplyBackdrop(slider, 0.05, 0.06, 0.08, 0.95, 0.28, 0.32, 0.38, 0.9, true)

    local thumb = slider:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    thumb:SetSize(18, 24)
    slider:SetThumbTexture(thumb)
    f.slider = slider

    -- Pre-create recycled icon buttons
    f.buttons = {}
    for r = 0, PICKER_ROWS - 1 do
        for c = 0, PICKER_COLS - 1 do
            local b = CreateFrame("Button", nil, gridBg, "BackdropTemplate")
            b:SetSize(PICKER_BTN_SIZE, PICKER_BTN_SIZE)
            b:SetPoint(
                "TOPLEFT",
                gridBg,
                "TOPLEFT",
                6 + c * (PICKER_BTN_SIZE + PICKER_BTN_GAP),
                -(6 + r * (PICKER_BTN_SIZE + PICKER_BTN_GAP))
            )
            ApplyBackdrop(b, 0.12, 0.14, 0.18, 0.9, 0.3, 0.34, 0.4, 0.85, true)

            local tex = b:CreateTexture(nil, "ARTWORK")
            tex:SetPoint("TOPLEFT", 3, -3)
            tex:SetPoint("BOTTOMRIGHT", -3, 3)
            tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            b.tex = tex

            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(b)
            hl:SetColorTexture(0.35, 0.7, 1.0, 0.3)

            b:SetScript("OnClick", function(selfBtn)
                if f.onSelect and selfBtn.iconValue then
                    f.onSelect(selfBtn.iconValue)
                end
                f:Hide()
            end)

            b:SetScript("OnEnter", function(selfBtn)
                if not selfBtn.iconValue then
                    return
                end
                GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(selfBtn.iconLabel or tostring(selfBtn.iconValue), 1, 1, 1)
                if tostring(selfBtn.iconValue) ~= selfBtn.iconLabel then
                    GameTooltip:AddLine(tostring(selfBtn.iconValue), 0.7, 0.85, 1.0)
                end
                GameTooltip:Show()
            end)

            b:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            f.buttons[#f.buttons + 1] = b
        end
    end

    local function RenderGrid()
        local list = f.activeList or PRESET_ICONS
        local rowOffset = math.floor((slider:GetValue() or 0) + 0.5)
        for i = 1, #f.buttons do
            local idx = rowOffset * PICKER_COLS + i
            local entry = list[idx]
            local btn = f.buttons[i]
            if entry then
                btn.iconValue = entry.icon
                btn.iconLabel = entry.label
                btn.tex:SetTexture(MM:ResolveIconTexture(entry.icon))
                btn:Show()
            else
                btn.iconValue = nil
                btn.iconLabel = nil
                btn:Hide()
            end
        end
    end

    local function SetMode(mode)
        f.mode = mode
        local presetSet = PRESET_SETS[f.presetType or "target"] or PRESET_SETS.target
        presetsBtn:SetText(presetSet.buttonText)

        if mode == "all" then
            f.activeList = MM:LoadAllWoWIcons()
            presetsBtn:Enable()
            allIconsBtn:Disable()
            countLabel:SetText(#f.activeList .. " icons")
        else
            f.activeList = presetSet.list
            presetsBtn:Disable()
            allIconsBtn:Enable()
            countLabel:SetText(#f.activeList .. " presets")
        end

        local totalRows = math.ceil(#f.activeList / PICKER_COLS)
        local maxOffset = math.max(0, totalRows - PICKER_ROWS)
        slider:SetMinMaxValues(0, maxOffset)
        slider:SetValue(0)
        if maxOffset == 0 then
            slider:Hide()
        else
            slider:Show()
        end
        RenderGrid()
    end

    slider:SetScript("OnValueChanged", function()
        RenderGrid()
    end)

    f:SetScript("OnMouseWheel", function(_, delta)
        local minVal, maxVal = slider:GetMinMaxValues()
        if maxVal <= minVal then
            return
        end
        local step = (delta > 0) and -3 or 3
        local nextVal = math.max(minVal, math.min(maxVal, slider:GetValue() + step))
        slider:SetValue(nextVal)
    end)

    presetsBtn:SetScript("OnClick", function()
        SetMode("presets")
    end)

    allIconsBtn:SetScript("OnClick", function()
        SetMode("all")
    end)

    f.SetMode = SetMode
    self.iconPickerFrame = f
end

function MM:OpenIconPicker(anchorFrame, onSelect, presetType)
    if not self.iconPickerFrame then
        return
    end
    local f = self.iconPickerFrame
    f.onSelect = onSelect
    f.presetType = presetType or "target"
    f:ClearAllPoints()
    if anchorFrame then
        f:SetPoint("LEFT", anchorFrame, "RIGHT", 8, 0)
    else
        f:SetPoint("CENTER")
    end
    f.SetMode("presets")
    f:Show()
end

-- ============================================================
-- Keybind Capture Dialog
-- ============================================================
local IGNORED_KEYS = {
    LSHIFT = true,
    RSHIFT = true,
    LCTRL = true,
    RCTRL = true,
    LALT = true,
    RALT = true,
    LMETA = true,
    RMETA = true,
    UNKNOWN = true,
}

local MOUSE_BUTTON_MAP = {
    MiddleButton = "BUTTON3",
    Button4 = "BUTTON4",
    Button5 = "BUTTON5",
}

local function BuildKeyCombo(rawKey)
    local parts = {}
    if IsAltKeyDown() then
        parts[#parts + 1] = "ALT"
    end
    if IsControlKeyDown() then
        parts[#parts + 1] = "CTRL"
    end
    if IsShiftKeyDown() then
        parts[#parts + 1] = "SHIFT"
    end
    parts[#parts + 1] = rawKey
    return table.concat(parts, "-")
end

function MM:InitKeybindCapture()
    local f = CreateFrame("Frame", "MacromindKeybindCaptureFrame", UIParent, "BackdropTemplate")
    f:SetSize(310, 126)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:EnableKeyboard(false)
    f:SetClampedToScreen(true)
    ApplyBackdrop(f, 0.06, 0.07, 0.09, 0.98, 1.0, 0.82, 0.0, 0.95)
    f:Hide()

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -14)
    title:SetText("Bind Capture Key")
    f.title = title

    local prompt = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    prompt:SetPoint("TOP", title, "BOTTOM", 0, -10)
    prompt:SetWidth(280)
    prompt:SetJustifyH("CENTER")
    prompt:SetText("Press any key (or Ctrl/Alt/Shift + key) to bind.\nPress ESC to cancel.")
    f.prompt = prompt

    local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearBtn:SetSize(84, 22)
    clearBtn:SetPoint("BOTTOMLEFT", 18, 14)
    clearBtn:SetText("Unbind")
    clearBtn:SetScript("OnClick", function()
        local idx = f.slotIndex
        MM:CancelKeybindCapture()
        if idx then
            MM:ClearSlotCaptureKeybind(idx)
        end
    end)

    local cancelBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancelBtn:SetSize(84, 22)
    cancelBtn:SetPoint("BOTTOMRIGHT", -18, 14)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetScript("OnClick", function()
        MM:CancelKeybindCapture()
    end)

    f:SetScript("OnKeyDown", function(selfFrame, key)
        if not selfFrame.slotIndex then
            return
        end
        if key == "ESCAPE" then
            MM:CancelKeybindCapture()
            return
        end
        if IGNORED_KEYS[key] then
            return
        end

        local idx = selfFrame.slotIndex
        local combo = BuildKeyCombo(key)
        MM:CancelKeybindCapture()
        MM:SetSlotCaptureKeybind(idx, combo)
    end)

    f:SetScript("OnMouseDown", function(selfFrame, button)
        local mapped = MOUSE_BUTTON_MAP[button]
        if not mapped or not selfFrame.slotIndex then
            return
        end
        local idx = selfFrame.slotIndex
        local combo = BuildKeyCombo(mapped)
        MM:CancelKeybindCapture()
        MM:SetSlotCaptureKeybind(idx, combo)
    end)

    self.keybindCaptureFrame = f
end

function MM:OpenKeybindCapture(slotIndex)
    if InCombatLockdown() then
        self:Print("Cannot change keybindings while in combat.")
        return
    end
    if not self.keybindCaptureFrame then
        return
    end

    local f = self.keybindCaptureFrame
    f.slotIndex = slotIndex
    f.title:SetText("Bind Capture Key — Slot " .. slotIndex)
    f:EnableKeyboard(true)
    if f.SetPropagateKeyboardInput then
        f:SetPropagateKeyboardInput(false)
    end
    f:Show()
end

function MM:CancelKeybindCapture()
    local f = self.keybindCaptureFrame
    if not f then
        return
    end
    f.slotIndex = nil
    f:EnableKeyboard(false)
    if not InCombatLockdown() and f.SetPropagateKeyboardInput then
        f:SetPropagateKeyboardInput(true)
    end
    f:Hide()
end

-- ============================================================
-- Auto Items Grid (Health, Mana, Healthstones, Scrolls, etc.)
-- ============================================================
function MM:CreateItemButton(parent, poolIndex)
    local btn = CreateFrame("Button", "MacromindAutoItemBtn" .. poolIndex, parent, "SecureActionButtonTemplate,BackdropTemplate")
    btn:SetHeight(36)
    ApplyBackdrop(btn, 0.12, 0.14, 0.18, 0.95, 0.35, 0.40, 0.48, 0.90, true)
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:RegisterForDrag("LeftButton")
    btn:SetAttribute("useOnKeyDown", false)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(btn)
    hl:SetColorTexture(1, 1, 1, 0.14)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", btn, "LEFT", 6, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local countText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countText:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    countText:SetJustifyH("RIGHT")
    btn.countText = countText

    local titleText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    titleText:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -1)
    titleText:SetPoint("RIGHT", countText, "LEFT", -4, 0)
    titleText:SetJustifyH("LEFT")
    titleText:SetWordWrap(false)
    btn.titleText = titleText

    local subText = btn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    subText:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6, 1)
    subText:SetPoint("RIGHT", countText, "LEFT", -4, 0)
    subText:SetJustifyH("LEFT")
    subText:SetWordWrap(false)
    btn.subText = subText

    btn:SetScript("OnDragStart", function(selfBtn)
        if selfBtn.activeRule then
            MM:PickupItemRuleMacro(selfBtn.activeRule)
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        local rule = selfBtn.activeRule
        if not rule then
            return
        end
        local state = MM.itemState and MM.itemState[rule.id]
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(MM:GetRuleSummaryLabel(rule) .. " (" .. rule.macroName .. ")", 1, 1, 1)

        local orderText = rule.highestFirst and "Order: Highest -> Lowest" or "Order: Least -> Max"
        GameTooltip:AddLine(orderText, 0.7, 0.7, 0.7)
        GameTooltip:AddLine(" ")

        if state and state.list and #state.list > 0 then
            for i = 1, #state.list do
                local item = state.list[i]
                local prefix = (i == 1) and "|cff33ff66Next:|r " or (i .. ". ")
                local valStr = (item.value and item.value > 0) and ("~" .. tostring(math.floor(item.value))) or ""
                GameTooltip:AddDoubleLine(
                    prefix .. item.name .. " (x" .. item.count .. ")",
                    valStr,
                    1, 1, 1,
                    0.85, 0.90, 1.0
                )
            end
        else
            GameTooltip:AddLine("No matching usable items in bags.", 0.6, 0.6, 0.6)
        end

        GameTooltip:AddLine(" ")
        if rule.category == "comprehend_scroll" then
            GameTooltip:AddLine("Left-Click: Cast Comprehend Scroll (1 per press)", 0.3, 0.85, 1.0)
        else
            GameTooltip:AddLine("Left-Click: Use item", 0.3, 0.85, 1.0)
        end
        GameTooltip:AddLine("Drag: Place '" .. rule.macroName .. "' onto action bar", 0.3, 0.85, 1.0)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    btn:Hide()
    return btn
end

function MM:RefreshItemUI()
    if not self.itemBar or not self.itemButtons or not self.db or not self.db.items then
        return
    end

    local inCombat = InCombatLockdown()
    if inCombat then
        self.pendingUIRefresh = true
    end

    local enabledRules = {}
    for _, rule in ipairs(self.db.items) do
        if rule.enabled and #enabledRules < (self.MAX_ITEM_RULES or 12) then
            enabledRules[#enabledRules + 1] = rule
        end
    end

    local count = #enabledRules

    for i = 1, #self.itemButtons do
        local btn = self.itemButtons[i]
        local rule = enabledRules[i]

        if rule then
            btn.activeRule = rule
            local state = self.itemState and self.itemState[rule.id]
            local cat = self.ITEM_CATEGORY_BY_ID[rule.category] or self.ITEM_CATEGORIES[1]
            local acc = cat.accent or { 0.12, 0.14, 0.18, 0.35, 0.40, 0.48 }
            btn:SetBackdropColor(acc[1], acc[2], acc[3], 0.95)
            btn:SetBackdropBorderColor(acc[4], acc[5], acc[6], 0.90)

            local configuredIcon = self:GetItemRuleIcon(rule)
            local isAutoIcon = (tostring(configuredIcon):upper() == "INV_MISC_QUESTIONMARK")
            local top = state and state.list and state.list[1]

            if top then
                if isAutoIcon then
                    btn.icon:SetTexture(self:ResolveIconTexture(top.icon))
                else
                    btn.icon:SetTexture(self:ResolveIconTexture(configuredIcon))
                end
                btn.icon:SetDesaturated(false)
                btn.titleText:SetText(top.name)
                btn.titleText:SetTextColor(1, 1, 1)
                btn.subText:SetText(rule.macroName)
                btn.countText:SetText("x" .. tostring(state.totalCount or 0))
                btn.countText:SetTextColor(1.0, 0.82, 0.0)
            else
                if isAutoIcon then
                    btn.icon:SetTexture("Interface\\Icons\\" .. (cat.defaultIcon or "INV_Misc_Bag_08"))
                else
                    btn.icon:SetTexture(self:ResolveIconTexture(configuredIcon))
                end
                btn.icon:SetDesaturated(true)
                btn.titleText:SetText(self:GetRuleSummaryLabel(rule))
                btn.titleText:SetTextColor(0.55, 0.58, 0.64)
                btn.subText:SetText("None in bags")
                btn.countText:SetText("x0")
                btn.countText:SetTextColor(0.45, 0.48, 0.54)
            end

            if not inCombat then
                local rowIdx = math.floor((i - 1) / 2)
                local colIdx = (i - 1) % 2
                local yPos = -(rowIdx * 40)

                btn:ClearAllPoints()
                if count == 1 then
                    btn:SetPoint("TOPLEFT", self.itemBar, "TOPLEFT", 0, yPos)
                    btn:SetPoint("TOPRIGHT", self.itemBar, "TOPRIGHT", 0, yPos)
                elseif colIdx == 0 then
                    btn:SetPoint("TOPLEFT", self.itemBar, "TOPLEFT", 0, yPos)
                    btn:SetPoint("RIGHT", self.itemBar, "CENTER", -3, 0)
                else
                    btn:SetPoint("TOPRIGHT", self.itemBar, "TOPRIGHT", 0, yPos)
                    btn:SetPoint("LEFT", self.itemBar, "CENTER", 3, 0)
                end

                btn:Show()
                btn:SetAttribute("type", "macro")
                local macroIdx = self:FindCharacterMacroIndex(rule.macroName)
                if macroIdx then
                    btn:SetAttribute("macro", rule.macroName)
                    btn:SetAttribute("macrotext", nil)
                else
                    btn:SetAttribute("macro", nil)
                    btn:SetAttribute("macrotext", (state and state.body) or "")
                end
            end
        else
            btn.activeRule = nil
            if not inCombat then
                btn:Hide()
                btn:SetAttribute("macro", nil)
                btn:SetAttribute("macrotext", nil)
            end
        end
    end

    if not inCombat then
        if count > 0 then
            self.itemBar:Show()
        else
            self.itemBar:Hide()
        end
    end

    if self.RefreshShardTrimmerUI then
        self:RefreshShardTrimmerUI()
    end
end

function MM:RefreshShardTrimmerUI()
    if not self.shardBar or not self.shardBtn or not self.GetSoulShardStats then
        return
    end
    local stats = self:GetSoulShardStats()
    if stats.capacity <= 0 then
        self.shardBtn.label:SetText("Soul Shards: " .. stats.totalShards .. " (No Soul/Reagent Bag)")
        self.shardBtn.label:SetTextColor(0.55, 0.58, 0.64)
        self.shardBtn:SetBackdropColor(0.10, 0.11, 0.14, 0.92)
        self.shardBtn:SetBackdropBorderColor(0.28, 0.30, 0.36, 0.85)
    elseif stats.excessCount > 0 then
        self.shardBtn.label:SetText(
            "Soul Shards: " .. stats.totalShards .. " / " .. stats.capacity
            .. "  —  Click to Trim (" .. stats.excessCount .. " excess)"
        )
        self.shardBtn.label:SetTextColor(1.0, 0.85, 0.30)
        self.shardBtn:SetBackdropColor(0.24, 0.11, 0.30, 0.96)
        self.shardBtn:SetBackdropBorderColor(0.75, 0.38, 0.95, 1.0)
    else
        self.shardBtn.label:SetText("Soul Shards: " .. stats.totalShards .. " / " .. stats.capacity .. " (OK)")
        self.shardBtn.label:SetTextColor(0.65, 0.72, 0.80)
        self.shardBtn:SetBackdropColor(0.11, 0.10, 0.16, 0.92)
        self.shardBtn:SetBackdropBorderColor(0.36, 0.28, 0.48, 0.85)
    end
end

function MM:ToggleWowMacroFrame()
    if InCombatLockdown() then
        self:Print("Cannot open the WoW Macros window while in combat.")
        return
    end
    if _G.MacroFrame and _G.MacroFrame:IsShown() then
        HideUIPanel(_G.MacroFrame)
        return
    end
    if type(_G.ShowMacroFrame) == "function" then
        _G.ShowMacroFrame()
        return
    end
    if C_AddOns and C_AddOns.LoadAddOn then
        C_AddOns.LoadAddOn("Blizzard_MacroUI")
    elseif _G.LoadAddOn then
        _G.LoadAddOn("Blizzard_MacroUI")
    end
    if _G.MacroFrame then
        ShowUIPanel(_G.MacroFrame)
    end
end

function MM:HookActionBarTooltips()
    if self.actionBarTooltipHooked then
        return
    end
    self.actionBarTooltipHooked = true

    hooksecurefunc(GameTooltip, "SetAction", function(tooltip, actionSlot)
        if not MM:IsEnabled() or not MM.db or not MM.db.slots or not actionSlot then
            return
        end
        local actionType, id = GetActionInfo(actionSlot)
        if actionType ~= "macro" then
            return
        end
        local macroName = (id and GetMacroInfo(id)) or GetActionText(actionSlot)
        if not macroName or macroName == "" then
            return
        end

        for i, slot in ipairs(MM.db.slots) do
            if slot.macroName == macroName then
                tooltip:AddLine(" ")
                if slot.targetName and slot.targetName ~= "" then
                    tooltip:AddDoubleLine("Target:", slot.targetName, 0.7, 0.7, 0.7, 0.4, 0.95, 0.5)
                else
                    tooltip:AddDoubleLine("Target:", "(Empty — Slot " .. i .. ")", 0.7, 0.7, 0.7, 0.55, 0.55, 0.55)
                end
                tooltip:Show()
                return
            end
        end
    end)
end

-- ============================================================
-- Main Floating Window Initialization
-- ============================================================
function MM:InitUI()
    if self.mainFrame then
        return
    end
    local f = CreateFrame("Frame", "MacromindFrame", UIParent, "BackdropTemplate")
    f:SetSize(WINDOW_WIDTH, 180)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    ApplyBackdrop(f, 0.07, 0.08, 0.10, 0.92, 0.35, 0.40, 0.48, 0.92)

    -- Draggable header bar
    local header = CreateFrame("Frame", nil, f)
    header:SetHeight(HEADER_HEIGHT)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", 0, 0)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function()
        if not MM.db.window.locked and not InCombatLockdown() then
            f:StartMoving()
        end
    end)
    header:SetScript("OnDragStop", function()
        if not InCombatLockdown() then
            f:StopMovingOrSizing()
            MM:SaveWindowPosition()
        end
    end)

    local headerBg = header:CreateTexture(nil, "BACKGROUND")
    headerBg:SetPoint("TOPLEFT", 3, -3)
    headerBg:SetPoint("BOTTOMRIGHT", -3, 0)
    headerBg:SetColorTexture(0.12, 0.14, 0.18, 0.95)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", header, "LEFT", 10, -1)
    title:SetText("|cff33ccffMacromind|r")

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -6, -1)
    closeBtn:SetText("X")
    closeBtn:SetScript("OnClick", function()
        MM:SetMainFrameShown(false)
    end)

    local lockBtn = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    lockBtn:SetSize(52, 20)
    lockBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    lockBtn:SetScript("OnClick", function()
        MM.db.window.locked = not MM.db.window.locked
        MM:UpdateLockButton()
    end)
    self.lockBtn = lockBtn

    -- Auto Items bar (2-column grid of enabled Item Helper macros)
    local itemBar = CreateFrame("Frame", nil, f)
    itemBar:SetHeight(POTION_BAR_HEIGHT)
    itemBar:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(HEADER_HEIGHT + 6))
    itemBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -(HEADER_HEIGHT + 6))

    local itemSep = itemBar:CreateTexture(nil, "ARTWORK")
    itemSep:SetHeight(1)
    itemSep:SetPoint("BOTTOMLEFT", itemBar, "BOTTOMLEFT", 0, 2)
    itemSep:SetPoint("BOTTOMRIGHT", itemBar, "BOTTOMRIGHT", 0, 2)
    itemSep:SetColorTexture(0.28, 0.32, 0.38, 0.7)

    self.itemBar = itemBar
    self.itemButtons = {}
    for i = 1, (self.MAX_ITEM_RULES or 12) do
        self.itemButtons[i] = self:CreateItemButton(itemBar, i)
    end

    -- Optional Soul Shard Trimmer bar
    local shardBar = CreateFrame("Frame", nil, f)
    shardBar:SetHeight(28)
    shardBar:Hide()

    local shardBtn = CreateFrame("Button", "MacromindTrimShardsBtn", shardBar, "BackdropTemplate")
    shardBtn:SetPoint("TOPLEFT", shardBar, "TOPLEFT", 0, 0)
    shardBtn:SetPoint("BOTTOMRIGHT", shardBar, "BOTTOMRIGHT", 0, 4)
    ApplyBackdrop(shardBtn, 0.11, 0.10, 0.16, 0.92, 0.36, 0.28, 0.48, 0.85, true)

    local shardHL = shardBtn:CreateTexture(nil, "HIGHLIGHT")
    shardHL:SetAllPoints(shardBtn)
    shardHL:SetColorTexture(0.70, 0.35, 0.95, 0.20)

    local shardIcon = shardBtn:CreateTexture(nil, "ARTWORK")
    shardIcon:SetSize(16, 16)
    shardIcon:SetPoint("LEFT", shardBtn, "LEFT", 6, 0)
    shardIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    shardIcon:SetTexture("Interface\\Icons\\INV_Misc_Gem_Amethyst_02")

    local shardLabel = shardBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    shardLabel:SetPoint("LEFT", shardIcon, "RIGHT", 6, 0)
    shardLabel:SetPoint("RIGHT", shardBtn, "RIGHT", -6, 0)
    shardLabel:SetJustifyH("LEFT")
    shardLabel:SetWordWrap(false)
    shardBtn.label = shardLabel

    shardBtn:SetScript("OnClick", function()
        if MM.TrimExcessSoulShard then
            MM:TrimExcessSoulShard(false)
        end
    end)
    shardBtn:SetScript("OnEnter", function(selfBtn)
        local stats = MM.GetSoulShardStats and MM:GetSoulShardStats()
        GameTooltip:SetOwner(selfBtn, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("Soul Shard Trimmer", 0.78, 0.50, 1.0)
        if stats then
            GameTooltip:AddDoubleLine("Bag Detected:", stats.bagKindLabel .. " (" .. stats.capacity .. " slots)", 0.7, 0.7, 0.7, 1, 1, 1)
            GameTooltip:AddDoubleLine("Total Shards:", tostring(stats.totalShards), 0.7, 0.7, 0.7, 1, 0.82, 0)
            GameTooltip:AddDoubleLine("Excess Shards:", tostring(stats.excessCount), 0.7, 0.7, 0.7, stats.excessCount > 0 and 1 or 0.5, stats.excessCount > 0 and 0.4 or 0.9, 0.4)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click: Destroy 1 excess Soul Shard", 0.3, 0.85, 1.0)
        GameTooltip:AddLine("Tip: Add /mm trimshards to your Drain Soul macro!", 0.75, 0.85, 1.0)
        GameTooltip:Show()
    end)
    shardBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.shardBar = shardBar
    self.shardBtn = shardBtn

    -- Scrollable slot container
    local scrollFrame = CreateFrame("ScrollFrame", "MacromindScrollFrame", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(HEADER_HEIGHT + 6 + POTION_BAR_HEIGHT + 4))
    scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, FOOTER_HEIGHT + 6)
    self.scrollFrame = scrollFrame

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetWidth(WINDOW_WIDTH - 38)
    scrollChild:SetHeight(1)
    scrollFrame:SetScrollChild(scrollChild)
    self.scrollChild = scrollChild

    local emptyHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    emptyHint:SetPoint("CENTER", scrollFrame, "CENTER", 6, 0)
    emptyHint:SetText("No slots yet. Click '+ Add Slot' or press a bound key.")
    emptyHint:Hide()
    self.emptyHint = emptyHint

    -- Pre-create the 18 secure slot rows out of combat
    self.rows = {}
    for i = 1, self.MAX_SLOTS do
        self.rows[i] = self:CreateSlotRow(scrollChild, i)
    end

    -- Footer toolbar
    local footer = CreateFrame("Frame", nil, f)
    footer:SetHeight(FOOTER_HEIGHT)
    footer:SetPoint("BOTTOMLEFT", 0, 0)
    footer:SetPoint("BOTTOMRIGHT", 0, 0)

    local footerSep = footer:CreateTexture(nil, "ARTWORK")
    footerSep:SetHeight(1)
    footerSep:SetPoint("TOPLEFT", 6, 0)
    footerSep:SetPoint("TOPRIGHT", -6, 0)
    footerSep:SetColorTexture(0.28, 0.32, 0.38, 0.7)

    local addBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
    addBtn:SetSize(86, 22)
    addBtn:SetPoint("LEFT", footer, "LEFT", 8, 0)
    addBtn:SetText("+ Add Slot")
    addBtn:SetScript("OnClick", function()
        MM:AddSlot()
    end)
    self.addBtn = addBtn

    local settingsBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
    settingsBtn:SetSize(72, 22)
    settingsBtn:SetPoint("LEFT", addBtn, "RIGHT", 6, 0)
    settingsBtn:SetText("Settings")
    settingsBtn:SetScript("OnClick", function()
        MM:OpenSettingsDialog()
    end)

    local macrosBtn = CreateFrame("Button", nil, footer, "UIPanelButtonTemplate")
    macrosBtn:SetSize(66, 22)
    macrosBtn:SetPoint("LEFT", settingsBtn, "RIGHT", 6, 0)
    macrosBtn:SetText("Macros")
    macrosBtn:SetScript("OnClick", function()
        MM:ToggleWowMacroFrame()
    end)
    macrosBtn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText("Open WoW's built-in Macros window (/macro)", 1, 1, 1)
        GameTooltip:Show()
    end)
    macrosBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local countText = footer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countText:SetPoint("RIGHT", footer, "RIGHT", -10, 0)
    self.countText = countText

    self.mainFrame = f

    self:InitEditDialog()
    self:InitSettingsDialog()
    self:InitItemRuleDialog()
    self:InitPlaceholderPopup()
    self:InitIconPicker()
    self:InitKeybindCapture()
    self:HookActionBarTooltips()
    self:RestoreWindowPosition()

    if self.db.window.shown then
        f:Show()
    else
        f:Hide()
    end

    self:RefreshUI()
end

function MM:HideAllWindows()
    if self.CancelKeybindCapture then
        self:CancelKeybindCapture()
    end
    local frames = {
        self.mainFrame,
        self.settingsFrame,
        self.editDialog,
        self.itemRuleDialog,
        self.placeholderPopup,
        self.iconPickerFrame,
    }
    for _, f in ipairs(frames) do
        if f and f.IsShown and f:IsShown() then
            f:Hide()
        end
    end
end
