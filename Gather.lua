--[[
Gathering helpers (the herbalism macros call these through /mab):
  /mab herbs     Find Herbs tracking on / off
  /mab grass     hide / show grass and ground clutter
  /mab autoloot  auto loot on / off
  /mab keyloot   loot and gather with the Interact key on / off
  /mab gather    "Gather mode": everything above in one press; pressing it
                 again puts every setting back the way it was

Settings (Settings > AddOns > Macro Buddy), saved in MacroBuddyDB:
  parts      which of the four Gather mode switches
  keepHerbs  Find Herbs stays on when leaving Gather mode, and comes back by
             itself after login and after death (Forever turns it off then)
]]

local ADDON, ns = ...

local HERBS = 2383
-- the gathering trackers: Find Herbs, Find Minerals, Find Treasure, Find Fish
local GATHER_TRACKERS = { [2383] = true, [2580] = true, [2481] = true, [43308] = true }

local NO_CLUTTER = { groundEffectDensity = "16", groundEffectDist = "0" }
local DEFAULT_PARTS = { tracking = true, grass = true, autoloot = true, interact = true }

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------

local function D()
    local db = MacroBuddyDB
    if not db.parts then
        db.parts = {}
        for k, v in pairs(DEFAULT_PARTS) do db.parts[k] = v end
    end
    return db
end
ns.GatherDB = D

---------------------------------------------------------------------------
-- CVars
---------------------------------------------------------------------------

local function GetCV(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    return GetCVar(name)
end

local function SetCV(name, value)
    if C_CVar and C_CVar.SetCVar then return C_CVar.SetCVar(name, value) end
    return SetCVar(name, value)
end

---------------------------------------------------------------------------
-- Minimap tracking (Forever: one tracking spell at a time; dying switches it off)
---------------------------------------------------------------------------

local function TrackingInfo(i)
    local a, _, c = C_Minimap.GetTrackingInfo(i)
    if type(a) == "table" then return a.name, a.active, a.spellID end
    return a, c, nil
end

local function HasTrackingApi()
    return C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo and C_Minimap.SetTracking
end

local function HerbsIndex()
    if not HasTrackingApi() then return end
    local herbName = ns.SpellName(HERBS)
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local name, _, spellID = TrackingInfo(i)
        if spellID == HERBS or (name and herbName and name == herbName) then return i end
    end
end

local function ActiveTrackers()
    local list = {}
    if not HasTrackingApi() then return list end
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local _, active = TrackingInfo(i)
        if active then list[#list + 1] = i end
    end
    return list
end

local function HerbsActive()
    local index = HerbsIndex()
    if not index then return false end
    local _, active = TrackingInfo(index)
    return active and true or false
end

local function GatherTrackerActive()
    if not HasTrackingApi() then return false end
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local _, active, spellID = TrackingInfo(i)
        if active and spellID and GATHER_TRACKERS[spellID] then return true end
    end
    return HerbsActive()
end

---------------------------------------------------------------------------
-- The four switches. get() = is it on; set(on); snapshot(); restore(saved)
---------------------------------------------------------------------------

local parts = {}

parts.tracking = {
    label = "Find Herbs",
    onText = "Find Herbs ON", offText = "Find Herbs OFF",
    get = HerbsActive,
    set = function(on)
        local index = HerbsIndex()
        if not index then
            ns.Print("can't find Find Herbs - do you know Herbalism, and is it in your minimap tracking menu?")
            return false
        end
        C_Minimap.SetTracking(index, on and true or false)
    end,
    snapshot = ActiveTrackers,
    restore = function(saved)
        if D().keepHerbs then return end
        local herbs = HerbsIndex()
        local wasOn = false
        for _, i in ipairs(saved) do if i == herbs then wasOn = true end end
        if herbs and not wasOn then C_Minimap.SetTracking(herbs, false) end
        for _, i in ipairs(saved) do C_Minimap.SetTracking(i, true) end
    end,
}

local function GrassOn()
    return D().grass ~= nil   -- the player's own values are kept while clutter is hidden
end

local function SetGrass(hidden)
    local db = D()
    if hidden then
        if db.grass then return end
        local saved = {}
        for name, value in pairs(NO_CLUTTER) do
            local current = GetCV(name)
            if current then
                saved[name] = current
                SetCV(name, value)
            end
        end
        if next(saved) then
            db.grass = saved
        else
            ns.Print("this client has no ground clutter settings.")
            return false
        end
    elseif db.grass then
        for name, value in pairs(db.grass) do SetCV(name, value) end
        db.grass = nil
    end
end

parts.grass = {
    label = "ground clutter off",
    onText = "ground clutter hidden - herbs are easier to spot", offText = "ground clutter shown",
    get = GrassOn,
    set = SetGrass,
    snapshot = GrassOn,
    restore = function(wasHidden) SetGrass(wasHidden) end,
}

parts.autoloot = {
    label = "auto loot",
    onText = "auto loot ON", offText = "auto loot OFF",
    get = function() return GetCV("autoLootDefault") == "1" end,
    set = function(on) SetCV("autoLootDefault", on and "1" or "0") end,
    snapshot = function() return GetCV("autoLootDefault") or "0" end,
    restore = function(value) SetCV("autoLootDefault", value) end,
}

-- the game's Interact Key (soft targeting): stand next to a node, press the key.
-- SoftTargetInteract: 0 = off, 1 = gamepad, 2 = keyboard and mouse, 3 = always
parts.interact = {
    label = "loot with a key press",
    onText = "key loot ON - stand next to a node and press your Interact key", offText = "key loot OFF",
    get = function()
        local v = GetCV("SoftTargetInteract")
        return v == "2" or v == "3"
    end,
    set = function(on)
        SetCV("SoftTargetInteract", on and "3" or "0")
        if on and GetBindingKey and not GetBindingKey("INTERACTTARGET") then
            ns.Print("no key is bound to |cffffd100Interact With Target|r yet (Options > Key Bindings > Targeting).")
        end
    end,
    snapshot = function() return GetCV("SoftTargetInteract") or "0" end,
    restore = function(value) SetCV("SoftTargetInteract", value) end,
}

local ORDER = { "tracking", "grass", "autoloot", "interact" }
ns.gatherParts = { order = ORDER, parts = parts }

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------

local function Toggle(key)
    local part = parts[key]
    local on = not part.get()
    if part.set(on) == false then return end
    ns.Print(on and part.onText or part.offText)
    if ns.OnChanged then ns.OnChanged() end
end

local function Gather()
    local db = D()
    if db.gather then
        local saved = db.gather
        db.gather = nil
        for _, key in ipairs(ORDER) do
            if saved[key] ~= nil then parts[key].restore(saved[key].v) end
        end
        ns.Print("Gather mode OFF - everything back the way it was.")
        if ns.OnChanged then ns.OnChanged() end
        return
    end
    local saved, names = {}, {}
    for _, key in ipairs(ORDER) do
        if db.parts[key] then
            local part = parts[key]
            local before = part.snapshot()
            if part.set(true) ~= false then
                saved[key] = { v = before }
                names[#names + 1] = part.label
            end
        end
    end
    if next(saved) then
        db.gather = saved
        ns.Print("Gather mode ON: " .. table.concat(names, ", ") .. ". Press again to go back.")
        if ns.OnChanged then ns.OnChanged() end
    else
        ns.Print("Gather mode has nothing to switch on (see Settings > AddOns > Macro Buddy).")
    end
end

function ns.GatherCommand(cmd)
    if cmd == "gather" then Gather()
    elseif cmd == "herbs" then Toggle("tracking")
    elseif cmd == "grass" then Toggle("grass")
    elseif cmd == "autoloot" then Toggle("autoloot")
    elseif cmd == "keyloot" then Toggle("interact")
    end
end

---------------------------------------------------------------------------
-- Keep Find Herbs on: after login, death and resurrection Forever switches
-- tracking off. Only when no gathering tracker is active, so a Find Minerals
-- you chose yourself is left alone.
---------------------------------------------------------------------------

local function EnsureHerbs()
    if not (MacroBuddyDB and D().keepHerbs) or InCombatLockdown() then return end
    if not HasTrackingApi() or GatherTrackerActive() then return end
    local index = HerbsIndex()
    if index then C_Minimap.SetTracking(index, true) end
end
ns.EnsureHerbs = EnsureHerbs

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_ALIVE")
f:RegisterEvent("PLAYER_UNGHOST")
f:SetScript("OnEvent", function()
    -- the tracking list is filled a moment after these events
    C_Timer.After(2, EnsureHerbs)
end)
