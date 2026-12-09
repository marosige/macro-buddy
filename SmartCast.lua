--[[
Smart Cast (the "Smart Cast" tab of the main window, every class): a few rows,
each one macro. Drag a spell from the spellbook into the slot, tick who it
should go to: the unit under your mouse, your focus, yourself while Alt is held,
and whether it is an enemy spell (otherwise a friendly / heal spell). The macro
(/cast [mod:alt,@player][@mouseover,help,nodead][] Spell) is written by itself
and removed again when you empty the slot.
]]

local ADDON, ns = ...

local ROWS, ROW_H, CELL = 4, 80, 40
local MAX_BODY = 255
local OPTIONS = {
    { key = "mouseover", text = "Mouseover" },
    { key = "focus",     text = "Focus" },
    { key = "alt",       text = "Alt: me" },
    { key = "enemy",     text = "Enemy spell" },
}

local frame, rows = nil, {}
local pending, waiting = false, false

local function DB()
    MacroBuddyCharDB = MacroBuddyCharDB or {}
    local s = MacroBuddyCharDB.smart
    if not s or not s.rows then
        s = { rows = {}, written = {} }
        MacroBuddyCharDB.smart = s
    end
    for i = 1, ROWS do
        s.rows[i] = s.rows[i] or { mouseover = true }
    end
    return s
end

local function Texture(id)
    local tex
    if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(id) end
    if not tex and GetSpellTexture then tex = GetSpellTexture(id) end
    return tex
end

-- "#showtooltip" + the cast line, or nil when the row is empty
local function Body(r)
    local name = r.spell and ns.SpellName(r.spell)
    if not name then return nil end
    local hh = r.enemy and "harm" or "help"
    local cond = ""
    if r.alt then cond = cond .. "[mod:alt,@player]" end
    if r.mouseover then cond = cond .. "[@mouseover," .. hh .. ",nodead]" end
    if r.focus then cond = cond .. "[@focus," .. hh .. ",nodead]" end
    cond = cond .. "[]"
    return "#showtooltip\n/cast " .. cond .. " " .. name
end

local function DefaultName(r)
    local name = r.spell and ns.SpellName(r.spell)
    return name and name:sub(1, 16) or ""
end

local function Apply(quiet)
    if InCombatLockdown() then pending = true; return end
    pending = false
    local s = DB()
    local owned = ns.OwnedTable(true)
    local now, made = {}, 0
    for _, r in ipairs(s.rows) do
        local body = Body(r)
        local name = r.name ~= nil and r.name ~= "" and r.name or DefaultName(r)
        if body and name ~= "" then
            if #body > MAX_BODY then
                ns.Print(name .. " is too long for a macro.")
            else
                local result, err = ns.Upsert(name, body, true)
                if result then now[name] = true; made = made + 1
                else ns.Print("skipped " .. name .. " (" .. err .. ")") end
            end
        end
    end
    for name in pairs(s.written) do
        if not now[name] then
            local index = ns.FindMacro(name)
            if index and owned[name] then DeleteMacro(index); owned[name] = nil end
        end
    end
    s.written = now
    if ns.OnChanged then ns.OnChanged() end
    if not quiet then ns.Print(made .. " smart macros up to date.") end
end

local function Later()
    if waiting then return end
    waiting = true
    C_Timer.After(1.0, function() waiting = false; Apply(true) end)
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local s = DB()
    for i = 1, ROWS do
        local r, row = s.rows[i], rows[i]
        row.icon:SetTexture(r.spell and Texture(r.spell) or nil)
        row.icon:SetShown(r.spell ~= nil)
        row.spell:SetText(r.spell and ns.SpellName(r.spell) or "Drag a spell here")
        local shown = r.name ~= nil and r.name ~= "" and r.name or DefaultName(r)
        if not row.name:HasFocus() and row.name:GetText() ~= shown then row.name:SetText(shown) end
        for _, o in ipairs(OPTIONS) do row.checks[o.key]:SetChecked(r[o.key] and true or false) end
    end
end

local function SpellFromCursor()
    local kind, a, _, d = GetCursorInfo()
    if kind == "spell" then
        local id = d or a
        if type(id) == "number" then return id end
    end
end

local function CreateRow(i)
    local row = CreateFrame("Frame", nil, frame)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    row:SetHeight(ROW_H)

    row.line = row:CreateTexture(nil, "BORDER")
    row.line:SetColorTexture(0.35, 0.25, 0.1, 0.45)
    row.line:SetPoint("BOTTOMLEFT", 0, 0)
    row.line:SetPoint("BOTTOMRIGHT", 0, 0)
    row.line:SetHeight(1)

    local cell = CreateFrame("Button", nil, row)
    cell:SetSize(CELL, CELL)
    cell:SetPoint("TOPLEFT", 6, -8)
    cell.bg = cell:CreateTexture(nil, "BACKGROUND")
    cell.bg:SetAllPoints()
    cell.bg:SetColorTexture(0.08, 0.05, 0.02, 0.55)
    row.icon = cell:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", 2, -2)
    row.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local function drop()
        local id = SpellFromCursor()
        if id then
            ClearCursor()
            local r = DB().rows[i]
            r.spell = id
            Refresh(); Apply(true)
            return true
        end
    end
    cell:SetScript("OnReceiveDrag", drop)
    cell:SetScript("OnClick", function(_, button)
        if drop() then return end
        local r = DB().rows[i]
        if button == "RightButton" and r.spell then r.spell = nil; r.name = nil; Refresh(); Apply(true) end
    end)

    row.spell = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.spell:SetPoint("TOPLEFT", cell, "TOPRIGHT", 10, -2)
    row.spell:SetTextColor(0.15, 0.09, 0.03)

    row.name = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    row.name:SetSize(120, 22)
    row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -10)
    row.name:SetAutoFocus(false)
    row.name:SetMaxLetters(16)
    row.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    row.name:SetScript("OnEscapePressed", function(self) self:ClearFocus(); Refresh() end)
    row.name:SetScript("OnTextChanged", function(self, user)
        if user then DB().rows[i].name = strtrim(self:GetText()); Later() end
    end)

    row.checks = {}
    local prev
    for n, o in ipairs(OPTIONS) do
        local c = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        c:SetSize(24, 24)
        c:SetPoint("TOPLEFT", row, "TOPLEFT", 52 + (n - 1) * 92, -46)
        c.Text:SetText(o.text)
        c.Text:SetTextColor(0.15, 0.09, 0.03)
        c:SetScript("OnClick", function(self)
            DB().rows[i][o.key] = self:GetChecked() and true or false
            Apply(true)
        end)
        row.checks[o.key] = c
    end
    return row
end

local function CreatePanel(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:SetScript("OnShow", Refresh)
    for i = 1, ROWS do rows[i] = CreateRow(i) end
    frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.hint:SetPoint("BOTTOMLEFT", 0, 0)
    frame.hint:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
    frame.hint:SetJustifyH("LEFT")
    frame.hint:SetTextColor(0.15, 0.09, 0.03)
    frame.hint:SetText("Drag a spell into a slot, right-click empties it. Then drag the macro from /macro onto a bar.")
    DB()
    frame:Hide()
    return frame
end

ns.CreateSmartPanel, ns.SmartRefresh, ns.SmartApply = CreatePanel, Refresh, Apply

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and pending then Later() end
end)
