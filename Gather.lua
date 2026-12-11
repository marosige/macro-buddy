--[[
Gathering helpers (the herbalism macros call these through /mab):
  /mab herbs     Find Herbs tracking on / off
  /mab grass     hide / show grass and ground clutter
  /mab autoloot  auto loot on / off
  /mab keyloot   loot and gather with the Interact key on / off
  /mab gather    "Gather mode": everything above in one press; pressing it
                 again switches it all off

Settings (the value at the end of each line of the Gather card in the window), saved in
MacroBuddyDB.gatherModes[part] (defaults: Find Herbs on, the rest toggle):
  toggle  follows Gather mode: on when it goes on, off when it goes off
  on      always switched on by Gather (and kept on: Find Herbs also comes back by itself
          after login and death)
  off     always switched off by Gather
  //      left out (MacroBuddyDB.gatherSkip[part]): Gather does not touch it (default: auto loot)
MacroBuddyDB.gatherOn is the internal state that every press of Gather turns around.
  lootKey your auto loot key (Shift) while auto loot is on because of us (it is set to
          none then, so Shift + click keeps looting everything)
]]

local ADDON, ns = ...

local HERBS = 2383
-- the gathering trackers: Find Herbs, Find Minerals, Find Treasure, Find Fish
local GATHER_TRACKERS = { [2383] = true, [2580] = true, [2481] = true, [43308] = true }

local NO_CLUTTER = { groundEffectDensity = "16", groundEffectDist = "0" }

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------

local function D() return MacroBuddyDB end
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
ns.GetCV, ns.SetCV = GetCV, SetCV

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
-- The four switches. get() = is it on; set(on)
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
}

-- The game's auto loot key (Shift by default) turns auto loot around for one click:
-- with auto loot off, Shift + click loots everything; with it on, Shift + click loots
-- by hand. So while we keep auto loot on, the key is set to none (MacroBuddyDB.lootKey
-- keeps yours): Shift + right click goes on looting everything, as you are used to.
local function LootKey() return GetModifiedClick and GetModifiedClick("AUTOLOOTTOGGLE") end
local function SetLootKey(key)
    if not (SetModifiedClick and key) then return end
    pcall(SetModifiedClick, "AUTOLOOTTOGGLE", key)
    if SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
end

local function SetAutoLoot(on)
    local db = D()
    if on then
        if GetCV("autoLootDefault") ~= "1" then
            local key = LootKey()
            if key and key ~= "NONE" and not db.lootKey and not InCombatLockdown() then
                db.lootKey = key
                SetLootKey("NONE")
            end
            SetCV("autoLootDefault", "1")
        end
    else
        SetCV("autoLootDefault", "0")
        if db.lootKey then
            SetLootKey(db.lootKey)
            db.lootKey = nil
        end
    end
end

parts.autoloot = {
    label = "auto loot",
    onText = "auto loot ON", offText = "auto loot OFF",
    get = function() return GetCV("autoLootDefault") == "1" end,
    set = SetAutoLoot,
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
}

local ORDER = { "tracking", "grass", "autoloot", "interact" }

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

-- what a part should be now: its own setting, else Gather mode's state
local MODES = { "toggle", "on", "off" }
ns.GATHER_MODES = MODES

-- the defaults: Find Herbs always on, auto loot left out (//), the rest follows Gather
local DEFAULT_MODES = { tracking = "on" }
local DEFAULT_SKIP = { autoloot = true }   -- "//": Gather leaves it alone

function ns.GatherMode(key)
    local m = D().gatherModes and D().gatherModes[key]
    return m or DEFAULT_MODES[key] or "toggle"
end

function ns.SetGatherMode(key, mode)
    local db = D()
    db.gatherModes = db.gatherModes or {}
    db.gatherModes[key] = mode   -- kept even when it is the default: the default may change
    if key == "tracking" and ns.EnsureHerbs then ns.EnsureHerbs() end
    if ns.OnChanged then ns.OnChanged() end
end

function ns.GatherSkipped(key)
    local s = D().gatherSkip and D().gatherSkip[key]
    if s == nil then return DEFAULT_SKIP[key] == true end
    return s
end

function ns.SetGatherSkip(key, v)
    local db = D()
    db.gatherSkip = db.gatherSkip or {}
    db.gatherSkip[key] = v and true or false
    if ns.OnChanged then ns.OnChanged() end
end

local function Wanted(key)
    if ns.GatherSkipped(key) then return false end
    local mode = ns.GatherMode(key)
    if mode == "on" then return true end
    if mode == "off" then return false end
    return D().gatherOn and true or false
end

local function Gather()
    local db = D()
    db.gatherOn = not db.gatherOn
    local changed = {}
    for _, key in ipairs(ORDER) do
        if not ns.GatherSkipped(key) and parts[key].set(Wanted(key)) ~= false then changed[#changed + 1] = parts[key].label end
    end
    ns.Print("Gather mode " .. (db.gatherOn and "ON" or "OFF") .. ": " .. table.concat(changed, ", ") .. ".")
    if ns.OnChanged then ns.OnChanged() end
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
    if not MacroBuddyDB or not Wanted("tracking") or InCombatLockdown() then return end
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
