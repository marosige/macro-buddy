--[[
Form Builder (/mab builder, druids): build one macro at a time. The editor lists
your forms with one slot next to each; drag a spell from the spellbook into a
slot. The macro casts the spell of the form you are in, so one button on any
bar does something different in Bear, Cat, Travel ... It is rewritten by
itself when you edit it, learn a form or change spec (after combat if needed).
]]

local ADDON, ns = ...

local PORTRAIT = "Interface\\AddOns\\MacroBuddy\\icon.tga"
local PAPER    = "Interface\\AddOns\\MacroBuddy\\paper.tga"
local MAX_BODY, MAX_MACROS = 255, 30
local CELL, GAP, LABEL_W = 36, 4, 110

-- form rows. ids: the form spells (Forever / retail IDs), used to find the form index
-- at the time the macros are written (indexes depend on which forms you know).
local FORMS = {
    { key = "none",    name = "No form",   cond = "noform" },
    { key = "bear",    name = "Bear",      ids = { 5487, 9634 } },
    { key = "aquatic", name = "Aquatic",   ids = { 1066 } },
    { key = "cat",     name = "Cat",       ids = { 768 } },
    { key = "travel",  name = "Travel",    ids = { 783 } },
    { key = "moonkin", name = "Moonkin",   ids = { 24858 } },
}
local FORM_SPELLS = {}   -- every form spell: cast with "!" so pressing it never leaves the form
for _, f in ipairs(FORMS) do for _, id in ipairs(f.ids or {}) do FORM_SPELLS[id] = true end end


local frame, cells, labels, listButtons = nil, {}, {}, {}
local selected = 1
local pending = false
local LIST_ROWS = 8

local function DB()
    MacroBuddyCharDB = MacroBuddyCharDB or {}
    local b = MacroBuddyCharDB.builder
    if not b or not b.macros then
        local old = b      -- 1.7.0 slot table: its "Form N" macros are cleaned up
        b = { macros = {}, written = {} }
        if old and old.cells then for i = 1, 24 do b.written["Form " .. i] = true end end
        MacroBuddyCharDB.builder = b
    end
    return b
end

local function Texture(id)
    local tex
    if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(id) end
    if not tex and GetSpellTexture then tex = GetSpellTexture(id) end
    return tex
end

-- the forms this character has, with their current "[form:N]" condition
local function ActiveForms()
    local list = { { key = "none", name = "No form", cond = "noform" } }
    local num = GetNumShapeshiftForms and GetNumShapeshiftForms() or 0
    for i = 1, num do
        local _, _, _, spellID = GetShapeshiftFormInfo(i)
        for _, f in ipairs(FORMS) do
            for _, id in ipairs(f.ids or {}) do
                if id == spellID then list[#list + 1] = { key = f.key, name = f.name, cond = "form:" .. i } end
            end
        end
    end
    return list
end

local function MacroBody(m, forms)
    local parts = {}
    for _, f in ipairs(forms) do
        local id = m.spells[f.key]
        local name = id and ns.SpellName(id)
        if name then
            parts[#parts + 1] = string.format("[%s] %s%s", f.cond, FORM_SPELLS[id] and "!" or "", name)
        end
    end
    if #parts == 0 then return nil end
    return "#showtooltip\n/cast " .. table.concat(parts, "; ")
end

-- write / update / remove the macros
local function Apply(quiet)
    if InCombatLockdown() then pending = true; return end
    pending = false
    local b = DB()
    local forms = ActiveForms()
    local owned = ns.OwnedTable(true)
    local now, made = {}, 0
    for _, m in ipairs(b.macros) do
        local body = m.name ~= "" and MacroBody(m, forms)
        if body then
            if #body > MAX_BODY then
                ns.Print(m.name .. " is too long for a macro, remove a spell.")
            else
                local result, err = ns.Upsert(m.name, body, true)
                if result then now[m.name] = true; made = made + 1
                else ns.Print("skipped " .. m.name .. " (" .. err .. ")") end
            end
        end
    end
    -- macros we wrote earlier that are gone, renamed or empty now
    for name in pairs(b.written) do
        if not now[name] then
            local index = ns.FindMacro(name)
            if index and owned[name] then DeleteMacro(index); owned[name] = nil end
        end
    end
    b.written = now
    if ns.OnChanged then ns.OnChanged() end
    if not quiet then ns.Print(made .. " form macros up to date.") end
end
ns.BuilderApply = Apply

local waiting
local function Later()
    if waiting then return end
    waiting = true
    C_Timer.After(1.5, function() waiting = false; Apply(true) end)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function SpellFromCursor()
    local kind, a, _, d = GetCursorInfo()
    if kind == "spell" then
        local id = d or a
        if type(id) == "number" then return id end
    end
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local b = DB()
    if selected > #b.macros then selected = #b.macros end
    if selected < 1 then selected = 1 end
    for i = 1, LIST_ROWS do
        local m, btn = b.macros[i], listButtons[i]
        btn:SetShown(m ~= nil)
        if m then
            btn:SetText(m.name ~= "" and m.name or "(unnamed)")
            btn:SetEnabled(i ~= selected)
        end
    end
    frame.new:SetEnabled(#b.macros < math.min(MAX_MACROS, LIST_ROWS))
    local m = b.macros[selected]
    frame.editor:SetShown(m ~= nil)
    frame.empty:SetShown(m == nil)
    if not m then return end
    if frame.name:GetText() ~= m.name then frame.name:SetText(m.name) end
    local forms = ActiveForms()
    for r = 1, #FORMS do
        local f = forms[r]
        labels[r]:SetShown(f ~= nil)
        cells[r].form = f and f.key
        if f then
            labels[r]:SetText(f.name)
            local id = m.spells[f.key]
            cells[r].icon:SetTexture(id and Texture(id) or nil)
            cells[r].icon:SetShown(id ~= nil)
            cells[r].spell:SetText(id and ns.SpellName(id) or "")
            cells[r]:Show()
        else
            cells[r]:Hide()
            cells[r].spell:SetText("")
        end
    end
end

local function SetCell(r, id)
    local m = DB().macros[selected]
    if not m or not cells[r].form then return end
    m.spells[cells[r].form] = id
    Refresh()
    Apply(true)
end

local function CreateCell(r)
    local cell = CreateFrame("Button", nil, frame.editor)
    cell:SetSize(CELL, CELL)
    cell:SetPoint("TOPLEFT", frame.editor, "TOPLEFT", LABEL_W, -(44 + (r - 1) * (CELL + GAP)))
    cell.bg = cell:CreateTexture(nil, "BACKGROUND")
    cell.bg:SetAllPoints()
    cell.bg:SetColorTexture(0.08, 0.05, 0.02, 0.55)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetPoint("TOPLEFT", 2, -2)
    cell.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    cell.spell = frame.editor:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cell.spell:SetPoint("LEFT", cell, "RIGHT", 10, 0)
    cell.spell:SetTextColor(0.15, 0.09, 0.03)
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:RegisterForDrag("LeftButton")
    local function drop()
        local id = SpellFromCursor()
        if id and cell.form then ClearCursor(); SetCell(r, id); return true end
    end
    cell:SetScript("OnReceiveDrag", drop)
    cell:SetScript("OnClick", function(_, button)
        if drop() then return end
        local m = DB().macros[selected]
        if button == "RightButton" and m and cell.form and m.spells[cell.form] then SetCell(r, nil) end
    end)
    cell:SetScript("OnDragStart", function()
        local m = DB().macros[selected]
        local id = m and cell.form and m.spells[cell.form]
        local pickup = (C_Spell and C_Spell.PickupSpell) or PickupSpell
        if id and pickup then pickup(id); SetCell(r, nil) end
    end)
    return cell
end

local function NewMacro()
    local b = DB()
    local n = #b.macros + 1
    local name = "Form " .. n
    local taken = true
    while taken do
        taken = false
        for _, m in ipairs(b.macros) do if m.name == name then taken = true; n = n + 1; name = "Form " .. n end end
    end
    b.macros[#b.macros + 1] = { name = name, spells = {} }
    selected = #b.macros
    Refresh()
end

local function CreateFrameOnce()
    local ok, f = pcall(CreateFrame, "Frame", "MacroBuddyBuilder", UIParent, "PortraitFrameTemplate")
    if not ok then f = CreateFrame("Frame", "MacroBuddyBuilder", UIParent) end
    frame = f
    frame:SetSize(560, 100 + #FORMS * (CELL + GAP) + 90)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    frame:SetScript("OnShow", Refresh)
    pcall(function()
        if frame.SetTitle then frame:SetTitle("Form Builder")
        elseif frame.TitleContainer then frame.TitleContainer.TitleText:SetText("Form Builder") end
    end)
    pcall(function()
        if frame.SetPortraitToAsset then frame:SetPortraitToAsset(PORTRAIT)
        elseif frame.PortraitContainer then frame.PortraitContainer.portrait:SetTexture(PORTRAIT) end
    end)
    pcall(function()
        local paper = frame:CreateTexture(nil, "ARTWORK", nil, -2)
        paper:SetTexture(PAPER)
        paper:SetPoint("TOPLEFT", 4, -22)
        paper:SetPoint("BOTTOMRIGHT", -4, 4)
    end)

    -- left: your macros
    for i = 1, LIST_ROWS do
        local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btn:SetSize(150, 24)
        btn:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -(66 + (i - 1) * 28))
        btn:SetScript("OnClick", function() selected = i; Refresh() end)
        listButtons[i] = btn
    end
    frame.new = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.new:SetSize(150, 26)
    frame.new:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 14)
    frame.new:SetText("New macro")
    frame.new:SetScript("OnClick", NewMacro)

    -- right: the editor
    frame.editor = CreateFrame("Frame", nil, frame)
    frame.editor:SetPoint("TOPLEFT", frame, "TOPLEFT", 190, -66)
    frame.editor:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 14)

    local nameLabel = frame.editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    nameLabel:SetPoint("TOPLEFT", 0, -8)
    nameLabel:SetText("Name")
    nameLabel:SetTextColor(0.15, 0.09, 0.03)
    frame.name = CreateFrame("EditBox", nil, frame.editor, "InputBoxTemplate")
    frame.name:SetSize(170, 22)
    frame.name:SetPoint("LEFT", nameLabel, "RIGHT", LABEL_W - 36, 0)
    frame.name:SetAutoFocus(false)
    frame.name:SetMaxLetters(16)
    frame.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    frame.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    frame.name:SetScript("OnTextChanged", function(self, user)
        local m = DB().macros[selected]
        if user and m then
            m.name = strtrim(self:GetText())
            Refresh(); Later()
        end
    end)

    for r = 1, #FORMS do
        local l = frame.editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        l:SetPoint("LEFT", frame.editor, "TOPLEFT", 0, -(44 + (r - 1) * (CELL + GAP) + CELL / 2))
        l:SetTextColor(0.15, 0.09, 0.03)
        labels[r] = l
        cells[r] = CreateCell(r)
    end

    frame.delete = CreateFrame("Button", nil, frame.editor, "UIPanelButtonTemplate")
    frame.delete:SetSize(100, 24)
    frame.delete:SetPoint("BOTTOMRIGHT", 0, 0)
    frame.delete:SetText("Delete")
    frame.delete:SetScript("OnClick", function()
        local b = DB()
        table.remove(b.macros, selected)
        Refresh(); Apply(true)
    end)

    frame.hint = frame.editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.hint:SetPoint("BOTTOMLEFT", 0, 4)
    frame.hint:SetPoint("RIGHT", frame.delete, "LEFT", -10, 0)
    frame.hint:SetJustifyH("LEFT")
    frame.hint:SetTextColor(0.15, 0.09, 0.03)
    frame.hint:SetText("Drag a spell into a slot, right-click empties it. Then drag the macro from /macro onto any bar.")

    frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.empty:SetPoint("CENTER", frame.editor, "CENTER")
    frame.empty:SetTextColor(0.15, 0.09, 0.03)
    frame.empty:SetText("Press \"New macro\" to start.")

    tinsert(UISpecialFrames, "MacroBuddyBuilder")
    frame:Hide()
end

function ns.ToggleBuilder()
    if ns.PlayerClass() ~= "DRUID" then ns.Print("the form builder is for druids."); return end
    DB()
    if not frame then CreateFrameOnce() end
    frame:SetShown(not frame:IsShown())
end

-- auto update
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "UPDATE_SHAPESHIFT_FORMS", "SPELLS_CHANGED",
                     "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
    if not MacroBuddyCharDB or ns.PlayerClass() ~= "DRUID" then return end
    local b = MacroBuddyCharDB.builder
    if not b or not b.macros or #b.macros == 0 then return end
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    Later()
end)
