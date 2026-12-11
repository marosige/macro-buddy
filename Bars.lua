--[[
Bars: Macro Buddy manages your macros like a spellbook. A macro is made when you
drag its icon out of the window (the window does it); a macro of ours that is on
no action bar is removed again, so /macro never fills up. Switch it off in the
Settings ("Delete macros that are no longer on the action bars") to add and remove them by hand.

Checked a moment after the cursor or a bar changes, out of combat, never while a
macro is on the cursor, and not until the bars have loaded after login.

What is on the bars is remembered per character and per specialization
(MacroBuddyDB.barSeen[character][spec group] = { name = true }), because only the
bars of the active spec can be read: a general macro stays while it is on any of
your characters' bars, and nothing is removed until every spec group of this
character has been seen once.

Also here: hidden macro names (the text on the action button is made invisible).
]]

local ADDON, ns = ...

local LAST_SLOT = 180
local ready = false
local waiting = false

local function ActionText(slot)
    local fn = (C_ActionBar and C_ActionBar.GetActionText) or GetActionText
    if fn then return fn(slot) end
end

-- what is on the bars now: the names the buttons show and the macro indexes.
-- A macro button that casts a spell reports the spell, not the macro, so the name
-- is what counts. unreadable = a macro button without a name: then nothing is removed.
local function Scan()
    local s = { names = {}, ids = {}, any = false, unreadable = false }
    for slot = 1, LAST_SLOT do
        local kind, id, sub = GetActionInfo(slot)
        if kind then s.any = true end
        if kind == "macro" then
            local text = ActionText(slot)
            if type(text) == "string" and text ~= "" then s.names[text] = true else s.unreadable = true end
            if type(id) == "number" and (sub == nil or sub == "" or sub == "macro") then s.ids[id] = true end
        end
    end
    return s
end

-- is the macro in any action slot? (scan: a Scan() to reuse)
local function OnBar(name, index, scan)
    scan = scan or Scan()
    return (scan.names[name] or (index and scan.ids[index])) and true or false
end
ns.OnBar, ns.BarScan = OnBar, Scan

local function SpecGroup()
    local g = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup()
    if not g and GetActiveTalentGroup then g = GetActiveTalentGroup() end
    return tonumber(g) or 1
end

local function SpecGroups()
    local n = (GetNumSpecGroups and GetNumSpecGroups()) or (GetNumTalentGroups and GetNumTalentGroups())
    return tonumber(n) or 1
end

local function Me()
    local name = UnitName and UnitName("player") or "?"
    local realm = GetRealmName and GetRealmName() or "?"
    return name .. "-" .. realm
end

-- is the macro on a bar of a spec group we remember (any character's for general macros)?
local function SeenAnywhere(name, perChar, seen, me)
    for who, specs in pairs(seen) do
        if who == me or not perChar then
            for _, names in pairs(specs) do
                if names[name] then return true end
            end
        end
    end
    return false
end

function ns.Sweep()
    if not (ns.Managed and ns.Managed()) or not ready or InCombatLockdown() then return end
    if GetCursorInfo and GetCursorInfo() == "macro" then return end
    local scan = Scan()
    if not scan.any or scan.unreadable then return end   -- bars not there yet / a button we can't read
    local general, char = GetNumMacros()
    if (general or 0) + (char or 0) == 0 then return end   -- the macros aren't loaded yet

    -- remember what this spec's bars hold
    local db = MacroBuddyDB
    db.barSeen = db.barSeen or {}
    local me = Me()
    db.barSeen[me] = db.barSeen[me] or {}
    local here = {}
    for _, perChar in ipairs({ false, true }) do
        for name in pairs(ns.OwnedTable(perChar)) do
            local index = ns.FindMacro(name)
            if index and OnBar(name, index, scan) then here[name] = true end
        end
    end
    db.barSeen[me][SpecGroup()] = here
    -- the other spec's bars can't be read now: wait until each spec group has been seen
    for g = 1, SpecGroups() do
        if not db.barSeen[me][g] then return end
    end

    local removed = {}
    for _, perChar in ipairs({ false, true }) do
        local owned = ns.OwnedTable(perChar)
        for name in pairs(owned) do
            local index = ns.FindMacro(name)
            if not index then
                owned[name] = nil                 -- deleted by hand: not ours any more
            elseif not SeenAnywhere(name, perChar, db.barSeen, me) then
                DeleteMacro(index)
                owned[name] = nil
                removed[#removed + 1] = name
            end
        end
    end
    if #removed > 0 then
        ns.Print("removed " .. table.concat(removed, ", ") .. " (not on an action bar).")
        if ns.OnChanged then ns.OnChanged() end
    end
end

local function Later()
    if waiting then return end
    waiting = true
    C_Timer.After(1.5, function() waiting = false; ns.Sweep() end)
end
ns.SweepLater = Later

-- a spec switch swaps the bars: wait until the new ones are in
local SPEC_EVENTS = { ACTIVE_TALENT_GROUP_CHANGED = true, ACTIVE_PLAYER_SPECIALIZATION_CHANGED = true,
                      PLAYER_SPECIALIZATION_CHANGED = true }

local f = CreateFrame("Frame")
for _, e in ipairs({ "CURSOR_CHANGED", "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
                     "ACTIVE_TALENT_GROUP_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }) do
    pcall(f.RegisterEvent, f, e)
end
local generation = 0
local function ReadyIn(seconds)
    ready = false
    generation = generation + 1
    local mine = generation
    C_Timer.After(seconds, function()
        if mine == generation then ready = true; Later() end
    end)
end
f:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_ENTERING_WORLD" then
        if not ready then ReadyIn(10) end   -- the bars fill in a moment after login
        return
    end
    if SPEC_EVENTS[event] then
        if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
        ReadyIn(5)
        return
    end
    if ready then Later() end
end)
function ns.BarsReady(v) ready = v; generation = generation + 1 end   -- (tests)

---------------------------------------------------------------------------
-- Hidden names: the text on the game's action buttons is made invisible for our
-- macros whose name is hidden (the eye on a card, or the default in the settings).
-- The macro keeps its name. Only the game's own action bars.
---------------------------------------------------------------------------

local BAR_BUTTONS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
                      "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button",
                      "MultiBar7Button" }

local NameOn
function NameOn(button)
    local label = type(button) == "table" and button.Name
    if type(label) ~= "table" or not label.SetAlpha then return end
    local action = button.action
    local hide = false
    if type(action) == "number" and GetActionInfo(action) == "macro" then
        local name = ActionText(action)
        hide = type(name) == "string" and ns.IsOurs(name) and ns.NameHidden(name) and true or false
    end
    label:SetAlpha(hide and 0 or 1)
    -- the game sets the text again whenever the button updates: keep it hidden then too
    if not label.macroBuddyHooked and hooksecurefunc and label.SetText then
        label.macroBuddyHooked = true
        pcall(hooksecurefunc, label, "SetText", function() NameOn(button) end)
    end
end

-- every action button: the game's own list, and the standard bars by name (both, in case
-- one of them misses a bar)
local function ForEachButton(fn)
    local seen = {}
    local function once(button)
        if type(button) == "table" and not seen[button] then seen[button] = true; fn(button) end
    end
    if ActionBarButtonEventsFrame and ActionBarButtonEventsFrame.ForEachFrame then
        ActionBarButtonEventsFrame:ForEachFrame(once)
    end
    for _, prefix in ipairs(BAR_BUTTONS) do
        for i = 1, 12 do once(_G[prefix .. i]) end
    end
end

function ns.RefreshButtonNames()
    if not MacroBuddyDB then return end
    ForEachButton(NameOn)
end

-- a button shows another action (a bar page, a form, a macro dragged on): its name again
if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "ActionButton.OnActionChanged",
        function(_, button) NameOn(button) end, ADDON)
end
local names = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "UPDATE_MACROS", "ACTIONBAR_PAGE_CHANGED",
                     "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM" }) do
    pcall(names.RegisterEvent, names, e)
end
local namesWaiting = false
names:SetScript("OnEvent", function()
    if namesWaiting then return end
    namesWaiting = true
    -- after the game's own buttons have updated
    C_Timer.After(0.1, function() namesWaiting = false; ns.RefreshButtonNames() end)
end)

---------------------------------------------------------------------------
-- Tooltip on the action bar: a macro without #showtooltip (the markers ...) only shows its
-- name, so Macro Buddy adds its description under it (small, grey, like a spell's text).
---------------------------------------------------------------------------

local function DescriptionOf(name)
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        for _, macro in ipairs(group.macros) do
            if macro.name == name and ns.Applies(group, macro) then
                if macro.body:find("#showtooltip", 1, true) then return nil end   -- it shows its spell
                return macro.desc
            end
        end
    end
end

if GameTooltip and hooksecurefunc then
    pcall(hooksecurefunc, GameTooltip, "SetAction", function(tt, slot)
        if type(slot) ~= "number" or GetActionInfo(slot) ~= "macro" then return end
        local name = ActionText(slot)
        if type(name) ~= "string" or not ns.IsOurs(name) then return end
        local desc = DescriptionOf(name)
        if not desc or desc == "" then return end
        for line in (desc .. "\n"):gmatch("([^\n]*)\n") do
            if line ~= "" then
                tt:AddLine(line, 0.78, 0.78, 0.78, true)
                local n = tt.NumLines and tt:NumLines()
                local fs = type(n) == "number" and _G["GameTooltipTextLeft" .. n]
                if type(fs) == "table" and fs.SetFontObject and GameTooltipTextSmall then fs:SetFontObject(GameTooltipTextSmall) end
            end
        end
        tt:Show()
    end)
end

---------------------------------------------------------------------------
-- Icons that follow a condition ("#showtooltip [stealth] Ravage; Shred"): the game does not
-- redraw a macro button when you go in or out of stealth, so do it then.
---------------------------------------------------------------------------

local function StealthButtons()
    ForEachButton(function(button)
        local action = type(button) == "table" and button.action
        if type(action) ~= "number" or GetActionInfo(action) ~= "macro" then return end
        local name = ActionText(action)
        if type(name) ~= "string" or not ns.IsOurs(name) then return end
        local index = ns.FindMacro(name)
        local body = index and select(3, GetMacroInfo(index))
        if type(body) == "string" and body:find("#showtooltip [stealth]", 1, true) and button.Update then
            pcall(button.Update, button)
        end
    end)
end

local stealthWaiting
local stealth = CreateFrame("Frame")
pcall(stealth.RegisterEvent, stealth, "UPDATE_STEALTH")
pcall(stealth.RegisterUnitEvent, stealth, "UNIT_AURA", "player")
stealth:SetScript("OnEvent", function()
    if stealthWaiting then return end
    stealthWaiting = true
    C_Timer.After(0.1, function() stealthWaiting = false; StealthButtons() end)
end)
