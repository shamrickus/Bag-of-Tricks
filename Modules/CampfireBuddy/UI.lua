local _, BOT = ...
local CB = BOT.CampfireBuddy

CB.UI = {}

local frame = nil
local myBuffsFrame = nil
local myBuffsRows = {}
local showUnknownMyBuffs = false
local activeTab = "PLAN"
local slotRows = {}
local rosterRows = {}
local priorityRows = {}
local sizeButtons = {}

local function GetClassColorHex(classFile)
    if RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
    end
    return "|cffffffff"
end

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
    f:SetBackdropColor(0.08, 0.08, 0.10, bgAlpha or 0.94)
    f:SetBackdropBorderColor(0.45, 0.35, 0.20, 0.95)
end

local function CreateButton(parent, width, height, text, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, height)
    btn:SetText(text)
    if onClick then
        btn:SetScript("OnClick", onClick)
    end
    return btn
end

local function CreateCheckbox(parent, label, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(label)
    cb:SetScript("OnClick", function(self)
        if onClick then onClick(self:GetChecked()) end
    end)
    return cb
end

local function SetActiveTab(tabName)
    activeTab = tabName
    if not frame then return end
    frame.planPanel:SetShown(tabName == "PLAN")
    frame.rosterPanel:SetShown(tabName == "ROSTER")
    frame.priorityPanel:SetShown(tabName == "PRIORITIES")

    for name, btn in pairs(frame.tabButtons) do
        if name == tabName then
            btn:LockHighlight()
        else
            btn:UnlockHighlight()
        end
    end
    CB.UI.Refresh()
end

local function UpdateSizeButtonHighlights()
    local db = CB.GetDB()
    local cur = (db and db.fireSize) or "AUTO"
    for val, btn in pairs(sizeButtons) do
        if val == cur then
            btn:LockHighlight()
        else
            btn:UnlockHighlight()
        end
    end
end

local function BuildMainFrame()
    if frame then return frame end

    local db = CB.GetDB()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    frame = CreateFrame("Frame", "BagOfTricksCampfireFrame", UIParent, template)
    frame:SetSize(480, 560)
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
        local mdb = CB.GetDB()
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
        table.insert(UISpecialFrames, "BagOfTricksCampfireFrame")
    end

    -- Title bar
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 14, -12)
    frame.title:SetText("|cffFF9933Campfire Buddy|r")

    frame.versionText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.versionText:SetPoint("LEFT", frame.title, "RIGHT", 8, -1)
    frame.versionText:SetText("v" .. CB.VERSION)

    local closeBtn = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    -- Controls row 1: Fire Size (Auto / 3 / 5 / 10) + Sync
    local sizeLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sizeLabel:SetPoint("TOPLEFT", 14, -40)
    sizeLabel:SetText("Fire Slots:")

    local sizes = {
        { val = "AUTO", label = "Auto", w = 48 },
        { val = 3,      label = "3",    w = 34 },
        { val = 5,      label = "5",    w = 34 },
        { val = 10,     label = "10",   w = 38 },
    }
    local prevBtn = sizeLabel
    for _, s in ipairs(sizes) do
        local b = CreateButton(frame, s.w, 22, s.label, function()
            local mdb = CB.GetDB()
            if mdb then mdb.fireSize = s.val end
            UpdateSizeButtonHighlights()
            CB.RecomputePlan()
            if CB.IsLocalPlayerCoordinator() and CB.Comm and CB.Comm.BroadcastPlanOverrides then
                CB.Comm.BroadcastPlanOverrides()
            end
        end)
        b:SetPoint("LEFT", prevBtn, "RIGHT", 6, 0)
        sizeButtons[s.val] = b
        prevBtn = b
    end

    local syncBtn = CreateButton(frame, 60, 22, "Sync", function()
        CB.ScheduleRescan(true)
        if CB.Comm and CB.Comm.RequestSync then
            CB.Comm.RequestSync()
        end
    end)
    syncBtn:SetPoint("TOPRIGHT", -14, -36)

    local myBuffsBtn = CreateButton(frame, 74, 22, "My Buffs", function()
        CB.UI.ToggleMyBuffs()
    end)
    myBuffsBtn:SetPoint("RIGHT", syncBtn, "LEFT", -6, 0)

    -- Controls row 2: Checkboxes
    frame.skipClassCB = CreateCheckbox(frame, "Skip Class-Covered Buffs", function(checked)
        local mdb = CB.GetDB()
        if mdb then mdb.skipClassBuffs = checked and true or false end
        CB.RecomputePlan()
    end)
    frame.skipClassCB:SetPoint("TOPLEFT", 12, -64)

    frame.includeStashCB = CreateCheckbox(frame, "Include Bank/Stash Mats", function(checked)
        local mdb = CB.GetDB()
        if mdb then mdb.includeStash = checked and true or false end
        CB.RecomputePlan()
    end)
    frame.includeStashCB:SetPoint("LEFT", frame.skipClassCB.label, "RIGHT", 16, 0)

    -- Navigation Tabs
    frame.tabButtons = {}
    local tabDefs = {
        { key = "PLAN",       label = "Campfire Plan", w = 110 },
        { key = "ROSTER",     label = "Group Roster",  w = 105 },
        { key = "PRIORITIES", label = "Priorities",    w = 90 },
    }
    local prevTab = nil
    for _, td in ipairs(tabDefs) do
        local tb = CreateButton(frame, td.w, 22, td.label, function()
            SetActiveTab(td.key)
        end)
        if not prevTab then
            tb:SetPoint("TOPLEFT", 14, -92)
        else
            tb:SetPoint("LEFT", prevTab, "RIGHT", 6, 0)
        end
        frame.tabButtons[td.key] = tb
        prevTab = tb
    end

    frame.multiLineCB = CreateCheckbox(frame, "1/line Announce", function(checked)
        local mdb = CB.GetDB()
        if mdb then mdb.announceMultiLine = checked and true or false end
    end)
    frame.multiLineCB:SetPoint("LEFT", prevTab, "RIGHT", 10, 0)

    -- Content container
    local content = CreateFrame("Frame", nil, frame, template)
    content:SetPoint("TOPLEFT", 12, -118)
    content:SetPoint("BOTTOMRIGHT", -12, 74)
    ApplyBackdrop(content, 0.55)

    -- Sync status bar
    frame.syncStatusText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.syncStatusText:SetPoint("BOTTOMLEFT", 14, 52)
    frame.syncStatusText:SetPoint("BOTTOMRIGHT", -14, 52)
    frame.syncStatusText:SetJustifyH("LEFT")

    -- ================= PLAN PANEL =================
    local planPanel = CreateFrame("Frame", nil, content)
    planPanel:SetAllPoints()
    frame.planPanel = planPanel

    local fireBox = CreateFrame("Frame", nil, planPanel, template)
    fireBox:SetPoint("TOPLEFT", 8, -8)
    fireBox:SetPoint("TOPRIGHT", -8, -8)
    fireBox:SetHeight(48)
    ApplyBackdrop(fireBox, 0.75)

    planPanel.fireText = fireBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    planPanel.fireText:SetPoint("TOPLEFT", 10, -7)
    planPanel.fireText:SetJustifyH("LEFT")

    planPanel.fireStatus = fireBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    planPanel.fireStatus:SetPoint("TOPRIGHT", -10, -8)
    planPanel.fireStatus:SetJustifyH("RIGHT")

    planPanel.fireBuffsText = fireBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    planPanel.fireBuffsText:SetPoint("BOTTOMLEFT", 10, 7)
    planPanel.fireBuffsText:SetPoint("BOTTOMRIGHT", -10, 7)
    planPanel.fireBuffsText:SetJustifyH("LEFT")

    for i = 1, 10 do
        local row = CreateFrame("Frame", nil, planPanel)
        row:SetPoint("TOPLEFT", 10, -62 - (i - 1) * 25)
        row:SetPoint("TOPRIGHT", -10, -62 - (i - 1) * 25)
        row:SetHeight(23)

        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        if i % 2 == 0 then
            bg:SetColorTexture(1, 1, 1, 0.04)
        else
            bg:SetColorTexture(1, 1, 1, 0.015)
        end

        row.slotNum = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.slotNum:SetPoint("LEFT", 4, 0)
        row.slotNum:SetWidth(20)
        row.slotNum:SetJustifyH("LEFT")
        row.slotNum:SetText(i .. ".")

        row.fixtureText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.fixtureText:SetPoint("LEFT", row.slotNum, "RIGHT", 2, 0)
        row.fixtureText:SetWidth(205)
        row.fixtureText:SetJustifyH("LEFT")

        row.playerText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.playerText:SetPoint("LEFT", row.fixtureText, "RIGHT", 6, 0)
        row.playerText:SetWidth(115)
        row.playerText:SetJustifyH("LEFT")

        row.statusText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.statusText:SetPoint("RIGHT", -4, 0)
        row.statusText:SetWidth(85)
        row.statusText:SetJustifyH("RIGHT")

        slotRows[i] = row
    end

    planPanel.skippedText = planPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    planPanel.skippedText:SetPoint("BOTTOMLEFT", 10, 8)
    planPanel.skippedText:SetPoint("BOTTOMRIGHT", -10, 8)
    planPanel.skippedText:SetJustifyH("LEFT")
    planPanel.skippedText:SetWordWrap(true)

    -- ================= ROSTER PANEL =================
    local rosterPanel = CreateFrame("Frame", nil, content)
    rosterPanel:SetAllPoints()
    rosterPanel:Hide()
    frame.rosterPanel = rosterPanel

    local rosterScroll = CreateFrame("ScrollFrame", nil, rosterPanel, "UIPanelScrollFrameTemplate")
    rosterScroll:SetPoint("TOPLEFT", 8, -8)
    rosterScroll:SetPoint("BOTTOMRIGHT", -28, 8)

    local rosterChild = CreateFrame("Frame", nil, rosterScroll)
    rosterChild:SetSize(410, 1)
    rosterScroll:SetScrollChild(rosterChild)
    rosterPanel.child = rosterChild

    -- ================= PRIORITIES PANEL =================
    local priorityPanel = CreateFrame("Frame", nil, content)
    priorityPanel:SetAllPoints()
    priorityPanel:Hide()
    frame.priorityPanel = priorityPanel

    for i = 1, #CB.Data.FIXTURES do
        local row = CreateFrame("Frame", nil, priorityPanel)
        row:SetPoint("TOPLEFT", 10, -8 - (i - 1) * 27)
        row:SetPoint("TOPRIGHT", -10, -8 - (i - 1) * 27)
        row:SetHeight(25)

        row.enableCB = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.enableCB:SetSize(20, 20)
        row.enableCB:SetPoint("LEFT", 2, 0)

        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.label:SetPoint("LEFT", row.enableCB, "RIGHT", 4, 0)
        row.label:SetWidth(285)
        row.label:SetJustifyH("LEFT")

        row.upBtn = CreateButton(row, 28, 20, "Up")
        row.upBtn:SetPoint("RIGHT", -34, 0)

        row.downBtn = CreateButton(row, 32, 20, "Dn")
        row.downBtn:SetPoint("RIGHT", 0, 0)

        priorityRows[i] = row
    end

    -- ================= BOTTOM ACTION BAR =================
    frame.placeFireBtn = CreateFrame("Button", "BagOfTricksPlaceFireBtn", frame, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    frame.placeFireBtn:SetSize(118, 28)
    frame.placeFireBtn:SetPoint("BOTTOMLEFT", 12, 14)
    frame.placeFireBtn:RegisterForClicks("AnyUp", "AnyDown")
    frame.placeFireBtn:SetText("Place Fire")

    frame.placeFixBtn = CreateFrame("Button", "BagOfTricksPlaceFixBtn", frame, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    frame.placeFixBtn:SetSize(148, 28)
    frame.placeFixBtn:SetPoint("LEFT", frame.placeFireBtn, "RIGHT", 6, 0)
    frame.placeFixBtn:RegisterForClicks("AnyUp", "AnyDown")
    frame.placeFixBtn:SetText("Place Fixture")

    local announceBtn = CreateButton(frame, 88, 28, "Announce", function()
        CB.AnnouncePlan()
    end)
    announceBtn:SetPoint("BOTTOMRIGHT", -76, 14)

    local resetBtn = CreateButton(frame, 58, 28, "Reset", function()
        CB.State.activeFire = nil
        CB.State.placed = {}
        CB.State.manualOverrides = {}
        CB.RecomputePlan()
    end)
    resetBtn:SetPoint("BOTTOMRIGHT", -12, 14)

    local tickAccum = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        tickAccum = tickAccum + elapsed
        if tickAccum < 1.0 then return end
        tickAccum = 0
        if CB.PruneExpiredTimers and CB.PruneExpiredTimers() then
            CB.RecomputePlan()
            return
        end
        local hasTimer = (CB.State.activeFire ~= nil) or (next(CB.State.placed) ~= nil)
        if hasTimer and activeTab == "PLAN" then
            CB.UI.Refresh()
        end
    end)

    frame:Hide()
    return frame
end

function CB.UI.UpdateActionButton()
    if not frame then return end
    if InCombatLockdown and InCombatLockdown() then
        frame.placeFireBtn:SetText("In Combat")
        frame.placeFixBtn:SetText("In Combat")
        return
    end

    local plan = CB.State.plan
    local me = CB.GetPlayerFullName()
    local localCap = CB.State.localCap

    local myFireAssigned = plan and plan.placer and plan.placer.name == me
    if myFireAssigned and plan.fireDef then
        local cfInfo = localCap and localCap.campfires and localCap.campfires[plan.fireDef.key]
        if cfInfo and cfInfo.status == CB.Data.STATUS.READY_BAGS then
            if cfInfo.useItem then
                frame.placeFireBtn:SetAttribute("type", "item")
                frame.placeFireBtn:SetAttribute("item", cfInfo.useItem)
                frame.placeFireBtn:SetAttribute("spell", nil)
            else
                frame.placeFireBtn:SetAttribute("type", "spell")
                frame.placeFireBtn:SetAttribute("spell", cfInfo.spellName or plan.fireDef.spellNames[1])
                frame.placeFireBtn:SetAttribute("item", nil)
            end
            frame.placeFireBtn:SetText("Place " .. plan.fireDef.slots .. "-Fire")
            frame.placeFireBtn:Enable()
        else
            frame.placeFireBtn:SetAttribute("type", nil)
            frame.placeFireBtn:SetText("Fire (In Stash)")
            frame.placeFireBtn:Disable()
        end
    else
        frame.placeFireBtn:SetAttribute("type", nil)
        frame.placeFireBtn:SetText("Fire: Other")
        frame.placeFireBtn:Disable()
    end

    local mySlot = nil
    if plan and plan.assignments then
        for _, slot in ipairs(plan.assignments) do
            if slot.player == me and slot.family then
                mySlot = slot
                break
            end
        end
    end

    if mySlot then
        local fInfo = localCap and localCap.fixtures and localCap.fixtures[mySlot.family]
        local tierInfo = CB.Data.GetFixtureTierInfo(mySlot.family, mySlot.tier or 1)
        local displayName = (tierInfo and tierInfo.name) or mySlot.family

        if mySlot.status == "PLACED" then
            frame.placeFixBtn:SetAttribute("type", nil)
            frame.placeFixBtn:SetText("Placed!")
            frame.placeFixBtn:Disable()
        elseif fInfo and fInfo.status == CB.Data.STATUS.READY_BAGS then
            frame.placeFixBtn:SetAttribute("type", "spell")
            frame.placeFixBtn:SetAttribute("spell", fInfo.spellName or displayName)
            frame.placeFixBtn:SetText("Place: " .. displayName)
            frame.placeFixBtn:Enable()
        elseif fInfo and fInfo.status == CB.Data.STATUS.READY_STASH then
            frame.placeFixBtn:SetAttribute("type", nil)
            frame.placeFixBtn:SetText(displayName .. " (Stash)")
            frame.placeFixBtn:Disable()
        else
            frame.placeFixBtn:SetAttribute("type", nil)
            frame.placeFixBtn:SetText("On CD / No Mats")
            frame.placeFixBtn:Disable()
        end
    else
        frame.placeFixBtn:SetAttribute("type", nil)
        frame.placeFixBtn:SetText("No Fixture Assigned")
        frame.placeFixBtn:Disable()
    end
end

local function RefreshPlanTab()
    local plan = CB.State.plan
    local roster = CB.GetGroupRoster()
    local pPanel = frame.planPanel

    if not plan then
        pPanel.fireText:SetText("Scanning capabilities...")
        pPanel.fireStatus:SetText("")
        return
    end

    if CB.PruneExpiredTimers then CB.PruneExpiredTimers() end
    local now = time and time() or 0
    local activeFire = CB.State.activeFire
    local hasActiveFire = activeFire and activeFire.expiresAt and activeFire.expiresAt > now

    local placedCount, statBuffs = 0, {}
    if CB.GetActiveCampfireSummary then
        placedCount, statBuffs = CB.GetActiveCampfireSummary()
    end

    local fireName = plan.fireDef and plan.fireDef.name or "Campfire"
    local totalSlots = (hasActiveFire and activeFire.slots) or plan.slots
    if hasActiveFire then
        local rInfo = activeFire.placer and roster[activeFire.placer]
        local clsHex = GetClassColorHex(rInfo and rInfo.classFile)
        pPanel.fireText:SetText(string.format("|cffFF9933Active:|r %s (%d/%d Used)  -  %s%s|r", activeFire.name or fireName, placedCount, totalSlots, clsHex, CB.ShortName(activeFire.placer)))
        pPanel.fireStatus:SetTextColor(0.35, 0.90, 1.0)
        pPanel.fireStatus:SetText(CB.FormatCountdown(activeFire.expiresAt - now) .. " left")
    elseif plan.placer then
        local rInfo = roster[plan.placer.name]
        local clsHex = GetClassColorHex(rInfo and rInfo.classFile)
        pPanel.fireText:SetText(string.format("%s (%d/%d Used)  -  Placer: %s%s|r", fireName, placedCount, totalSlots, clsHex, CB.ShortName(plan.placer.name)))
        local col = CB.Data.STATUS_COLORS[plan.placer.status] or { 1, 1, 1 }
        pPanel.fireStatus:SetTextColor(col[1], col[2], col[3])
        pPanel.fireStatus:SetText(CB.Data.STATUS_LABELS[plan.placer.status] or plan.placer.status)
    else
        pPanel.fireText:SetText(string.format("%s (%d/%d Used)  -  Placer: |cffFF5555None Detected|r", fireName, placedCount, totalSlots))
        pPanel.fireStatus:SetText("")
    end

    if pPanel.fireBuffsText then
        if #statBuffs > 0 then
            pPanel.fireBuffsText:SetText("|cffaaaaaaBuffs:|r |cff40F273" .. table.concat(statBuffs, ", ") .. "|r")
        else
            pPanel.fireBuffsText:SetText("|cff777777Buffs: None placed yet|r")
        end
    end

    for i = 1, 10 do
        local row = slotRows[i]
        if i <= plan.slots then
            row:Show()
            local slot = plan.assignments[i]
            if slot and slot.family then
                local fam = CB.Data.FIXTURE_BY_KEY[slot.family]
                local tierInfo = CB.Data.GetFixtureTierInfo(slot.family, slot.tier or 1)
                local fixName = (tierInfo and tierInfo.name) or (fam and fam.shortName) or slot.family
                local buffName = fam and fam.buffName or ""
                local tierTag = slot.tier and ("|cff88CCFF[T" .. slot.tier .. "]|r ") or ""
                row.fixtureText:SetText(string.format("%s%s |cffaaaaaa(%s)|r", tierTag, fixName, buffName))

                local rInfo = slot.player and roster[slot.player]
                local clsHex = GetClassColorHex(rInfo and rInfo.classFile)
                row.playerText:SetText(slot.player and (clsHex .. CB.ShortName(slot.player) .. "|r") or "|cff888888Unassigned|r")

                if slot.status == "PLACED" then
                    row.statusText:SetTextColor(0.35, 0.85, 1.0)
                    if slot.expiresAt and slot.expiresAt > now then
                        row.statusText:SetText("Placed (" .. CB.FormatCountdown(slot.expiresAt - now) .. ")")
                    else
                        row.statusText:SetText("Placed")
                    end
                else
                    local col = CB.Data.STATUS_COLORS[slot.status] or { 0.8, 0.8, 0.8 }
                    row.statusText:SetTextColor(col[1], col[2], col[3])
                    row.statusText:SetText(CB.Data.STATUS_LABELS[slot.status] or slot.status)
                end
            else
                row.fixtureText:SetText("|cff666666-- Open Slot --|r")
                row.playerText:SetText("")
                row.statusText:SetTextColor(0.5, 0.5, 0.5)
                row.statusText:SetText("Open")
            end
        else
            row:Hide()
        end
    end

    if plan.skippedByClass and #plan.skippedByClass > 0 then
        local sk = {}
        for _, item in ipairs(plan.skippedByClass) do
            local fam = CB.Data.FIXTURE_BY_KEY[item.family]
            table.insert(sk, (fam and fam.shortName or item.family) .. " (" .. item.coveredBy .. ")")
        end
        pPanel.skippedText:SetText("Auto-skipped (covered by group): " .. table.concat(sk, ", "))
    else
        pPanel.skippedText:SetText("")
    end
end

local function RefreshRosterTab()
    local roster = CB.GetGroupRoster()
    local child = frame.rosterPanel.child

    local names = {}
    for name in pairs(roster) do table.insert(names, name) end
    table.sort(names)

    for idx, name in ipairs(names) do
        local row = rosterRows[idx]
        if not row then
            row = CreateFrame("Frame", nil, child)
            row:SetSize(410, 34)
            row:SetPoint("TOPLEFT", 0, -(idx - 1) * 36)

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.nameText:SetPoint("TOPLEFT", 4, -2)
            row.nameText:SetWidth(150)
            row.nameText:SetJustifyH("LEFT")

            row.fireText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.fireText:SetPoint("TOPRIGHT", -4, -2)
            row.fireText:SetJustifyH("RIGHT")

            row.fixText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.fixText:SetPoint("TOPLEFT", 4, -17)
            row.fixText:SetPoint("TOPRIGHT", -4, -17)
            row.fixText:SetJustifyH("LEFT")

            rosterRows[idx] = row
        end
        row:Show()

        local member = roster[name]
        local cap = CB.State.peers[name]
        local clsHex = GetClassColorHex(member.classFile)
        row.nameText:SetText(clsHex .. member.shortName .. "|r")

        if not cap then
            row.fireText:SetText("|cff888888No Addon|r")
            row.fixText:SetText("|cff666666Waiting for sync / Campfire Buddy not installed|r")
        else
            local fireList = {}
            for _, cf in ipairs(CB.Data.CAMPFIRES) do
                local c = cap.campfires and cap.campfires[cf.key]
                if c then
                    table.insert(fireList, cf.slots .. "(" .. c.status .. ")")
                end
            end
            local cdTag = (cap.cdRemaining and cap.cdRemaining > 0) and (" |cffFF8833CD:" .. math.ceil(cap.cdRemaining / 60) .. "m|r") or ""
            row.fireText:SetText("Fires: " .. (#fireList > 0 and table.concat(fireList, "/") or "-") .. cdTag)

            local fixList = {}
            for _, fam in ipairs(CB.Data.FIXTURES) do
                local f = cap.fixtures and cap.fixtures[fam.key]
                if f then
                    local color = f.status == "B" and "|cff33E659" or (f.status == "S" and "|cffF2C733" or "|cff999999")
                    table.insert(fixList, string.format("%s%s(T%d:%s)|r", color, fam.shortName, f.tier or 1, f.status))
                end
            end
            row.fixText:SetText(#fixList > 0 and table.concat(fixList, ", ") or "|cff777777No fixtures detected|r")
        end
    end

    for i = #names + 1, #rosterRows do
        rosterRows[i]:Hide()
    end
    child:SetHeight(math.max(1, #names * 36))
end

local function RefreshPriorityTab()
    CB.EnsurePriorityOrder()
    local db = CB.GetDB()
    if not db then return end
    local order = db.priorityOrder
    local disabled = db.disabledFixtures

    for i, famKey in ipairs(order) do
        local row = priorityRows[i]
        local fam = CB.Data.FIXTURE_BY_KEY[famKey]
        if row and fam then
            row:Show()
            row.enableCB:SetChecked(not disabled[famKey])
            row.enableCB:SetScript("OnClick", function(self)
                disabled[famKey] = not self:GetChecked()
                CB.RecomputePlan()
            end)

            local excl = fam.exclusiveBuff and (" |cff888888[" .. fam.exclusiveBuff .. "]|r") or ""
            row.label:SetText(string.format("%d. %s - %s%s", i, fam.shortName, fam.buffName, excl))

            row.upBtn:SetEnabled(i > 1)
            row.upBtn:SetScript("OnClick", function()
                if i > 1 then
                    order[i], order[i - 1] = order[i - 1], order[i]
                    CB.RecomputePlan()
                end
            end)

            row.downBtn:SetEnabled(i < #order)
            row.downBtn:SetScript("OnClick", function()
                if i < #order then
                    order[i], order[i + 1] = order[i + 1], order[i]
                    CB.RecomputePlan()
                end
            end)
        end
    end
end

local function FormatSyncTimestamp(ts)
    if not ts or ts <= 0 then
        return "|cffFF8844Never|r"
    end
    local now = time and time() or ts
    local diff = math.max(0, now - ts)
    local clock = date and date("%H:%M", ts) or ""
    local clockSuffix = clock ~= "" and (" (" .. clock .. ")") or ""

    if diff < 60 then
        return "|cff33E659Just now|r" .. clockSuffix
    elseif diff < 3600 then
        return string.format("|cff33E659%dm ago|r%s", math.floor(diff / 60), clockSuffix)
    elseif diff < 86400 then
        local h = math.floor(diff / 3600)
        local m = math.floor((diff % 3600) / 60)
        return string.format("|cffF2C733%dh %dm ago|r%s", h, m, clockSuffix)
    else
        return string.format("|cffFF8844%dd ago|r", math.floor(diff / 86400))
    end
end

function CB.UI.Refresh()
    if not frame or not frame:IsShown() then return end

    local db = CB.GetDB()
    local charDB = CB.GetCharDB()

    UpdateSizeButtonHighlights()
    if db then
        frame.skipClassCB:SetChecked(db.skipClassBuffs)
        frame.includeStashCB:SetChecked(db.includeStash)
        if frame.multiLineCB then
            frame.multiLineCB:SetChecked(db.announceMultiLine ~= false)
        end
    end

    if frame.syncStatusText then
        local profTs = charDB and charDB.lastProfScanAt or 0
        local bankTs = charDB and charDB.lastBankScanAt or 0
        frame.syncStatusText:SetText(string.format(
            "Professions synced: %s   |   Bank synced: %s",
            FormatSyncTimestamp(profTs),
            FormatSyncTimestamp(bankTs)
        ))
    end

    if activeTab == "PLAN" then
        RefreshPlanTab()
    elseif activeTab == "ROSTER" then
        RefreshRosterTab()
    elseif activeTab == "PRIORITIES" then
        RefreshPriorityTab()
    end

    CB.UI.UpdateActionButton()
end

function CB.UI.Toggle()
    local f = BuildMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        SetActiveTab(activeTab)
        CB.ScheduleRescan(true)
        if CB.Comm and CB.Comm.RequestSync then
            CB.Comm.RequestSync()
        end
    end
end

function CB.UI.HideAll()
    if frame and frame:IsShown() then
        frame:Hide()
    end
    if myBuffsFrame and myBuffsFrame:IsShown() then
        myBuffsFrame:Hide()
    end
end

-- ================= MY BUFFS & MATS WINDOW =================

local function FormatReagentDetails(details, fallbackReagents, kitInBags, kitInTotal, kitName)
    if kitInBags and kitInBags > 0 and kitName then
        return string.format("|cff33E659%s x%d (Bags)|r", kitName, kitInBags)
    end
    if details and #details > 0 then
        local parts = {}
        for _, d in ipairs(details) do
            if d.bagCount >= d.needed then
                table.insert(parts, string.format("|cff33E659%s %d/%d (Bags)|r", d.name, d.bagCount, d.needed))
            elseif d.totalCount >= d.needed then
                table.insert(parts, string.format("|cffF2C733%s %d/%d bags, %d stash|r", d.name, d.bagCount, d.needed, d.bankCount))
            else
                table.insert(parts, string.format("|cffFF5555%s %d/%d (Missing)|r", d.name, d.totalCount, d.needed))
            end
        end
        return table.concat(parts, "  |  ")
    end
    if fallbackReagents and #fallbackReagents > 0 then
        local parts = {}
        for _, r in ipairs(fallbackReagents) do
            table.insert(parts, string.format("|cff888888%s x%d|r", r.name or "Reagent", r.count or 1))
        end
        return table.concat(parts, ", ")
    end
    return "|cff888888No reagents required|r"
end

local function BuildMyBuffsFrame()
    if myBuffsFrame then return myBuffsFrame end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    myBuffsFrame = CreateFrame("Frame", "BagOfTricksCampfireMyBuffsFrame", UIParent, template)
    myBuffsFrame:SetSize(460, 460)
    myBuffsFrame:SetPoint("CENTER", 260, 0)
    myBuffsFrame:SetMovable(true)
    myBuffsFrame:EnableMouse(true)
    myBuffsFrame:RegisterForDrag("LeftButton")
    myBuffsFrame:SetClampedToScreen(true)
    myBuffsFrame:SetFrameStrata("DIALOG")
    ApplyBackdrop(myBuffsFrame, 0.95)

    myBuffsFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    myBuffsFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "BagOfTricksCampfireMyBuffsFrame")
    end

    myBuffsFrame.title = myBuffsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    myBuffsFrame.title:SetPoint("TOPLEFT", 14, -12)
    myBuffsFrame.title:SetText("|cffFF9933My Campfire Buffs & Mats|r")

    local closeBtn = CreateFrame("Button", nil, myBuffsFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    myBuffsFrame.headerText = myBuffsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    myBuffsFrame.headerText:SetPoint("TOPLEFT", 14, -38)
    myBuffsFrame.headerText:SetJustifyH("LEFT")

    local rescanBtn = CreateButton(myBuffsFrame, 68, 22, "Rescan", function()
        CB.ScheduleRescan(true)
    end)
    rescanBtn:SetPoint("TOPRIGHT", -14, -34)

    myBuffsFrame.showUnknownCB = CreateCheckbox(myBuffsFrame, "Show unlearned fixtures", function(checked)
        showUnknownMyBuffs = checked and true or false
        CB.UI.RefreshMyBuffs()
    end)
    myBuffsFrame.showUnknownCB:SetPoint("TOPLEFT", 12, -58)

    local listBox = CreateFrame("Frame", nil, myBuffsFrame, template)
    listBox:SetPoint("TOPLEFT", 12, -84)
    listBox:SetPoint("BOTTOMRIGHT", -12, 34)
    ApplyBackdrop(listBox, 0.55)

    local scroll = CreateFrame("ScrollFrame", nil, listBox, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)

    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(400, 1)
    scroll:SetScrollChild(child)
    myBuffsFrame.child = child

    myBuffsFrame.footerText = myBuffsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    myBuffsFrame.footerText:SetPoint("BOTTOMLEFT", 14, 12)
    myBuffsFrame.footerText:SetPoint("BOTTOMRIGHT", -14, 12)
    myBuffsFrame.footerText:SetJustifyH("LEFT")

    myBuffsFrame:Hide()
    return myBuffsFrame
end

local function GetOrCreateMyBuffsRow(idx)
    local row = myBuffsRows[idx]
    if row then return row end

    row = CreateFrame("Frame", nil, myBuffsFrame.child)
    row:SetSize(400, 38)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()

    row.topLeft = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.topLeft:SetPoint("TOPLEFT", 6, -4)
    row.topLeft:SetWidth(285)
    row.topLeft:SetJustifyH("LEFT")

    row.topRight = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.topRight:SetPoint("TOPRIGHT", -6, -4)
    row.topRight:SetWidth(105)
    row.topRight:SetJustifyH("RIGHT")

    row.bottomText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.bottomText:SetPoint("TOPLEFT", 6, -20)
    row.bottomText:SetPoint("TOPRIGHT", -6, -20)
    row.bottomText:SetJustifyH("LEFT")

    myBuffsRows[idx] = row
    return row
end

function CB.UI.RefreshMyBuffs()
    if not myBuffsFrame or not myBuffsFrame:IsShown() then return end

    local cap = CB.State.localCap or (CB.Scanner and CB.Scanner.ScanLocal())
    if not cap then return end

    local clsHex = GetClassColorHex(cap.classFile)
    local cdText
    if cap.cdRemaining and cap.cdRemaining > 0 then
        local m = math.floor(cap.cdRemaining / 60)
        local s = cap.cdRemaining % 60
        cdText = string.format("|cffFF8833Fixture CD: %dm %02ds|r", m, s)
    else
        cdText = "|cff33E659Fixture CD: Ready|r"
    end
    myBuffsFrame.headerText:SetText(string.format("%s%s|r   |   %s", clsHex, CB.ShortName(cap.name), cdText))

    local entries = {}

    table.insert(entries, { isHeader = true, title = "Campfires (Cooking)" })
    local anyFire = false
    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        local info = cap.campfires and cap.campfires[cf.key]
        if info or showUnknownMyBuffs then
            anyFire = true
            table.insert(entries, {
                isHeader = false,
                title = string.format("%s |cffaaaaaa(%d slots)|r", cf.name, cf.slots),
                status = info and info.status or "UNKNOWN",
                matLine = info
                    and FormatReagentDetails(info.reagentDetails, cf.reagents, info.kitInBags, info.kitInTotal, cf.itemNames and cf.itemNames[1])
                    or ("|cff777777Not learned  -  " .. FormatReagentDetails(nil, cf.reagents) .. "|r"),
            })
        end
    end
    if not anyFire then
        table.insert(entries, {
            isHeader = false,
            title = "|cff888888No campfires detected yet|r",
            status = "UNKNOWN",
            matLine = "|cff777777Open Cooking once or check 'Show unlearned fixtures'.|r",
        })
    end

    table.insert(entries, { isHeader = true, title = "Profession Buffs & Fixtures" })
    local anyFix = false
    for _, fam in ipairs(CB.Data.FIXTURES) do
        local info = cap.fixtures and cap.fixtures[fam.key]
        if info or showUnknownMyBuffs then
            anyFix = true
            local tier = info and info.tier or 1
            local tierInfo = CB.Data.GetFixtureTierInfo(fam.key, tier)
            local fixName = (tierInfo and tierInfo.name) or fam.shortName
            local tierTag = info and ("|cff88CCFF[T" .. tier .. "]|r ") or ""
            local statusLabel = nil
            if info and info.status == CB.Data.STATUS.ON_COOLDOWN and info.matStatus then
                statusLabel = "On CD (" .. (info.matStatus == "B" and "Bags" or (info.matStatus == "S" and "Stash" or "No Mats")) .. ")"
            end
            table.insert(entries, {
                isHeader = false,
                title = string.format("%s%s |cffaaaaaa(%s)|r", tierTag, fixName, fam.buffName),
                status = info and info.status or "UNKNOWN",
                statusLabel = statusLabel,
                matLine = info
                    and FormatReagentDetails(info.reagentDetails, tierInfo and tierInfo.reagents)
                    or ("|cff777777Not learned (" .. fam.profession .. ")  -  " .. FormatReagentDetails(nil, tierInfo and tierInfo.reagents) .. "|r"),
            })
        end
    end
    if not anyFix then
        table.insert(entries, {
            isHeader = false,
            title = "|cff888888No profession fixtures detected yet|r",
            status = "UNKNOWN",
            matLine = "|cff777777Open your Profession window once to cache learned recipes.|r",
        })
    end

    local yOffset = 0
    for idx, entry in ipairs(entries) do
        local row = GetOrCreateMyBuffsRow(idx)
        row:Show()
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -yOffset)

        if entry.isHeader then
            row:SetHeight(22)
            row.bg:SetColorTexture(0.25, 0.18, 0.08, 0.55)
            row.topLeft:SetText("|cffFFCC66" .. entry.title .. "|r")
            row.topRight:SetText("")
            row.bottomText:SetText("")
            yOffset = yOffset + 24
        else
            row:SetHeight(38)
            if idx % 2 == 0 then
                row.bg:SetColorTexture(1, 1, 1, 0.04)
            else
                row.bg:SetColorTexture(1, 1, 1, 0.015)
            end
            row.topLeft:SetText(entry.title)
            if entry.status == "UNKNOWN" then
                row.topRight:SetTextColor(0.55, 0.55, 0.55)
                row.topRight:SetText("Unlearned")
            else
                local col = CB.Data.STATUS_COLORS[entry.status] or { 0.8, 0.8, 0.8 }
                row.topRight:SetTextColor(col[1], col[2], col[3])
                row.topRight:SetText(entry.statusLabel or CB.Data.STATUS_LABELS[entry.status] or entry.status)
            end
            row.bottomText:SetText(entry.matLine)
            yOffset = yOffset + 40
        end
    end

    for i = #entries + 1, #myBuffsRows do
        myBuffsRows[i]:Hide()
    end
    myBuffsFrame.child:SetHeight(math.max(1, yOffset))

    local charDB = CB.GetCharDB()
    local profTs = charDB and charDB.lastProfScanAt or 0
    local bankTs = charDB and charDB.lastBankScanAt or 0
    myBuffsFrame.footerText:SetText(string.format(
        "Professions synced: %s   |   Bank synced: %s",
        FormatSyncTimestamp(profTs),
        FormatSyncTimestamp(bankTs)
    ))
end

function CB.UI.ToggleMyBuffs()
    local f = BuildMyBuffsFrame()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        CB.ScheduleRescan(false)
        CB.UI.RefreshMyBuffs()
    end
end
