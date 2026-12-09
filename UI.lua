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

-- spells that appear in a macro (its {id} tokens and its icon spell): name -> id
local function MacroSpells(macro)
    local list, seen = {}, {}
    local function add(id)
        local name = id and ns.SpellName(id)
        if name and not seen[name] then seen[name] = true; list[#list + 1] = { name = name, id = id } end
    end
    for token in macro.body:gmatch("{([^}]+)}") do
        for part in token:gmatch("[^|]+") do add(tonumber(part)) end
    end
    add(macro.icon)
    table.sort(list, function(a, b) return #a.name > #b.name end)   -- Dire Bear Form before Bear Form
    return list
end

-- spell names in the description become links (hover shows the spell)
local function LinkSpells(macro, text)
    local list = MacroSpells(macro)
    for i, spell in ipairs(list) do
        local pattern = spell.name:gsub("%p", "%%%0")
        text = text:gsub(pattern, "\1" .. i .. "\2")
    end
    return (text:gsub("\1(%d+)\2", function(i)
        local spell = list[tonumber(i)]
        return "|cff1a4f8f|Hspell:" .. spell.id .. "|h" .. spell.name .. "|h|r"
    end))
end

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function IconOf(macro)
    if not macro.body:find("#showtooltip", 1, true) then
        return ns.MacroTexture(macro) or QUESTION   -- creative / general icon, as on the action bar
    end
    if macro.item then
        local tex
        if C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(macro.item) end
        if not tex and GetItemIcon then tex = GetItemIcon(macro.item) end
        if tex then return tex end
    end
    if macro.icon then
        local tex
        if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(macro.icon) end
        if not tex and GetSpellTexture then tex = GetSpellTexture(macro.icon) end
        if tex then return tex end
        if macro.iconFallback then return macro.iconFallback end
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
    if ns.PlayerClass() == "DRUID" then list[#list + 1] = "builder" end
    list[#list + 1] = "smart"
    return list
end

local BUTTON_TEXT = {
    new = "Add", outdated = "Update", same = "Remove",
    taken = "Name taken", unknown = "Unknown spell", toolong = "Too long", full = "No free slot",
}

local function Refresh()
    if not window or not window:IsShown() then return end
    local keys = VisibleGroups()
    if not selected or not tContains(keys, selected) then selected = keys[1] end
    local group = ns.groups[selected]    -- nil on the Form Builder tab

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
        if key == "builder" then
            b:SetText("Form Builder")
        elseif key == "smart" then
            b:SetText("Smart Cast")
        else
            local added, total = 0, 0
            for _, macro in ipairs(ns.groups[key].macros) do
                if ns.Applies(ns.groups[key], macro) then
                    total = total + 1
                    local state = ns.Evaluate(ns.groups[key], macro)
                    if state == "same" or state == "outdated" then added = added + 1 end
                end
            end
            b:SetText(ns.groups[key].label .. " " .. added .. "/" .. total)
        end
        b:Show()
        if key == selected then b:LockHighlight() else b:UnlockHighlight() end
    end
    for i = #keys + 1, #tabButtons do tabButtons[i]:Hide() end

    -- the Form Builder tab replaces the macro list
    local panelTab = selected == "builder" or selected == "smart"
    window.list:SetShown(not panelTab)
    window.slider:SetShown(false)
    window.addAll:SetShown(not panelTab)
    window.hint:SetShown(not panelTab)
    if window.builderPanel then window.builderPanel:SetShown(selected == "builder") end
    if window.smartPanel then window.smartPanel:SetShown(selected == "smart") end
    if panelTab then
        if selected == "builder" and ns.BuilderRefresh then ns.BuilderRefresh() end
        if selected == "smart" and ns.SmartRefresh then ns.SmartRefresh() end
        return
    end

    -- macros of the selected tab
    wipe(current)
    for _, macro in ipairs(group.macros) do
        if ns.Applies(group, macro) then current[#current + 1] = macro end
    end
    -- macros you already have (added / outdated) first, unless switched off in the settings
    if MacroBuddyDB.activeFirst ~= false then
        local have, rest = {}, {}
        for _, macro in ipairs(current) do
            local state = ns.Evaluate(group, macro)
            local list = (state == "same" or state == "outdated") and have or rest
            list[#list + 1] = macro
        end
        wipe(current)
        for _, macro in ipairs(have) do current[#current + 1] = macro end
        for _, macro in ipairs(rest) do current[#current + 1] = macro end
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
            row.desc:Clear()
            row.desc:AddMessage(LinkSpells(macro, macro.desc), 0.15, 0.09, 0.03)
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

    -- a message frame, so spell names in the text can be hovered
    row.desc = CreateFrame("ScrollingMessageFrame", nil, row)
    row.desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
    row.desc:SetPoint("RIGHT", row.button, "LEFT", -34, 0)
    row.desc:SetHeight(46)
    row.desc:SetFontObject(GameFontHighlightSmall)
    row.desc:SetJustifyH("LEFT")
    row.desc:SetFading(false)
    row.desc:SetMaxLines(8)
    pcall(row.desc.SetInsertMode, row.desc, "TOP")
    row.desc:EnableMouseWheel(false)
    row.desc:SetHyperlinksEnabled(true)
    row.desc:SetScript("OnHyperlinkEnter", function(self, link)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetHyperlink(link)
        GameTooltip:Show()
    end)
    row.desc:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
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

    -- the settings page links back to this window with its own button
    window.settings = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    window.settings:SetSize(100, 26)
    window.settings:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 20, 14)
    window.settings:SetText("Settings")
    window.settings:SetScript("OnClick", function()
        window:Hide()
        ns.OpenSettings()
    end)

    if ns.PlayerClass() == "DRUID" and ns.CreateBuilderPanel then
        local panel = ns.CreateBuilderPanel(window)
        panel:SetPoint("TOPLEFT", window.list, "TOPLEFT", 0, 0)
        panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -20, 50)
        window.builderPanel = panel
    end

    if ns.CreateSmartPanel then
        local panel = ns.CreateSmartPanel(window)
        panel:SetPoint("TOPLEFT", window.list, "TOPLEFT", 0, 0)
        panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -20, 50)
        window.smartPanel = panel
    end

    window.hint = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.hint:SetPoint("LEFT", window.settings, "RIGHT", 12, 0)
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

-- /mab builder: the window, on the Form Builder tab
function ns.ToggleBuilder()
    if ns.PlayerClass() ~= "DRUID" then ns.Print("the form builder is for druids."); return end
    if not window then CreateWindow() end
    if window:IsShown() and selected == "builder" then
        window:Hide()
    else
        selected = "builder"
        window:Show()
        Refresh()
    end
end

ns.OnChanged = Refresh

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", Refresh)

-- Settings > AddOns > Macro Buddy
local settingsCategory

function ns.OpenSettings()
    if settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(settingsCategory:GetID())
    end
end

local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    panel.name = "Macro Buddy"
    local db = MacroBuddyDB

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Macro Buddy")

    local function Section(text, anchor, offsetY)
        local h = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        h:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)
        h:SetText(text)
        local line = panel:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 0.82, 0, 0.35)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -4)
        line:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
        return h
    end

    local function Check(anchor, offsetY, text, get, set)
        local c = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        c:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", offsetY == 0 and 0 or -4, offsetY)
        c.Text:SetText(text)
        c:SetChecked(get())
        c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
        return c
    end

    -- Macros
    local head1 = Section("Macros", title, -16)
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(180, 26)
    open:SetPoint("TOPLEFT", head1, "BOTTOMLEFT", 0, -14)
    open:SetText("Open Macro Buddy")
    open:SetScript("OnClick", function()
        if HideUIPanel and SettingsPanel then HideUIPanel(SettingsPanel) end
        if not (window and window:IsShown()) then ns.ToggleWindow() end
    end)
    local minimap = Check(open, -8, "Show the minimap button (left click: window, right click: Gather mode)",
        function() return not db.minimapHide end,
        function(v) db.minimapHide = not v; if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end end)
    local creative = Check(minimap, 0, "Creative icons (a fitting picture for each macro; off: one general icon per kind)",
        function() return db.creativeIcons ~= false end,
        function(v) db.creativeIcons = v; ns.RefreshIcons() end)

    local first = Check(creative, 0, "Show the macros you already have at the top of each tab",
        function() return db.activeFirst ~= false end,
        function(v) db.activeFirst = v; if ns.OnChanged then ns.OnChanged() end end)

    -- Gather mode
    local head2 = Section("Gather mode (the Gather macro)", first, -14)
    local last = head2
    local first = true
    local labels = {
        tracking = "Find Herbs on",
        grass = "Hide grass and ground clutter",
        autoloot = "Auto loot on",
        interact = "Loot and gather with a key press (Interact key)",
    }
    for _, key in ipairs(ns.gatherParts.order) do
        last = Check(last, first and -12 or 0, labels[key],
            function() return ns.GatherDB().parts[key] end,
            function(v) ns.GatherDB().parts[key] = v end)
        first = false
    end
    local keep = Check(last, 0, "Keep Find Herbs on: leaving Gather mode leaves it on, and it comes back after login and death",
        function() return ns.GatherDB().keepHerbs end,
        function(v) ns.GatherDB().keepHerbs = v; if v then ns.EnsureHerbs() end end)
    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", keep, "BOTTOMLEFT", 4, -10)
    note:SetPoint("RIGHT", panel, "RIGHT", -24, 0)
    note:SetJustifyH("LEFT")
    note:SetText("Press the Gather macro again and every setting goes back the way it was. Key loot needs a key bound to \"Interact With Target\" (Options > Key Bindings > Targeting).")

    settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, "Macro Buddy")
    Settings.RegisterAddOnCategory(settingsCategory)
end
ns.RegisterSettings = RegisterSettings

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function() pcall(RegisterSettings) end)
