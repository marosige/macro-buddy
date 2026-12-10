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
    DRUID = { label = "Form Builder", forms = {
        -- left: the caster and getting around (Moonkin, a talent, at the bottom); right: the melee forms
        { key = "none",    name = "No form",   cond = "noform", col = 1 },
        { key = "travel",  name = "Travel",    ids = { 783 }, col = 1 },
        { key = "aquatic", name = "Aquatic",   ids = { 1066 }, col = 1 },
        { key = "moonkin", name = "Moonkin",   ids = { 24858 }, col = 1 },   -- last: a talent, not every druid has it
        { key = "bear",    name = "Bear",      ids = { 9634, 5487 }, col = 2 },   -- Dire Bear Form when you have it, else Bear Form
        { key = "cat",     name = "Cat",       ids = { 768 }, col = 2 },
        { key = "prowl",   name = "Cat (Prowl)", ids = { 768 }, also = "stealth", icon = 5215, col = 2 },
    } },
    WARRIOR = { label = "Stance Builder", forms = {
        { key = "battle",    name = "Battle Stance",    ids = { 2457 } },
        { key = "defensive", name = "Defensive Stance", ids = { 71 } },
        { key = "berserker", name = "Berserker Stance", ids = { 2458 } },
    } },
    PRIEST = { label = "Form Builder", forms = { NO_FORM, { key = "shadow", name = "Shadowform", ids = { 15473 } } } },
    SHAMAN = { label = "Form Builder", forms = { NO_FORM, { key = "wolf", name = "Ghost Wolf", ids = { 2645 } } } },
    ROGUE = { label = "Stealth Builder", forms = {
        { key = "none",    name = "Not in stealth", cond = "nostealth", icon = 1752 },   -- Sinister Strike
        { key = "stealth", name = "Stealth",        cond = "stealth",   icon = 1784 },
    } },
}

-- this character's forms (nil: the class has none, so no Form Builder)
local function ClassForms() return CLASS_FORMS[ns.PlayerClass()] end
local function Forms() local c = ClassForms(); return c and c.forms or {} end
function ns.HasBuilder() return ClassForms() ~= nil end
function ns.BuilderLabel() local c = ClassForms(); return c and c.label or "Form Builder" end

-- every form spell: cast with "!" so pressing it never leaves the form
local FORM_SPELLS = {}
for _, c in pairs(CLASS_FORMS) do
    for _, f in ipairs(c.forms) do for _, id in ipairs(f.ids or {}) do FORM_SPELLS[id] = true end end
end


local frame, cells = nil, {}
local selected = 1
local pending = false

local function DB()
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
            parts[#parts + 1] = string.format("[%s] %s%s", f.cond, FORM_SPELLS[id] and "!" or "",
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

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local b = DB()
    if selected > #b.macros then selected = #b.macros end
    if selected < 1 then selected = 1 end
    local m = b.macros[selected]
    frame.card:SetShown(m ~= nil)
    frame.empty:SetShown(m == nil)
    if not m then return end
    if strtrim(frame.name:GetText() or "") ~= m.name then frame.name:SetText(m.name) end
    local forms = ActiveForms()
    local icon
    for r = 1, #cells do
        local f, cell = forms[r], cells[r]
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
    frame.card.icon:SetTexture(icon or QUESTION)
    local body, left = MacroBody(m, forms)
    local later = false
    for _, f in ipairs(forms) do if not f.learned and m.spells[f.key] then later = true end end
    -- the whole macro, full width under the slots, with its flow rows
    local used = frame.preview:Set(body, body and MacroBody(m, forms, true))
    frame.card:SetHeight(-PreviewTop() + used + 50)
    local owned = ns.OwnedTable(true)
    local note = ""
    if m.name ~= "" and ns.FindMacro(m.name) and not owned[m.name] then
        note = "You already have a macro named " .. m.name .. ": pick another name."
    elseif body == nil then
        note = "Empty: drag a spell into a slot."
    elseif left then
        note = "Chat and emote lines of a macro slot are left out: they can't depend on the form."
    elseif later then
        note = "A form you haven't learned yet is left out for now: it is added by itself once you learn it."
    end
    frame.body:SetText(note)
end

local function SetCell(r, id)
    local m = DB().macros[selected]
    if not m or not cells[r].form then return end
    if id and MacroOf(id) == m.name then return end   -- the macro itself: it would grow with every update
    m.spells[cells[r].form] = id
    Refresh()
    Apply(true)
end

local function CreateCell(r)
    local card = frame.card
    local holder = CreateFrame("Frame", nil, card)
    holder:SetHeight(SLOT_H)
    local col, row = SlotPlace(r)
    local y = SLOTS_TOP - row * (SLOT_H + SLOT_GAP_Y)
    if col == 0 then
        holder:SetPoint("TOPLEFT", card, "TOPLEFT", 20, y)
        holder:SetPoint("RIGHT", card, "CENTER", -SLOT_GAP_X / 2, 0)
    else
        holder:SetPoint("TOPLEFT", card, "TOP", SLOT_GAP_X / 2, y)
        holder:SetPoint("RIGHT", card, "RIGHT", -20, 0)
    end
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
        if id and cell.form then ClearCursor(); SetCell(r, id); return true end
    end
    cell:SetScript("OnReceiveDrag", drop)
    cell:SetScript("OnClick", function(self, button)
        if drop() then return end
        local m = DB().macros[selected]
        if button == "LeftButton" and cell.form and not (m and m.spells[cell.form]) then
            ns.OpenEntryPicker(self, function(entry) SetCell(r, entry) end)   -- browse macros
            return
        end
        if button == "RightButton" and m and cell.form and m.spells[cell.form] then SetCell(r, nil) end
    end)
    cell:SetScript("OnDragStart", function()
        local m = DB().macros[selected]
        local id = m and cell.form and m.spells[cell.form]
        if not id then return end
        if MacroOf(id) then
            local index = ns.FindMacro(MacroOf(id))
            if index and PickupMacro then PickupMacro(index); SetCell(r, nil) end
            return
        end
        local item = ItemOf(id)
        local pickup = item and ((C_Item and C_Item.PickupItem) or PickupItem) or ((C_Spell and C_Spell.PickupSpell) or PickupSpell)
        if pickup then pickup(item or id); SetCell(r, nil) end
    end)
    -- shown / hidden with its row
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
    selected = #b.macros
    Changed()
end

local function CreatePanel(parent)
    frame = CreateFrame("Frame", nil, parent)
    frame:SetScript("OnShow", Refresh)

    local card = CreateFrame("Frame", nil, frame)
    frame.card = card
    card:SetPoint("TOPLEFT")
    card:SetPoint("TOPRIGHT")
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
        local m = DB().macros[selected]
        if not m or m.name == "" then return end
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

    frame.name = CreateFrame("EditBox", nil, card, "InputBoxTemplate")
    frame.name:SetSize(190, 22)
    frame.name:SetPoint("TOPLEFT", card.ribbon, "TOPLEFT", 78, -12)
    frame.name:SetAutoFocus(false)
    frame.name:SetMaxLetters(16)
    frame.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    frame.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    frame.name:SetScript("OnTextChanged", function(self, user)
        local m = DB().macros[selected]
        if user and m then
            m.name = strtrim(self:GetText() or "")
            Changed(); Later()
        end
    end)
    card.desc:SetPoint("RIGHT", card, "RIGHT", -20, 0)
    card.desc:SetText(ns.PlayerClass() == "WARRIOR"
        and "One button for every stance: it casts what is in the slot of the stance you are in."
        or "One button for every form: it casts what is in the slot of the form you are in.")

    for r = 1, #Forms() do cells[r] = CreateCell(r) end

    frame.preview = ns.CreatePreview(card, PreviewTop())
    frame.body = ns.Text(card, "OVERLAY", "GameFontHighlightSmall")
    frame.body:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 22, 16)
    frame.body:SetPoint("RIGHT", card, "RIGHT", -130, 0)
    frame.body:SetJustifyH("LEFT")
    ns.Color(frame.body, ns.GRAY)

    frame.delete = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    frame.delete:SetSize(104, 22)
    frame.delete:SetPoint("BOTTOMRIGHT", -14, 12)
    frame.delete:SetText("Delete")
    frame.delete:SetScript("OnClick", function()
        local b = DB()
        table.remove(b.macros, selected)
        if selected > #b.macros then selected = #b.macros end
        Changed(); Apply(true)
    end)

    frame.empty = ns.Text(frame, "OVERLAY", "GameFontNormal")
    frame.empty:SetPoint("TOP", 0, -60)
    frame.empty:SetText("Press \"New macro\" to start.")

    DB()
    frame:Hide()
    return frame
end

ns.CreateBuilderPanel, ns.BuilderRefresh, ns.BuilderNew = CreatePanel, Refresh, NewMacro
ns.BUILDER_MAX = MAX_MACROS
function ns.BuilderMacros() return DB().macros end
function ns.BuilderSelected() return selected end
function ns.BuilderSelect(i) selected = i end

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
