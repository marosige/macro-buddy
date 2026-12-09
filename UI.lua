--[[
Macro Buddy window (/mab): a Blizzard window styled like Trainer Buddy's new
spells popup. One tab per macro group (Druid, Herbalism, ...), every macro
with its icon, a short description and an Add / Update / Remove button.
]]

local ADDON, ns = ...

local PAPER    = "Interface\\AddOns\\MacroBuddy\\paper.tga"
local PORTRAIT = "Interface\\AddOns\\MacroBuddy\\icon.tga"
local QUESTION = 134400

local WIDTH, HEIGHT = 640, 470
local TAB_W, TAB_H = 150, 30
local ROW_H, ROWS = 66, 5
local LIST_W = WIDTH - TAB_W - 76   -- leaves room for the scroll bar inside the window

local window, tabButtons, rows = nil, {}, {}
local selected            -- key of the selected group
local offset = 0          -- first visible macro (0-based)
local current = {}        -- macros shown in the selected tab

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function IconOf(macro)
    if macro.item then
        local tex
        if C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(macro.item) end
        if not tex and GetItemIcon then tex = GetItemIcon(macro.item) end
        if tex then return tex end
    end
    if macro.texture then
        return macro.texture:find("\\") and macro.texture or ("Interface\\Icons\\" .. macro.texture)
    end
    if macro.icon then
        local tex
        if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(macro.icon) end
        if not tex and GetSpellTexture then tex = GetSpellTexture(macro.icon) end
        if tex then return tex end
    end
    return QUESTION
end

-- groups that have something for this character; "custom" only when it has macros
local function VisibleGroups()
    local list = {}
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        if group then
            local any = false
            for _, macro in ipairs(group.macros) do
                if ns.Applies(group, macro) then any = true; break end
            end
            if any then list[#list + 1] = key end
        end
    end
    return list
end

local BUTTON_TEXT = {
    new = "Add", outdated = "Update", same = "Remove",
    taken = "Name taken", unknown = "Unknown spell", toolong = "Too long", full = "No free slot",
}

local function Refresh()
    if not window or not window:IsShown() then return end
    local keys = VisibleGroups()
    if not selected or not ns.groups[selected] or not tContains(keys, selected) then selected = keys[1] end
    local group = ns.groups[selected]

    -- tabs
    for i, key in ipairs(keys) do
        local b = tabButtons[i]
        if not b then
            b = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
            b:SetSize(TAB_W, TAB_H)
            b:SetPoint("TOPLEFT", window, "TOPLEFT", 18, -72 - (i - 1) * (TAB_H + 4))
            b:SetScript("OnClick", function(self)
                selected, offset = self.key, 0
                Refresh()
            end)
            tabButtons[i] = b
        end
        b.key = key
        local added, total = 0, 0
        for _, macro in ipairs(ns.groups[key].macros) do
            if ns.Applies(ns.groups[key], macro) then
                total = total + 1
                local state = ns.Evaluate(ns.groups[key], macro)
                if state == "same" or state == "outdated" then added = added + 1 end
            end
        end
        b:SetText(ns.groups[key].label .. " " .. added .. "/" .. total)
        b:Show()
        if key == selected then b:LockHighlight() else b:UnlockHighlight() end
    end
    for i = #keys + 1, #tabButtons do tabButtons[i]:Hide() end

    -- macros of the selected tab
    wipe(current)
    for _, macro in ipairs(group.macros) do
        if ns.Applies(group, macro) then current[#current + 1] = macro end
    end
    local maxOffset = math.max(0, #current - ROWS)
    offset = math.min(offset, maxOffset)
    window.slider:SetMinMaxValues(0, maxOffset)
    window.slider:SetValue(offset)
    window.slider:SetShown(maxOffset > 0)

    local combat = InCombatLockdown()
    local addable = 0
    for _, macro in ipairs(current) do
        local state = ns.Evaluate(group, macro)
        if state == "new" or state == "outdated" then addable = addable + 1 end
    end

    for i = 1, ROWS do
        local row, macro = rows[i], current[offset + i]
        if macro then
            local state, _, err = ns.Evaluate(group, macro)
            row.macro, row.group = macro, group
            row.icon:SetTexture(IconOf(macro))
            row.name:SetText(macro.name)
            row.desc:SetText(err and (macro.desc .. "\n|cffff8080" .. err .. "|r") or macro.desc)
            row.button:SetText(BUTTON_TEXT[state] or state)
            row.button:SetEnabled(not combat and (state == "new" or state == "outdated" or state == "same"))
            row.check:SetShown(state == "same")
            row:Show()
        else
            row:Hide()
        end
    end

    window.addAll:SetText("Add all (" .. addable .. ")")
    window.addAll:SetEnabled(not combat and addable > 0)
end

local function CreateRow(i)
    local row = CreateFrame("Frame", nil, window.list)
    row:SetSize(LIST_W, ROW_H)
    row:SetPoint("TOPLEFT", window.list, "TOPLEFT", 0, -(i - 1) * ROW_H)

    row.line = row:CreateTexture(nil, "BORDER")
    row.line:SetColorTexture(0.35, 0.25, 0.1, 0.45)
    row.line:SetPoint("BOTTOMLEFT", 0, 0)
    row.line:SetPoint("BOTTOMRIGHT", 0, 0)
    row.line:SetHeight(1)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(40, 40)
    row.icon:SetPoint("LEFT", 6, 0)
    if HasAtlas("UI-HUD-ActionBar-IconFrame") then
        row.frame = row:CreateTexture(nil, "OVERLAY")
        row.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
        row.frame:SetAllPoints(row.icon)
    end

    row.button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.button:SetSize(104, 24)
    row.button:SetPoint("RIGHT", -4, 0)
    row.button:SetScript("OnClick", function()
        local macro, group = row.macro, row.group
        local state = ns.Evaluate(group, macro)
        if state == "same" then ns.RemoveOne(group, macro) else ns.AddOne(group, macro) end
    end)

    row.check = row:CreateTexture(nil, "OVERLAY")
    row.check:SetSize(20, 20)
    row.check:SetPoint("RIGHT", row.button, "LEFT", -6, 0)
    if HasAtlas("common-icon-checkmark") then
        row.check:SetAtlas("common-icon-checkmark")
    else
        row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    end

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.name:SetJustifyH("LEFT")

    row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.desc:SetPoint("RIGHT", row.button, "LEFT", -34, 0)
    row.desc:SetJustifyH("LEFT")
    row.desc:SetJustifyV("TOP")
    row.desc:SetTextColor(0.15, 0.09, 0.03)
    return row
end

local function CreateWindow()
    local db = MacroBuddyDB
    local ok, frame = pcall(CreateFrame, "Frame", "MacroBuddyWindow", UIParent, "PortraitFrameTemplate")
    if not ok then frame = CreateFrame("Frame", "MacroBuddyWindow", UIParent) end
    window = frame
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    local pos = db.windowPos
    if pos then
        window:ClearAllPoints()
        window:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.SetUserPlaced then self:SetUserPlaced(false) end
        local point, _, relPoint, x, y = self:GetPoint()
        db.windowPos = { point, relPoint, x, y }
    end)
    window:SetScript("OnShow", Refresh)

    pcall(function()
        if window.SetTitle then window:SetTitle("Macro Buddy")
        elseif window.TitleContainer then window.TitleContainer.TitleText:SetText("Macro Buddy") end
    end)
    pcall(function()
        if window.SetPortraitToAsset then window:SetPortraitToAsset(PORTRAIT)
        elseif window.PortraitContainer then window.PortraitContainer.portrait:SetTexture(PORTRAIT) end
    end)
    pcall(function()
        local paper = window:CreateTexture(nil, "ARTWORK", nil, -2)
        paper:SetTexture(PAPER)
        paper:SetPoint("TOPLEFT", 4, -22)
        paper:SetPoint("BOTTOMRIGHT", -4, 4)
    end)

    -- list area on the right of the tabs
    window.list = CreateFrame("Frame", nil, window)
    window.list:SetSize(LIST_W, ROW_H * ROWS)
    window.list:SetPoint("TOPLEFT", window, "TOPLEFT", TAB_W + 36, -72)
    window.list:EnableMouseWheel(true)
    window.list:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, offset - delta)
        Refresh()
    end)
    for i = 1, ROWS do rows[i] = CreateRow(i) end

    -- own thin scroll bar (a template slider keeps its horizontal width and sticks out of the window)
    window.slider = CreateFrame("Slider", nil, window)
    window.slider:SetOrientation("VERTICAL")
    window.slider:SetWidth(14)
    window.slider:SetPoint("TOPLEFT", window.list, "TOPRIGHT", 8, -2)
    window.slider:SetPoint("BOTTOMLEFT", window.list, "BOTTOMRIGHT", 8, 2)
    window.slider.track = window.slider:CreateTexture(nil, "BACKGROUND")
    window.slider.track:SetAllPoints()
    window.slider.track:SetColorTexture(0.2, 0.12, 0.04, 0.35)
    window.slider:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    window.slider:GetThumbTexture():SetSize(18, 24)
    window.slider:SetValueStep(1)
    window.slider:SetObeyStepOnDrag(true)
    window.slider:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        if value ~= offset then offset = value; Refresh() end
    end)

    window.addAll = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    window.addAll:SetSize(140, 26)
    window.addAll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -34, 14)
    window.addAll:SetScript("OnClick", function()
        ns.Make(selected)
    end)

    window.hint = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.hint:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 20, 20)
    window.hint:SetPoint("RIGHT", window.addAll, "LEFT", -10, 0)
    window.hint:SetJustifyH("LEFT")
    window.hint:SetTextColor(0.15, 0.09, 0.03)
    window.hint:SetText("Add a macro, then drag it from /macro onto your action bar.")

    tinsert(UISpecialFrames, "MacroBuddyWindow")
    window:Hide()
end

function ns.ToggleWindow()
    if not window then CreateWindow() end
    window:SetShown(not window:IsShown())
end

ns.OnChanged = Refresh

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", Refresh)

-- Settings > AddOns > Macro Buddy: just a way to open the window
local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    panel.name = "Macro Buddy"
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Macro Buddy")
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(180, 26)
    button:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
    button:SetText("Open Macro Buddy")
    button:SetScript("OnClick", function()
        if HideUIPanel and SettingsPanel then HideUIPanel(SettingsPanel) end
        if not (window and window:IsShown()) then ns.ToggleWindow() end
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, "Macro Buddy")
    Settings.RegisterAddOnCategory(category)
end
local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function() pcall(RegisterSettings) end)
