--[[
Minimap button (like the other addon buttons around the minimap):
  left click   open the Macro Buddy window
  right click  Gather mode on / off (a green check shows while it is on)
  drag         move it around the minimap edge
No tooltip: the state is readable from the button itself.
Named like a LibDBIcon button so button-collecting addons (MinimapButtonButton ...) pick it up.
]]

local ADDON, ns = ...

local ICON = "Interface\\AddOns\\MacroBuddy\\icon.tga"
local button

local function Atan2(y, x)
    if math.atan2 then return math.atan2(y, x) end
    return math.atan(y, x)
end

local function UpdatePosition()
    if not button then return end
    local angle = math.rad(MacroBuddyDB.minimapAngle or 215)
    local x, y = math.cos(angle), math.sin(angle)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        -- push the point out to the square edge
        local m = math.max(math.abs(x), math.abs(y))
        x, y = x / m, y / m
    end
    local w, h = Minimap:GetWidth() / 2 + 5, Minimap:GetHeight() / 2 + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function UpdateState()
    if not button then return end
    button.active:SetShown(MacroBuddyDB.gatherOn and true or false)
end

local function CreateButton()
    button = CreateFrame("Button", "LibDBIcon10_MacroBuddy", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(19, 19)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    icon:SetPoint("TOPLEFT", 6, -5)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    button.active = button:CreateTexture(nil, "OVERLAY", nil, 2)
    button.active:SetSize(15, 15)
    button.active:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    button.active:SetPoint("BOTTOMRIGHT", 0, 3)
    button.active:Hide()

    button:SetScript("OnClick", function(_, mouse)
        -- an error in the window must not leave the button stuck: say what it is in chat
        local ok, err = pcall(function()
            if mouse == "RightButton" then
                ns.GatherCommand("gather")
            else
                ns.ToggleWindow()
            end
        end)
        UpdateState()
        if not ok then ns.Print("the minimap button failed: " .. tostring(err)) end
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            MacroBuddyDB.minimapAngle = math.deg(Atan2(cy / scale - my, cx / scale - mx))
            UpdatePosition()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
end

function ns.UpdateMinimapButton()
    if MacroBuddyDB.minimapHide then
        if button then button:Hide() end
        return
    end
    if not button then CreateButton() end
    UpdatePosition()
    UpdateState()
    button:Show()
end

-- keep the check in step with Gather mode (the window refreshes on the same signal)
local previous = ns.OnChanged
ns.OnChanged = function()
    UpdateState()
    if previous then previous() end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() ns.UpdateMinimapButton() end)
