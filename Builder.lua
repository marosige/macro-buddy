--[[
Form Builder ("Form Builder" in the main window, /mab builder opens it), for every class
with forms or stances: druid forms, warrior stances (the Stance Builder), priest
Shadowform, shaman Ghost Wolf, rogue Stealth. Build one macro at a time: the page lists
the forms, each with a slot next to its icon; drag a spell from the spellbook (or an item
from your bags, or a macro) into a slot. The macro casts the spell of the form you are
in, so one button on any bar does something different in each. It is rewritten by
itself when you edit it, learn a form or change spec (after combat if needed).
]]

local ADDON, ns = ...

local MAX_BODY, MAX_MACROS = 255, 8

-- form rows per class. ids: the form spells, used to find the form index at the time the
-- macros are written (indexes depend on which forms you know). A row with cond instead of
-- ids is always there (No form; the rogue's stealth, which is a condition of its own);
-- icon = a spell whose picture the row shows. also = more conditions on top of the form
-- ("stealth": the prowling cat); such a row is cast first, before the plain form's row.
-- col = the column of the page the row sits in (1 left, 2 right), read top to bottom:
-- forms that belong together stay under each other (Cat, then Cat (Prowl)). Without
-- col the rows fill the left column first, then the right one.
local NO_FORM = { key = "none", name = "No form", cond = "noform" }
local CLASS_FORMS = {
    -- icon: the picture of the builder in the menu on the left
    DRUID = { label = "Form Builder", icon = 768, forms = {
        -- left: the caster and getting around (Moonkin, a talent, at the bottom); right: the melee forms
        { key = "none",    name = "No form",   cond = "noform", col = 1 },
        { key = "travel",  name = "Travel",    ids = { 783 }, col = 1 },
        { key = "aquatic", name = "Aquatic",   ids = { 1066 }, col = 1 },
        { key = "moonkin", name = "Moonkin",   ids = { 24858 }, col = 1 },   -- last: a talent, not every druid has it
        { key = "bear",    name = "Bear",      ids = { 9634, 5487 }, col = 2 },   -- Dire Bear Form when you have it, else Bear Form
        { key = "cat",     name = "Cat",       ids = { 768 }, col = 2 },
        { key = "prowl",   name = "Cat (Prowl)", ids = { 768 }, also = "stealth", icon = 5215, col = 2 },
    } },
    WARRIOR = { label = "Stance Builder", icon = 2457, forms = {
        -- one column: the three stances under each other
        { key = "battle",    name = "Battle Stance",    ids = { 2457 }, col = 1 },
        { key = "defensive", name = "Defensive Stance", ids = { 71 },   col = 1 },
        { key = "berserker", name = "Berserker Stance", ids = { 2458 }, col = 1 },
    } },
    PRIEST = { label = "Form Builder", icon = 15473, forms = { NO_FORM, { key = "shadow", name = "Shadowform", ids = { 15473 } } } },
    SHAMAN = { label = "Form Builder", icon = 2645, forms = { NO_FORM, { key = "wolf", name = "Ghost Wolf", ids = { 2645 } } } },
    ROGUE = { label = "Stealth Builder", icon = 1784, forms = {
        { key = "none",    name = "Not in stealth", cond = "nostealth", icon = 1752 },   -- Sinister Strike
        { key = "stealth", name = "Stealth",        cond = "stealth",   icon = 1784 },
    } },
}

-- Preview (/mab builder <class>): the page as another class sees it, to look at; it is
-- kept in memory only and never writes a macro
local viewClass, viewDB = nil, {}

-- this character's forms (nil: the class has none, so no Form Builder)
local function ClassForms() return CLASS_FORMS[viewClass or ns.PlayerClass()] end
local function Forms() local c = ClassForms(); return c and c.forms or {} end
function ns.HasBuilder() return ClassForms() ~= nil end
function ns.BuilderLabel() local c = ClassForms(); return c and c.label or "Form Builder" end
function ns.BuilderIcon() local c = ClassForms(); return c and c.icon and ns.SpellTexture(c.icon) end

-- every form spell: cast with "!" so pressing it never leaves the form
local FORM_SPELLS = {}
for _, c in pairs(CLASS_FORMS) do
    for _, f in ipairs(c.forms) do for _, id in ipairs(f.ids or {}) do FORM_SPELLS[id] = true end end
end


local frame           -- the page: a scrolling list of cards, one per form macro
local cards = {}      -- card i shows macro i
local pending = false

local function DB()
    if viewClass then
        viewDB[viewClass] = viewDB[viewClass] or { macros = {}, written = {} }
        return viewDB[viewClass]
    end
    MacroBuddyCharDB = MacroBuddyCharDB or {}
    local b = MacroBuddyCharDB.builder
    if not b then
        b = { macros = {}, written = {} }
        MacroBuddyCharDB.builder = b
    end
    return b
end

-- a slot holds a spell (a number) or an item ("item:ID")
local function ItemOf(e) return type(e) == "string" and tonumber(e:match("^item:(%d+)$")) end

-- a slot can also hold one of your macros ("macro:Name"): its lines are added with the form condition
local function MacroOf(e) return type(e) == "string" and e:match("^macro:(.+)$") end

local function Texture(id)
    local mac = MacroOf(id)
    if mac then
        local _, icon = ns.MacroText(mac)
        return (icon and icon ~= 134400) and icon or 132089   -- a scroll when it has no picture of its own
    end
    local item = ItemOf(id)
    if item then
        return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item))
            or (GetItemIcon and GetItemIcon(item))
    end
    local tex
    if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(id) end
    if not tex and GetSpellTexture then tex = GetSpellTexture(id) end
    return tex
end

local NO_FORM_ICON_SPELL = 5185   -- Healing Touch: the No form icon when the race picture is missing

-- every form of the class, in order: the ones you know have their "[form:N]" condition,
-- the others are listed too (learned = false): fill them in now, they work once you learn the form
local function ActiveForms()
    if viewClass then
        -- preview: every form counts as learned, numbered in order; the flow rows name
        -- them by their spell ("form:@ID", the numbers are not yours)
        local list, n = {}, 0
        for _, f in ipairs(Forms()) do
            if f.cond then
                local icon = f.icon and Texture(f.icon) or (ns.RaceIcon and ns.RaceIcon()) or Texture(NO_FORM_ICON_SPELL)
                list[#list + 1] = { key = f.key, name = f.name, cond = f.cond, learned = true, icon = icon }
            else
                n = n + 1
                local also = f.also and ("," .. f.also) or ""
                list[#list + 1] = { key = f.key, name = f.name, learned = true, also = f.also,
                    cond = "form:" .. n .. also, flowCond = "form:@" .. f.ids[1] .. also,
                    icon = Texture(f.icon or f.ids[1]) }
            end
        end
        return list
    end
    local byKey = {}
    local num = GetNumShapeshiftForms and GetNumShapeshiftForms() or 0
    for i = 1, num do
        local _, _, _, spellID = GetShapeshiftFormInfo(i)
        for _, f in ipairs(Forms()) do
            for _, id in ipairs(f.ids or {}) do
                if id == spellID then
                    byKey[f.key] = { cond = "form:" .. i .. (f.also and ("," .. f.also) or ""),
                                     icon = Texture(f.icon or id) }
                end
            end
        end
    end
    local list = {}
    for _, f in ipairs(Forms()) do
        if f.cond then   -- always there: No form (your race picture), the rogue's stealth rows
            local icon = f.icon and Texture(f.icon) or (ns.RaceIcon and ns.RaceIcon()) or Texture(NO_FORM_ICON_SPELL)
            list[#list + 1] = { key = f.key, name = f.name, cond = f.cond, learned = true, icon = icon }
        else
            local k = byKey[f.key]
            local icon = k and k.icon
            if not icon and f.icon then icon = Texture(f.icon) end
            if not icon then   -- the best form spell of this kind that you know, else the last one
                for _, id in ipairs(f.ids) do
                    if ns.Known(id) then icon = Texture(id); break end
                end
                icon = icon or Texture(f.ids[#f.ids])
            end
            list[#list + 1] = { key = f.key, name = f.name, cond = k and k.cond, learned = k ~= nil, icon = icon, also = f.also }
        end
    end
    return list
end

local function EntryName(e)
    if MacroOf(e) then return MacroOf(e) end
    local item = ItemOf(e)
    if item then
        return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item))
            or (GetItemInfo and (GetItemInfo(item))) or ("item " .. item)
    end
    return ns.SpellName(e)
end

-- the commands that take [conditions] (the game's own, and /mab): only these can
-- depend on the form; a chat line or an emote would say the condition out loud
local CONDITIONAL = {}
for _, c in ipairs({ "cast", "use", "castrandom", "userandom", "castsequence", "stopmacro", "target", "targetenemy",
                     "targetfriend", "focus", "clearfocus", "cleartarget", "assist", "startattack", "stopattack",
                     "stopcasting", "cancelaura", "cancelform", "dismount", "equip", "equipslot", "petattack",
                     "petfollow", "petstay", "petpassive", "petdefensive", "click", "tm", "worldmarker",
                     "clearworldmarker", "mab", "macrobuddy" }) do
    CONDITIONAL["/" .. c] = true
end

-- "/cast [@mouseover,help][] Rejuvenation; Regrowth" + "form:1" ->
-- "/cast [form:1,@mouseover,help][form:1] Rejuvenation; [form:1] Regrowth"
local function WithCondition(args, cond)
    local out = {}
    for clause in (args .. ";"):gmatch("([^;]*);") do
        local conds, rest = {}, (clause:gsub("^%s+", ""))
        while true do
            local group, after = rest:match("^%[([^%]]*)%]%s*(.*)$")
            if not group then break end
            conds[#conds + 1] = group
            rest = after
        end
        if #conds == 0 then conds[1] = "" end
        local merged = {}
        for _, g in ipairs(conds) do
            merged[#merged + 1] = "[" .. cond .. (strtrim(g) ~= "" and ("," .. strtrim(g)) or "") .. "]"
        end
        out[#out + 1] = strtrim(table.concat(merged) .. " " .. rest)
    end
    return table.concat(out, "; ")
end

-- tok = a template (spell IDs as {id}) for the preview, else the real macro text.
-- Returns the body, and true when lines of a macro slot were left out (they can't
-- depend on the form).
local function MacroBody(m, forms, tok)
    local parts, extra, left = {}, {}, false
    -- rows with more conditions ("Cat (Prowl)") first: the first branch that fits is cast
    local ordered = {}
    for _, f in ipairs(forms) do if f.also then ordered[#ordered + 1] = f end end
    for _, f in ipairs(forms) do if not f.also then ordered[#ordered + 1] = f end end
    for _, f in ipairs(ordered) do
        local id = f.cond and m.spells[f.key]
        if MacroOf(id) then
            local text = ns.MacroText(MacroOf(id))
            for line in ((text or "") .. "\n"):gmatch("([^\n]*)\n") do
                local cmd, args = line:match("^(/%S+)%s*(.*)$")
                if cmd and CONDITIONAL[cmd:lower()] then
                    extra[#extra + 1] = cmd .. " " .. WithCondition(args, f.cond)
                elseif cmd then
                    left = true
                end
            end
        elseif ItemOf(id) then
            parts[#parts + 1] = string.format("[%s] %s", f.cond, id)
        elseif id and ns.SpellName(id) then
            parts[#parts + 1] = string.format("[%s] %s%s", tok and f.flowCond or f.cond, FORM_SPELLS[id] and "!" or "",
                tok and ("{" .. id .. "}") or ns.SpellName(id))
        end
    end
    if #parts == 0 and #extra == 0 then return nil, left end
    local body = "#showtooltip"
    if #parts > 0 then body = body .. "\n/cast " .. table.concat(parts, "; ") end
    if #extra > 0 then body = body .. "\n" .. table.concat(extra, "\n") end
    return body, left
end

-- write / update / remove the macros
local function Apply(quiet, create)
    if viewClass then return end   -- a preview writes nothing
    if InCombatLockdown() then pending = true; return end
    pending = false
    local b = DB()
    local forms = ActiveForms()
    local owned = ns.OwnedTable(true)
    local now, made = {}, 0
    for _, m in ipairs(b.macros) do
        -- renamed in the name box: rename the macro itself, so it stays on the bars
        if m.wrote and m.name ~= "" and m.wrote ~= m.name and ns.RenameOwned(m.wrote, m.name, true) then
            b.written[m.wrote] = nil
            m.wrote = m.name
        end
        local body = m.name ~= "" and MacroBody(m, forms)
        local stuck = m.wrote and m.wrote ~= m.name and owned[m.wrote] and ns.FindMacro(m.wrote)
        if stuck then
            now[m.wrote] = true   -- the name box is empty, or the new name is one of your macros: keep the old one
        elseif body then
            if #body > MAX_BODY then
                ns.Print(m.name .. " is too long for a macro, remove a spell.")
                if owned[m.name] then now[m.name] = true end   -- the macro you have stays as it was
            else
                local result, err = ns.Upsert(m.name, body, true, nil, nil, m.name == create)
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
    for _, m in ipairs(b.macros) do
        if owned[m.name] and ns.FindMacro(m.name) then m.wrote = m.name
        elseif not (m.wrote and now[m.wrote]) then m.wrote = nil end
    end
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
-- Page of the main window (UI.lua puts it where the cards are; your form
-- macros are listed under "Form Builder" on the left): one tall card with the
-- name on the ribbon, a slot per form, the macro text and Delete.
---------------------------------------------------------------------------

local QUESTION = 134400
local SLOT_H, SLOT_GAP_X, SLOT_GAP_Y = 36, 10, 4
local SLOTS_TOP = -96
-- where slot r sits: column (0 left, 1 right) and row, read down each column
local function SlotPlace(r)
    local forms = Forms()
    if forms[r] and forms[r].col then
        local row = 0
        for i = 1, r - 1 do if forms[i].col == forms[r].col then row = row + 1 end end
        return forms[r].col - 1, row
    end
    local rows = math.ceil(#forms / 2)
    return (r > rows) and 1 or 0, (r - 1) % rows
end

-- the macro text starts under the longest column
local function PreviewTop()
    local rows = 0
    for r = 1, #Forms() do rows = math.max(rows, select(2, SlotPlace(r)) + 1) end
    return SLOTS_TOP - rows * (SLOT_H + SLOT_GAP_Y) - 2
end

-- what the cursor carries: a spell ID, or "item:ID"
local function SpellFromCursor()
    local kind, a, _, d = GetCursorInfo()
    if kind == "spell" then
        local id = d or a
        if type(id) == "number" then return id end
    elseif kind == "item" and type(a) == "number" then
        return "item:" .. a
    elseif kind == "macro" and type(a) == "number" then
        local name = GetMacroInfo(a)
        if name then return "macro:" .. name end
    end
end

local function Changed()
    if ns.OnChanged then ns.OnChanged() end
end

local PlaceCell, CreateCell   -- below: a card places and makes its slots
local Sections, SectionByID   -- below

-- one card: macro i of the list
local function RefreshCard(c, m)
    if strtrim(c.name:GetText() or "") ~= m.name and not c.name:HasFocus() then c.name:SetText(m.name) end
    local forms = ActiveForms()
    for r = #c.cells + 1, #forms do c.cells[r] = CreateCell(c, r) end
    for r = 1, #forms do PlaceCell(c, c.cells[r].holder, r) end
    c.preview:Place(PreviewTop())
    c.card.desc:SetText((viewClass or ns.PlayerClass()) == "WARRIOR"
        and "One button for every stance: it casts what is in the slot of the stance you are in."
        or "One button for every form: it casts what is in the slot of the form you are in.")
    local icon
    for r = 1, #c.cells do
        local f, cell = forms[r], c.cells[r]
        cell.form = f and f.key
        cell:SetShown(f ~= nil)
        if f then
            local id = m.spells[f.key]
            local tex = id and Texture(id)
            icon = icon or tex
            cell.icon:SetTexture(tex or nil)
            cell.icon:SetShown(tex ~= nil)
            cell.plus:SetShown(tex == nil)
            cell.formIcon:SetTexture(f.icon or QUESTION)
            cell.formName:SetText(f.name .. (f.learned and "" or "  |cffff7070not learned yet|r"))
            if id then
                local unknownSpell = type(id) == "number" and not ns.Known(id)
                cell.spell:SetText((EntryName(id) or "?") .. (unknownSpell and "  |cffff7070(not learned yet)|r" or ""))
                ns.Color(cell.spell, ns.WHITE)
            else
                cell.spell:SetText("Drop a spell, item or macro")
                ns.Color(cell.spell, ns.GRAY)
            end
        end
    end
    c.card.icon:SetTexture(icon or QUESTION)
    local section = SectionByID(m.section)
    c.section:SetShown(#Sections() > 0)
    c.section:SetText(section and section.name or "Other")
    c.body:SetPoint("RIGHT", c.card, "RIGHT", #Sections() > 0 and -300 or -130, 0)
    local body, left = MacroBody(m, forms)
    local later = false
    for _, f in ipairs(forms) do if not f.learned and m.spells[f.key] then later = true end end
    -- the whole macro, full width under the slots, with its flow rows
    local used = c.preview:Set(body, body and MacroBody(m, forms, true))
    c.card:SetHeight(-PreviewTop() + used + 50)
    local owned = ns.OwnedTable(true)
    local note = ""
    if viewClass then
        note = "Preview as " .. viewClass:sub(1, 1) .. viewClass:sub(2):lower()
            .. ": nothing is saved or written. Type /mab builder to go back."
    elseif m.name ~= "" and ns.FindMacro(m.name) and not owned[m.name] then
        note = "You already have a macro named " .. m.name .. ": pick another name."
    elseif body == nil then
        note = "Empty: drag a spell into a slot."
    elseif left then
        note = "Chat and emote lines of a macro slot are left out: they can't depend on the form."
    elseif later then
        note = "A form you haven't learned yet is left out for now: it is added by itself once you learn it."
    end
    c.body:SetText(note)
end

local CreateCard   -- below

-- Sections (like the lists of Apple's Reminders): b.sections = { { id, name }, ... } and
-- m.section = id. Macros in none of them are listed last, under "Other". Without any
-- section the page is a plain list.
local MAX_SECTIONS = 8

function Sections() return DB().sections or {} end

function SectionByID(id)
    for i, s in ipairs(Sections()) do
        if s.id == id then return s, i end
    end
end

-- what the page lists, top to bottom: { section = s } / { other = true } / { macro = i }
local function Layout()
    local rows, macros, sections = {}, DB().macros, Sections()
    for _, s in ipairs(sections) do
        rows[#rows + 1] = { section = s }
        for i, m in ipairs(macros) do
            if m.section == s.id then rows[#rows + 1] = { macro = i } end
        end
    end
    local rest = {}
    for i, m in ipairs(macros) do
        if not SectionByID(m.section) then rest[#rest + 1] = { macro = i } end
    end
    if #sections > 0 and #rest > 0 then rows[#rows + 1] = { other = true } end
    for _, r in ipairs(rest) do rows[#rows + 1] = r end
    return rows
end

local function NewSection()
    local b = DB()
    b.sections = b.sections or {}
    if #b.sections >= MAX_SECTIONS then return end
    local id = 1
    while SectionByID(id) do id = id + 1 end
    b.sections[#b.sections + 1] = { id = id, name = "Section " .. id }
    if frame then frame.newSection = id end   -- show it, with its name ready to type
    Changed()
    return id
end

local function RenameSection(id, name)
    local s = SectionByID(id)
    name = strtrim(name or "")
    if not s or name == "" or name == s.name then return end
    s.name = name
    Changed()
end

-- only the section goes: its macros move to "Other"
local function DeleteSection(id)
    local _, i = SectionByID(id)
    if not i then return end
    table.remove(DB().sections, i)
    for _, m in ipairs(DB().macros) do
        if m.section == id then m.section = nil end
    end
    Changed()
end

local function SetSection(index, id)
    local m = DB().macros[index]
    if not m then return end
    m.section = id
    Changed()
end

-- a heading of the page: the section's name, a pencil (rename) and Delete
local HEADER_H = 32
local function CreateHeader(own)
    local h = CreateFrame("Frame", nil, frame.list)
    h:SetHeight(HEADER_H)
    h.label = ns.Text(h, "OVERLAY", "GameFontNormalLarge")
    h.label:SetPoint("LEFT", 10, -2)
    h.line = h:CreateTexture(nil, "ARTWORK")
    h.line:SetHeight(1)
    h.line:SetColorTexture(0.6, 0.45, 0.2, 0.5)
    h.line:SetPoint("LEFT", h.label, "RIGHT", own and 40 or 8, 0)
    h.line:SetPoint("RIGHT", h, "RIGHT", own and -92 or -10, 0)
    if not own then   -- "Other": not a section of yours, nothing to rename or delete
        h.label:SetText("Other")
        return h
    end

    h.edit = CreateFrame("EditBox", nil, h, "InputBoxTemplate")
    h.edit:SetSize(200, 22)
    h.edit:SetPoint("LEFT", 16, -2)
    h.edit:SetAutoFocus(false)
    h.edit:SetMaxLetters(24)
    h.edit:Hide()
    local function Done(keep)
        if not h.editing then return end
        h.editing = nil
        local text = h.edit:GetText()
        h.edit:Hide()
        h.label:SetAlpha(1)
        h.pencil:Show()
        if keep then RenameSection(h.id, text) end
    end
    function h:Rename()
        local s = SectionByID(self.id)
        if not s then return end
        self.editing = true
        self.label:SetAlpha(0)
        self.pencil:Hide()
        self.edit:SetText(s.name)
        self.edit:Show()
        self.edit:SetFocus()
        self.edit:HighlightText()
    end
    h.edit:SetScript("OnEnterPressed", function(self) Done(true); self:ClearFocus() end)
    h.edit:SetScript("OnEscapePressed", function(self) Done(false); self:ClearFocus() end)
    h.edit:SetScript("OnEditFocusLost", function() Done(true) end)

    h.pencil = CreateFrame("Button", nil, h)
    h.pencil:SetSize(18, 18)
    h.pencil:SetPoint("LEFT", h.label, "RIGHT", 10, 0)
    h.pencil:SetNormalTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
    h.pencil:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    h.pencil:SetScript("OnClick", function() h:Rename() end)

    h.delete = CreateFrame("Button", nil, h, "UIPanelButtonTemplate")
    h.delete:SetSize(76, 20)
    h.delete:SetPoint("RIGHT", -8, -2)
    h.delete:SetText("Delete")
    local armed, ask = false, 0
    local function Disarm() armed = false; h.delete:SetText("Delete") end
    h.delete:SetScript("OnClick", function()
        if not armed then
            armed = true
            h.delete:SetText("Sure?")
            ask = ask + 1
            local mine = ask
            C_Timer.After(4, function() if armed and ask == mine then Disarm() end end)
            return
        end
        Disarm()
        DeleteSection(h.id)
    end)
    h.delete:SetScript("OnHide", Disarm)
    return h
end

-- the page: the sections' headings and a card for every form macro, one under the other
local headers = {}    -- section id -> its heading
local GAP = 8
local function Refresh()
    if not frame or not frame:IsShown() then return end
    local macros = DB().macros
    local width = frame.scroll:GetWidth()
    if type(width) == "number" and width > 0 then frame.list:SetWidth(width) end
    local y, shown, newAt = 0, {}, nil
    local function Place(f)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", frame.list, "TOPLEFT", 0, -y)
        f:SetPoint("TOPRIGHT", frame.list, "TOPRIGHT", 0, -y)
        f:Show()
        shown[f] = true
    end
    for _, row in ipairs(Layout()) do
        if row.macro then
            local c = cards[row.macro] or CreateCard(row.macro)
            Place(c.card)
            RefreshCard(c, macros[row.macro])
            local h = c.card:GetHeight()
            y = y + (type(h) == "number" and h or 0) + GAP
        elseif row.other then
            frame.other = frame.other or CreateHeader(false)
            Place(frame.other)
            y = y + HEADER_H + GAP
        else
            local id = row.section.id
            local h = headers[id] or CreateHeader(true)
            headers[id], h.id = h, id
            Place(h)
            if not h.editing then h.label:SetText(row.section.name) end
            if frame.newSection == id then newAt = y; h:Rename() end
            y = y + HEADER_H + GAP
        end
    end
    for _, c in ipairs(cards) do if not shown[c.card] then c.card:Hide() end end
    for _, h in pairs(headers) do if not shown[h] then h:Hide() end end
    if frame.other and not shown[frame.other] then frame.other:Hide() end
    frame.list:SetHeight(math.max(y, 1))
    frame.empty:SetShown(#macros == 0 and #Sections() == 0)
    frame.newSection = nil
    if frame.toEnd or newAt then   -- a new macro or section: show it
        local toEnd = frame.toEnd
        frame.toEnd = nil
        C_Timer.After(0, function()
            if frame.scroll.SetVerticalScroll and frame.scroll.GetVerticalScrollRange then
                local range = frame.scroll:GetVerticalScrollRange() or 0
                frame.scroll:SetVerticalScroll(toEnd and range or math.min(newAt, range))
            end
        end)
    end
end

local function SetCell(c, r, id)
    local m = DB().macros[c.index]
    if not m or not c.cells[r].form then return end
    if id and MacroOf(id) == m.name then return end   -- the macro itself: it would grow with every update
    m.spells[c.cells[r].form] = id
    Refresh()
    Apply(true)
end

-- put slot r where it belongs (the class decides the columns)
function PlaceCell(c, holder, r)
    local card = c.card
    local col, row = SlotPlace(r)
    local y = SLOTS_TOP - row * (SLOT_H + SLOT_GAP_Y)
    holder:ClearAllPoints()
    if col == 0 then
        holder:SetPoint("TOPLEFT", card, "TOPLEFT", 20, y)
        holder:SetPoint("RIGHT", card, "CENTER", -SLOT_GAP_X / 2, 0)
    else
        holder:SetPoint("TOPLEFT", card, "TOP", SLOT_GAP_X / 2, y)
        holder:SetPoint("RIGHT", card, "RIGHT", -20, 0)
    end
end

function CreateCell(c, r)
    local card = c.card
    local holder = CreateFrame("Frame", nil, card)
    holder:SetHeight(SLOT_H)
    PlaceCell(c, holder, r)
    holder.bg = holder:CreateTexture(nil, "BACKGROUND")
    holder.bg:SetAllPoints()
    ns.Atlas(holder.bg, "Legacy-Challenge-Cards-Bar", false, 0, 0, 0, 0.35)

    -- the form's icon, an arrow, and the slot next to it
    holder.formIcon = holder:CreateTexture(nil, "ARTWORK")
    holder.formIcon:SetSize(SLOT_H - 6, SLOT_H - 6)
    holder.formIcon:SetPoint("LEFT", 4, 0)
    local formFrame = holder:CreateTexture(nil, "OVERLAY")
    formFrame:SetPoint("TOPLEFT", holder.formIcon, "TOPLEFT", -1, 1)
    formFrame:SetPoint("BOTTOMRIGHT", holder.formIcon, "BOTTOMRIGHT", 1, -1)
    if ns.HasAtlas("UI-HUD-ActionBar-IconFrame") then formFrame:SetAtlas("UI-HUD-ActionBar-IconFrame")
    else formFrame:SetColorTexture(0, 0, 0, 0) end
    local arrow = holder:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(14, 14)
    arrow:SetPoint("LEFT", holder.formIcon, "RIGHT", 6, 0)
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")

    local cell = CreateFrame("Button", nil, holder)
    cell.formIcon = holder.formIcon
    cell:SetSize(SLOT_H - 6, SLOT_H - 6)
    cell:SetPoint("LEFT", arrow, "RIGHT", 6, 0)
    cell.bg = cell:CreateTexture(nil, "BACKGROUND")
    cell.bg:SetAllPoints()
    cell.bg:SetColorTexture(0, 0, 0, 0.6)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetAllPoints()
    -- an empty slot: a faint, friendly plus
    cell.plus = cell:CreateTexture(nil, "ARTWORK")
    cell.plus:SetSize(18, 18)
    cell.plus:SetPoint("CENTER")
    cell.plus:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
    cell.plus:SetAlpha(0.3)
    if ns.HasAtlas("UI-HUD-ActionBar-IconFrame") then
        cell.frame = cell:CreateTexture(nil, "OVERLAY")
        cell.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
        cell.frame:SetPoint("TOPLEFT", -1, 1)
        cell.frame:SetPoint("BOTTOMRIGHT", 2, -2)
    end
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    cell.formName = ns.Text(holder, "OVERLAY", "GameFontNormal")
    cell.formName:SetPoint("TOPLEFT", cell, "TOPRIGHT", 10, -1)
    cell.formName:SetPoint("RIGHT", holder, "RIGHT", -6, 0)
    cell.formName:SetJustifyH("LEFT")
    cell.spell = ns.Text(holder, "OVERLAY", "GameFontHighlight")
    cell.spell:SetPoint("BOTTOMLEFT", cell, "BOTTOMRIGHT", 10, 1)
    cell.spell:SetPoint("RIGHT", holder, "RIGHT", -6, 0)
    cell.spell:SetJustifyH("LEFT")
    cell.spell:SetWordWrap(false)

    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:RegisterForDrag("LeftButton")
    local function drop()
        local id = SpellFromCursor()
        if id and cell.form then ClearCursor(); SetCell(c, r, id); return true end
    end
    cell:SetScript("OnReceiveDrag", drop)
    cell:SetScript("OnClick", function(self, button)
        if drop() then return end
        local m = DB().macros[c.index]
        if button == "LeftButton" and cell.form and not (m and m.spells[cell.form]) then
            ns.OpenEntryPicker(self, function(entry) SetCell(c, r, entry) end)   -- browse macros
            return
        end
        if button == "RightButton" and m and cell.form and m.spells[cell.form] then SetCell(c, r, nil) end
    end)
    cell:SetScript("OnDragStart", function()
        local m = DB().macros[c.index]
        local id = m and cell.form and m.spells[cell.form]
        if not id then return end
        if MacroOf(id) then
            local index = ns.FindMacro(MacroOf(id))
            if index and PickupMacro then PickupMacro(index); SetCell(c, r, nil) end
            return
        end
        local item = ItemOf(id)
        local pickup = item and ((C_Item and C_Item.PickupItem) or PickupItem) or ((C_Spell and C_Spell.PickupSpell) or PickupSpell)
        if pickup then pickup(item or id); SetCell(c, r, nil) end
    end)
    -- shown / hidden with its row
    cell.holder = holder
    cell.SetShown = function(self, on) holder:SetShown(on) end
    return cell
end

-- browse: a menu of Macro Buddy's macros (by group) and your own macros
function ns.OpenEntryPicker(owner, choose)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        ns.Print("drag a spell, item or macro onto the slot.")
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        for _, key in ipairs(ns.groupOrder) do
            local group = ns.groups[key]
            local sub
            for _, macro in ipairs(group.macros) do
                if ns.Applies(group, macro) then
                    sub = sub or root:CreateButton(group.label or key)
                    sub:CreateButton(macro.name, function() choose("macro:" .. macro.name) end)
                end
            end
        end
        local mine
        local ours = {}
        for _, perChar in ipairs({ false, true }) do
            for name in pairs(ns.OwnedTable(perChar)) do ours[name] = true end
        end
        for i = 1, ns.AllMacros() do
            local name = GetMacroInfo(i)
            if name and strtrim(name) ~= "" and not ours[name] then   -- Macro Buddy's own are listed above
                mine = mine or root:CreateButton("Your macros")
                mine:CreateButton(name, function() choose("macro:" .. name) end)
            end
        end
    end)
end

local function NewMacro()
    local b = DB()
    if #b.macros >= MAX_MACROS then return end
    local n = #b.macros + 1
    local name = "Form " .. n
    local taken = true
    while taken do
        taken = false
        for _, m in ipairs(b.macros) do if m.name == name then taken = true; n = n + 1; name = "Form " .. n end end
    end
    b.macros[#b.macros + 1] = { name = name, spells = {} }
    if frame then frame.toEnd = true end
    Changed()
end

-- card i: the name on the ribbon, a slot per form, the macro text and Delete
function CreateCard(i)
    local c = { index = i, cells = {} }
    local card = CreateFrame("Frame", nil, frame.list)
    c.card = card
    card:SetHeight(-PreviewTop() + 82)
    ns.DressCard(card, true)
    ns.SetCardState(card, true, false)   -- a character macro: the brown ribbon
    card.label:Hide()                    -- the name box takes its place

    -- the round icon: drag it onto an action bar (it picks the macro up)
    local grab = CreateFrame("Button", nil, card)
    grab:SetAllPoints(card.icon)
    grab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    grab:RegisterForDrag("LeftButton")
    grab:SetScript("OnDragStart", function()
        local m = DB().macros[c.index]
        if not m or m.name == "" then return end
        if viewClass then ns.Print("this is a preview: nothing to drag."); return end
        if InCombatLockdown() then ns.Print("can't pick a macro up in combat."); return end
        local index = ns.FindMacro(m.name)
        if index and not ns.OwnedTable(true)[m.name] then
            ns.Print("you already have a macro named " .. m.name .. ": pick another name.")
            return
        end
        if not index then Apply(true, m.name); index = ns.FindMacro(m.name) end
        if index and PickupMacro then PickupMacro(index)
        else ns.Print("put a spell into a slot first, then drag the icon.") end
    end)
    card.grab = grab

    c.name = CreateFrame("EditBox", nil, card, "InputBoxTemplate")
    c.name:SetSize(190, 22)
    c.name:SetPoint("TOPLEFT", card.ribbon, "TOPLEFT", 78, -12)
    c.name:SetAutoFocus(false)
    c.name:SetMaxLetters(16)
    c.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    c.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    c.name:SetScript("OnTextChanged", function(self, user)
        local m = DB().macros[c.index]
        if user and m then
            m.name = strtrim(self:GetText() or "")
            Changed(); Later()
        end
    end)
    card.desc:SetPoint("RIGHT", card, "RIGHT", -20, 0)

    for r = 1, #Forms() do c.cells[r] = CreateCell(c, r) end

    c.preview = ns.CreatePreview(card, PreviewTop())
    c.body = ns.Text(card, "OVERLAY", "GameFontHighlightSmall")
    c.body:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 22, 16)
    c.body:SetPoint("RIGHT", card, "RIGHT", -130, 0)
    c.body:SetJustifyH("LEFT")
    ns.Color(c.body, ns.GRAY)

    c.delete = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    c.delete:SetSize(104, 22)
    c.delete:SetPoint("BOTTOMRIGHT", -14, 12)
    c.delete:SetText("Delete")
    -- the first click asks ("Sure?"), the second deletes; unanswered, it goes back after a moment
    local armed, ask = false, 0
    local function Disarm() armed = false; c.delete:SetText("Delete") end
    c.delete:SetScript("OnClick", function()
        if not armed then
            armed = true
            c.delete:SetText("Sure?")
            ask = ask + 1
            local mine = ask
            C_Timer.After(4, function() if armed and ask == mine then Disarm() end end)
            return
        end
        Disarm()
        table.remove(DB().macros, c.index)
        Changed(); Apply(true)
    end)
    c.delete:SetScript("OnHide", Disarm)

    -- which section the macro is in (only once you have sections)
    c.section = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    c.section:SetSize(160, 22)
    c.section:SetPoint("RIGHT", c.delete, "LEFT", -8, 0)
    c.section:SetScript("OnClick", function(self)
        local m = DB().macros[c.index]
        if not m then return end
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateTitle("Move to section")
                local function Radio(label, id)
                    root:CreateRadio(label, function()
                        local now = SectionByID(m.section)
                        return (now and now.id) == id
                    end, function() SetSection(c.index, id) end)
                end
                for _, s in ipairs(Sections()) do Radio(s.name, s.id) end
                Radio("Other", nil)
            end)
        else   -- no menu: the next section
            local _, at = SectionByID(m.section)
            local next = Sections()[(at or 0) + 1]
            SetSection(c.index, next and next.id)
        end
    end)

    cards[i] = c
    return c
end

local function CreatePanel(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:SetScript("OnShow", Refresh)

    -- the cards scroll like the macro list (the same thin scroll bar at the same place)
    frame.scroll = CreateFrame("ScrollFrame", nil, frame)
    frame.scroll:SetAllPoints()
    frame.list = CreateFrame("Frame", nil, frame.scroll)
    frame.list:SetSize(1, 1)
    frame.scroll:SetScrollChild(frame.list)
    frame.scroll:SetScript("OnSizeChanged", function(self, w) if type(w) == "number" and w > 0 then frame.list:SetWidth(w) end end)
    local ok, bar = pcall(CreateFrame, "EventFrame", nil, frame, "MinimalScrollBar")
    if ok and bar and ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        bar:SetPoint("TOPLEFT", frame.scroll, "TOPRIGHT", 8, -5)
        bar:SetPoint("BOTTOMLEFT", frame.scroll, "BOTTOMRIGHT", 8, 1)
        if bar.SetHideIfUnscrollable then bar:SetHideIfUnscrollable(true) end
        ScrollUtil.InitScrollFrameWithScrollBar(frame.scroll, bar)
        frame.bar = bar
    else
        if ok and bar then bar:Hide() end
        frame.scroll:EnableMouseWheel(true)
        frame.scroll:SetScript("OnMouseWheel", function(self, delta)
            local range = self:GetVerticalScrollRange() or 0
            self:SetVerticalScroll(math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 60)))
        end)
    end

    frame.empty = ns.Text(frame, "OVERLAY", "GameFontNormal")
    frame.empty:SetPoint("TOP", 0, -60)
    frame.empty:SetText("Press \"New macro\" to start.")

    DB()
    frame:Hide()
    return frame
end

ns.CreateBuilderPanel, ns.BuilderRefresh, ns.BuilderNew = CreatePanel, Refresh, NewMacro
ns.BUILDER_MAX, ns.BUILDER_MAX_SECTIONS = MAX_MACROS, MAX_SECTIONS
ns.BuilderLayout, ns.BuilderSections = Layout, Sections
ns.BuilderNewSection, ns.BuilderRenameSection = NewSection, RenameSection
ns.BuilderDeleteSection, ns.BuilderSetSection = DeleteSection, SetSection
function ns.BuilderMacros() return DB().macros end

-- /mab builder <class>: look at another class's builder (nil: back to your own)
function ns.BuilderPreview(class)
    class = class and class:upper()
    if class and not CLASS_FORMS[class] then return false end
    if class == ns.PlayerClass() then class = nil end
    viewClass = class
    if class and #DB().macros == 0 then NewMacro() end
    return true
end
function ns.BuilderClasses()
    local list = {}
    for c in pairs(CLASS_FORMS) do list[#list + 1] = c:lower() end
    table.sort(list)
    return list
end

-- auto update
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "UPDATE_SHAPESHIFT_FORMS", "SPELLS_CHANGED",
                     "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
    if not MacroBuddyCharDB or not ClassForms() then return end
    local b = MacroBuddyCharDB.builder
    if not b or not b.macros or #b.macros == 0 then return end
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    Later()
end)
