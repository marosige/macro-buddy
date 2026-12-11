--[[
New macros window: when you learn a spell that makes macros possible (or better), a small
window lists them with their description. Drag a macro onto an action bar (it is made
for you, like dragging a card in the main window). It stays until the macro is on a bar,
or you close it with the X. Off by default (Settings: "New macros window").

MacroBuddyCharDB.seen[name] = the macro text last seen for each macro with spells in it;
a macro that is new there, or whose text changed because of a spell, is "fresh".
MacroBuddyCharDB.fresh[name] = true while it waits to be placed.
]]
local ADDON, ns = ...

local ICON, ROW_H, WIDTH, TOP, PAD = 40, 62, 330, 30, 12
local window, rows = nil, {}

local function CharDB() return MacroBuddyCharDB end

-- macros that hold spells and can be written now: { name = { group, macro, body } }
local function Available()
    local out = {}
    for _, key in ipairs(ns.groupOrder) do
        local group = ns.groups[key]
        for _, macro in ipairs(group.macros) do
            if ns.Applies(group, macro) and macro.body:find("{", 1, true) and not macro.best then
                local state, body = ns.Evaluate(group, macro)
                if state == "new" or state == "outdated" or state == "same" or state == "full" then
                    out[macro.name] = { group = group, macro = macro, body = body }
                end
            end
        end
    end
    return out
end

-- compare with what was seen last time
local function Scan()
    local c = CharDB()
    if not c or not ns.groups then return end
    local now = Available()
    if not c.seen then   -- the first time: what you can do now is not "new"
        c.seen, c.fresh = {}, {}
        for name, a in pairs(now) do c.seen[name] = a.body end
        return
    end
    c.fresh = c.fresh or {}
    for name, a in pairs(now) do
        if c.seen[name] ~= a.body then
            if MacroBuddyDB and MacroBuddyDB.newMacros then c.fresh[name] = true end
            c.seen[name] = a.body
        end
    end
    for name in pairs(c.fresh) do if not now[name] then c.fresh[name] = nil end end
end

-- the macros waiting to be placed (not on a bar yet), in the order of the groups
local function Waiting()
    local c, list = CharDB(), {}
    if not c or not c.fresh or not (MacroBuddyDB and MacroBuddyDB.newMacros) then return list end
    -- the bars can be empty or half there right after a loading screen (leaving an
    -- instance): a macro that is on a bar would look "not placed". Wait for readable bars.
    local scan = ns.BarScan and ns.BarScan()
    if scan and (not scan.any or scan.unreadable) then return list, true end
    local now = Available()
    for _, key in ipairs(ns.groupOrder) do
        for _, macro in ipairs(ns.groups[key].macros) do
            local a = c.fresh[macro.name] and now[macro.name]
            if a then
                local index = ns.FindMacro(macro.name)
                if scan and ns.OnBar(macro.name, index, scan) then
                    c.fresh[macro.name] = nil
                else
                    list[#list + 1] = a
                end
            end
        end
    end
    return list
end

local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, window)
    r:SetHeight(ROW_H)
    r:RegisterForDrag("LeftButton")
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(0, 0, 0, 0.25)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("LEFT", 8, 0)
    r.name = ns.Text(r, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -2)
    r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    r.name:SetJustifyH("LEFT")
    r.desc = ns.Text(r, "OVERLAY", "GameFontHighlightSmall")
    r.desc:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.desc:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    r.desc:SetJustifyH("LEFT")
    r.desc:SetJustifyV("TOP")
    r:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local function pick(self)
        local a = self.entry
        if InCombatLockdown() or not a then return end
        ClearCursor()
        ns.AddOne(a.group, a.macro)   -- made now; removed again if it lands on no bar
        local index = ns.FindMacro(a.macro.name)
        if index and index > 0 and PickupMacro then PickupMacro(index) end
    end
    r:SetScript("OnDragStart", pick)
    r:SetScript("OnClick", pick)
    r:SetScript("OnEnter", function(self)
        local a = self.entry
        if not a or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(a.macro.name, 1, 1, 1)
        GameTooltip:AddLine("Drag: onto an action bar.", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    rows[i] = r
    return r
end

local function CreateWindow()
    local ok, frame = pcall(CreateFrame, "Frame", "MacroBuddyNewWindow", UIParent, "PortraitFrameTemplate")
    if not ok then frame = CreateFrame("Frame", "MacroBuddyNewWindow", UIParent) end
    window = frame
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    local pos = MacroBuddyDB.newPos
    window:ClearAllPoints()
    if pos then window:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else window:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 260) end
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        MacroBuddyDB.newPos = { point, relPoint, x, y }
    end)
    pcall(function()
        if window.SetTitle then window:SetTitle("New macros")
        elseif window.TitleContainer then window.TitleContainer.TitleText:SetText("New macros") end
    end)
    pcall(function()
        local icon = "Interface\\AddOns\\MacroBuddy\\icon.tga"
        if window.SetPortraitToAsset then window:SetPortraitToAsset(icon)
        elseif window.PortraitContainer then window.PortraitContainer.portrait:SetTexture(icon) end
    end)
    local bg = window:CreateTexture(nil, "BACKGROUND", nil, -5)
    bg:SetPoint("TOPLEFT", 2, -21)
    bg:SetPoint("BOTTOMRIGHT", -2, 2)
    ns.Atlas(bg, "Legacy-Challenge-BG", false, 0.06, 0.05, 0.04, 1)
    if type(window.CloseButton) == "table" then
        window.CloseButton:SetScript("OnClick", function()
            if CharDB() then wipe(CharDB().fresh) end
            window:Hide()
        end)
    end
    window:Hide()
end

-- a macro is only announced when two looks in a row (a few seconds apart) agree: spell and
-- bar data is unsteady for a moment after a loading screen, and a window that appears
-- and vanishes again is worse than one that comes a little later
local looked = {}

function ns.NewMacrosRefresh()
    if not MacroBuddyDB then return end
    Scan()
    local list, notReady = Waiting()
    local stable, seenNow = {}, {}
    for _, a in ipairs(list) do
        seenNow[a.macro.name] = true
        if looked[a.macro.name] then stable[#stable + 1] = a end
    end
    local again = #stable < #list or notReady
    looked = notReady and looked or seenNow
    if again then ns.NewMacrosLater(3) end
    list = stable
    if #list == 0 then
        if window then window:Hide() end
        return
    end
    if not window then CreateWindow() end
    local y = -(TOP + 6)
    for i, a in ipairs(list) do
        local r = Row(i)
        r.entry = a
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, y)
        r:SetPoint("RIGHT", window, "RIGHT", -PAD, 0)
        r.icon:SetTexture(ns.IconOf(a.macro))
        r.name:SetText(a.macro.name)
        r.desc:SetText(ns.DescOf(a.macro))
        local dh = r.desc:GetStringHeight()
        local h = math.max(ROW_H, 28 + (type(dh) == "number" and dh or 0) + 8)
        r:SetHeight(h)
        r:Show()
        y = y - h - 4
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    window:SetSize(WIDTH, -y + PAD)
    window:Show()
end

local pending
local function Later(delay)
    if pending then return end
    pending = true
    C_Timer.After(delay, function() pending = false; if ns.NewMacrosRefresh then ns.NewMacrosRefresh() end end)
end
ns.NewMacrosLater = Later

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED", "CURSOR_CHANGED" }) do
    pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
    -- right after login the spell data is not complete yet: wait before the first look
    Later(event == "PLAYER_ENTERING_WORLD" and 8 or 2)
end)
