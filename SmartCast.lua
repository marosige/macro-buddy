--[[
Smart Cast ("Smart Cast" in the list of the main window, every class): build one
macro at a time, like the Form Builder. Drag a spell from the spellbook onto the
round slot, tick who it should go to: the unit under your mouse, your focus,
yourself while Alt is held, and whether it is an enemy spell (otherwise a friendly
/ heal spell). The macro
(/cast [mod:alt,@player][@mouseover,help,nodead][] Spell) is written by itself and
removed again when you delete it or empty the slot. Your macros are listed under
"Smart Cast" on the left; "New macro" adds one.
]]

local ADDON, ns = ...

local MAX_BODY, MAX_MACROS = 255, 12
local OPTIONS = {
    { key = "mouseover", text = "Mouseover",   desc = "The unit under your mouse first." },
    { key = "focus",     text = "Focus",       desc = "Then your focus target." },
    { key = "alt",       text = "Alt: me",     desc = "Hold Alt to cast it on yourself." },
    { key = "enemy",     text = "Enemy spell", desc = "An attack, not a heal or a buff." },
}

local frame
local selected = 1
local pending, waiting = false, false

local function DB()
    MacroBuddyCharDB = MacroBuddyCharDB or {}
    local s = MacroBuddyCharDB.smart
    if not s then
        s = { macros = {}, written = {} }
        MacroBuddyCharDB.smart = s
    end
    return s
end

local function Texture(id)
    local tex
    if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(id) end
    if not tex and GetSpellTexture then tex = GetSpellTexture(id) end
    return tex
end

-- "#showtooltip" + the cast line, or nil when the slot is empty
local function Body(r, tok)
    local name = r.spell and ns.SpellName(r.spell)
    if not name then return nil end
    if tok then name = "{" .. r.spell .. "}" end   -- a template for the preview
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

local function NameOf(r)
    return (r.name ~= nil and r.name ~= "") and r.name or DefaultName(r)
end

local function Apply(quiet, create)
    if InCombatLockdown() then pending = true; return end
    pending = false
    local s = DB()
    local owned = ns.OwnedTable(true)
    local now, made = {}, 0
    for _, r in ipairs(s.macros) do
        local body, name = Body(r), NameOf(r)
        -- a new name (typed, or the spell changed): rename the macro itself, so it stays on the bars
        if r.wrote and name ~= "" and r.wrote ~= name and ns.RenameOwned(r.wrote, name, true) then
            r.wrote = name
        end
        local stuck = r.wrote and r.wrote ~= name and owned[r.wrote] and ns.FindMacro(r.wrote)
        if stuck and body then
            now[r.wrote] = true   -- the new name is one of your macros: the old one stays
        elseif body and name ~= "" then
            if #body > MAX_BODY then
                ns.Print(name .. " is too long for a macro.")
                if owned[name] then now[name] = true end
            else
                local result, err = ns.Upsert(name, body, true, nil, nil, name == create)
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
    for _, r in ipairs(s.macros) do
        local name = NameOf(r)
        if name ~= "" and owned[name] and ns.FindMacro(name) then r.wrote = name
        elseif not (r.wrote and now[r.wrote]) then r.wrote = nil end
    end
    if ns.OnChanged then ns.OnChanged() end
    if not quiet then ns.Print(made .. " smart macros up to date.") end
end

local function Later()
    if waiting then return end
    waiting = true
    C_Timer.After(1.0, function() waiting = false; Apply(true) end)
end

local function Changed()
    if ns.OnChanged then ns.OnChanged() end
end

---------------------------------------------------------------------------
-- The page: one tall Legacy card (round spell slot, name on the ribbon, the
-- four options, the macro text, Delete)
---------------------------------------------------------------------------

local OPT_TOP, OPT_ROW = -104, 56
local PREVIEW_TOP = OPT_TOP - 2 * OPT_ROW - 4

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local s = DB()
    if selected > #s.macros then selected = #s.macros end
    if selected < 1 then selected = 1 end
    local r = s.macros[selected]
    frame.card:SetShown(r ~= nil)
    frame.empty:SetShown(r == nil)
    if not r then return end
    local card = frame.card
    local tex = r.spell and Texture(r.spell)
    if tex then
        card.icon:SetTexture(tex)
    else
        card.icon:SetColorTexture(0, 0, 0, 0.55)   -- an empty, dark circle
    end
    local shown = NameOf(r)
    if not frame.name:HasFocus() and frame.name:GetText() ~= shown then frame.name:SetText(shown) end
    for _, o in ipairs(OPTIONS) do frame.checks[o.key]:SetChecked(r[o.key] and true or false) end
    local body = Body(r)
    local used = frame.preview:Set(body, body and Body(r, true))
    frame.card:SetHeight(-PREVIEW_TOP + used + 50)
    frame.body:SetText(body == nil and "Drag a spell from your spellbook onto the circle." or "")
end

local function SpellFromCursor()
    local kind, a, _, d = GetCursorInfo()
    if kind == "spell" then
        local id = d or a
        if type(id) == "number" then return id end
    end
end

local function NewMacro()
    local s = DB()
    if #s.macros >= MAX_MACROS then return end
    s.macros[#s.macros + 1] = { mouseover = true }
    selected = #s.macros
    Changed()
end

local function CreatePanel(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:SetScript("OnShow", Refresh)

    local card = CreateFrame("Frame", nil, frame)
    frame.card = card
    card:SetPoint("TOPLEFT")
    card:SetPoint("TOPRIGHT")
    card:SetHeight(-OPT_TOP + 2 * OPT_ROW + 92)
    ns.DressCard(card, true)
    ns.SetCardState(card, true, false)   -- a character macro: the brown ribbon
    card.label:Hide()                    -- the name box takes its place
    card.desc:SetPoint("RIGHT", card, "RIGHT", -20, 0)
    card.desc:SetText("Drop a spell on the circle, then tick who it goes to.")

    -- the round icon is the spell slot
    local slot = CreateFrame("Button", nil, card)
    slot:SetAllPoints(card.icon)
    slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    slot:RegisterForDrag("LeftButton")
    local function drop()
        local id = SpellFromCursor()
        local r = DB().macros[selected]
        if id and r then
            ClearCursor()
            r.spell = id
            Refresh(); Apply(true)
            return true
        end
    end
    slot:SetScript("OnReceiveDrag", drop)
    slot:SetScript("OnClick", function(_, button)
        if drop() then return end
        local r = DB().macros[selected]
        if button == "RightButton" and r and r.spell then r.spell = nil; r.name = nil; Refresh(); Apply(true) end
    end)
    slot:SetScript("OnDragStart", function()
        -- drag the slot out: the macro, onto an action bar (made now if it isn't there yet)
        local r = DB().macros[selected]
        if not r or not r.spell then return end
        if InCombatLockdown() then ns.Print("can't pick a macro up in combat."); return end
        local name = NameOf(r)
        local index = ns.FindMacro(name)
        if index and not ns.OwnedTable(true)[name] then
            ns.Print("you already have a macro named " .. name .. ": pick another name.")
            return
        end
        if not index then Apply(true, name); index = ns.FindMacro(name) end
        if index and PickupMacro then PickupMacro(index) end
    end)
    card.slot = slot

    frame.name = CreateFrame("EditBox", nil, card, "InputBoxTemplate")
    frame.name:SetSize(190, 22)
    frame.name:SetPoint("TOPLEFT", card.ribbon, "TOPLEFT", 78, -12)
    frame.name:SetAutoFocus(false)
    frame.name:SetMaxLetters(16)
    frame.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    frame.name:SetScript("OnEscapePressed", function(self) self:ClearFocus(); Refresh() end)
    frame.name:SetScript("OnTextChanged", function(self, user)
        local r = DB().macros[selected]
        if user and r then
            r.name = strtrim(self:GetText() or "")
            Changed(); Later()
        end
    end)

    -- the options: two columns, a check box, a name and a grey line each
    frame.checks = {}
    for n, o in ipairs(OPTIONS) do
        local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
        local y = OPT_TOP - row * OPT_ROW
        local c = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
        c:SetSize(26, 26)
        if col == 0 then c:SetPoint("TOPLEFT", card, "TOPLEFT", 20, y)
        else c:SetPoint("TOPLEFT", card, "TOP", 10, y) end
        local label = ns.Text(card, "OVERLAY", "GameFontHighlight")
        label:SetPoint("TOPLEFT", c, "TOPRIGHT", 4, -3)
        label:SetText(o.text)
        local d = ns.Text(card, "OVERLAY", "GameFontHighlightSmall")
        d:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -3)
        d:SetText(o.desc)
        ns.Color(d, ns.GRAY)
        c:SetHitRectInsets(0, -200, 0, -24)
        c:SetScript("OnClick", function(self)
            local r = DB().macros[selected]
            if not r then return end
            r[o.key] = self:GetChecked() and true or false
            Refresh(); Apply(true)
        end)
        frame.checks[o.key] = c
    end

    frame.preview = ns.CreatePreview(card, PREVIEW_TOP)
    frame.body = ns.Text(card, "OVERLAY", "GameFontHighlightSmall")
    frame.body:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 22, 16)
    frame.body:SetPoint("RIGHT", card, "RIGHT", -130, 0)
    frame.body:SetJustifyH("LEFT")
    frame.body:SetWordWrap(false)
    ns.Color(frame.body, ns.GRAY)

    frame.delete = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    frame.delete:SetSize(104, 22)
    frame.delete:SetPoint("BOTTOMRIGHT", -14, 12)
    frame.delete:SetText("Delete")
    frame.delete:SetScript("OnClick", function()
        local s = DB()
        table.remove(s.macros, selected)
        if selected > #s.macros then selected = #s.macros end
        Changed(); Apply(true)
    end)

    frame.empty = ns.Text(frame, "OVERLAY", "GameFontNormal")
    frame.empty:SetPoint("TOP", 0, -60)
    frame.empty:SetText("Press \"New macro\" to start.")

    DB()
    frame:Hide()
    return frame
end

ns.CreateSmartPanel, ns.SmartRefresh, ns.SmartApply, ns.SmartNew = CreatePanel, Refresh, Apply, NewMacro
ns.SMART_MAX = MAX_MACROS
function ns.SmartMacros() return DB().macros end
function ns.SmartSelected() return selected end
function ns.SmartSelect(i) selected = i end
function ns.SmartName(i) local r = DB().macros[i]; return r and NameOf(r) or "" end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_ENABLED")   -- an edit made in combat is written afterwards
f:SetScript("OnEvent", function()
    if pending then Later() end
end)
