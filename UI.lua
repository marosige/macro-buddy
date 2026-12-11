--[[
Macro Buddy window (/mab), drawn like the game's own Legacy Challenges window:
  left    a search box and the categories: "Macros" (General, Druid, Herbalism ...)
          and, for classes with forms or stances, "Form Builder" with your form macros
  right   one card per macro: icon (click = run it, drag = onto an action bar), name, a
          short description (an Add / Update / Remove button only without bar
          management); on the right a dark "under the hood" code panel, the same for
          every macro (if / else if / else, the /command, the spell icon: hover them for
          what they are); added macros are bright, the others dimmed
  edge    bookmark tabs: Macros, Settings
  bottom  a hint, Add all / New macro
Only the game's own art (the Legacy Challenges atlases); an atlas this client
doesn't have falls back to a plain colour, never to a green square.
]]

local ADDON, ns = ...

local PORTRAIT = "Interface\\AddOns\\MacroBuddy\\icon.tga"
local QUESTION = 134400

local WIDTH, HEIGHT = 1080, 580
local LIST_W = 250            -- the category list on the left
local PANE_X = LIST_W + 14    -- the cards start here
local TOP, BOTTOM = 34, 40    -- room for the title above and the buttons below
local CARD_H, CARD_GAP = 78, 6    -- the smallest card, the gap between cards
local CARD_W = WIDTH - PANE_X - 34
local CODE_W = 470                -- the code panel on the right of a card
local LEFT_W = CARD_W - CODE_W - 22   -- icon, name, description and button
local ICON_W = 58                     -- the icon's column
local BTN_W = 66
-- the description is as wide as the card's left part; the Add / Remove button (only without
-- bar management) takes room at the lower right
local function DescW() return LEFT_W - ICON_W - 14 - ((ns.Managed and ns.Managed()) and 0 or BTN_W) end
local ROW_H = 25              -- a row of the category list

local GOLD, WHITE, GRAY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.55, 0.55, 0.55 }

local window
local page = "macros"         -- "macros" or "builder"
local group                   -- the selected group (key)
local search = ""
local catButtons = {}
local shown = {}              -- the cards of the current list: { group, macro }
local lastList

---------------------------------------------------------------------------
-- Style helpers (Builder.lua uses them too)
---------------------------------------------------------------------------

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

-- the game's atlas, or a plain colour when this client doesn't have it
local function Atlas(tex, name, useSize, r, g, b, a)
    if HasAtlas(name) then
        tex:SetAtlas(name, useSize and true or false)
        return true
    end
    if r then tex:SetColorTexture(r, g, b, a or 1) end
    return false
end

local function Text(parent, layer, font, fallback)
    local fs = parent:CreateFontString(nil, layer)
    fs:SetFontObject(_G[font] or _G[fallback or "GameFontNormal"] or GameFontNormal)
    return fs
end

local function Color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- a Legacy Challenges card on an existing frame: background, title ribbon, round icon.
-- tiled = a tall card (top, tiled middle, bottom) instead of one stretched piece;
-- ribbonRight = room right of the ribbon (default 80).
local function DressCard(card, tiled, ribbonRight)
    if tiled then
        card.middle = card:CreateTexture(nil, "BACKGROUND", nil, -1)
        card.middle:SetPoint("TOPLEFT", 0, -10)
        card.middle:SetPoint("BOTTOMRIGHT", 0, 10)
        card.top = card:CreateTexture(nil, "BACKGROUND")
        card.top:SetPoint("TOPLEFT")
        card.top:SetPoint("TOPRIGHT")
        card.bottom = card:CreateTexture(nil, "BACKGROUND")
        card.bottom:SetPoint("BOTTOMLEFT")
        card.bottom:SetPoint("BOTTOMRIGHT")
    else
        card.bg = card:CreateTexture(nil, "BACKGROUND")
        card.bg:SetAllPoints()
    end
    card.ribbon = card:CreateTexture(nil, "ARTWORK")
    card.ribbon:SetPoint("TOPLEFT", 5, -4)
    card.ribbon:SetPoint("TOPRIGHT", -(ribbonRight or 80), -4)
    card.ribbon:SetHeight(40)   -- the atlas gives the real height

    card.iconHolder = CreateFrame("Frame", nil, card)
    card.iconHolder:SetSize(60, 60)
    card.iconHolder:SetPoint("TOPLEFT", 12, -18)
    card.icon = card.iconHolder:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(50, 50)
    card.icon:SetPoint("CENTER")
    if card.iconHolder.CreateMaskTexture and HasAtlas("UI-Frame-IconMask") then
        local mask = card.iconHolder:CreateMaskTexture()
        mask:SetAtlas("UI-Frame-IconMask")
        mask:SetAllPoints(card.icon)
        card.icon:AddMaskTexture(mask)
    end
    card.iconFrame = card.iconHolder:CreateTexture(nil, "OVERLAY")
    card.iconFrame:SetPoint("CENTER")
    Atlas(card.iconFrame, "Legacy-Tree-Frame-icon-frame", true)

    card.label = Text(card, "OVERLAY", "GameFontHighlightLarge")
    card.label:SetPoint("TOPLEFT", card.ribbon, "TOPLEFT", 70, -18)
    card.label:SetJustifyH("LEFT")
    card.desc = Text(card, "OVERLAY", "SystemFont_Shadow_Med1", "GameFontHighlight")
    card.desc:SetPoint("TOPLEFT", card.ribbon, "BOTTOMLEFT", 72, -2)
    card.desc:SetJustifyH("LEFT")
    card.desc:SetJustifyV("TOP")
    return card
end

-- bright (added / in use) or dimmed; blue ribbon = account wide, brown = this character
local function SetCardState(card, bright, account)
    local suffix = bright and "" or "-Disable"
    if card.bg then
        Atlas(card.bg, "Legacy-Challenge-Cards" .. suffix, false, 0.12, 0.09, 0.06, 0.95)
    else
        Atlas(card.top, "Legacy-Challenge-Cards-tiled-top" .. suffix, true)
        Atlas(card.middle, "Legacy-Challenge-Cards-tiled-vertical" .. suffix, true, 0.12, 0.09, 0.06, 0.95)
        if card.middle.SetVertTile then card.middle:SetVertTile(true) end
        Atlas(card.bottom, "Legacy-Challenge-Cards-tiled-bottom" .. suffix, true)
    end
    Atlas(card.ribbon, "Legacy-Challenge-Cards-Ribbon-" .. (account and "Blue" or "Brown") .. suffix, not card.compactRibbon,
        0.3, 0.2, 0.1, 0.8)
    -- the compact ribbon of the list cards: leave out the dark band along the bottom of the atlas
    if card.compactRibbon then
        card.ribbon:SetAlpha(0)   -- no dark band behind the name: the line under it says the same
        if card.rule then
            -- one dark brown line, fading out to the right
            local r, g, b = 0.3, 0.21, 0.1
            local a = bright and 0.95 or 0.5
            local ok = CreateColor and card.rule.SetGradient and pcall(card.rule.SetGradient, card.rule, "HORIZONTAL",
                CreateColor(r, g, b, a), CreateColor(r, g, b, 0))
            if not ok then card.rule:SetColorTexture(r, g, b, a * 0.6) end
        end
    end
    local c = bright and WHITE or GRAY
    Color(card.label, c)
    Color(card.desc, c)
    card.icon:SetDesaturated(false)   -- icons stay in colour, only the card dims
end

ns.Atlas, ns.HasAtlas, ns.Text, ns.Color, ns.DressCard, ns.SetCardState = Atlas, HasAtlas, Text, Color, DressCard, SetCardState
ns.WHITE, ns.GRAY = WHITE, GRAY

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local function IconOf(macro)
    if macro.best and ns.BestItem then macro = { body = macro.body, item = ns.BestItem(macro.best) } end
    if not macro.body:find("#showtooltip", 1, true) then
        return ns.MacroTexture(macro) or QUESTION   -- creative / general icon, as on the action bar
    end
    if macro.item then
        local tex
        if C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(macro.item) end
        if not tex and GetItemIcon then tex = GetItemIcon(macro.item) end
        if tex then return tex end
    end
    if macro.icon then
        local tex
        if C_Spell and C_Spell.GetSpellTexture then tex = C_Spell.GetSpellTexture(macro.icon) end
        if not tex and GetSpellTexture then tex = GetSpellTexture(macro.icon) end
        if tex then return tex end
        if macro.iconFallback then return macro.iconFallback end
    end
    return QUESTION
end

ns.IconOf = IconOf

-- the picture of a spell by its ID (nil when the client has none)
function ns.SpellTexture(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if GetSpellTexture then return GetSpellTexture(id) end
end

-- a macro the list shows: everything of a class group (another class only to look at:
-- its spells are not yours, so it can't be made), the rest when it is for you
local function Listed(g, macro)
    return g.kind == "class" or ns.Applies(g, macro)
end

-- the groups the settings show (Categories) that have something to list
local function VisibleGroups()
    local list = {}
    for _, key in ipairs(ns.groupOrder) do
        local g = ns.groups[key]
        if g and ns.GroupShown(key) then
            for _, macro in ipairs(g.macros) do
                if Listed(g, macro) then list[#list + 1] = key; break end
            end
        end
    end
    return list
end

local function IsAdded(state) return state == "same" or state == "outdated" end

-- what a macro's card shows (ns.Evaluate), worked out once per refresh of the window: one
-- refresh asks about the same macro several times (the list counts, the card's height, the
-- card itself). Every refresh starts afresh; cards drawn later while scrolling ask again.
local evalNow = {}
local function Eval(g, macro)
    local e = evalNow[macro]
    if not e then
        e = { ns.Evaluate(g, macro) }
        evalNow[macro] = e
    end
    return e[1], e[2], e[3]
end

-- the game's "press and hold casting": while a key is held its action fires again
-- after the global cooldown (needs casting on key down)
local function HoldCasting() return ns.GetCV and ns.GetCV("ActionButtonUseKeyHeldSpell") == "1" end
ns.HoldCasting = HoldCasting

function ns.SetHoldCasting(on)
    if InCombatLockdown() then
        print("|cff66ccffMacro Buddy|r: Hold to keep casting can't be switched in combat.")
        return false
    end
    ns.SetCV("ActionButtonUseKeyHeldSpell", on and "1" or "0")
    if on then ns.SetCV("ActionButtonUseKeyDown", "1") end
    if ns.OnChanged then ns.OnChanged() end
    return true
end

-- the written description; macros with hold = true say how holding the key helps
local function DescOf(macro)
    local d = macro.desc or ""
    if macro.hold then
        d = d .. (HoldCasting() and " Hold to keep casting is on: just hold the key."
            or " Or turn on Hold to keep casting in the settings and just hold the key.")
    end
    return d
end
ns.DescOf = DescOf

local function Count(key)
    local g, added, total = ns.groups[key], 0, 0
    for _, macro in ipairs(g.macros) do
        if Listed(g, macro) then
            total = total + 1
            -- another class's macros can't be made here: nothing to count, nothing to work out
            if ns.Applies(g, macro) and IsAdded(Eval(g, macro)) then added = added + 1 end
        end
    end
    return added, total
end

local function Matches(macro)
    local s = search
    return macro.name:lower():find(s, 1, true) or (macro.desc or ""):lower():find(s, 1, true)
end

---------------------------------------------------------------------------
-- Under the hood: every macro drawn the same way, like code in a dark panel
-- on the right of its card (line numbers, if / else if / else, the /command,
-- the spell icon and name). Hover the /command for what it is, the icon or the
-- name for the game's own spell / item tooltip.
---------------------------------------------------------------------------

local CODE_LINE, CODE_PAD = 19, 9   -- a code line's height, the panel's inner margin

local UNITS = {
    mouseover = "mouseover", player = "you", target = "target", focus = "focus",
    targettarget = "target's target", pet = "your pet", cursor = "the cursor",
}
local FLAGS = {
    stealth = "stealthed", nostealth = "not stealthed",
    swimming = "swimming", noswimming = "not swimming",
    outdoors = "outdoors", indoors = "indoors",
    combat = "in combat", nocombat = "out of combat",
    mounted = "mounted", nomounted = "not mounted",
    flying = "flying", noflying = "not flying",
    noform = "no form", form = "in a form",
    group = "in a group", nogroup = "not in a group",
    channeling = "channeling", nochanneling = "not channeling",
    mod = "a modifier key is held", nomod = "no modifier key is held",
    ["mod:alt"] = "Alt is held", ["mod:shift"] = "Shift is held", ["mod:ctrl"] = "Ctrl is held",
    ["nomod:alt"] = "Alt is not held", ["nomod:shift"] = "Shift is not held", ["nomod:ctrl"] = "Ctrl is not held",
}
local MARKERS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local MARKER_COLORS = { "ffff40", "ff9020", "d060ff", "40ff40", "c8d0e0", "4090ff", "ff4040", "ffffff" }

-- what a slash command does: { what the line says, what the hover says }
local COMMANDS = {
    ["/cast"] = { nil, "Casts a spell. Conditions in [brackets] are checked from left to right and the first branch that fits is cast; a ! before the spell never toggles it off (a form you are already in stays)." },
    ["/use"] = { nil, "Uses an item (or casts a spell)." },
    ["/tm"] = { nil, "Target marker: puts a raid marker on a unit; the same marker again (or 0) takes it off." },
    ["/dismount"] = { "get off your mount", "Gets you off your mount." },
    ["/cancelform"] = { "leave your form", "Takes you out of your shapeshift form." },
    ["/assist"] = { "target what your target targets", "Targets your target's target." },
    ["/follow"] = { "follow your target", "Your character follows your target." },
    ["/inspect"] = { "inspect your target", "Opens your target's gear." },
    ["/trade"] = { "trade with your target", "Opens a trade with your target." },
    ["/cleartarget"] = { "clear your target", "Clears your target." },
    ["/readycheck"] = { "start a ready check", "Asks your group whether everyone is ready." },
    ["/reload"] = { "reload the interface", "Reloads the user interface (and your addons)." },
    ["/sit"] = { "sit down", "Your character sits down." },
    ["/afk"] = { "go AFK", "Marks you away; the chat shows you as AFK. Use it again to be back." },
    ["/mab"] = { "open the Macro Buddy window", "Macro Buddy's own command." },
}
-- chat commands: the line shows the text itself
local CHAT = {
    ["/s"] = "Says it out loud: the players near you see it.",
    ["/say"] = "Says it out loud: the players near you see it.",
    ["/y"] = "Yells it: a bigger area hears it.",
    ["/yell"] = "Yells it: a bigger area hears it.",
    ["/p"] = "Party chat (in a raid only your own sub-group).",
    ["/party"] = "Party chat (in a raid only your own sub-group).",
    ["/raid"] = "Raid chat.",
    ["/g"] = "Guild chat.",
    ["/guild"] = "Guild chat.",
    ["/e"] = "A custom emote: your name and the text.",
    ["/emote"] = "A custom emote: your name and the text.",
}
local MAB = {
    gather = "Gather mode on / off", herbs = "Find Herbs on / off", grass = "ground clutter on / off",
    autoloot = "auto loot on / off", keyloot = "key loot on / off", make = "create / update your macros",
    builder = "open the Form Builder", settings = "open the settings",
}
local EMOTES = {
    bow = true, bye = true, cheer = true, congratulate = true, dance = true, hello = true,
    laugh = true, sorry = true, thank = true, wave = true, welcome = true, wait = true,
}

local function Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- "in (form icon) form 2"
-- (druids count their forms; the other classes read better with the name: "in Battle Stance")
local function FormName(n)
    if not n or n < 1 then return "that form (not learned yet)" end   -- the form is not in your list
    local icon, _, _, spellID
    if GetShapeshiftFormInfo then icon, _, _, spellID = GetShapeshiftFormInfo(n) end
    local pic = icon and ("|T" .. icon .. ":14|t ") or ""
    local name = ns.PlayerClass() ~= "DRUID" and spellID and ns.SpellName(spellID)
    return pic .. (name or ("form " .. n))
end

-- "form:@2457": a form named by its spell (another class's stance, a form you haven't
-- learned yet): "Battle Stance" with its picture
local function FormSpell(id)
    local tex = ns.SpellTexture(id)
    return (tex and ("|T" .. tex .. ":14|t ") or "") .. (ns.SpellName(id) or ("form " .. id))
end

-- "[@mouseover,help,nodead]" -> unit, condition text
local function Condition(group)
    local unit, help, harm, dead, nodead, exists
    local parts = {}
    for raw in group:gmatch("[^,]+") do
        local item = Trim(raw)
        local u = item:match("^@(.+)") or item:match("^target=(.+)")
        if u then unit = u
        elseif item == "help" then help = true
        elseif item == "harm" then harm = true
        elseif item == "dead" then dead = true
        elseif item == "nodead" then nodead = true
        elseif item == "exists" then exists = true
        elseif item:match("^noform:@%d") then parts[#parts + 1] = "not in " .. FormSpell(tonumber(item:match("%d+")))
        elseif item:match("^form:@%d") then parts[#parts + 1] = "in " .. FormSpell(tonumber(item:match("%d+")))
        elseif item:match("^noform:%d") then parts[#parts + 1] = "not in " .. FormName(tonumber(item:match("%d+")))
        elseif item:match("^form:%d") then parts[#parts + 1] = "in " .. FormName(tonumber(item:match("%d+")))
        elseif item ~= "" then parts[#parts + 1] = FLAGS[item] or item
        end
    end
    local who = UNITS[unit or "target"] or unit or "target"
    if help or harm or dead or nodead then
        local noun = help and "friend" or harm and "enemy" or "target"
        table.insert(parts, 1, who .. " " .. (dead and "dead " or "") .. noun)
        unit = unit or "target"
    elseif exists then
        table.insert(parts, 1, who .. " exists")
        unit = unit or "target"
    end
    return unit, table.concat(parts, " and ")
end

-- "{774}" / "!{768}" / "{Revive}" / "item:6948" -> icon, kind, id, name
local function Action(text, macro)
    text = Trim(text):gsub("^!", "")
    local token = text:match("^{([^}]+)}$")
    local best = token and token:match("^best:(%a+)$")
    if best then   -- the best item of that kind in your bags, as an item line
        text = "item:" .. (ns.BestItem and ns.BestItem(best) or 0)
        local icon, kind, id, name = Action(text, macro)
        return icon, kind, id, "best " .. (ns.consumableKinds[best] and ns.consumableKinds[best].label or best) .. ": " .. name
    end
    if token then
        local name, id = ns.Resolve(token)
        local icon
        -- the spell by its name gives the rank you have (a rank 1 ID shows the wrong tooltip,
        -- and a spell without an ID of ours is found this way too)
        if name and C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(name)
            if type(info) == "table" and info.spellID then id = info.spellID end
        end
        if C_Spell and C_Spell.GetSpellTexture then icon = C_Spell.GetSpellTexture(id or name) end
        if not icon and macro.iconFallback then icon = macro.iconFallback end
        return icon, "spell", id, name or token
    end
    local item = text:match("^item:(%d+)")
    if item then
        item = tonumber(item)
        local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
        local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
        if not name and GetItemInfo then name = GetItemInfo(item) end
        if not name and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(item)   -- the name is there next time
        end
        return icon, "item", item, name or ("item " .. item)
    end
    return nil, nil, nil, text
end

-- the rows (branches) of a macro, from its template so the spells are known by ID.
-- A row: kw (If / Else if / Else / Do / Then / Then if), cond, cmd, tip, icon,
-- kind / id (for the tooltip), name + on (what it does, on whom), style, action.
local function MacroFlow(macro)
    local rows, lineNo = {}, 0
    -- "{form:768}" = the number of that form (for "[form:N]"): a druid's forms are counted
    -- ("form 2"); another class's stance, or a form you don't have yet, is named by its
    -- spell instead ("@2457": "in Battle Stance"), never "that form"
    local body = macro.body:gsub("{form:([%d|]+)}", function(ids)
        local n = ns.FormIndex(ids)
        if n and ns.PlayerClass() == "DRUID" then return tostring(n) end
        local first
        for id in ids:gmatch("%d+") do first = first or id; if ns.Known(tonumber(id)) then first = id; break end end
        return "@" .. first
    end)
    for raw in (body .. "\n"):gmatch("([^\n]*)\n") do
        local line = Trim(raw)
        local cmd, rest = line:match("^(/%S+)%s*(.*)$")
        if cmd and not line:find("^#") then
            lineNo = lineNo + 1
            cmd = cmd:lower()
            local first = #rows + 1
            local info = COMMANDS[cmd]
            if cmd == "/cast" or cmd == "/use" or cmd == "/tm" then
                -- branches: "; " between clauses, [a][b] = a, else b, with the same action
                local branches, anyUnit = {}, false
                for clause in (rest .. ";"):gmatch("([^;]*);") do
                    local conds, action = {}, clause
                    for g in clause:gmatch("%[([^%]]*)%]") do conds[#conds + 1] = g end
                    action = Trim(action:gsub("%b[]", ""))
                    if #conds == 0 then conds[1] = "" end
                    for _, g in ipairs(conds) do
                        local unit, cond = Condition(g)
                        if unit then anyUnit = true end
                        branches[#branches + 1] = { unit = unit, cond = cond, action = action }
                    end
                end
                for _, b in ipairs(branches) do
                    local row = { cmd = cmd, tip = info[2], cond = b.cond }
                    local unit = b.unit or (anyUnit and "target" or nil)
                    -- "on mouseover" only when the condition doesn't say it already
                    row.on = (unit and b.cond == "") and (" on " .. (UNITS[unit] or unit)) or ""
                    if cmd == "/tm" then
                        local n = tonumber(b.action) or 0
                        if MARKERS[n] then
                            row.icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. n
                            row.name, row.style, row.color = MARKERS[n], "marker", MARKER_COLORS[n]
                        else
                            row.name, row.style = "Remove the marker", "comment"
                            row.on = (unit and b.cond == "") and (" from " .. (UNITS[unit] or unit)) or ""
                        end
                    elseif b.action == "" then   -- "[form:3] ;" an empty branch: nothing happens
                        row.name, row.style = "nothing, you are already there", "comment"
                    else
                        local icon, kind, id, name = Action(b.action, macro)
                        row.icon, row.kind, row.id, row.name = icon, kind, id, name
                        row.style = kind or "plain"
                    end
                    row.action = row.name .. row.on
                    rows[#rows + 1] = row
                end
            else
                local what = info and info[1]
                local tip = info and info[2]
                local style = "comment"
                local sub, text = rest:match("^(%S+)%s*(.*)$")
                sub = (sub or ""):lower()
                if cmd == "/mab" and sub == "gather" then
                    -- Gather mode: one line per switch; the value at the end of the line says how
                    -- Gather treats it: toggle (follows Gather on / off), on, off
                    local LINES = {
                        { "/mab herbs", "Find Herbs", "tracking",
                          "Find Herbs tracking. toggle: on with Gather on, off with Gather off. on: Gather always turns it on (it also comes back after login and death). off: Gather always turns it off." },
                        { "/mab grass", "hide grass", "grass",
                          "Hides grass and ground clutter so herbs stand out. toggle: hidden with Gather on, shown with Gather off. on: always hidden. off: always shown." },
                        { "/mab autoloot", "auto loot", "autoloot",
                          "Loot goes straight into your bags, with Shift + click too. toggle: on with Gather on, off with Gather off." },
                        { "/mab keyloot", "loot with a key", "interact",
                          "Stand next to a node and press your Interact key. Needs a key bound to Interact With Target (Options > Key Bindings > Targeting)." },
                    }
                    for _, l in ipairs(LINES) do
                        rows[#rows + 1] = { cmd = l[1], tip = l[4], cond = "", name = l[2], on = "",
                            style = "plain", action = l[2],
                            skip = { get = function() return ns.GatherSkipped(l[3]) end,
                                     set = function(v) ns.SetGatherSkip(l[3], v) end },
                            mode = { get = function() return ns.GatherMode(l[3]) end,
                                     set = function(v) ns.SetGatherMode(l[3], v) end } }
                    end
                elseif cmd == "/mab" and sub == "group" then
                    cmd, what, style = "/mab group", '"' .. text .. '"', "string"
                    tip = "Macro Buddy: says it in raid chat in a raid, in party chat in a party, in instance chat in an instance group."
                elseif cmd == "/mab" and MAB[sub] then
                    what = MAB[sub]
                    cmd = "/mab " .. sub
                elseif CHAT[cmd] then
                    what, style, tip = '"' .. rest .. '"', "string", CHAT[cmd]
                elseif cmd == "/target" or cmd == "/targetlasttarget" then
                    -- "/target [@mouseover,exists]": aim at the unit (and back again after the emote)
                    local group = rest:match("^%[([^%]]*)%]")
                    local unit, cond = Condition(group or "")
                    local back = cmd == "/targetlasttarget"
                    rows[#rows + 1] = { cmd = cmd, tip = back and "Goes back to your previous target."
                        or "Targets the unit for a moment, so the emote is aimed at it.",
                        cond = cond, name = back and "back to your previous target" or ("aim at " .. (UNITS[unit or "target"] or unit or "it")),
                        on = "", style = "comment", action = back and "back" or "aim" }
                    cmd = nil
                elseif EMOTES[cmd:sub(2)] then
                    what = "emote: " .. cmd:sub(2)
                    tip = "An emote: your character does it, and the people around see it."
                end
                if cmd and not (cmd == "/mab" and sub == "gather") then
                    rows[#rows + 1] = { cmd = cmd, tip = tip or "A slash command.", cond = "",
                        name = what or line, on = "", style = style, action = what or line }
                end
            end
            -- keywords: If / Else if / Else on a line, Do / Then for a new line
            for i = first, #rows do
                local r, cond = rows[i], rows[i].cond ~= ""
                r.macroDesc = macro.desc
                if i == first then
                    if lineNo == 1 then r.kw = cond and "If" or "Do"
                    else r.kw = cond and "Then if" or "Then" end
                else
                    r.kw = cond and "Else if" or "Else"
                end
            end
        end
    end
    return rows
end
ns.MacroFlow = MacroFlow

-- rows -> code lines: one line per branch (the condition and what it does side by side)
local function CodeLines(rows)
    local lines = {}
    for i, r in ipairs(rows) do
        -- a branch you can't cast yet: the next spell branch is what the macro does instead
        local nextRow = rows[i + 1]
        r.instead = nil
        if r.kind == "spell" and r.id and ns.Known and not ns.Known(r.id)
            and nextRow and nextRow.kind == "spell" and nextRow.name then
            r.instead = nextRow.name
        end
        lines[#lines + 1] = { row = r }
    end
    return lines
end

-- the colours of the code: WoW gold keywords, spell link blue, item white,
-- marker colours, chat text warm, what a plain command does as a comment
local CODE = {
    kw = "ffd100", cond = "d8d8d8", cmd = { 0.55, 0.8, 1 }, spell = "71d5ff", item = "ffffff",
    on = "8a8a8a", string = "e6a86e", comment = "7fae6a", plain = "d8d8d8", num = { 0.42, 0.4, 0.36 },
}

local function LineText(row)
    local style = row.style
    if row.header then return "" end
    if style == "comment" then return "|cff" .. CODE.comment .. "-- " .. row.name .. row.on .. "|r" end
    local color = row.color or CODE[style] or CODE.plain
    if row.kind == "spell" and row.id and ns.Known and not ns.Known(row.id) then
        return "|cff" .. color .. row.name .. "|r|cffff7070 (not learned yet" .. (row.instead and (": " .. row.instead .. " instead") or "") .. ")|r"
    end
    return "|cff" .. color .. row.name .. "|r" .. (row.on ~= "" and ("|cff" .. CODE.on .. row.on .. "|r") or "")
end

local function HideTooltip() if GameTooltip then GameTooltip:Hide() end end

-- hover on a code line's command, icon or name: the game's own spell / item
-- tooltip when the line has one, otherwise what the /command does
local function RowTooltip(self)
    local row = self.row
    if not row or not GameTooltip then return end
    local tt = GameTooltip
    tt:SetOwner(self, "ANCHOR_RIGHT")
    if row.id and not self.isCommand then
        if row.kind == "item" then
            if tt.SetItemByID then tt:SetItemByID(row.id) else tt:SetHyperlink("item:" .. row.id) end
        elseif tt.SetSpellByID then
            tt:SetSpellByID(row.id)
        else
            tt:SetHyperlink("spell:" .. row.id)
        end
        -- the game had no tooltip for that ID: at least say what it is
        local n = tt.NumLines and tt:NumLines()
        if n == 0 or n == nil then
            tt:SetText(row.name or "", 1, 1, 1)
            tt:AddLine(row.tip or "", GOLD[1], GOLD[2], GOLD[3], true)
        end
    elseif not self.isCommand and row.macroDesc and row.macroDesc ~= "" and row.name and row.name ~= "" then
        -- an icon / name without a spell tooltip of its own (a marker ...): its name, and
        -- the description under it in small grey, like the text of a spell tooltip
        tt:SetText(row.name, 1, 1, 1)
        for line in (row.macroDesc .. "\n"):gmatch("([^\n]*)\n") do
            if line ~= "" then
                tt:AddLine(line, 0.78, 0.78, 0.78, true)
                local n = tt.NumLines and tt:NumLines()
                local fs = type(n) == "number" and _G["GameTooltipTextLeft" .. n]
                if type(fs) == "table" and fs.SetFontObject and GameTooltipTextSmall then fs:SetFontObject(GameTooltipTextSmall) end
            end
        end
    else
        tt:SetText(row.cmd or "", 1, 1, 1)
        tt:AddLine(row.tip or "", GOLD[1], GOLD[2], GOLD[3], true)
    end
    tt:Show()
end

local function Hoverable(button, isCommand)
    button.isCommand = isCommand
    button:SetScript("OnEnter", RowTooltip)
    button:SetScript("OnLeave", HideTooltip)
end

-- the dark panel: tooltip-style backdrop with a bronze edge, a line number gutter
local function CodePanel(parent)
    local ok, p = pcall(CreateFrame, "Frame", nil, parent, "BackdropTemplate")
    if not ok or not p then p = CreateFrame("Frame", nil, parent) end
    if p.SetBackdrop then
        p:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        p:SetBackdropColor(0.03, 0.03, 0.04, 0.94)
        p:SetBackdropBorderColor(0.62, 0.5, 0.32, 1)
    else
        local bg = p:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.03, 0.03, 0.04, 0.94)
    end
    local gutter = p:CreateTexture(nil, "BORDER")
    gutter:SetPoint("TOPLEFT", 4, -4)
    gutter:SetPoint("BOTTOMLEFT", 4, 4)
    gutter:SetWidth(20)
    gutter:SetColorTexture(1, 1, 1, 0.04)
    local edge = p:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", gutter, "TOPRIGHT", 0, 0)
    edge:SetPoint("BOTTOMLEFT", gutter, "BOTTOMRIGHT", 0, 0)
    edge:SetWidth(1)
    edge:SetColorTexture(0.62, 0.5, 0.32, 0.35)
    p.lines = {}
    return p
end

local KW_X, COND_X, COND_W, CMD_X = 28, 76, 158, 242

local function CodeLine(panel, i)
    local l = panel.lines[i]
    if l then return l end
    l = CreateFrame("Frame", nil, panel)
    l:SetHeight(CODE_LINE)
    l:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -(CODE_PAD + (i - 1) * CODE_LINE))
    l:SetPoint("RIGHT", panel, "RIGHT", -6, 0)
    l.num = Text(l, "OVERLAY", "GameFontHighlight")
    l.num:SetPoint("RIGHT", l, "LEFT", 17, 0)
    l.num:SetJustifyH("RIGHT")
    l.num:SetTextColor(CODE.num[1], CODE.num[2], CODE.num[3])
    l.num:SetText(i)

    -- the value at the end of a Gather line: toggle / on / off (click: a menu)
    l.value = CreateFrame("Button", nil, l)
    l.value:SetSize(74, 16)
    l.value:SetPoint("RIGHT", l, "RIGHT", 0, 0)
    l.value.bg = l.value:CreateTexture(nil, "BACKGROUND")
    l.value.bg:SetAllPoints()
    l.value.bg:SetColorTexture(1, 1, 1, 0.08)
    l.value.text = Text(l.value, "OVERLAY", "GameFontHighlight")
    l.value.text:SetPoint("LEFT", 6, 0)
    l.value.arrow = l.value:CreateTexture(nil, "OVERLAY")
    l.value.arrow:SetSize(12, 12)
    l.value.arrow:SetPoint("RIGHT", -3, 0)
    l.value.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    l.value:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    l.value:SetScript("OnClick", function(self)
        local m = self.row and self.row.mode
        if not m then return end
        local modes = ns.GATHER_MODES
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                for _, v in ipairs(modes) do
                    root:CreateRadio(v, function() return m.get() == v end, function() m.set(v) end)
                end
            end)
        else   -- no menu: the next value
            for i, v in ipairs(modes) do
                if v == m.get() then m.set(modes[i % #modes + 1]); break end
            end
        end
    end)

    -- "//" comments a Gather line out: Gather leaves that part alone
    l.slash = CreateFrame("Button", nil, l)
    l.slash:SetSize(22, CODE_LINE)
    l.slash:SetPoint("LEFT", l, "LEFT", 4, 0)
    l.slash.text = Text(l.slash, "OVERLAY", "GameFontHighlight")
    l.slash.text:SetPoint("LEFT", 0, 0)
    l.slash.text:SetText("//")
    l.slash:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    l.slash:SetScript("OnClick", function(self)
        local sk = self.row and self.row.skip
        if sk then sk.set(not sk.get()) end
    end)

    l.kw = Text(l, "OVERLAY", "GameFontHighlight")
    l.kw:SetPoint("LEFT", l, "LEFT", KW_X, 0)
    l.kw:SetWidth(COND_X - KW_X - 2)
    l.kw:SetJustifyH("LEFT")
    l.kw:SetWordWrap(false)
    l.cond = Text(l, "OVERLAY", "GameFontHighlight")
    l.cond:SetPoint("LEFT", l, "LEFT", COND_X, 0)
    l.cond:SetWidth(COND_W)
    l.cond:SetJustifyH("LEFT")
    l.cond:SetWordWrap(false)

    -- the /command: hover = what it does
    l.chip = CreateFrame("Button", nil, l)
    l.chip:SetHeight(16)
    l.chip:SetPoint("LEFT", l, "LEFT", CMD_X, 0)
    l.chip.bg = l.chip:CreateTexture(nil, "BACKGROUND")
    l.chip.bg:SetAllPoints()
    l.chip.bg:SetColorTexture(0.55, 0.8, 1, 0.1)
    l.chip.text = Text(l.chip, "OVERLAY", "GameFontHighlight")
    l.chip.text:SetPoint("CENTER", 0, 0)
    l.chip.text:SetTextColor(CODE.cmd[1], CODE.cmd[2], CODE.cmd[3])
    Hoverable(l.chip, true)

    -- the spell / item / marker icon; hover = the game's own tooltip
    l.iconBtn = CreateFrame("Button", nil, l)
    l.iconBtn:SetSize(15, 15)
    l.iconBtn:SetPoint("LEFT", l.chip, "RIGHT", 4, 0)
    l.iconBtn.icon = l.iconBtn:CreateTexture(nil, "ARTWORK")
    l.iconBtn.icon:SetAllPoints()
    Hoverable(l.iconBtn)

    -- what it does (spell / item name ...); hover = the same tooltip as the icon
    l.nameBtn = CreateFrame("Button", nil, l)
    l.nameBtn:SetHeight(CODE_LINE)
    Hoverable(l.nameBtn)
    l.name = Text(l.nameBtn, "OVERLAY", "GameFontHighlight")
    l.name:SetPoint("LEFT", 0, 0)
    l.name:SetPoint("RIGHT", 0, 0)
    l.name:SetJustifyH("LEFT")
    l.name:SetWordWrap(false)
    panel.lines[i] = l
    return l
end

local function DrawCode(panel, lines, bright)
    local anyCond = false
    for _, line in ipairs(lines) do if line.row.cond ~= "" then anyCond = true end end
    for i, line in ipairs(lines) do
        local l = CodeLine(panel, i)
        local row = line.row
        local mode = row.mode
        l.value:SetShown(mode ~= nil)
        l.value.row = row
        if mode then
            local v = mode.get()
            local color = v == "on" and "6bd66b" or v == "off" and "ff7070" or "d8d8d8"
            l.value.text:SetText("|cff" .. color .. v .. "|r")
        end
        local skip = row.skip
        l.slash:SetShown(skip ~= nil)
        l.slash.row = row
        local skipped = skip and skip.get()
        if skip then l.slash.text:SetText(skipped and "|cff" .. CODE.comment .. "//|r" or "|cff6b6b6b//|r") end
        l:SetAlpha(skipped and 0.45 or 1)
        l.kw:SetShown(true)
        l.kw:SetText(row.header and "" or ("|cff" .. CODE.kw .. (mode and "do" or row.kw:lower()) .. "|r"))
        l.cond:SetText("|cff" .. CODE.cond .. row.cond .. "|r")
        l.chip.text:SetText(row.cmd)
        local w = l.chip.text:GetStringWidth()
        l.chip:SetWidth((type(w) == "number" and w or 30) + 8)
        l.chip:ClearAllPoints()
        l.chip:SetPoint("LEFT", l, "LEFT", row.header and KW_X or (anyCond and CMD_X or COND_X), 0)   -- no conditions: no empty column
        l.chip.row, l.iconBtn.row, l.nameBtn.row = row, row, row
        l.iconBtn:SetShown(row.icon ~= nil)
        l.iconBtn.icon:SetTexture(row.icon)
        l.nameBtn:ClearAllPoints()
        l.nameBtn:SetPoint("LEFT", row.icon and l.iconBtn or l.chip, "RIGHT", 4, 0)
        l.nameBtn:SetPoint("RIGHT", l, "RIGHT", mode and -80 or 0, 0)
        l.name:SetText(LineText(row))
        l:Show()
    end
    for i = #lines + 1, #panel.lines do panel.lines[i]:Hide() end
    panel:SetAlpha(bright and 1 or 0.85)
end

local function CodeHeight(n) return n * CODE_LINE + 2 * CODE_PAD + 2 end

-- Under-the-hood preview for the Form Builder card: one dark panel with the
-- whole macro: the #showtooltip line first, then the same flow rows as on the macro cards.
-- p:Set(realBody, templateBody) returns the height used (0 when there is no macro).
function ns.CreatePreview(card, topY)
    local p = {}
    p.flow = CodePanel(card)
    function p:Place(y)
        self.flow:ClearAllPoints()
        self.flow:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y)
        self.flow:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, y)
    end
    p:Place(topY)
    function p:Set(real, template)
        if not real then self.flow:Hide(); return 0 end
        local lines = {}
        -- the Form Builder card shows the #showtooltip line first
        if real:find("^#showtooltip") then
            lines[1] = { row = { cmd = "#showtooltip", kw = "", cond = "", name = "", on = "", style = "comment", action = "",
                tip = "Shows the icon and the tooltip of the spell the macro would cast right now.", header = true } }
        end
        for _, line in ipairs(CodeLines(MacroFlow({ name = "", body = template or real }))) do lines[#lines + 1] = line end
        DrawCode(self.flow, lines, true)
        self.flow:SetHeight(CodeHeight(#lines))
        self.flow:Show()
        return CodeHeight(#lines)
    end
    return p
end

local BUTTON_TEXT = {
    new = "Add", outdated = "Update", same = "Remove",
    taken = "Name taken", unknown = "Unknown spell", needspell = "Needs spell", toolong = "Too long", full = "No free slot",
}

---------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------

local function RibbonHeight()
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Legacy-Challenge-Cards-Ribbon-Brown")
    return info and info.height or 40
end

-- how a card is laid out: icon, ribbon with the name, description and button on
-- the left, the code panel on the right; the taller of the two decides the height
local function Layout(data)
    if data.header then return { height = 34 } end
    if data.layout then return data.layout end
    local m = window.measure
    m:SetWidth(DescW())
    m:SetText(DescOf(data.macro))
    local descH = m:GetStringHeight()
    if type(descH) ~= "number" or descH < 1 then descH = 12 end
    local lines = CodeLines(MacroFlow(data.macro))
    local left = 7 + 28 + 6 + descH + 12
    if Eval(data.group, data.macro) == "needspell" then left = left + 16 end
    data.layout = {
        descH = descH, lines = lines,
        height = math.max(CARD_H, left, CodeHeight(#lines) + 16),
    }
    return data.layout
end

-- a section heading between the cards
local function InitHeader(frame, data)
    if not frame.label then
        frame.label = Text(frame, "OVERLAY", "GameFontNormalLarge", "GameFontNormal")
        frame.label:SetPoint("LEFT", 10, -3)
        frame.line = frame:CreateTexture(nil, "ARTWORK")
        frame.line:SetHeight(1)
        frame.line:SetPoint("LEFT", frame.label, "RIGHT", 8, 0)
        frame.line:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
        frame.line:SetColorTexture(0.6, 0.45, 0.2, 0.5)
    end
    frame.label:SetText(data.header)
end

local function InitCard(card, data)
    if not card.ribbon then
        card.bg = card:CreateTexture(nil, "BACKGROUND")
        card.bg:SetAllPoints()
        card.ribbon = card:CreateTexture(nil, "ARTWORK")
        card.ribbon:SetPoint("TOPLEFT", ICON_W + 2, -7)
        card.ribbon:SetPoint("TOPRIGHT", card, "TOPLEFT", LEFT_W, -7)
        card.ribbon:SetHeight(28)
        card.compactRibbon = true   -- keep the 24 px height whatever the atlas says

        card.iconHolder = CreateFrame("Frame", nil, card)
        card.iconHolder:SetSize(54, 54)
        card.iconHolder:SetPoint("LEFT", 8, 0)
        card.icon = card.iconHolder:CreateTexture(nil, "ARTWORK")
        card.icon:SetSize(44, 44)
        card.icon:SetPoint("CENTER")
        if card.iconHolder.CreateMaskTexture and HasAtlas("UI-Frame-IconMask") then
            local mask = card.iconHolder:CreateMaskTexture()
            mask:SetAtlas("UI-Frame-IconMask")
            mask:SetAllPoints(card.icon)
            card.icon:AddMaskTexture(mask)
        end
        -- paired macros ("Shred (Ravage)"): the everyday spell is the big icon, the rarer one a
        -- small badge on its lower right corner, in the same shape (mask and frame) as the big one
        card.badge = card.iconHolder:CreateTexture(nil, "OVERLAY", nil, 1)
        card.badge:SetSize(20, 20)
        card.badge:SetPoint("BOTTOMRIGHT", card.iconHolder, "BOTTOMRIGHT", 1, -1)
        if card.iconHolder.CreateMaskTexture and HasAtlas("UI-Frame-IconMask") then
            local shape = card.iconHolder:CreateMaskTexture()
            shape:SetAtlas("UI-Frame-IconMask")
            shape:SetAllPoints(card.badge)
            card.badge:AddMaskTexture(shape)
        end
        card.badgeRing = card.iconHolder:CreateTexture(nil, "OVERLAY", nil, 2)
        card.badgeRing:SetPoint("CENTER", card.badge, "CENTER")
        Atlas(card.badgeRing, "Legacy-Tree-Frame-icon-frame", true)
        card.badgeRing:SetSize(25, 25)
        card.badgeRing:Hide()
        card.badge:Hide()
        card.iconFrame = card.iconHolder:CreateTexture(nil, "OVERLAY")
        card.iconFrame:SetPoint("CENTER")
        Atlas(card.iconFrame, "Legacy-Tree-Frame-icon-frame", true)
        card.iconFrame:SetSize(56, 56)

        card.label = Text(card, "OVERLAY", "GameFontHighlightLarge")
        do   -- bold: the same face with an outline, a little smaller than before
            local face = card.label:GetFont()
            if type(face) == "string" then card.label:SetFont(face, 15, "OUTLINE") end
        end
        card.label:SetPoint("LEFT", card.ribbon, "LEFT", 12, 0)
        -- instead of the dark ribbon: a thin line under the name that fades to the right
        card.rule = card:CreateTexture(nil, "ARTWORK")
        card.rule:SetHeight(2)
        card.rule:SetPoint("TOPLEFT", card.ribbon, "BOTTOMLEFT", 8, 0)
        card.rule:SetPoint("TOPRIGHT", card.ribbon, "BOTTOMRIGHT", -8, 0)
        card.rule:SetColorTexture(1, 1, 1, 1)
        card.label:SetPoint("RIGHT", card.ribbon, "RIGHT", -34, 0)
        card.label:SetJustifyH("LEFT")
        card.label:SetWordWrap(false)
        -- the eye: show or hide this macro's name on the action bar (crossed out = no name)
        card.eye = CreateFrame("Button", nil, card)
        card.eye:SetSize(24, 24)
        card.eye:SetPoint("RIGHT", card.ribbon, "RIGHT", -8, 0)
        card.eye.icon = card.eye:CreateTexture(nil, "ARTWORK")
        card.eye.icon:SetAllPoints()
        card.eye.icon:SetTexture("Interface\\AddOns\\MacroBuddy\\eye_on.tga")
        card.eye:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        card.eye.card = card
        card.eye:SetScript("OnClick", function(self)
            local d = self.card.data
            if not d then return end
            local name = d.macro.name
            -- three states: follow the setting, always show, always hide
            local setting = MacroBuddyDB.hideNames and "hidden" or "shown"
            local modes = {
                { "default", "Follow global setting (" .. setting .. ")" },
                { "show", "Always show the name" },
                { "hide", "Always hide the name" },
            }
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(self, function(_, root)
                    root:CreateTitle("Name on the action bar")
                    for _, m in ipairs(modes) do
                        root:CreateRadio(m[2], function() return ns.NameMode(name) == m[1] end,
                            function() ns.SetNameMode(name, m[1]) end)
                    end
                end)
            else   -- no menu: the next state
                for i, m in ipairs(modes) do
                    if m[1] == ns.NameMode(name) then ns.SetNameMode(name, modes[i % #modes + 1][1]); break end
                end
            end
        end)
        card.desc = Text(card, "OVERLAY", "GameFontHighlight")
        card.desc:SetPoint("TOPLEFT", card.ribbon, "BOTTOMLEFT", 12, -6)
        card.desc:SetWidth(DescW())
        card.desc:SetJustifyH("LEFT")
        card.desc:SetJustifyV("TOP")

        -- the icon is a button: click = run the macro (a live test, even before you
        -- add it), drag = pick the macro up for an action bar (once it is added)
        local ok, run = pcall(CreateFrame, "Button", nil, card, "SecureActionButtonTemplate")
        if not ok or not run then run = CreateFrame("Button", nil, card) end
        card.run = run
        run:SetAllPoints(card.iconHolder)
        -- the click runs the macro on release only (never on the press, even with "cast on
        -- key down"), so a drag can't cast it
        run:RegisterForClicks("AnyUp")
        run:SetAttribute("useOnKeyDown", false)
        run:RegisterForDrag("LeftButton")
        run.hl = run:CreateTexture(nil, "HIGHLIGHT")
        run.hl:SetPoint("CENTER")
        run.hl:SetSize(44, 44)
        run.hl:SetColorTexture(1, 1, 1, 0.22)
        run.card = card
        run:SetScript("OnDragStart", function(self)
            local d = self.card.data
            if InCombatLockdown() or not d then return end
            self:SetAttribute("type", nil)   -- disarmed until the mouse is released
            -- only a macro that can be written (not one that needs a spell, nor a name of your own macro)
            local state, _, why = ns.Evaluate(d.group, d.macro)
            if state ~= "new" and state ~= "outdated" and state ~= "same" then
                if state ~= "needspell" and why then ns.Print(d.macro.name .. ": " .. why .. ".") end
                return
            end
            local index = ns.FindMacro(d.macro.name)
            if not (index and index > 0) then
                ns.AddOne(d.group, d.macro)      -- made now; it is removed again if it lands on no bar
                index = ns.FindMacro(d.macro.name)
            end
            if index and index > 0 and PickupMacro then PickupMacro(index) end
        end)

        -- hover: what the macro is, before you click or drag it
        run:SetScript("OnEnter", function(self)
            local d = self.card.data
            if not d or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(d.macro.name, 1, 1, 1)
            GameTooltip:AddLine("Click: run it.", GOLD[1], GOLD[2], GOLD[3])
            GameTooltip:AddLine("Drag: onto an action bar.", GOLD[1], GOLD[2], GOLD[3])
            GameTooltip:Show()
        end)
        run:SetScript("OnLeave", HideTooltip)
        run:SetScript("OnMouseUp", function(self)
            C_Timer.After(0.3, function()
                if not InCombatLockdown() then self:SetAttribute("type", "macro") end
            end)
        end)

        card.button = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
        card.button:SetSize(BTN_W, 24)
        card.button:SetPoint("BOTTOMRIGHT", card, "BOTTOMLEFT", LEFT_W - 4, 9)
        card.button.card = card
        card.button:SetScript("OnClick", function(self)
            local d = self.card.data
            if not d then return end
            if ns.Evaluate(d.group, d.macro) == "same" then ns.RemoveOne(d.group, d.macro)
            else ns.AddOne(d.group, d.macro) end
        end)

        -- red line: which spell is missing
        card.needs = Text(card, "OVERLAY", "GameFontNormal")
        card.needs:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", ICON_W + 10, 10)
        card.needs:SetWidth(LEFT_W - ICON_W - BTN_W - 20)
        card.needs:SetJustifyH("LEFT")
        card.needs:SetWordWrap(false)

        card.code = CodePanel(card)
        card.code:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -7)
        card.code:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, 7)
        card.code:SetWidth(CODE_W)
    end
    card.data = data
    local g, macro = data.group, data.macro
    local layout = Layout(data)
    local state, body, why = Eval(g, macro)
    local added = IsAdded(state)
    SetCardState(card, added, not g.perChar)
    local second = macro.icon2 and ns.SpellTexture(macro.icon2)
    card.badge:SetShown(second and true or false)
    card.badgeRing:SetShown(second and true or false)
    if second then
        card.badge:SetTexture(IconOf(macro))   -- the stealth opener, small
        card.icon:SetTexture(second)           -- the everyday spell, big
    else
        card.icon:SetTexture(IconOf(macro))
    end
    local needsSpell = state == "needspell"
    card.icon:SetDesaturated(needsSpell)                    -- grey: not usable until you learn the spell
    card.needs:SetShown(needsSpell)
    card.needs:SetText(needsSpell and ("|cffff4040" .. (why or "needs a spell") .. "|r") or "")
    card.label:SetText(macro.name)
    card.desc:SetWidth(DescW())
    card.desc:SetText(DescOf(macro))
    card.desc:SetHeight(layout.descH)
    DrawCode(card.code, layout.lines, added)
    -- what a click on the icon runs: the macro as it would be written now
    if not InCombatLockdown() and card.run.SetAttribute then
        card.run:SetAttribute("type", "macro")
        card.run:SetAttribute("macrotext", body or "")
    end
    -- the eye: open or crossed out = what the bar shows; dim = it follows the setting,
    -- bright = forced for this macro
    local hidden = ns.NameHidden(macro.name)
    card.eye.icon:SetTexture(hidden and "Interface\\AddOns\\MacroBuddy\\eye_off.tga"
        or "Interface\\AddOns\\MacroBuddy\\eye_on.tga")
    card.eye.icon:SetAlpha(ns.NameMode(macro.name) == "default" and 0.4 or 1)
    card.button:SetShown(not ns.Managed())   -- bar managed: the icon is the button (drag it onto a bar)
    card.button:SetText(BUTTON_TEXT[state] or state)
    card.button:SetEnabled(not InCombatLockdown() and (state == "new" or state == "outdated" or state == "same"))
end

---------------------------------------------------------------------------
-- A small picture with a frame (the menu on the left, the settings): an icon in the
-- cards' round-cornered mask and frame, a class circle as it is, or (round) a round
-- icon in the minimap button's ring. pic:Set(icon, class) changes it.
---------------------------------------------------------------------------

local function NewPic(parent, size, round)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    local shadow = holder:CreateTexture(nil, "BACKGROUND")
    shadow:SetPoint("TOPLEFT", -2, 1)
    shadow:SetPoint("BOTTOMRIGHT", 2, -3)
    shadow:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    shadow:SetVertexColor(0, 0, 0, 0.55)
    local t = holder:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    local mask = holder.CreateMaskTexture and holder:CreateMaskTexture()
    local masked, frame = false, nil
    if round then
        if mask then
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            mask:SetAllPoints(t)
            t:AddMaskTexture(mask)
        end
        -- the minimap button's ring, scaled to this size (button: icon 19 px, ring 53 px)
        local k = size / 19
        local ring = holder:CreateTexture(nil, "OVERLAY")
        ring:SetSize(53 * k, 53 * k)
        ring:SetPoint("TOPLEFT", t, "TOPLEFT", -6 * k, 5 * k)
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        shadow:Hide()
    else
        if mask and HasAtlas("UI-Frame-IconMask") then
            mask:SetAtlas("UI-Frame-IconMask")
            mask:SetAllPoints(t)
            masked = true
        end
        frame = holder:CreateTexture(nil, "OVERLAY")
        frame:SetPoint("CENTER")
        if Atlas(frame, "Legacy-Tree-Frame-icon-frame", true) then
            frame:SetSize(size * 56 / 44, size * 56 / 44)   -- the same proportion as on the cards
        end
    end
    function holder:Set(def, class)
        local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if coords then   -- a class circle: round already, no frame
            if masked then t:RemoveMaskTexture(mask) end
            t:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            t:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            if frame then frame:Hide() end
            return
        end
        t:SetTexture(def or QUESTION)
        if masked then
            t:SetTexCoord(0, 1, 0, 1)
            t:AddMaskTexture(mask)
        elseif not round then
            t:SetTexCoord(0.07, 0.93, 0.07, 0.93)   -- at least without the icon's dark edge
        end
        if frame then frame:Show() end
    end
    return holder
end

-- the picture of a macro group: its class circle, its own icon, else its first macro's
local function GroupPic(key)
    local g = ns.groups[key]
    if g.kind == "class" then return nil, g.class end
    if g.icon then return ns.ResolveIcon(g.icon) end
    return g.macros[1] and IconOf(g.macros[1])
end

---------------------------------------------------------------------------
-- Category list
---------------------------------------------------------------------------

local function CatButton(i)
    local b = catButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, window.cats)
    b:SetHeight(ROW_H)
    b.normal = b:CreateTexture(nil, "BACKGROUND")
    b.normal:SetAllPoints()
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetBlendMode("ADD")
    b.hl:SetAlpha(0.4)
    b.pic = NewPic(b, 17)
    b.pic:SetPoint("LEFT", 6, 0)
    b.text = Text(b, "OVERLAY", "Game15Font_Shadow", "GameFontNormal")
    b.text:SetPoint("LEFT", b.pic, "RIGHT", 8, 0)
    b.text:SetPoint("RIGHT", -34, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.count = Text(b, "OVERLAY", "GameFontHighlightSmall")
    b.count:SetPoint("RIGHT", -10, 0)
    b:SetScript("OnClick", function(self)
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        if self.onClick then self.onClick() end
    end)
    catButtons[i] = b
    return b
end

local function ClearSearch()
    if search == "" then return end
    search = ""
    if SearchBoxTemplate_ClearText then SearchBoxTemplate_ClearText(window.search) else window.search:SetText("") end
end

-- the menu: every macro group, then the Form Builder; each with its picture
local function Entries(keys)
    local list = {}
    for _, key in ipairs(keys) do
        local added, total = Count(key)
        local icon, class = GroupPic(key)
        list[#list + 1] = {
            text = ns.groups[key].label, count = added .. "/" .. total, icon = icon, class = class,
            selected = page == "macros" and search == "" and group == key,
            onClick = function() ClearSearch(); page, group = "macros", key end,
        }
    end
    if window.builderPanel then
        list[#list + 1] = {
            text = ns.BuilderLabel(), icon = ns.BuilderIcon(),
            count = #ns.BuilderMacros() .. "/" .. (ns.BUILDER_MAX or 8),
            selected = page == "builder",
            onClick = function() ClearSearch(); page = "builder" end,
        }
    end
    return list
end

local function RefreshCategories(keys)
    local y = -35
    local list = Entries(keys)
    for i, e in ipairs(list) do
        local b = CatButton(i)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", window.cats, "TOPLEFT", 8, y)
        b:SetPoint("TOPRIGHT", window.cats, "TOPRIGHT", -20, y)
        y = y - ROW_H - 1
        b.text:SetText(e.text)
        b.count:SetText(e.count or "")
        b.count:SetShown(e.count ~= nil)
        b.pic:Set(e.icon, e.class)
        Atlas(b.normal, e.selected and "Legacy-Challenge-Left-Sub-Tab-selected" or "Legacy-Challenge-Left-Sub-Tab", false,
            1, 0.82, 0, e.selected and 0.18 or 0)
        Atlas(b.hl, "Legacy-Challenge-Left-Sub-Tab-selected", false, 1, 0.82, 0, 0.12)
        b.onClick = function() e.onClick(); ns.OnChanged() end
        Color(b.text, e.selected and WHITE or GOLD)
        b:Show()
    end
    for i = #list + 1, #catButtons do catButtons[i]:Hide() end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

local function Refresh()
    wipe(evalNow)   -- a change brought us here: work every macro out again
    if not window or not window:IsShown() then return end
    local keys = VisibleGroups()
    if not group or not tContains(keys, group) then group = keys[1] end
    if search ~= "" then page = "macros" end
    if page == "builder" and not window.builderPanel then page = "macros" end
    local combat = InCombatLockdown()

    local onSettings = page == "settings"
    -- "New section" sits left of "New macro", on the Form Builder page only
    window.section:SetShown(page == "builder")
    window.hint:SetPoint("RIGHT", page == "builder" and window.section or window.action, "LEFT", -12, 0)
    window.settingsPage:SetShown(onSettings)
    window.cats:SetShown(not onSettings)
    window.divider:SetShown(not onSettings)
    window.action:SetShown(not onSettings)
    local selectedTab = onSettings and 2 or 1
    for i, tab in ipairs(window.tabs) do
        if tab.SetChecked then tab:SetChecked(i == selectedTab) end
    end
    if onSettings then
        window.cards:Hide()
        if window.builderPanel then window.builderPanel:Hide() end
        window.hint:SetText("")
        window.empty:Hide()
        return
    end

    RefreshCategories(keys)

    local onBuilder = page == "builder"
    window.cards:SetShown(page == "macros")
    if window.builderPanel then window.builderPanel:SetShown(onBuilder) end
    window.action:SetShown(page ~= "settings")

    if onBuilder then
        local n, max = #ns.BuilderMacros(), ns.BUILDER_MAX or 8
        window.action:SetText("New macro")
        window.action:SetEnabled(n < max)
        window.section:SetEnabled(#ns.BuilderSections() < ns.BUILDER_MAX_SECTIONS)
        window.hint:SetText("Drag spells into the slots (right-click empties), then drag the round icon to a bar.")
        window.empty:Hide()
        if ns.BuilderRefresh then ns.BuilderRefresh() end
        return
    end

    -- the cards: the selected group, or every match of the search
    wipe(shown)
    local added, addable = 0, 0
    for _, key in ipairs(search ~= "" and keys or { group }) do
        local g = ns.groups[key]
        for _, macro in ipairs(g.macros) do
            if Listed(g, macro) and (search == "" or Matches(macro)) then
                shown[#shown + 1] = { group = g, macro = macro }
                local state = Eval(g, macro)
                if IsAdded(state) then added = added + 1 end
                if state == "new" or state == "outdated" then addable = addable + 1 end
            end
        end
    end
    local listKey = search ~= "" and ("?" .. search) or group
    local keep = listKey == lastList
    lastList = listKey
    -- the cards, with a heading before each section (only when the group has more than one)
    local copy, sections, order = {}, {}, {}
    for _, d in ipairs(shown) do
        local s = d.macro.section or ""
        if not sections[s] then sections[s] = {}; order[#order + 1] = s end
        sections[s][#sections[s] + 1] = d
    end
    local headers = search == "" and #order > 1
    for _, s in ipairs(order) do
        if headers and s ~= "" then copy[#copy + 1] = { header = s } end
        for _, d in ipairs(sections[s]) do copy[#copy + 1] = d end
    end
    -- another class's (untested) macros: the note above the list, the list starts under it
    local untested = search == "" and ns.groups[group] and ns.groups[group].untested and true or false
    window.note:SetShown(untested)
    window.scroll:ClearAllPoints()
    window.scroll:SetPoint("TOPLEFT", 4, untested and -40 or -12)
    window.scroll:SetPoint("BOTTOMRIGHT", 0, 5)
    -- another list: release every card first, so no card of the old list stays behind
    if not keep and window.scroll.Flush then pcall(window.scroll.Flush, window.scroll) end
    window.scroll:SetDataProvider(CreateDataProvider(copy),
        keep and ScrollBoxConstants.RetainScrollPosition or ScrollBoxConstants.DiscardScrollPosition)

    window.empty:SetShown(#shown == 0)
    window.action:SetText("Add all (" .. addable .. ")")
    window.action:SetEnabled(not combat and addable > 0)
    window.action:SetShown(not ns.Managed())
    window.hint:SetText(ns.Managed() and "Drag a card's icon onto an action bar: the macro is made for you, and removed again when it is on no bar."
        or "Add a macro, then drag it from /macro onto your action bar.")
end

local function AddAll()
    if page == "builder" then
        if ns.BuilderNew then ns.BuilderNew() end
        return
    end
    if search == "" then ns.Make(group); return end
    for _, d in ipairs(shown) do
        local state = ns.Evaluate(d.group, d.macro)
        if state == "new" or state == "outdated" then ns.AddOne(d.group, d.macro) end
    end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

-- the Form Builder page sits where the cards are (classes with forms, or a preview)
local function MakeBuilderPanel()
    if window.builderPanel or not (ns.HasBuilder and ns.HasBuilder() and ns.CreateBuilderPanel) then return end
    local panel = ns.CreateBuilderPanel(window)
    panel:SetPoint("TOPLEFT", window.cards, "TOPLEFT", 4, -3)
    panel:SetPoint("BOTTOMRIGHT", window.cards, "BOTTOMRIGHT", 0, 5)
    window.builderPanel = panel
end

local function CreateWindow()
    local db = MacroBuddyDB
    local ok, frame = pcall(CreateFrame, "Frame", "MacroBuddyWindow", UIParent, "PortraitFrameTemplate")
    if not ok then frame = CreateFrame("Frame", "MacroBuddyWindow", UIParent) end
    window = frame
    window:SetSize(WIDTH, HEIGHT)
    window:EnableMouse(true)
    -- a normal game panel: opens at the top left and stacks beside the other panels
    -- (character, spellbook ...), the game moves it; no custom position
    if UIPanelWindows then
        -- extraWidth: the bookmark tabs stick out on the right and count as part of the window
        UIPanelWindows["MacroBuddyWindow"] = { area = "left", pushable = 1, whileDead = 1, extraWidth = 44 }
    end
    window:SetScript("OnShow", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
        Refresh()
    end)
    window:SetScript("OnHide", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
    end)

    pcall(function()
        if window.SetTitle then window:SetTitle("Macro Buddy")
        elseif window.TitleContainer then window.TitleContainer.TitleText:SetText("Macro Buddy") end
    end)
    pcall(function()
        if window.SetPortraitToAsset then window:SetPortraitToAsset(PORTRAIT)
        elseif window.PortraitContainer then window.PortraitContainer.portrait:SetTexture(PORTRAIT) end
    end)

    -- the Legacy Challenges background, under the window border
    local bg = window:CreateTexture(nil, "BACKGROUND", nil, -5)
    bg:SetPoint("TOPLEFT", 2, -21)
    bg:SetPoint("BOTTOMRIGHT", -2, 2)
    Atlas(bg, "Legacy-Challenge-BG", false, 0.06, 0.05, 0.04, 1)
    -- The background has a grey band at its top (Blizzard's search bar sits on it). Keep it
    -- behind the search box only: the right column gets the same picture without its top
    -- part, so the cards don't scroll up into grey.
    local BAND = 90
    local right = window:CreateTexture(nil, "BACKGROUND", nil, -4)
    right:SetPoint("TOPLEFT", window, "TOPLEFT", LIST_W + 4, -21)
    right:SetPoint("BOTTOMRIGHT", -2, 2)
    local cropped = Atlas(right, "Legacy-Challenge-BG", false) and pcall(function()
        local ulx, uly, llx, lly, urx = right:GetTexCoord()
        local w, h = WIDTH - 4, HEIGHT - 23          -- the size of the whole background
        local u = ulx + (urx - ulx) * ((LIST_W + 2) / w)
        local v = uly + (lly - uly) * (BAND / h)
        right:SetTexCoord(u, urx, v, lly)
    end)
    if not cropped then right:Hide() end

    -- left: search box and categories
    window.cats = CreateFrame("Frame", nil, window)
    window.cats:SetPoint("TOPLEFT", window, "TOPLEFT", 6, -(TOP + 8))
    window.cats:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 6, BOTTOM)
    window.cats:SetWidth(LIST_W)
    local sok, box = pcall(CreateFrame, "EditBox", nil, window.cats, "SearchBoxTemplate")
    if not sok then box = CreateFrame("EditBox", nil, window.cats, "InputBoxTemplate") end
    window.search = box
    box:SetHeight(20)
    box:SetPoint("TOPLEFT", 13, -8)
    box:SetPoint("TOPRIGHT", -12, -8)
    box:SetAutoFocus(false)
    box:SetScript("OnTextChanged", function(self, user)
        if SearchBoxTemplate_OnTextChanged then SearchBoxTemplate_OnTextChanged(self) end
        search = strtrim(self:GetText() or ""):lower()
        Refresh()
    end)


    local divider = window:CreateTexture(nil, "ARTWORK")
    window.divider = divider
    divider:SetSize(12, HEIGHT - TOP - BOTTOM + 4)
    divider:SetPoint("TOPLEFT", window, "TOPLEFT", LIST_W - 2, -TOP)
    Atlas(divider, "Legacy-Tree-Frame-divider-Vertical", false, 0.35, 0.25, 0.1, 0.6)
    if not HasAtlas("Legacy-Tree-Frame-divider-Vertical") then divider:SetWidth(1) end
    -- the window template's grey streaks under the title: only behind the search box, not over
    -- the cards on the right (they scroll up into it)
    local streaks = window.TopTileStreaks
    if type(streaks) == "table" and streaks.ClearAllPoints then
        streaks:ClearAllPoints()
        streaks:SetPoint("TOPLEFT", window, "TOPLEFT", 6, -21)
        streaks:SetPoint("TOPRIGHT", window, "TOPLEFT", LIST_W + 2, -21)
    end

    -- right: the cards
    window.cards = CreateFrame("Frame", nil, window)
    window.cards:SetPoint("TOPLEFT", window, "TOPLEFT", PANE_X, -TOP)
    window.cards:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -30, BOTTOM)
    window.scroll = CreateFrame("Frame", nil, window.cards, "WowScrollBoxList")
    window.scroll:SetPoint("TOPLEFT", 4, -12)
    window.scroll:SetPoint("BOTTOMRIGHT", 0, 5)
    -- another class's macros: a low note above the list (it stays there while the list scrolls)
    -- that nobody has tried them in game yet
    local note = CreateFrame("Frame", nil, window.cards)
    window.note = note
    note:SetHeight(24)
    note:SetPoint("TOPLEFT", 4, -10)
    note:SetPoint("TOPRIGHT", -2, -10)
    note.bg = note:CreateTexture(nil, "BACKGROUND")
    note.bg:SetAllPoints()
    note.bg:SetColorTexture(0.42, 0.1, 0.07, 0.45)
    note.text = Text(note, "OVERLAY", "GameFontHighlightSmall")
    note.text:SetPoint("LEFT", 12, 0)
    note.text:SetPoint("RIGHT", -12, 0)
    note.text:SetJustifyH("LEFT")
    note.text:SetWordWrap(false)
    note.text:SetTextColor(1, 0.72, 0.62)
    note.text:SetText("Written by AI and not tested in game yet (no character of this class). Spotted a problem? Tell us in the CurseForge comments.")
    note:Hide()
    window.scrollBar = CreateFrame("EventFrame", nil, window.cards, "MinimalScrollBar")
    window.scrollBar:SetPoint("TOPLEFT", window.scroll, "TOPRIGHT", 8, -5)
    window.scrollBar:SetPoint("BOTTOMLEFT", window.scroll, "BOTTOMRIGHT", 8, 1)
    local view = CreateScrollBoxListLinearView(0, 0, 0, 0, CARD_GAP)
    view:SetElementExtentCalculator(function(_, data) return Layout(data).height end)
    view:SetElementFactory(function(factory, data)
        if data.header then
            factory("Button", InitHeader)   -- a different template: its frames never mix with the cards'
        else
            factory("Frame", InitCard)
        end
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(window.scroll, window.scrollBar, view)
    if ScrollUtil.AddManagedScrollBarVisibilityBehavior then
        ScrollUtil.AddManagedScrollBarVisibilityBehavior(window.scroll, window.scrollBar)
    end
    -- measures descriptions (the cards grow with them)
    window.measure = Text(window, "OVERLAY", "GameFontHighlight")
    window.measure:SetWidth(DescW())
    window.measure:SetAlpha(0)
    window.empty = Text(window.cards, "OVERLAY", "GameFontNormal")
    window.empty:SetPoint("TOP", 0, -60)
    window.empty:SetText("No macros found.")

    MakeBuilderPanel()

    -- bottom: Settings, hint, Add all / New macro
    -- the settings page covers the list and the cards
    window.settingsPage = CreateFrame("Frame", nil, window)
    window.settingsPage:SetPoint("TOPLEFT", window, "TOPLEFT", 10, -TOP)
    window.settingsPage:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -10, BOTTOM)
    window.settingsPage:Hide()
    ns.BuildOptions(window.settingsPage)

    -- bookmark tabs on the right edge, like the Professions window
    local function SideTab(index, icon, onClick)
        local ok, tab = pcall(CreateFrame, "Frame", nil, window, "LargeSideTabButtonTemplate")
        if not ok or not tab then tab = CreateFrame("Button", nil, window) tab:SetSize(43, 50) end
        if index == 1 then
            tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -60)
        else
            tab:SetPoint("TOPLEFT", window.tabs[index - 1], "BOTTOMLEFT", 0, -2)
        end
        if type(tab.Icon) == "table" then
            tab.Icon:SetTexture(icon)
            if tab.SetFillToInterior then tab:SetFillToInterior(true) end
        end
        if tab.SetCustomOnMouseUpHandler then
            tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
                if button == "LeftButton" and upInside then onClick() end
            end)
        else
            tab:SetScript("OnClick", onClick)
        end
        window.tabs[index] = tab
    end
    window.tabs = {}
    SideTab(1, "Interface\\Icons\\INV_Misc_Book_09", function() ns.ShowPage("macros") end)
    SideTab(2, "Interface\\Icons\\Trade_Engineering", function() ns.ShowPage("settings") end)

    window.action = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    window.action:SetSize(140, 24)
    window.action:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -30, 10)
    window.action:SetScript("OnClick", AddAll)
    window.addAll = window.action

    window.section = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    window.section:SetSize(120, 24)
    window.section:SetPoint("RIGHT", window.action, "LEFT", -8, 0)
    window.section:SetText("New section")
    window.section:SetScript("OnClick", function() if ns.BuilderNewSection then ns.BuilderNewSection() end end)
    window.section:Hide()

    window.hint = Text(window, "OVERLAY", "GameFontHighlightSmall")
    window.hint:SetPoint("LEFT", window, "BOTTOMLEFT", PANE_X + 4, 22)
    window.hint:SetPoint("RIGHT", window.action, "LEFT", -12, 0)
    window.hint:SetJustifyH("LEFT")
    Color(window.hint, GRAY)

    window:Hide()
end

-- show / hide through the game's panel manager (so it sits like the other windows)
local function SetWindowShown(show)
    if not window then CreateWindow() end
    if show == window:IsShown() then return end
    local fn = show and ShowUIPanel or HideUIPanel
    if not (fn and pcall(fn, window)) then window:SetShown(show) end
end

function ns.ToggleWindow()
    if not window then CreateWindow() end
    SetWindowShown(not window:IsShown())
end

-- /mab builder: the window, on the Form Builder page
-- /mab builder <class>: the page as another class sees it (a preview, writes nothing)
function ns.PreviewBuilder(class)
    if not ns.BuilderPreview(class) then
        ns.Print("no builder for " .. tostring(class) .. ". Try: " .. table.concat(ns.BuilderClasses(), ", "))
        return
    end
    if not window then CreateWindow() end
    MakeBuilderPanel()
    if not window.builderPanel then return end
    ClearSearch()
    page = "builder"
    SetWindowShown(true)
    Refresh()
    if window.builderPanel:IsShown() and ns.BuilderRefresh then ns.BuilderRefresh() end
end

function ns.ToggleBuilder()
    if ns.BuilderPreview then ns.BuilderPreview(nil) end   -- a preview ends: your own builder again
    if not (ns.HasBuilder and ns.HasBuilder()) then ns.Print("your class has no forms or stances for the Form Builder."); return end
    if not window then CreateWindow() end
    if window:IsShown() and page == "builder" then
        SetWindowShown(false)
    else
        ClearSearch()
        page = "builder"
        SetWindowShown(true)
        Refresh()
    end
end

-- open the window on a page: "macros", "builder" or "settings"
function ns.ShowPage(p)
    if not window then CreateWindow() end
    ClearSearch()
    page = p
    SetWindowShown(true)
    Refresh()
end

ns.OnChanged = Refresh

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
-- a spell learned, the bags changed: what the cards show may be different now (once, a moment
-- later: these come in bursts)
local later = false
local function RefreshSoon()
    if later or not (window and window:IsShown()) then return end
    later = true
    C_Timer.After(0.5, function() later = false; Refresh() end)
end
pcall(f.RegisterEvent, f, "SPELLS_CHANGED")
pcall(f.RegisterEvent, f, "BAG_UPDATE_DELAYED")
f:SetScript("OnEvent", function(_, event)
    if event == "SPELLS_CHANGED" or event == "BAG_UPDATE_DELAYED" then RefreshSoon() else Refresh() end
end)

-- Settings > AddOns > Macro Buddy
local settingsCategory

function ns.OpenSettings() ns.ShowPage("settings") end

-- the options, built on a frame: the window's Settings page. Cards with a small picture by
-- each title and option; on the right the Categories: which groups the list shows.
local function BuildOptions(panel)
    local db = MacroBuddyDB
    local DESC = { 0.88, 0.8, 0.64 }   -- the grey lines: a light parchment tone, readable on the cards
    local refreshers = {}
    local ROW, COL_W, GAP = 50, 510, 12
    local CELL_W, CELL_H = 160, 26

    -- a small picture, set in like the card icons: a soft shadow behind it, the rounded icon
    -- mask and the game's icon frame on top. def = a texture path / file ID; class = the
    -- game's class circle (already round: only the shadow); round = like the minimap button
    -- (round, with the minimap's gold tracking ring)
    local function Pic(parent, size, def, class, round)
        local pic = NewPic(parent, size, round)
        pic:Set(def, class)
        return pic
    end

    -- a Legacy card with a ribbon title (and a picture), rows below it: y = where the next row goes
    local function SettingsCard(title, icon, x, y, intro)
        local card = CreateFrame("Frame", nil, panel)
        card:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
        card:SetWidth(COL_W)
        card.bg = card:CreateTexture(nil, "BACKGROUND")
        card.bg:SetAllPoints()
        Atlas(card.bg, "Legacy-Challenge-Cards", false, 0.12, 0.09, 0.06, 0.95)
        card.ribbon = card:CreateTexture(nil, "ARTWORK")
        card.ribbon:SetPoint("TOPLEFT", 5, -4)
        card.ribbon:SetPoint("TOPRIGHT", -5, -4)
        card.ribbon:SetHeight(RibbonHeight())
        Atlas(card.ribbon, "Legacy-Challenge-Cards-Ribbon-Blue", true, 0.2, 0.3, 0.5, 0.8)
        local pic = Pic(card, 22, icon)
        pic:SetPoint("LEFT", card.ribbon, "LEFT", 16, -3)
        card.title = Text(card, "OVERLAY", "GameFontHighlightLarge")
        card.title:SetPoint("LEFT", pic, "RIGHT", 8, 0)
        card.title:SetText(title)
        card.y = 4 + RibbonHeight() + 10
        if intro then
            local t = Text(card, "OVERLAY", "GameFontHighlightSmall")
            t:SetPoint("TOPLEFT", 18, -card.y)
            t:SetWidth(COL_W - 36)
            t:SetJustifyH("LEFT")
            Color(t, DESC)
            t:SetText(intro)
            card.y = card.y + 30
        end
        return card
    end

    -- a check box, a small picture, the name and a grey line under it
    local function Option(card, icon, label, desc, get, set, inset, round)
        local c = CreateFrame("CheckButton", nil, card, "UICheckButtonTemplate")
        c:SetSize(26, 26)
        c:SetPoint("TOPLEFT", 14, -card.y)
        c:SetHitRectInsets(0, -(COL_W - 60 - (inset or 0)), 0, -(ROW - 30))
        local pic = Pic(card, 20, icon, nil, round)
        pic:SetPoint("LEFT", c, "RIGHT", 6, 0)
        local l = Text(card, "OVERLAY", "GameFontHighlight")
        l:SetPoint("LEFT", pic, "RIGHT", 8, 0)
        l:SetPoint("RIGHT", card, "RIGHT", -(inset or 16), 0)
        l:SetJustifyH("LEFT")
        l:SetText(label)
        local d = Text(card, "OVERLAY", "GameFontHighlightSmall")
        d:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -3)
        d:SetPoint("RIGHT", card, "RIGHT", -(inset or 16), 0)
        d:SetJustifyH("LEFT")
        d:SetJustifyV("TOP")
        Color(d, DESC)
        d:SetText(desc)
        c:SetChecked(get())
        c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
        refreshers[#refreshers + 1] = function() c:SetChecked(get()) end
        card.y = card.y + ROW
        return c
    end

    local function Finish(card, footer)
        if footer then
            local f = Text(card, "OVERLAY", "GameFontHighlightSmall")
            f:SetPoint("TOPLEFT", 18, -(card.y + 2))
            f:SetWidth(COL_W - 36)
            f:SetJustifyH("LEFT")
            Color(f, DESC)
            f:SetText(footer)
            card.y = card.y + 34
        end
        card:SetHeight(card.y + 8)
        return card.y + 8
    end

    -- left column: the addon, then the action bars
    local left = SettingsCard("Macro Buddy", PORTRAIT, 6, 4)
    Option(left, PORTRAIT, "Minimap button", "Left click opens this window, right click switches Gather mode.",
        function() return not db.minimapHide end,
        function(v) db.minimapHide = not v; if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end end,
        nil, true)   -- drawn like the minimap button itself
    Option(left, "Interface\\Icons\\INV_Scroll_03", "New macros window",
        "When you learn a spell that makes a new or better macro, a small window lists it.",
        function() return db.newMacros and true or false end,
        function(v) db.newMacros = v; if ns.NewMacrosRefresh then ns.NewMacrosRefresh() end end)
    Option(left, "Interface\\Icons\\INV_Crate_01", "Delete macros that are no longer on the action bars",
        "Drag a card's icon onto a bar to make its macro; take it off every bar and it is deleted. Off: Add / Remove buttons on the cards.",
        function() return db.barManaged ~= false end,
        function(v) db.barManaged = v; if v and ns.SweepLater then ns.SweepLater() end; if ns.OnChanged then ns.OnChanged() end end)
    local leftH = Finish(left)

    local bars = SettingsCard("Action bars", "Interface\\Icons\\INV_Misc_PocketWatch_01", 6, 4 + leftH + GAP)
    local hideNames = Option(bars, "Interface\\AddOns\\MacroBuddy\\eye_off.tga", "Hide macro names on bars",
        "The default for every macro (a dim eye on its card). Click a card's eye to always show or always hide one (a bright eye).",
        function() return db.hideNames and true or false end,
        function(v) ns.SetHideNamesDefault(v) end, 140)
    local apply = CreateFrame("Button", nil, bars, "UIPanelButtonTemplate")
    local level = bars:GetFrameLevel()
    if type(level) == "number" then apply:SetFrameLevel(level + 5) end
    apply:SetSize(110, 22)
    apply:SetPoint("TOPRIGHT", bars, "TOPLEFT", COL_W - 14, -(bars.y - ROW + 4))
    -- clears every forced eye: all macros follow the setting again
    -- the first click asks ("Sure?"), the second resets; unanswered, it goes back after a moment
    local armed, ask = false, 0
    local function ShowCount()
        armed = false
        local n = ns.ForcedNames()
        apply:SetText(n > 0 and ("Reset eyes (" .. n .. ")") or "Reset eyes")
        apply:SetEnabled(n > 0)
    end
    ShowCount()
    refreshers[#refreshers + 1] = ShowCount
    apply:SetScript("OnClick", function()
        if not armed then
            armed = true
            apply:SetText("Sure?")
            ask = ask + 1
            local mine = ask
            C_Timer.After(4, function() if armed and ask == mine then ShowCount() end end)
            return
        end
        ns.ClearNameModes()
        for _, fn in ipairs(refreshers) do fn() end
    end)
    apply:SetScript("OnHide", ShowCount)
    Option(bars, "Interface\\Icons\\INV_Misc_PocketWatch_01", "Hold to keep casting",
        "A held key fires its action again after the global cooldown: hold Prowl or Dash to shift, then cast.",
        HoldCasting,
        function(v)
            if not ns.SetHoldCasting(v) then
                for _, fn in ipairs(refreshers) do fn() end
            end
        end)
    Finish(bars)

    -- right column: the categories, in three kinds, a grid of small check boxes
    local cats = SettingsCard("Categories", "Interface\\Icons\\INV_Misc_Book_09", 6 + COL_W + GAP, 4,
        "Which groups the list shows. Your class and your professions are on by default; another class's macros are there to look at.")
    local function Heading(text)
        local h = Text(cats, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", 18, -cats.y)
        h:SetText(text)
        cats.y = cats.y + 20
    end
    local function Cell(key, n)
        local g = ns.groups[key]
        local col, row = (n - 1) % 3, math.floor((n - 1) / 3)
        local c = CreateFrame("CheckButton", nil, cats, "UICheckButtonTemplate")
        c:SetSize(22, 22)
        c:SetPoint("TOPLEFT", 14 + col * CELL_W, -(cats.y + row * CELL_H))
        c:SetHitRectInsets(0, -(CELL_W - 30), 0, 0)
        local first
        for _, m in ipairs(g.macros) do first = first or m end
        local icon = g.icon and ns.ResolveIcon(g.icon) or (first and IconOf(first))
        local pic = Pic(cats, 18, icon, g.kind == "class" and g.class)
        pic:SetPoint("LEFT", c, "RIGHT", 4, 0)
        local l = Text(cats, "OVERLAY", "GameFontHighlight")
        l:SetPoint("LEFT", pic, "RIGHT", 6, 0)
        l:SetText(g.label)
        local cc = g.kind == "class" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class]
        if cc then l:SetTextColor(cc.r, cc.g, cc.b) end
        c:SetChecked(ns.GroupShown(key))
        c:SetScript("OnClick", function(self) ns.SetGroupShown(key, self:GetChecked() and true or false) end)
        refreshers[#refreshers + 1] = function() c:SetChecked(ns.GroupShown(key)) end
    end
    local function Grid(title, keep)
        local keys = {}
        for _, key in ipairs(ns.groupOrder) do
            local g = ns.groups[key]
            if g and keep(g, key) then keys[#keys + 1] = key end
        end
        if #keys == 0 then return end
        Heading(title)
        for n, key in ipairs(keys) do Cell(key, n) end
        cats.y = cats.y + math.ceil(#keys / 3) * CELL_H + 8
    end
    Grid("For everyone", function(g, key) return not g.kind and (key ~= "custom" or #g.macros > 0) end)
    Grid("Classes", function(g) return g.kind == "class" end)
    Grid("Professions", function(g) return g.kind == "profession" end)
    Finish(cats)

    -- the game's settings can change outside this page: read them again when it opens
    panel:HookScript("OnShow", function()
        for _, fn in ipairs(refreshers) do fn() end
    end)
end
ns.BuildOptions = BuildOptions

local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = CreateFrame("Frame")
    panel.name = "Macro Buddy"
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Macro Buddy")
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(200, 26)
    open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14)
    open:SetText("Open Macro Buddy")
    open:SetScript("OnClick", function()
        if HideUIPanel and SettingsPanel then HideUIPanel(SettingsPanel) end
        ns.ShowPage("macros")
    end)
    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)
    note:SetText("The settings are in the Macro Buddy window (the Settings tab on its right edge).")
    settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, "Macro Buddy")
    Settings.RegisterAddOnCategory(settingsCategory)
end
ns.RegisterSettings = RegisterSettings

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function() pcall(RegisterSettings) end)
