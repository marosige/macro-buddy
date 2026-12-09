--[[
Form Builder (/mab builder, druids): a table of forms x action bar slots.
Drag a spell from your spellbook into a cell; every slot becomes one macro
("Form 1" ... "Form N") that casts the spell of the form you are in, so the
same action bar button does something different in Bear, Cat, Travel ...
The macros are rewritten by themselves when you edit a cell, learn a form
or change spec (out of combat; in combat it waits for the fight to end).
]]

local ADDON, ns = ...

local PORTRAIT = "Interface\\AddOns\\MacroBuddy\\icon.tga"
local PAPER    = "Interface\\AddOns\\MacroBuddy\\paper.tga"
local MAX_BODY, MAX_SLOTS, PAGE = 255, 24, 12
local CELL, GAP, LABEL_W = 36, 4, 120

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

local frame, cells, labels, headers = nil, {}, {}, {}
local page, pending = 1, false

local function DB()
    MacroBuddyCharDB = MacroBuddyCharDB or {}
    local b = MacroBuddyCharDB.builder
    if not b then b = { slots = 12, cells = {} }; MacroBuddyCharDB.builder = b end
    return b
end

local function Texture(id)
    local tex
    if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(id) end
    if not tex and GetSpellTexture then tex = GetSpellTexture(id) end
    return tex
end

-- which form rows this character has, with their current "[form:N]" condition
local function ActiveForms()
    local list = { { key = "none", name = "No form", cond = "noform" } }
    local num = GetNumShapeshiftForms and GetNumShapeshiftForms() or 0
    for i = 1, num do
        local _, _, _, spellID = GetShapeshiftFormInfo(i)
        for _, f in ipairs(FORMS) do
            if f.ids then
                for _, id in ipairs(f.ids) do
                    if id == spellID then
                        list[#list + 1] = { key = f.key, name = f.name, cond = "form:" .. i }
                    end
                end
            end
        end
    end
    return list
end

local function SlotBody(slot, forms, cells)
    local parts = {}
    for _, f in ipairs(forms) do
        local id = cells[f.key] and cells[f.key][slot]
        local name = id and ns.SpellName(id)
        if name then
            parts[#parts + 1] = string.format("[%s] %s%s", f.cond, FORM_SPELLS[id] and "!" or "", name)
        end
    end
    if #parts == 0 then return nil end
    return "#showtooltip\n/cast " .. table.concat(parts, "; ")
end

-- write / update / remove the "Form N" macros
local function Apply(quiet)
    if InCombatLockdown() then pending = true; return end
    pending = false
    local b = DB()
    local forms = ActiveForms()
    local owned = ns.OwnedTable(true)
    local made = 0
    for slot = 1, MAX_SLOTS do
        local name = "Form " .. slot
        local body = slot <= b.slots and SlotBody(slot, forms, b.cells)
        local index = ns.FindMacro(name)
        if body then
            if #body > MAX_BODY then
                ns.Print(name .. " is too long for a macro, remove a spell from that slot.")
            else
                local result, err = ns.Upsert(name, body, true)
                if result then made = made + 1 else ns.Print("skipped " .. name .. " (" .. err .. ")") end
            end
        elseif index and owned[name] then
            DeleteMacro(index)
            owned[name] = nil
        end
    end
    if ns.OnChanged then ns.OnChanged() end
    if not quiet then ns.Print(made .. " form macros up to date. Drag them from /macro onto your bar.") end
end
ns.BuilderApply = Apply

-- auto update: a short pause so several events cause one rewrite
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
    local forms = ActiveForms()
    local pages = math.ceil(b.slots / PAGE)
    if page > pages then page = pages end
    for r = 1, #FORMS do
        local f = forms[r]
        labels[r]:SetShown(f ~= nil)
        if f then labels[r]:SetText(f.name) end
    end
    for c = 1, PAGE do
        local slot = (page - 1) * PAGE + c
        headers[c]:SetText(slot <= b.slots and slot or "")
        for r = 1, #FORMS do
            local cell, f = cells[r][c], forms[r]
            cell.slot, cell.form = slot, f and f.key
            if f and slot <= b.slots then
                local id = b.cells[f.key] and b.cells[f.key][slot]
                cell.icon:SetTexture(id and Texture(id) or nil)
                cell.icon:SetShown(id ~= nil)
                cell:Show()
            else
                cell:Hide()
            end
        end
    end
    frame.slots:SetText("Slots: " .. b.slots)
    frame.prev:SetEnabled(page > 1)
    frame.next:SetEnabled(page < pages)
    frame.page:SetText(pages > 1 and ("Page " .. page .. " / " .. pages) or "")
end

local function SetCell(cell, id)
    local b = DB()
    b.cells[cell.form] = b.cells[cell.form] or {}
    b.cells[cell.form][cell.slot] = id
    Refresh()
    Apply(true)
end

local function CreateCell(r, c)
    local cell = CreateFrame("Button", nil, frame)
    cell:SetSize(CELL, CELL)
    cell:SetPoint("TOPLEFT", frame, "TOPLEFT",
        20 + LABEL_W + (c - 1) * (CELL + GAP), -(86 + (r - 1) * (CELL + GAP)))
    cell.bg = cell:CreateTexture(nil, "BACKGROUND")
    cell.bg:SetAllPoints()
    cell.bg:SetColorTexture(0.08, 0.05, 0.02, 0.55)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetPoint("TOPLEFT", 2, -2)
    cell.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    cell.border = cell:CreateTexture(nil, "OVERLAY")
    cell.border:SetAllPoints()
    cell.border:SetColorTexture(0, 0, 0, 0)
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:RegisterForDrag("LeftButton")
    local function drop()
        local id = SpellFromCursor()
        if id and cell.form then
            ClearCursor()
            SetCell(cell, id)
            return true
        end
    end
    cell:SetScript("OnReceiveDrag", drop)
    cell:SetScript("OnClick", function(_, button)
        if drop() then return end
        if button == "RightButton" and cell.form then
            local b = DB()
            if b.cells[cell.form] and b.cells[cell.form][cell.slot] then SetCell(cell, nil) end
        end
    end)
    -- drag a spell out of a cell: onto the cursor (and so onto another cell)
    cell:SetScript("OnDragStart", function()
        local b = DB()
        local id = cell.form and b.cells[cell.form] and b.cells[cell.form][cell.slot]
        if not id then return end
        local pickup = (C_Spell and C_Spell.PickupSpell) or PickupSpell
        if pickup then pickup(id); SetCell(cell, nil) end
    end)
    return cell
end

local function CreateFrameOnce()
    local ok, f = pcall(CreateFrame, "Frame", "MacroBuddyBuilder", UIParent, "PortraitFrameTemplate")
    if not ok then f = CreateFrame("Frame", "MacroBuddyBuilder", UIParent) end
    frame = f
    local width = 20 + LABEL_W + PAGE * (CELL + GAP) + 20
    frame:SetSize(width, 86 + #FORMS * (CELL + GAP) + 110)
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

    for c = 1, PAGE do
        local h = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOP", frame, "TOPLEFT", 20 + LABEL_W + (c - 1) * (CELL + GAP) + CELL / 2, -68)
        h:SetTextColor(0.15, 0.09, 0.03)
        headers[c] = h
    end
    for r = 1, #FORMS do
        local l = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        l:SetPoint("LEFT", frame, "TOPLEFT", 24, -(86 + (r - 1) * (CELL + GAP) + CELL / 2))
        l:SetWidth(LABEL_W - 8)
        l:SetJustifyH("LEFT")
        l:SetTextColor(0.15, 0.09, 0.03)
        labels[r] = l
        cells[r] = {}
        for c = 1, PAGE do cells[r][c] = CreateCell(r, c) end
    end

    local function button(text, w)
        local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btn:SetSize(w, 24)
        btn:SetText(text)
        return btn
    end
    local y = 86 + #FORMS * (CELL + GAP) + 14
    frame.minus = button("-", 28); frame.minus:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -y)
    frame.slots = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.slots:SetPoint("LEFT", frame.minus, "RIGHT", 8, 0)
    frame.slots:SetWidth(70)
    frame.slots:SetTextColor(0.15, 0.09, 0.03)
    frame.plus = button("+", 28); frame.plus:SetPoint("LEFT", frame.slots, "RIGHT", 4, 0)
    local function resize(delta)
        local b = DB()
        b.slots = math.max(1, math.min(MAX_SLOTS, b.slots + delta))
        Refresh(); Apply(true)
    end
    frame.minus:SetScript("OnClick", function() resize(-1) end)
    frame.plus:SetScript("OnClick", function() resize(1) end)

    frame.prev = button("<", 28); frame.prev:SetPoint("LEFT", frame.plus, "RIGHT", 40, 0)
    frame.page = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.page:SetPoint("LEFT", frame.prev, "RIGHT", 8, 0)
    frame.page:SetWidth(80)
    frame.page:SetTextColor(0.15, 0.09, 0.03)
    frame.next = button(">", 28); frame.next:SetPoint("LEFT", frame.page, "RIGHT", 4, 0)
    frame.prev:SetScript("OnClick", function() page = math.max(1, page - 1); Refresh() end)
    frame.next:SetScript("OnClick", function() page = page + 1; Refresh() end)

    frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.hint:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -(y + 36))
    frame.hint:SetPoint("RIGHT", frame, "RIGHT", -20, 0)
    frame.hint:SetJustifyH("LEFT")
    frame.hint:SetTextColor(0.15, 0.09, 0.03)
    frame.hint:SetText("Drag spells from your spellbook into the table. Right-click empties a cell. "
        .. "Then drag \"Form 1\" ... from /macro onto your bar: each slot casts the spell of the form you are in.")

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
    if not b or not next(b.cells) then return end
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    Later()
end)
