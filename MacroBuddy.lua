--[[
Macro Buddy
  * /mab make: creates or updates every macro in Macros.lua that fits your
    class (druid macros as character macros, herbalism ones as general macros).
  * Spell names are filled in from spell IDs, so the macros work in any client language.
  * Only macros Macro Buddy created itself are ever touched (remembered in
    MacroBuddyDB.owned / MacroBuddyCharDB.owned); same-named macros of the
    player are left alone.
]]

local ADDON, ns = ...

local ICON = 134400  -- question mark: the macro shows the icon of its #showtooltip spell
local MAX_BODY = 255

local LEGACY_PREFIX = "MB "  -- names used up to 1.1.1; such macros are renamed in place

local db      -- = MacroBuddyDB (account), set on ADDON_LOADED
local charDB  -- = MacroBuddyCharDB (character)

local function Print(msg)
    print("|cff66ccffMacro Buddy|r: " .. tostring(msg))
end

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

local function Known(id)
    local checks = {
        C_SpellBook and C_SpellBook.IsSpellKnown,
        IsPlayerSpell,
        IsSpellKnown,
    }
    for _, fn in ipairs(checks) do
        if fn then
            local ok, res = pcall(fn, id)
            if ok and res then return true end
        end
    end
    return false
end

-- "9634|5487" -> name of the first known spell, else of the last one
local function Resolve(token)
    local ids = {}
    for id in token:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
    for _, id in ipairs(ids) do
        if Known(id) then
            local name = SpellName(id)
            if name then return name end
        end
    end
    return SpellName(ids[#ids])
end

local function BuildBody(template)
    local missing
    local body = template:gsub("{([%d|]+)}", function(token)
        local name = Resolve(token)
        if not name then missing = token; return "" end
        return name
    end)
    return body, missing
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

local function OwnedTable(perChar)
    return perChar and charDB.owned or db.owned
end

local function FindMacro(name)
    local index = GetMacroIndexByName(name)
    if index and index > 0 then return index end
end

-- What would happen to this macro right now?
--   new / outdated / same  - ours (or an old "MB " one), absent / different / up to date
--   taken   - the player has a macro with this name
--   unknown - a spell of the macro doesn't exist in this client
--   toolong, full
local function Evaluate(group, macro)
    local body, missing = BuildBody(macro.body)
    if missing then return "unknown", body, "unknown spell " .. missing end
    if #body > MAX_BODY then return "toolong", body, "longer than " .. MAX_BODY .. " characters" end
    local owned = OwnedTable(group.perChar)
    local index = FindMacro(macro.name)
    if index then
        if not owned[macro.name] then return "taken", body, "you already have a macro with this name" end
        local _, _, oldBody = GetMacroInfo(index)
        return (oldBody == body) and "same" or "outdated", body
    end
    if FindMacro(LEGACY_PREFIX .. macro.name) then return "outdated", body end
    local numGeneral, numChar = GetNumMacros()
    if group.perChar and numChar >= (MAX_CHARACTER_MACROS or 18) then return "full", body, "no free character macro slot" end
    if not group.perChar and numGeneral >= (MAX_ACCOUNT_MACROS or 120) then return "full", body, "no free general macro slot" end
    return "new", body
end

local function Changed()
    if ns.OnChanged then ns.OnChanged() end
end

local function Upsert(name, body, perChar, texture)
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
    -- an old "MB <name>" macro: rename it, so buttons on the action bars stay
    index = FindMacro(LEGACY_PREFIX .. name)
    if index then
        EditMacro(index, name, texture, body)
        owned[name] = true
        return "updated"
    end
    local numGeneral, numChar = GetNumMacros()
    if perChar and numChar >= (MAX_CHARACTER_MACROS or 18) then
        return nil, "no free character macro slot"
    end
    if not perChar and numGeneral >= (MAX_ACCOUNT_MACROS or 120) then
        return nil, "no free general macro slot"
    end
    CreateMacro(name, texture, body, perChar == true)
    owned[name] = true
    return "created"
end

local function Make(onlyGroup, quiet)
    if InCombatLockdown() then
        Print("macros can't be changed in combat. Try again after the fight.")
        return
    end
    local count = { created = 0, updated = 0, same = 0, skipped = 0 }
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        if group and (not onlyGroup or onlyGroup == key) then
            for _, macro in ipairs(group.macros) do
                if Applies(group, macro) then
                    local body, missing = BuildBody(macro.body)
                    local result, err
                    if missing then
                        err = "unknown spell " .. missing
                    elseif #body > MAX_BODY then
                        err = "longer than " .. MAX_BODY .. " characters"
                    else
                        result, err = Upsert(macro.name, body, group.perChar, macro.texture)
                    end
                    if result then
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
    if not quiet or count.created + count.updated + count.skipped > 0 then
        Print(string.format("%d created, %d updated, %d unchanged, %d skipped. Open them with /macro.",
            count.created, count.updated, count.same, count.skipped))
    end
end

-- window buttons: create / update one macro, or remove it again
local function AddOne(group, macro)
    if InCombatLockdown() then Print("macros can't be changed in combat."); return end
    local state, body, err = Evaluate(group, macro)
    if err then Print("skipped " .. macro.name .. " (" .. err .. ")"); return end
    local result, err2 = Upsert(macro.name, body, group.perChar, macro.texture)
    if not result then Print("skipped " .. macro.name .. " (" .. err2 .. ")") end
    Changed()
end

local function RemoveOne(group, macro)
    if InCombatLockdown() then Print("macros can't be changed in combat."); return end
    local owned = OwnedTable(group.perChar)
    local index = FindMacro(macro.name)
    if index and owned[macro.name] then DeleteMacro(index) end
    owned[macro.name] = nil
    local legacy = FindMacro(LEGACY_PREFIX .. macro.name)
    if legacy then DeleteMacro(legacy) end
    Changed()
end

ns.Print, ns.Applies, ns.Evaluate = Print, Applies, Evaluate
ns.AddOne, ns.RemoveOne, ns.Make = AddOne, RemoveOne, Make

-- names of the macros Macro Buddy created, plus the old "MB " names
local function OurNames()
    local names = {}
    for name in pairs(db.owned) do names[name] = true end
    for name in pairs(charDB.owned) do names[name] = true end
    for _, group in pairs(ns.groups) do
        for _, macro in ipairs(group.macros) do names[LEGACY_PREFIX .. macro.name] = true end
    end
    return names
end

local function DeleteAll()
    if InCombatLockdown() then
        Print("macros can't be changed in combat.")
        return
    end
    local ours, n = OurNames(), 0
    local total = (MAX_ACCOUNT_MACROS or 120) + (MAX_CHARACTER_MACROS or 18)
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
-- Ground clutter toggle (herbalism)
---------------------------------------------------------------------------

-- the values used while clutter is hidden; the player's own values are kept in db.grass
local NO_CLUTTER = { groundEffectDensity = "16", groundEffectDist = "0" }

local function GetCVarValue(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    return GetCVar(name)
end

local function SetCVarValue(name, value)
    if C_CVar and C_CVar.SetCVar then return C_CVar.SetCVar(name, value) end
    return SetCVar(name, value)
end

local function ToggleGrass()
    if db.grass then
        for name, value in pairs(db.grass) do SetCVarValue(name, value) end
        db.grass = nil
        Print("ground clutter ON")
    else
        local saved = {}
        for name, value in pairs(NO_CLUTTER) do
            local current = GetCVarValue(name)
            if current then
                saved[name] = current
                SetCVarValue(name, value)
            end
        end
        if next(saved) then
            db.grass = saved
            Print("ground clutter OFF - herbs are easier to spot")
        else
            Print("this client has no ground clutter settings.")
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
        if db.auto == nil then db.auto = false end
        db.owned = db.owned or {}
        MacroBuddyCharDB = MacroBuddyCharDB or {}
        charDB = MacroBuddyCharDB
        charDB.owned = charDB.owned or {}
    elseif event == "PLAYER_ENTERING_WORLD" and (arg1 or arg2) then
        if not db.welcomed then
            db.welcomed = true
            C_Timer.After(5, function() Print("type |cffffd100/mab make|r to create your macros, |cffffd100/mab help|r for more.") end)
        end
        if db.auto then
            -- the spellbook and macros are ready a moment after login
            C_Timer.After(4, function()
                if not InCombatLockdown() then Make(nil, true) end
            end)
        end
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

SLASH_MACROBUDDY1 = "/macrobuddy"
SLASH_MACROBUDDY2 = "/mab"

local function PrintHelp()
    Print("commands:")
    print("  /mab - open the Macro Buddy window")
    print("  /mab make - create / update all your macros")
    print("  /mab druid | herb | general | custom - only that group")
    print("  /mab list - which macros you would get")
    print("  /mab delete - delete the Macro Buddy macros")
    print("  /mab grass - hide / show grass and ground clutter")
    print("  /mab auto - update the macros at every login (now " .. (db.auto and "ON" or "OFF") .. ")")
end

SlashCmdList["MACROBUDDY"] = function(msg)
    msg = strtrim((msg or ""):lower())
    if msg == "" or msg == "open" then
        if ns.ToggleWindow then ns.ToggleWindow() end
    elseif msg == "make" then
        Make()
    elseif ns.groups[msg] then
        Make(msg)
    elseif msg == "list" then
        List()
    elseif msg == "delete" then
        DeleteAll()
    elseif msg == "grass" then
        ToggleGrass()
    elseif msg == "auto" then
        db.auto = not db.auto
        Print("update at login " .. (db.auto and "ON" or "OFF"))
    else
        PrintHelp()  -- "help" and anything unknown
    end
end
