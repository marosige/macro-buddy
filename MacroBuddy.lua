--[[
Macro Buddy
  * The window (/mab): drag a macro's icon onto an action bar and the macro is made
    (Bars.lua removes it again when it is on no bar). Druid macros are character
    macros, the others general ones. At login the macros you have are brought up
    to date; /mab make does it by hand (and, with bar management off, makes them all).
  * Spell names are filled in from spell IDs, so the macros work in any client language.
  * Only macros Macro Buddy created itself are ever touched (remembered in
    MacroBuddyDB.owned / MacroBuddyCharDB.owned); same-named macros of the
    player are left alone.
]]

local ADDON, ns = ...

local ICON = 134400  -- question mark: the macro shows the icon of its #showtooltip spell
local MAX_BODY = 255


local db      -- = MacroBuddyDB (account), set on ADDON_LOADED
local charDB  -- = MacroBuddyCharDB (character)

local function Print(msg)
    print("|cff66ccffMacro Buddy|r: " .. tostring(msg))
end

-- how many general / character macros the game allows (its own constants; the
-- character macros are numbered after the general ones)
local function Limits()
    local mc = Constants and Constants.MacroConsts
    return (mc and mc.MAX_ACCOUNT_MACROS) or MAX_ACCOUNT_MACROS or 120,
           (mc and mc.MAX_CHARACTER_MACROS) or MAX_CHARACTER_MACROS or 18
end
local function AllMacros()
    local general, char = Limits()
    return general + char
end
ns.AllMacros = AllMacros

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local name = C_Spell.GetSpellName(id)
        if name then return name end
    end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function KnownID(id)
    for _, fn in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown, IsPlayerSpell, IsSpellKnown }) do
        if fn then
            local ok, res = pcall(fn, id)
            if ok and res then return true end
        end
    end
    return false
end

-- In Classic only the highest rank you have learned counts as known: a rank 1 ID is "not
-- known" once you have rank 2. So when the ID itself is not known, ask for the spell by name:
-- the game gives the ID of the rank you have.
local function Known(id)
    if KnownID(id) then return true end
    local name = SpellName(id)
    local info = name and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
    local other = type(info) == "table" and info.spellID
    return other and other ~= id and KnownID(other) or false
end

-- "9634|5487" -> name (and ID) of the first known spell, else of the last one
-- A part may also be a spell name ("Revive"): used as it is when the client
-- doesn't know it, so a spell whose ID we don't have never blocks a macro.
local function Resolve(token)
    local parts = {}
    for part in token:gmatch("[^|]+") do parts[#parts + 1] = tonumber(part) or part end
    local function name(part)
        return SpellName(part) or (type(part) == "string" and part or nil)
    end
    for _, part in ipairs(parts) do
        if type(part) == "string" or Known(part) then
            local n = name(part)
            if n then return n, type(part) == "number" and part or nil end
        end
    end
    local last = parts[#parts]
    return name(last), type(last) == "number" and last or nil
end

-- number of the shapeshift form whose spell is this ID (for "[form:N]")
local function FormIndex(spellID)
    for i = 1, GetNumShapeshiftForms and GetNumShapeshiftForms() or 0 do
        local _, _, _, id = GetShapeshiftFormInfo(i)
        if id == spellID then return i end
    end
end

-- "768" or "9634|5487": the number of the first of these forms you have
local function FormIndexOf(ids)
    for part in ids:gmatch("[^|]+") do
        local index = FormIndex(tonumber(part))
        if index then return index end
    end
end

-- has the player learned (one of) the spell(s) of this {token}?
local function TokenLearned(token)
    if token:match("^best:") then return true end
    local formIDs = token:match("^form:([%d|]+)$")
    if formIDs then return FormIndexOf(formIDs) ~= nil end
    for part in token:gmatch("[^|]+") do
        local n = tonumber(part)
        if n then
            if Known(n) then return true end
        else
            local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(part)
            if type(info) == "table" and info.spellID and Known(info.spellID) then return true end
        end
    end
    return false
end

-- /cast and /use lines: the parts ("; ") whose spell you haven't learned are left out.
-- Returns the template, and the names of the missing spells when nothing is left to cast.
local function DropUnlearned(template)
    local out, dropped, had, kept = {}, {}, 0, 0
    for line in (template .. "\n"):gmatch("([^\n]*)\n") do
        -- exactly /cast and /use (not /castsequence, /userandom ...)
        local cmd, rest = line:match("^(/%a+)%s+(.*)$")
        local isTip = line:match("^#showtooltip%s+%S")   -- "#showtooltip [stealth] A; B": same clauses
        if isTip then cmd, rest = "#showtooltip", line:match("^#showtooltip%s+(.*)$") end
        if cmd ~= "/cast" and cmd ~= "/use" and not isTip then cmd = nil end
        if cmd then
            local keep = {}
            for clause in (rest .. ";"):gmatch("([^;]*);") do
                local tokens = {}
                for t in clause:gmatch("{([^}]+)}") do tokens[#tokens + 1] = t end
                local ok = true
                for _, t in ipairs(tokens) do if not TokenLearned(t) then ok = false end end
                if #tokens > 0 and not isTip then had = had + 1 end
                if ok then
                    keep[#keep + 1] = clause
                    if not isTip then kept = kept + 1 end
                elseif not isTip then
                    -- name the spell of the branch, not its "[form:{form:2457}]" condition
                    local spell
                    for _, t in ipairs(tokens) do
                        if not t:find("^form:") and not t:find("^best:") then spell = t; break end
                    end
                    spell = spell or (tokens[1] and tokens[1]:match("^form:([%d|]+)$"))
                    dropped[#dropped + 1] = (spell and Resolve(spell)) or tokens[1]
                end
            end
            if #keep > 0 then
                out[#out + 1] = cmd .. " " .. strtrim(table.concat(keep, ";"))
            elseif isTip then
                out[#out + 1] = "#showtooltip"   -- nothing to name: the first spell of the macro decides
            end
        else
            out[#out + 1] = line
        end
    end
    local needs
    if had > 0 and kept == 0 then
        needs = {}
        local seen = {}
        for _, n in ipairs(dropped) do if not seen[n] then seen[n] = true; needs[#needs + 1] = n end end
    end
    return table.concat(out, "\n"), needs
end

local function BuildBody(template)
    local needs
    template, needs = DropUnlearned(template)
    local missing
    local body = template:gsub("{([^}]+)}", function(token)
        local kind = token:match("^best:(%a+)$")
        if kind then   -- the best food / drink / potion in your bags (Consumables.lua)
            local id = ns.BestItem and ns.BestItem(kind)
            if not id then missing = token; return "" end
            return "item:" .. id
        end
        local formIDs = token:match("^form:([%d|]+)$")
        if formIDs then   -- the form's number, for "[form:{form:768}]"
            local index = FormIndexOf(formIDs)
            if not index then missing = token; return "" end
            return tostring(index)
        end
        local name = (Resolve(token))
        if not name then missing = token; return "" end
        return name
    end)
    return body, missing, needs
end

---------------------------------------------------------------------------
-- Macros
---------------------------------------------------------------------------

local function PlayerClass()
    return (select(2, UnitClass("player")))
end

local function Applies(group, macro)
    local class = macro.class or group.class
    return not class or class == PlayerClass()
end

-- Which groups the window lists (settings: Categories). Your own class and the professions
-- you have are on by default, other classes off; MacroBuddyCharDB.groupsShown[key] keeps a
-- choice made in the settings.
local function GroupDefault(key)
    local g = ns.groups[key]
    if not g then return false end
    if g.kind == "class" then return g.class == PlayerClass() end
    if g.kind == "profession" then return g.profession and Known(g.profession) or false end
    return #g.macros > 0   -- "custom" only when it has macros
end
ns.GroupDefault = GroupDefault

function ns.GroupShown(key)
    local o = charDB and charDB.groupsShown and charDB.groupsShown[key]
    if o ~= nil then return o end
    return GroupDefault(key)
end

-- The check box shows the new state at once; the window catches up on the next frame
-- (one refresh for several quick clicks), so a click never waits for the list.
local groupsLater = false
function ns.SetGroupShown(key, shown)
    charDB.groupsShown = charDB.groupsShown or {}
    charDB.groupsShown[key] = shown and true or false
    if groupsLater then return end
    if C_Timer and C_Timer.After then
        groupsLater = true
        C_Timer.After(0, function()
            groupsLater = false
            if ns.OnChanged then ns.OnChanged() end
        end)
    elseif ns.OnChanged then
        ns.OnChanged()
    end
end

local function OwnedTable(perChar)
    return perChar and charDB.owned or db.owned
end

-- A macro can show no name on the action bar. The macro keeps its name; Bars.lua makes
-- the text on the action button invisible (no renaming, no limit).
-- Is this macro's name hidden? A per-macro choice (db.nameOverride) beats the default
-- of the settings (db.hideNames).
local function NameHiddenNow(name)
    local o = db.nameOverride and db.nameOverride[name]
    if o ~= nil then return o end
    return db.hideNames and true or false
end

-- by the exact name (the game's lookup may ignore upper / lower case)
local function FindMacro(name)
    local index = GetMacroIndexByName(name)
    if index and index > 0 and (GetMacroInfo(index)) == name then return index end
    if index and index > 0 then
        for i = 1, AllMacros() do
            if (GetMacroInfo(i)) == name then return i end
        end
    end
end

-- What would happen to this macro right now?
--   new / outdated / same  - ours, absent / different / up to date
--   taken   - the player has a macro with this name
--   unknown - a spell of the macro doesn't exist in this client
--   toolong, full
local function Evaluate(group, macro)
    local body, missing, needs = BuildBody(macro.body)
    if missing then return "unknown", body, "unknown spell " .. missing end
    if needs then return "needspell", body, "needs " .. table.concat(needs, ", ") end
    if #body > MAX_BODY then return "toolong", body, "longer than " .. MAX_BODY .. " characters" end
    local owned = OwnedTable(group.perChar)
    local index = FindMacro(macro.name)
    if index then
        if not owned[macro.name] then return "taken", body, "you already have a macro with this name" end
        local _, _, oldBody = GetMacroInfo(index)
        return (oldBody == body) and "same" or "outdated", body
    end
    local numGeneral, numChar = GetNumMacros()
    if group.perChar and numChar >= select(2, Limits()) then return "full", body, "no free character macro slot" end
    if not group.perChar and numGeneral >= (Limits()) then return "full", body, "no free general macro slot" end
    return "new", body
end

local function Changed()
    if ns.OnChanged then ns.OnChanged() end
end

-- the character's own race picture (the game's race achievement icon), as a file ID
local RACE_ICONS = {   -- Achievement_Character_<race>_<sex>: female, male (file IDs)
    Human = { 236447, 236448 }, Dwarf = { 236443, 236444 }, NightElf = { 236449, 236450 },
    Gnome = { 236445, 236446 }, Draenei = { 236441, 236442 }, Orc = { 236451, 236452 },
    Scourge = { 236457, 236458 }, Tauren = { 236453, 236454 }, Troll = { 236455, 236456 },
    BloodElf = { 236439, 236440 }, Pandaren = { 626190, 626190 },
}
function ns.RaceIcon()
    if not UnitRace then return nil end
    local _, race = UnitRace("player")
    local ids = race and RACE_ICONS[race]
    if not ids then return nil end
    return ids[(UnitSex and UnitSex("player") == 3) and 1 or 2]
end

local ResolveIcon
function ResolveIcon(def)
    if type(def) == "table" then
        if def.race then return ns.RaceIcon() or ResolveIcon(def.fallback) end
        if def.item then
            if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(def.item) end
            if GetItemIcon then return GetItemIcon(def.item) end
        elseif def.spell then
            if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(def.spell) end
            if GetSpellTexture then return GetSpellTexture(def.spell) end
        end
        return nil
    end
    return type(def) == "number" and def or nil   -- icons are always numbers (file IDs)
end

ns.ResolveIcon = ResolveIcon

-- The icon a macro is written with: a conditional #showtooltip keeps the question mark (so the
-- icon follows the condition), a plain #showtooltip gets its spell's picture; the others get
-- their own picture (macro.texture), else one general icon per kind (macro.cat), else the
-- question mark.
local function MacroTexture(macro)
    -- "#showtooltip [stealth] A; B": the icon follows the condition, which only works while the
    -- macro itself carries the question mark (a stored spell icon would be shown always)
    if macro.body:find("#showtooltip%s+%[") or macro.body:find("#showtooltip%s+{[^}]*}%s*;") then return ICON end
    if macro.body:find("#showtooltip", 1, true) then
        -- the bar shows the spell's own picture; the macro still gets that picture as its icon,
        -- so a spell you can't cast yet (a res you haven't learned) doesn't show a question mark
        local tex
        if macro.item then tex = ResolveIcon({ item = macro.item }) end
        if not tex and type(macro.icon) == "number" then tex = ResolveIcon({ spell = macro.icon }) end
        if not tex and type(macro.icon) == "string" and C_Spell and C_Spell.GetSpellTexture then
            tex = C_Spell.GetSpellTexture(macro.icon)
        end
        return tex or macro.iconFallback or ICON
    end
    if macro.texture then
        local tex = ResolveIcon(macro.texture)
        if tex then return tex end
    end
    local cat = macro.cat and ns.categoryIcons and ns.categoryIcons[macro.cat]
    return ResolveIcon(cat) or ICON
end
ns.MacroTexture = MacroTexture

-- Bars.lua: macros only live while they are on an action bar. A macro is made when
-- you drag its icon out of the window; the ones that are on no bar are removed again.
local function Managed() return db.barManaged ~= false end
ns.Managed = Managed

-- create = make it when it doesn't exist yet (otherwise, with bar management on, only
-- macros that exist are brought up to date)
local function Upsert(name, body, perChar, texture, macro, create)
    texture = texture or ICON
    local owned = OwnedTable(perChar)
    local index = FindMacro(name)
    if index then
        if not owned[name] then
            return nil, "you already have a macro with this name"
        end
        local _, _, oldBody = GetMacroInfo(index)
        if oldBody == body then return "same" end
        EditMacro(index, name, texture, body)
        return "updated"
    end
    if not create and Managed() then return "idle" end   -- not on a bar: nothing to keep up to date
    local numGeneral, numChar = GetNumMacros()
    if perChar and numChar >= select(2, Limits()) then
        return nil, "no free character macro slot"
    end
    if not perChar and numGeneral >= (Limits()) then
        return nil, "no free general macro slot"
    end
    -- the icon may be a path the client refuses: try the question mark then, and
    -- check that the macro really exists afterwards (say why when it doesn't)
    local ok, err = pcall(CreateMacro, name, texture, body, perChar == true)
    if not ok or not FindMacro(name) then
        local ok2, err2 = pcall(CreateMacro, name, ICON, body, perChar == true)
        if not ok2 or not FindMacro(name) then
            return nil, "the game refused to create it: " .. tostring(err2 or err or "no reason given")
        end
    end
    owned[name] = true
    return "created"
end

-- updateOnly (login / reload): only macros you already have are brought up to date,
-- nothing new is made (a macro you removed stays removed)
local function Make(onlyGroup, quiet, updateOnly)
    if InCombatLockdown() then
        Print("macros can't be changed in combat. Try again after the fight.")
        return
    end
    local count = { created = 0, updated = 0, same = 0, skipped = 0, idle = 0 }
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        if group and (not onlyGroup or onlyGroup == key) then
            for _, macro in ipairs(group.macros) do
                if Applies(group, macro) then
                    local body, missing, needs = BuildBody(macro.body)
                    local result, err
                    -- updateOnly: ours in the game; a same-named macro of yours is left alone
                    local have = FindMacro(macro.name) and OwnedTable(group.perChar)[macro.name]
                    local idle = needs or (updateOnly and not have)   -- a spell you haven't learned / nothing to update
                    if idle then
                        count.idle = count.idle + 1
                    elseif missing then
                        err = "unknown spell " .. missing
                    elseif #body > MAX_BODY then
                        err = "longer than " .. MAX_BODY .. " characters"
                    else
                        result, err = Upsert(macro.name, body, group.perChar, MacroTexture(macro), macro)
                    end
                    if idle then
                        -- counted above
                    elseif result then
                        count[result] = count[result] + 1
                    else
                        count.skipped = count.skipped + 1
                        Print("skipped " .. macro.name .. " (" .. err .. ")")
                    end
                end
            end
        end
    end
    Changed()
    if quiet then return end   -- the skipped ones said so above
    if Managed() then
        Print(string.format("%d updated, %d unchanged, %d skipped. Macros are made when you drag a card's icon onto an action bar.",
            count.updated, count.same, count.skipped))
    else
        Print(string.format("%d created, %d updated, %d unchanged, %d skipped. Open them with /macro.",
            count.created, count.updated, count.same, count.skipped))
    end
end

-- window buttons: create / update one macro, or remove it again
local function AddOne(group, macro)
    if InCombatLockdown() then Print("macros can't be changed in combat."); return end
    local _, body, err = Evaluate(group, macro)
    if err then Print("skipped " .. macro.name .. " (" .. err .. ")"); return end
    local result, err2 = Upsert(macro.name, body, group.perChar, MacroTexture(macro), macro, true)
    if not result then Print("skipped " .. macro.name .. " (" .. err2 .. ")") end
    Changed()
end

local function RemoveOne(group, macro)
    if InCombatLockdown() then Print("macros can't be changed in combat."); return end
    local owned = OwnedTable(group.perChar)
    local index = FindMacro(macro.name)
    if index and owned[macro.name] then DeleteMacro(index) end
    owned[macro.name] = nil
    Changed()
end

ns.Print, ns.Applies, ns.Evaluate = Print, Applies, Evaluate
ns.SpellName, ns.Known, ns.Resolve, ns.FormIndex = SpellName, Known, Resolve, FormIndexOf
-- give the macros you have the icon they should have (login / reload)
local function RefreshIcons(quiet)
    if InCombatLockdown() then
        if not quiet then Print("icons can't be changed in combat.") end
        return
    end
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        for _, macro in ipairs(group.macros) do
            if Applies(group, macro) and OwnedTable(group.perChar)[macro.name] then
                local index = FindMacro(macro.name)
                if index then
                    local _, _, body = GetMacroInfo(index)
                    pcall(EditMacro, index, macro.name, MacroTexture(macro), body)
                    -- a macro the game shows without a picture gets the question mark
                    local _, icon = GetMacroInfo(index)
                    if not icon or icon == 0 or icon == "" then pcall(EditMacro, index, macro.name, ICON, body) end
                end
            end
        end
    end
    Changed()
end

ns.AddOne, ns.RemoveOne, ns.Make, ns.RefreshIcons = AddOne, RemoveOne, Make, RefreshIcons

-- text and icon of a macro by its name: one of ours (the group definition), else your own in the game
function ns.MacroText(name)
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        for _, macro in ipairs(group.macros) do
            if macro.name == name and Applies(group, macro) then
                local _, body = Evaluate(group, macro)
                return body, MacroTexture(macro)
            end
        end
    end
    local index = FindMacro(name)
    if index then
        local _, icon, body = GetMacroInfo(index)
        return body, icon
    end
end

function ns.NameHidden(name) return NameHiddenNow(name) end

-- rename a macro, keeping its icon and text
local function Rename(index, name)
    local _, icon, body = GetMacroInfo(index)
    return pcall(EditMacro, index, name, icon, body)
end

-- is this one of the macros Macro Buddy made?
function ns.IsOurs(name)
    return (db and db.owned[name]) or (charDB and charDB.owned[name]) or false
end

local function NamesChanged()
    if ns.RefreshButtonNames then
        ns.RefreshButtonNames()
        C_Timer.After(0.5, ns.RefreshButtonNames)   -- once more after the game's own updates
    end
    Changed()
end

-- One macro's name on the action bar has three states (the eye on its card):
--   "default"  follows the setting "Hide macro names on bars"
--   "show"     always shown, whatever the setting says
--   "hide"     always hidden
-- db.nameOverride[name] = true (hide) / false (show); no entry = default.
function ns.NameMode(name)
    local o = db.nameOverride and db.nameOverride[name]
    if o == true then return "hide" end
    if o == false then return "show" end
    return "default"
end

function ns.SetNameMode(name, mode)
    db.nameOverride = db.nameOverride or {}
    if mode == "hide" then
        db.nameOverride[name] = true
    elseif mode == "show" then
        db.nameOverride[name] = false
    else
        db.nameOverride[name] = nil
    end
    NamesChanged()
end

-- how many macros are forced to show or hide their name
function ns.ForcedNames()
    local n = 0
    for _ in pairs(db.nameOverride or {}) do n = n + 1 end
    return n
end

-- the settings button: every macro follows the setting again
function ns.ClearNameModes()
    db.nameOverride = {}
    NamesChanged()
    Print("every macro follows the setting again (" .. (db.hideNames and "names hidden" or "names shown") .. ").")
end

-- settings: the default for every macro (the forced ones keep their choice)
function ns.SetHideNamesDefault(hide)
    db.hideNames = hide and true or false
    NamesChanged()
end

-- one of our macros gets a new name (Form Builder name box): the macro
-- itself is renamed, so it keeps its places on the action bars
function ns.RenameOwned(old, new, perChar)
    if InCombatLockdown() or old == new then return false end
    local owned = OwnedTable(perChar)
    if not owned[old] or FindMacro(new) then return false end
    local index = FindMacro(old)
    if not index then return false end
    if not Rename(index, new) or FindMacro(new) ~= index then
        Rename(index, old)
        return false
    end
    owned[new], owned[old] = true, nil
    db.nameOverride[new], db.nameOverride[old] = db.nameOverride[old], nil   -- a hidden name stays hidden
    return true
end

ns.Upsert, ns.FindMacro, ns.OwnedTable, ns.PlayerClass = Upsert, FindMacro, OwnedTable, PlayerClass

-- names of the macros Macro Buddy made
local function OurNames()
    local names = {}
    for _, owned in ipairs({ db.owned, charDB.owned }) do
        for name in pairs(owned) do names[name] = true end
    end
    return names
end

local function DeleteAll()
    if InCombatLockdown() then
        Print("macros can't be changed in combat.")
        return
    end
    local ours, n = OurNames(), 0
    local total = AllMacros()
    for i = total, 1, -1 do
        local name = GetMacroInfo(i)
        if name and ours[name] then
            DeleteMacro(i)
            n = n + 1
        end
    end
    wipe(db.owned)
    wipe(charDB.owned)
    Changed()
    Print(n .. " Macro Buddy macros deleted.")
end

local function List()
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        local names = {}
        for _, macro in ipairs(group.macros) do
            if Applies(group, macro) then names[#names + 1] = macro.name end
        end
        if #names > 0 then
            Print("|cffffd100" .. group.label .. "|r (/mab " .. key .. "): " .. table.concat(names, ", "))
        end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        MacroBuddyDB = MacroBuddyDB or {}
        db = MacroBuddyDB
        if db.barManaged == nil then db.barManaged = true end
        db.nameOverride = db.nameOverride or {}
        db.owned = db.owned or {}
        MacroBuddyCharDB = MacroBuddyCharDB or {}
        charDB = MacroBuddyCharDB
        charDB.owned = charDB.owned or {}
    elseif event == "PLAYER_ENTERING_WORLD" and (arg1 or arg2) then
        if not db.welcomed then
            db.welcomed = true
            C_Timer.After(5, function()
                Print("type |cffffd100/mab|r and drag a macro's icon onto an action bar; |cffffd100/mab help|r for more.")
            end)
        end
        -- login and /reload: bring the macros you have up to date (the spellbook and macros
        -- are ready a moment later); nothing new is made
        C_Timer.After(4, function()
            if not InCombatLockdown() then Make(nil, true, true); RefreshIcons(true) end
        end)
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

SLASH_MACROBUDDY1 = "/macrobuddy"
SLASH_MACROBUDDY2 = "/mab"

-- /mab group <text>: to the group you are in (raid, party or instance group);
-- /p in a raid would only reach your own sub-group
local function GroupSay(text)
    text = strtrim(text or "")
    if text == "" then Print("/mab group <text>"); return end
    local channel
    local instance = LE_PARTY_CATEGORY_INSTANCE
    if instance and IsInGroup(instance) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
        channel = "INSTANCE_CHAT"
    elseif IsInRaid() then
        channel = "RAID"
    elseif IsInGroup() then
        channel = "PARTY"
    end
    if not channel then Print("you are not in a group.") return end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local ok = pcall(send, text, channel)
    if not ok then Print("the game didn't let the message out (" .. channel:lower() .. ").") end
end

local function PrintHelp()
    Print("commands:")
    print("  /mab - open the Macro Buddy window")
    if Managed() then
        print("  /mab make - bring the macros you have up to date (new ones: drag a card's icon onto a bar)")
    else
        print("  /mab make - create / update all your macros")
    end
    print("  /mab general | markers | emotes | chat | consumables | druid | herb | custom - only that group")
    print("  /mab group <text> - say it in your raid, party or instance chat")
    print("  /mab builder - Form Builder: one button, a different spell in each form")
    print("  /mab builder <class> - look at another class's builder (a preview: writes nothing)")
    print("  /mab list - which macros you would get")
    print("  /mab delete - delete the Macro Buddy macros")
    print("  /mab gather - Gather mode: Find Herbs, no grass, auto loot, key loot (press again to go back)")
    print("  /mab herbs | grass | autoloot | keyloot - one of those switches on its own")
    print("  /mab minimap - show / hide the minimap button")
    print("  /mab settings - the Macro Buddy settings")
end

SlashCmdList["MACROBUDDY"] = function(msg)
    local raw = strtrim(msg or "")
    -- macro conditions, like the game's own commands: /mab [form:1] gather
    if raw:find("^%[") and SecureCmdOptionParse then
        local rest = SecureCmdOptionParse(raw)
        if not rest then return end      -- no condition fits: nothing to do
        raw = strtrim(rest)
    end
    msg = raw:lower()
    if msg:match("^group%s") or msg == "group" then
        GroupSay(raw:sub(6))   -- the text as typed (not lower case)
    elseif msg == "" or msg == "open" then
        if ns.ToggleWindow then ns.ToggleWindow() end
    elseif msg == "make" then
        Make()
    elseif ns.groups[msg] then
        Make(msg)
    elseif msg == "list" then
        List()
    elseif msg == "delete" then
        DeleteAll()
    elseif msg == "gather" or msg == "herbs" or msg == "grass" or msg == "autoloot" or msg == "keyloot" then
        ns.GatherCommand(msg)
    elseif msg == "builder" then
        if ns.ToggleBuilder then ns.ToggleBuilder() end
    elseif msg:match("^builder%s+%a+$") then
        if ns.PreviewBuilder then ns.PreviewBuilder(msg:match("^builder%s+(%a+)$")) end
    elseif msg == "minimap" then
        db.minimapHide = not db.minimapHide
        Print("minimap button " .. (db.minimapHide and "hidden" or "shown"))
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    elseif msg == "settings" then
        if ns.OpenSettings then ns.OpenSettings() end
    else
        PrintHelp()  -- "help" and anything unknown
    end
end
