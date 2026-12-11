--[[
Consumables: macros that use the best food, drink and potions in your bags.
A macro can't choose by itself, so the macro text names the item
("/use item:ID") and Macro Buddy rewrites it when your bags change (out of
combat only: macros can't be edited in combat).

"Best" = the item that restores the most. How much an item restores is read from
the description of the spell it casts (English clients: "Restores 61 health",
"Restores 700 to 900 mana"); an item you can't use yet (level) is skipped.
A macro token {best:food} / {best:drink} / {best:health} / {best:mana} / {best:bandage} becomes
that item; with none in your bags it is a basic item of that kind (the macro then
shows its icon with a 0).
]]

local ADDON, ns = ...

local KINDS = {
    food   = { fallback = 117,  class = 5, stat = "health", label = "food" },    -- Tough Jerky
    drink  = { fallback = 159,  class = 5, stat = "mana",   label = "drink" },   -- Refreshing Spring Water
    health = { fallback = 118,  class = 1, stat = "health", label = "health potion" },  -- Minor Healing Potion
    mana   = { fallback = 2455, class = 1, stat = "mana",   label = "mana potion" },    -- Minor Mana Potion
    bandage = { fallback = 1251, class = 7, stat = "damage", label = "bandage" },       -- Linen Bandage ("Heals 66 damage over 6 sec")
}
ns.consumableKinds = KINDS

local CONSUMABLE = (Enum and Enum.ItemClass and Enum.ItemClass.Consumable) or 0

local cache = {}   -- kind -> item ID (cleared when the bags change)

-- "Restores 700 to 900 health" / "Restores 61 health over 18 sec" -> the biggest number
local function Amount(description, stat)
    if type(description) ~= "string" then return 0 end
    local text = description:gsub(",", ""):lower()
    local best = 0
    for _, hi in text:gmatch("(%d+)%s+to%s+(%d+)%s+" .. stat) do best = math.max(best, tonumber(hi)) end
    for n in text:gmatch("(%d+)%s+" .. stat) do best = math.max(best, tonumber(n)) end
    return best
end
ns.ConsumableAmount = Amount

local function ItemSpell(itemID)
    if C_Item and C_Item.GetItemSpell then return C_Item.GetItemSpell(itemID) end
    if GetItemSpell then return GetItemSpell(itemID) end
end

local function SpellText(spellID)
    if C_Spell and C_Spell.GetSpellDescription then return C_Spell.GetSpellDescription(spellID) end
    if GetSpellDescription then return GetSpellDescription(spellID) end
end

-- class ID, subclass ID, minimum level of an item
local function ItemFacts(itemID)
    local classID, subID, minLevel
    if C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, c, sc = C_Item.GetItemInfoInstant(itemID)
        classID, subID = c, sc
    end
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if info then minLevel = select(5, info(itemID)) end
    return classID, subID, minLevel or 0
end

local function BagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
    if GetContainerNumSlots then return GetContainerNumSlots(bag) end
    return 0
end

local function SlotItem(bag, slot)
    if C_Container and C_Container.GetContainerItemID then return C_Container.GetContainerItemID(bag, slot) end
    if GetContainerItemID then return GetContainerItemID(bag, slot) end
end

-- a bandage needs enough First Aid skill (the level alone doesn't tell)
local function Usable(kind, itemID)
    if kind ~= "bandage" then return true end
    local fn = (C_Item and C_Item.IsUsableItem) or IsUsableItem
    if not fn then return true end
    local ok, usable = pcall(fn, itemID)
    return not ok or usable and true or false
end

local function BestOf(kind)
    local k = KINDS[kind]
    local level = UnitLevel and UnitLevel("player") or 1
    local best, bestAmount = nil, 0
    local seen = {}
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, BagSlots(bag) do
            local id = SlotItem(bag, slot)
            if id and not seen[id] then
                seen[id] = true
                local classID, subID, minLevel = ItemFacts(id)
                if classID == CONSUMABLE and subID == k.class and minLevel <= level and Usable(kind, id) then
                    local _, spellID = ItemSpell(id)
                    local amount = spellID and Amount(SpellText(spellID), k.stat) or 0
                    if amount > bestAmount then best, bestAmount = id, amount end
                end
            end
        end
    end
    return best
end

-- the item ID the macro should use now
function ns.BestItem(kind)
    if not KINDS[kind] then return nil end
    local id = cache[kind]
    if not id then
        id = BestOf(kind) or KINDS[kind].fallback
        cache[kind] = id
    end
    return id
end

---------------------------------------------------------------------------
-- Keep the macros up to date
---------------------------------------------------------------------------

local pending = false

local function UpdateMacros()
    pending = false
    if InCombatLockdown() then pending = true; return end
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        for _, macro in ipairs(group.macros) do
            if macro.best and ns.Applies(group, macro) and ns.Evaluate(group, macro) == "outdated" then
                ns.AddOne(group, macro)   -- only macros you have added are "outdated"
            end
        end
    end
end

ns.UpdateConsumables = UpdateMacros
function ns.ClearConsumableCache() wipe(cache) end   -- (tests: what BAG_UPDATE_DELAYED does)

local frame = CreateFrame("Frame")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_REGEN_ENABLED" then wipe(cache) end
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    -- the bags settle for a moment after a change; do it once
    if C_Timer and C_Timer.After then
        if not frame.waiting then
            frame.waiting = true
            C_Timer.After(1, function() frame.waiting = false; UpdateMacros() end)
        end
    else
        UpdateMacros()
    end
end)
