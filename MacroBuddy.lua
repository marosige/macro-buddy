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

local LEGACY_PREFIX = "MB "  -- names used up to 0.0.5; such macros are renamed in place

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
            if n then return n end
        end
    end
    return name(parts[#parts])
end

local function BuildBody(template)
    local missing
    local body = template:gsub("{([^}]+)}", function(token)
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

-- an older macro of ours: "MB <name>" or one of the names in macro.was
local function LegacyIndex(macro)
    local index = FindMacro(LEGACY_PREFIX .. macro.name)
    if index then return index end
    for _, old in ipairs(macro.was or {}) do
        index = FindMacro(old)
        if index then return index end
    end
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
    if LegacyIndex(macro) then return "outdated", body end
    local numGeneral, numChar = GetNumMacros()
    if group.perChar and numChar >= (MAX_CHARACTER_MACROS or 18) then return "full", body, "no free character macro slot" end
    if not group.perChar and numGeneral >= (MAX_ACCOUNT_MACROS or 120) then return "full", body, "no free general macro slot" end
    return "new", body
end

local function Changed()
    if ns.OnChanged then ns.OnChanged() end
end

-- Icon of a macro that has no #showtooltip (those show their spell's icon anyway):
-- creative = a fitting picture of its own, otherwise one general icon per kind
-- (macro.cat), otherwise the general question mark.
local GENERAL_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function ResolveIcon(def)
    if type(def) == "table" then
        if def.item then
            if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(def.item) end
            if GetItemIcon then return GetItemIcon(def.item) end
        elseif def.spell then
            if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(def.spell) end
            if GetSpellTexture then return GetSpellTexture(def.spell) end
        end
        return nil
    end
    return def
end

local function MacroTexture(macro)
    if macro.body:find("#showtooltip", 1, true) then return ICON end
    if db.creativeIcons ~= false and macro.texture then
        local tex = ResolveIcon(macro.texture)
        if tex then return tex end
    end
    local cat = macro.cat and ns.categoryIcons and ns.categoryIcons[macro.cat]
    return ResolveIcon(cat) or GENERAL_ICON
end
ns.MacroTexture = MacroTexture

local function Upsert(name, body, perChar, texture, macro)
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
    index = macro and LegacyIndex(macro) or FindMacro(LEGACY_PREFIX .. name)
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
                        result, err = Upsert(macro.name, body, group.perChar, MacroTexture(macro), macro)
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
    local result, err2 = Upsert(macro.name, body, group.perChar, MacroTexture(macro), macro)
    if not result then Print("skipped " .. macro.name .. " (" .. err2 .. ")") end
    Changed()
end

local function RemoveOne(group, macro)
    if InCombatLockdown() then Print("macros can't be changed in combat."); return end
    local owned = OwnedTable(group.perChar)
    local index = FindMacro(macro.name)
    if index and owned[macro.name] then DeleteMacro(index) end
    owned[macro.name] = nil
    local legacy = LegacyIndex(macro)
    if legacy then DeleteMacro(legacy) end
    Changed()
end

ns.Print, ns.Applies, ns.Evaluate = Print, Applies, Evaluate
ns.SpellName, ns.Known = SpellName, Known
-- the creative / general icon setting changed: give the existing macros the new icons
local function RefreshIcons()
    if InCombatLockdown() then Print("icons can't be changed in combat."); return end
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        for _, macro in ipairs(group.macros) do
            if Applies(group, macro) and OwnedTable(group.perChar)[macro.name] then
                local index = FindMacro(macro.name)
                if index then
                    local _, _, body = GetMacroInfo(index)
                    EditMacro(index, macro.name, MacroTexture(macro), body)
                end
            end
        end
    end
    Changed()
end

ns.AddOne, ns.RemoveOne, ns.Make, ns.RefreshIcons = AddOne, RemoveOne, Make, RefreshIcons
ns.Upsert, ns.FindMacro, ns.OwnedTable, ns.PlayerClass = Upsert, FindMacro, OwnedTable, PlayerClass

-- names of the macros Macro Buddy created, plus the old "MB " names
local function OurNames()
    local names = {}
    for name in pairs(db.owned) do names[name] = true end
    for name in pairs(charDB.owned) do names[name] = true end
    for _, group in pairs(ns.groups) do
        for _, macro in ipairs(group.macros) do
            names[LEGACY_PREFIX .. macro.name] = true
            for _, old in ipairs(macro.was or {}) do names[old] = true end
        end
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
        if db.creativeIcons == nil then db.creativeIcons = true end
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
    print("  /mab builder - druid form builder: one skill per form on every action bar slot")
    print("  /mab list - which macros you would get")
    print("  /mab delete - delete the Macro Buddy macros")
    print("  /mab gather - Gather mode: Find Herbs, no grass, auto loot, key loot (press again to go back)")
    print("  /mab herbs | grass | autoloot | keyloot - one of those switches on its own")
    print("  /mab minimap - show / hide the minimap button")
    print("  /mab settings - the Macro Buddy settings")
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
    elseif msg == "gather" or msg == "herbs" or msg == "grass" or msg == "autoloot" or msg == "keyloot" then
        ns.GatherCommand(msg)
    elseif msg == "builder" then
        if ns.ToggleBuilder then ns.ToggleBuilder() end
    elseif msg == "minimap" then
        db.minimapHide = not db.minimapHide
        Print("minimap button " .. (db.minimapHide and "hidden" or "shown"))
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    elseif msg == "settings" then
        if ns.OpenSettings then ns.OpenSettings() end
    elseif msg == "auto" then
        db.auto = not db.auto
        Print("update at login " .. (db.auto and "ON" or "OFF"))
    else
        PrintHelp()  -- "help" and anything unknown
    end
end
