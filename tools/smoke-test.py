#!/usr/bin/env python3
"""Smoke test without the game: runs the addon in a mocked WoW API (lupa)
and prints every macro /mab make would create for a druid.

    pip install lupa
    python3 tools/smoke-test.py
"""
import os
from lupa import LuaRuntime

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

MOCK = r'''
NAMES = {[774]="Rejuvenation",[8936]="Regrowth",[5185]="Healing Touch",[18562]="Swiftmend",
  [29166]="Innervate",[2782]="Remove Curse",[2893]="Abolish Poison",[8946]="Cure Poison",
  [1126]="Mark of the Wild",[467]="Thorns",[20484]="Rebirth",[339]="Entangling Roots",
  [768]="Cat Form",[9634]="Dire Bear Form",[5487]="Bear Form",[5215]="Prowl",[1850]="Dash",
  [24858]="Moonkin Form",[1066]="Aquatic Form",[783]="Travel Form",[6785]="Ravage",
  [5221]="Shred",[9005]="Pounce",[1082]="Claw",[1822]="Rake",[2383]="Find Herbs"}
KNOWN = {[5487]=true}
C_Spell = {GetSpellName=function(id) return NAMES[id] end, GetSpellTexture=function(id) return type(id) == "number" and 1000+id or nil end}
NOT_KNOWN = {[9634]=true}
C_SpellBook = {IsSpellKnown=function(id) if KNOWN[id] then return true end return NAMES[id] ~= nil and not NOT_KNOWN[id] end}
MACROS = {}
CV = {groundEffectDensity="64", groundEffectDist="70", autoLootDefault="0", SoftTargetInteract="0"}
TRACK = {{name="Find Herbs", spell=2383, active=false}, {name="Find Minerals", spell=2580, active=true}}
C_Minimap = {
  GetNumTrackingTypes = function() return #TRACK end,
  GetTrackingInfo = function(i) local t = TRACK[i]; return {name=t.name, active=t.active, spellID=t.spell} end,
  SetTracking = function(i, on)
    if on then for _, t in ipairs(TRACK) do t.active = false end end   -- Forever: one tracker at a time
    TRACK[i].active = on
  end,
}
function GetBindingKey() return "F" end
Settings = {RegisterCanvasLayoutCategory = function() return {GetID = function() return 1 end} end,
            RegisterAddOnCategory = function() end, OpenToCategory = function() end}
C_CVar = {GetCVar=function(n) return CV[n] end, SetCVar=function(n,v) CV[n]=v end}
function GetMacroIndexByName(n) for i,m in pairs(MACROS) do if m.name==n then return i end end return 0 end
function GetMacroInfo(i) local m=MACROS[i]; if m then return m.name,m.icon,m.body end end
function EditMacro(i,n,ic,b) local pc = MACROS[i] and MACROS[i].pc; MACROS[i]={name=n,icon=ic,body=b,pc=pc} end
function GetNumMacros() local g, c = 0, 0; for _, m in pairs(MACROS) do if m.pc then c = c + 1 else g = g + 1 end end; return g, c end
Constants = {MacroConsts = {MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 60}}
function CreateMacro(n,ic,b,pc) MACROS[#MACROS+1]={name=n,icon=ic,body=b,pc=pc} end
function DeleteMacro(i) MACROS[i]=nil end
function InCombatLockdown() return false end
function GetNumShapeshiftForms() return 3 end
function GetShapeshiftFormInfo(i) return 0, false, true, ({5487, 768, 783})[i] end
CURSOR = {"spell", 1, "spell", 774}
function GetCursorInfo() return CURSOR[1], CURSOR[2], CURSOR[3], CURSOR[4] end
BARS = {}
function GetActionInfo(slot) local b = BARS[slot]; if type(b) == "table" then return b[1], b[2], b[3] elseif b then return "macro", b end end
function GetActionText(slot) local b = BARS[slot]; local m = type(b) == "number" and MACROS[b]; return m and m.name end
function SecureCmdOptionParse(s) local cond, rest = s:match("^%[([^%]]*)%]%s*(.*)$"); if cond == "nope" then return nil end return rest or s end
function PickupMacro(i) CURSOR = {"macro", i} end
function ClearCursor() end
function UnitClass() return "Druid","DRUID" end
function strtrim(s) if type(s) ~= "string" then return "" end return (s:gsub("^%s+",""):gsub("%s+$","")) end   -- a mock GetText returns the frame
C_Timer = {After=function() end}
C_Texture = {GetAtlasInfo=function(name) return {width=10, height=10} end}   -- every atlas exists
-- ScrollBox: SetDataProvider runs the element initializer on a fresh frame per element
function CreateScrollBoxListLinearView()
  local v = {}
  function v:SetElementExtent() end
  function v:SetElementInitializer(_, fn) self.init = fn end
  function v:SetElementFactory(fn) self.factory = fn end
  function v:SetElementExtentCalculator(fn) self.calc = fn end
  return v
end
ScrollUtil = {InitScrollBoxListWithScrollBar = function(box, bar, view)
  box.SetDataProvider = function(self, dp)
    local list = {}
    if view.calc then CARDS = list else ROWS = list end   -- cards vs the My Macros rows
    for i, d in ipairs(dp.items) do
      if d.header then
        assert(view.calc(i, d) == 34, "header height")
        local init
        view.factory(function(_, fn) init = fn end, d)
        init(CreateFrame("Button"), d)
      else
        if view.calc then assert(view.calc(i, d) >= 78, "card height") end
        local c = CreateFrame("Frame")
        if view.factory then view.factory(function(_, fn) view.init = fn end, d) end
        view.init(c, d); list[#list + 1] = c
      end
    end
  end
end}
function CreateDataProvider(t) return {items = t} end
ScrollBoxConstants = {RetainScrollPosition = 1, DiscardScrollPosition = 2}
-- any frame method (CamelCase) works and returns the frame; other fields are nil
-- like on a real frame; scripts are kept
local proxy = {}
proxy.__index = function(t, k)
  if k == "Text" then return setmetatable({}, proxy) end   -- CheckButton.Text is a fontstring
  if type(k) == "string" and k:match("^%l") then return nil end
  return function(self) return self end
end
function CreateFrame(_, name)
  local f = setmetatable({scripts = {}}, proxy)
  if name then _G[name] = f end
  function f:SetScript(script, fn) f.scripts[script] = fn; if script == "OnEvent" then f.fn = fn end end
  FRAME = FRAME or f
  return f
end
UIPanelWindows = {}
UIParent = CreateFrame(); GameTooltip = CreateFrame(); FRAME = nil
Minimap = CreateFrame()
function Minimap:GetWidth() return 140 end
function Minimap:GetHeight() return 140 end
function Minimap:GetCenter() return 100, 100 end
function Minimap:GetEffectiveScale() return 1 end
function GetCursorPosition() return 100, 200 end
FRAME = nil   -- the first frame the addon creates receives ADDON_LOADED
UISpecialFrames = {}
function tinsert(t, v) t[#t + 1] = v end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
SlashCmdList = {}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
-- a player macro with a taken name (must stay)
CreateMacro("Thorns", 134400, "/say my own thorns", true)
'''

lua = LuaRuntime()
lua.execute(MOCK)
ns = lua.table()
lua.globals().ns_ = ns
run = lua.eval("function(src, name, ns) return assert(load(src, '@' .. name, 't', _G))('MacroBuddy', ns) end")
lua.execute(r"""
  -- bags: 3 foods, 2 drinks, a health potion (too high a level) and a good one
  BAGS = { [0] = {5001, 5002, 5003, 6001, 6002, 7001, 7002, 7003, 9999} }
  ITEMS = {
    [5001] = {class = 0, sub = 5, level = 1,  text = "Restores 61 health over 18 sec. Must remain seated while eating."},
    [5002] = {class = 0, sub = 5, level = 5,  text = "Restores 1,235 health over 30 sec. Must remain seated while eating."},
    [5003] = {class = 0, sub = 5, level = 60, text = "Restores 9000 health over 30 sec."},
    [6001] = {class = 0, sub = 5, level = 1,  text = "Restores 151 mana over 18 sec."},
    [6002] = {class = 0, sub = 5, level = 5,  text = "Restores 900 health and 1000 mana over 30 sec."},
    [7001] = {class = 0, sub = 1, level = 1,  text = "Restores 70 to 90 health."},
    [7002] = {class = 0, sub = 1, level = 20, text = "Restores 400 to 600 health."},
    [7003] = {class = 0, sub = 1, level = 1,  text = "Restores 100 to 140 mana."},
    [9999] = {class = 15, sub = 0, level = 1, text = "Restores 99999 health."},
  }
  UnitLevel = function() return 12 end
  NUM_BAG_SLOTS = 4
  C_Container = {
    GetContainerNumSlots = function(b) return BAGS[b] and #BAGS[b] or 0 end,
    GetContainerItemID = function(b, s) return BAGS[b] and BAGS[b][s] end,
  }
  C_Item = {
    GetItemInfoInstant = function(id) local i = ITEMS[id]; if i then return id, "", "", "", 0, i.class, i.sub end end,
    GetItemInfo = function(id) local i = ITEMS[id]; if i then return "Item" .. id, "", 1, 1, i.level end end,
    GetItemSpell = function(id) if ITEMS[id] then return "Spell" .. id, id end end,
    GetItemIconByID = function(id) return 3000 + id end,
    GetItemNameByID = function(id) return "Item" .. id end,
  }
  C_Spell.GetSpellDescription = function(id) return ITEMS[id] and ITEMS[id].text end
""")
for f in ("Macros.lua", "MacroBuddy.lua", "Consumables.lua", "Bars.lua", "Gather.lua", "UI.lua", "Builder.lua", "NewMacros.lua", "Minimap.lua"):
    with open(os.path.join(ROOT, f), encoding="utf-8") as fh:
        run(fh.read(), f, ns)

lua.execute('FRAME.fn(nil, "ADDON_LOADED", "MacroBuddy")')
lua.execute('MacroBuddyDB.barManaged = false')   # the by-hand mode first (add / remove buttons)
lua.execute('SlashCmdList.MACROBUDDY("")')  # opens (builds) the window
lua.execute('SlashCmdList.MACROBUDDY("make")')
for m in lua.eval("MACROS").values():
    print("==", m.name, "(character)" if m.pc else "(general)")
    print(m.body)
    assert len(m.body) <= 255 and len(m.name) <= 16, m.name
macros = {m.name: m for m in lua.eval("MACROS").values()}
assert macros["Thorns"].body == "/say my own thorns", "player macro overwritten"
lua.execute('SlashCmdList.MACROBUDDY("make")')  # second run: everything unchanged
lua.execute('SlashCmdList.MACROBUDDY("delete")')
left = sorted(m.name for m in lua.eval("MACROS").values())
assert left == ["Thorns"], left
# window buttons: add one macro, then remove it again
lua.execute('local g = ns_.groups.druid; ns_.AddOne(g, g.macros[1])')
assert any(m.name == "Rejuv" for m in lua.eval("MACROS").values()), "AddOne failed"
lua.execute('local g = ns_.groups.druid; ns_.RemoveOne(g, g.macros[1])')
assert not any(m.name == "Rejuv" for m in lua.eval("MACROS").values()), "RemoveOne failed"
# Form Builder: one custom macro, a spell per form
lua.execute(r"""
  SlashCmdList.MACROBUDDY("builder")
  local b = MacroBuddyCharDB.builder
  b.macros[1] = {name = "Attack", spells = {none = 774, bear = 5487, cat = 768}}
  ns_.BuilderApply(true)
  local m = MACROS[ns_.FindMacro("Attack")]
  assert(m.body == "#showtooltip\n/cast [noform] Rejuvenation; [form:1] !Bear Form; [form:2] !Cat Form", m.body)
  b.macros[1].spells.prowl = 6785   -- the prowling cat: its branch comes first
  ns_.BuilderApply(true)
  m = MACROS[ns_.FindMacro("Attack")]
  assert(m.body == "#showtooltip\n/cast [form:2,stealth] Ravage; [noform] Rejuvenation; [form:1] !Bear Form; [form:2] !Cat Form", m.body)
  b.macros[1].spells.prowl = nil
  print(m.body)
  b.macros[1].name = "Fight"          -- renamed: the old one goes away
  ns_.BuilderApply(true)
  assert(ns_.FindMacro("Attack") == nil and ns_.FindMacro("Fight") ~= nil, "rename")
  b.macros = {}
  ns_.BuilderApply(true)
  assert(ns_.FindMacro("Fight") == nil, "deleted macro removed")
""")
# other classes: only your own class (and your professions) are listed by default; a priest
# gets the priest macros, the best heal it knows and no spell it hasn't learned
lua.execute(r"""
  assert(ns_.GroupShown("druid") and not ns_.GroupShown("priest"), "own class only")
  assert(ns_.GroupShown("herb") and ns_.GroupShown("general"), "herbalist: Herbalism shown")
  for id, n in pairs({[2060]="Greater Heal",[2054]="Heal",[2050]="Lesser Heal",[2061]="Flash Heal",[139]="Renew",
                      [17]="Power Word: Shield",[2006]="Resurrection",[527]="Dispel Magic",[552]="Abolish Disease",
                      [528]="Cure Disease",[1243]="Power Word: Fortitude",[589]="Shadow Word: Pain",[15473]="Shadowform"}) do
    NAMES[id] = n
  end
  NOT_KNOWN[2060] = true; NOT_KNOWN[552] = true; NOT_KNOWN[15473] = true
  UnitClass = function() return "Priest", "PRIEST" end
  assert(ns_.GroupShown("priest") and not ns_.GroupShown("druid"), "a priest sees the priest macros")
  ns_.Make("priest", true)
  local m = MACROS[ns_.FindMacro("Heal")]
  assert(m and m.body == "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] Heal", m and m.body)
  assert(MACROS[ns_.FindMacro("Disease")].body:find("Cure Disease", 1, true), "Abolish not known: Cure Disease")
  assert(not ns_.FindMacro("Shadowform"), "Shadowform not learned: not made")
  for _, g in pairs(ns_.groups) do
    for _, mac in ipairs(g.macros) do assert(#mac.name <= 16, mac.name) end
  end
  assert(ns_.HasBuilder() and ns_.BuilderLabel() == "Form Builder", "priest: Shadowform builder")
  for _, mac in ipairs(ns_.groups.priest.macros) do ns_.RemoveOne(ns_.groups.priest, mac) end
  UnitClass = function() return "Warrior", "WARRIOR" end
  assert(ns_.BuilderLabel() == "Stance Builder", "warrior: stances")
  UnitClass = function() return "Hunter", "HUNTER" end
  assert(not ns_.HasBuilder(), "hunter: no forms")
  UnitClass = function() return "Druid", "DRUID" end
  -- a druid looking at the warrior macros: the stance is named, the missing spells too
  NAMES[100], NAMES[2457] = "Charge", "Battle Stance"
  NOT_KNOWN[100], NOT_KNOWN[2457] = true, true
  local charge
  for _, mac in ipairs(ns_.groups.warrior.macros) do if mac.name == "Charge" then charge = mac end end
  local state, _, why = ns_.Evaluate(ns_.groups.warrior, charge)
  assert(state == "needspell" and why == "needs Charge, Battle Stance", tostring(why))
  local rows = ns_.MacroFlow(charge)
  assert(rows[1].cond:find("in |T3457:14|t Battle Stance", 1, true), rows[1].cond)
  ns_.SetGroupShown("priest", true)
  assert(ns_.GroupShown("priest"), "switched on in the settings")
  ns_.ShowPage("macros")
  local box = MacroBuddyWindow.search
  box.GetText = function() return "flash heal" end
  box.scripts.OnTextChanged(box, true)
  local found
  for _, c in ipairs(CARDS) do if c.data and c.data.macro.name == "Flash Heal" then found = true end end
  assert(found, "search finds a macro of another class that is switched on")
  box.GetText = function() return "" end
  box.scripts.OnTextChanged(box, true)
  ns_.SetGroupShown("priest", false)
  ns_.groups.general.untested = true   -- the note above an untested list
  local shown
  local note = MacroBuddyWindow.note
  note.SetShown = function(_, v) shown = v end
  ns_.ShowPage("macros")
  assert(shown == true, "note shown above an untested list")
  ns_.groups.general.untested = nil
  ns_.ShowPage("macros")
  assert(shown == false, "no note above a tested list")
""")
lua.execute('SlashCmdList.MACROBUDDY("grass")')
assert lua.eval("CV.groundEffectDist") == "0"
lua.execute('SlashCmdList.MACROBUDDY("grass")')
assert lua.eval("CV.groundEffectDist") == "70"
# Gather mode: a state that every press turns around; each line can follow it (toggle) or be forced on / off
lua.execute(r"""
  local function tracking() for _, t in ipairs(TRACK) do if t.active then return t.name end end end
  assert(ns_.GatherMode("tracking") == "on" and ns_.GatherSkipped("autoloot") and not ns_.GatherSkipped("grass"), "defaults")
  for _, k in ipairs({"tracking", "grass", "autoloot", "interact"}) do ns_.SetGatherMode(k, "toggle"); ns_.SetGatherSkip(k, false) end
  SlashCmdList.MACROBUDDY("gather")
  assert(MacroBuddyDB.gatherOn and tracking() == "Find Herbs", "herbs on")
  assert(CV.autoLootDefault == "1" and CV.SoftTargetInteract == "3" and CV.groundEffectDist == "0", "all on")
  SlashCmdList.MACROBUDDY("gather")
  assert(not MacroBuddyDB.gatherOn and tracking() == nil, "herbs off")
  assert(CV.autoLootDefault == "0" and CV.SoftTargetInteract == "0" and CV.groundEffectDist == "70", "all off")
  -- forced values
  ns_.SetGatherMode("tracking", "on"); ns_.SetGatherMode("interact", "off")
  SlashCmdList.MACROBUDDY("gather")
  assert(tracking() == "Find Herbs" and CV.SoftTargetInteract == "0" and CV.autoLootDefault == "1", "forced + toggled")
  SlashCmdList.MACROBUDDY("gather")
  assert(tracking() == "Find Herbs" and CV.autoLootDefault == "0", "forced on stays on")
  -- after death nothing is tracked: forced-on Find Herbs comes back, a manual Find Minerals is left alone
  for _, t in ipairs(TRACK) do t.active = false end
  ns_.EnsureHerbs(); assert(tracking() == "Find Herbs", "restored after death")
  C_Minimap.SetTracking(2, true); ns_.EnsureHerbs(); assert(tracking() == "Find Minerals", "manual choice respected")
  ns_.SetGatherMode("tracking", "toggle"); ns_.SetGatherMode("interact", "toggle")
  for _, t in ipairs(TRACK) do t.active = false end
  ns_.EnsureHerbs(); assert(tracking() == nil, "toggle + Gather off: not forced")
  -- single toggles
  SlashCmdList.MACROBUDDY("keyloot"); assert(CV.SoftTargetInteract == "3")
  SlashCmdList.MACROBUDDY("keyloot"); assert(CV.SoftTargetInteract == "0")
  SlashCmdList.MACROBUDDY("herbs"); assert(tracking() == "Find Herbs")
  SlashCmdList.MACROBUDDY("herbs"); assert(tracking() == nil)
  ns_.RegisterSettings()
""")
# minimap button: left click opens the window, right click is Gather mode (green check), drag moves it
lua.execute(r"""
  ns_.UpdateMinimapButton()
  local b = LibDBIcon10_MacroBuddy
  assert(b, "minimap button exists")
  b.scripts.OnClick(b, "RightButton"); assert(MacroBuddyDB.gatherOn, "right click = Gather on")
  b.scripts.OnClick(b, "RightButton"); assert(not MacroBuddyDB.gatherOn, "right click again = off")
  b.scripts.OnClick(b, "LeftButton")
  b.scripts.OnDragStart(b); b.scripts.OnUpdate(); b.scripts.OnDragStop(b)
  assert(math.abs(MacroBuddyDB.minimapAngle - 90) < 0.001, "dragged straight above the centre: " .. tostring(MacroBuddyDB.minimapAngle))
  SlashCmdList.MACROBUDDY("minimap"); assert(MacroBuddyDB.minimapHide == true)
  SlashCmdList.MACROBUDDY("minimap"); assert(MacroBuddyDB.minimapHide == false)
""")
# the first General macro opens the window; the window and the settings page link to each other
lua.execute(r"""
  assert(ns_.groupOrder[1] == "general")
  assert(ns_.groups.general.macros[1].name == "Dismount")
  ns_.ToggleWindow()
  local w = MacroBuddyWindow
  assert(w.tabs and #w.tabs == 2 and w.settingsPage, "window has two tabs")
  ns_.RegisterSettings()
  ns_.OpenSettings()   -- the window's Settings page
  assert(w.settingsPage:IsShown(), "settings page")
  ns_.ShowPage("macros")
""")
# the window: General cards first, a card's button adds / removes its macro, search, Form Builder page
lua.execute(r"""
  local w = MacroBuddyWindow
  ns_.ToggleWindow()
  assert(#CARDS > 0 and CARDS[1].data.macro.name == "Dismount", "General cards")
  w.search.scripts.OnTextChanged(w.search)   -- empty search: no change
  function w.search:GetText() return "rejuv" end
  w.search.scripts.OnTextChanged(w.search, true)
  assert(#CARDS == 1 and CARDS[1].data.macro.name == "Rejuv", "search finds Rejuv: " .. #CARDS)
  CARDS[1].button.scripts.OnClick(CARDS[1].button)
  assert(ns_.FindMacro("Rejuv"), "card button adds the macro")
  CARDS[1].button.scripts.OnClick(CARDS[1].button)
  assert(not ns_.FindMacro("Rejuv"), "card button removes it again")
  function w.search:GetText() return "" end
  w.search.scripts.OnTextChanged(w.search, true)
  -- the flow under every description: one row per branch
  local function flow(group, name)
    for _, m in ipairs(ns_.groups[group].macros) do
      if m.name == name then
        local out = {}
        for _, r in ipairs(ns_.MacroFlow(m)) do
          if not r.header then out[#out + 1] = r.kw .. "|" .. r.cond .. "|" .. r.cmd .. "|" .. r.action .. "|" .. tostring(r.id or r.icon) end
        end
        return table.concat(out, "\n")
      end
    end
  end
  local function expect(group, name, want)
    local got = flow(group, name)
    assert(got == want, name .. ":\n" .. tostring(got))
  end
  expect("druid", "Rejuv", "If|mouseover friend|/cast|Rejuvenation|774\n"
    .. "Else if|target friend|/cast|Rejuvenation|774\n"
    .. "Else||/cast|Rejuvenation on you|774")
  expect("druid", "Travel", "If|swimming and in |T2066:14|t Aquatic Form|/cast|nothing, you are already there|nil\n"
    .. "Else if|swimming|/cast|Aquatic Form|1066\n"
    .. "Else if|outdoors and in |T0:14|t form 3|/cast|nothing, you are already there|nil\n"
    .. "Else if|outdoors|/cast|Travel Form|783\n"
    .. "Else if|in |T0:14|t form 2|/cast|nothing, you are already there|nil\nElse||/cast|Cat Form|768")
  expect("druid", "Prowl", "If|not in |T0:14|t form 2|/cast|Cat Form|768\nThen if|not stealthed|/cast|Prowl|5215")
  expect("druid", "Bear", "If|not in |T0:14|t form 1|/cast|Bear Form|5487")
  expect("druid", "Formless", "Do||/dismount|get off your mount|nil\nThen||/cancelform|leave your form|nil")
  expect("markers", "Skull", "If|mouseover exists|/tm|Skull|Interface\\TargetingFrame\\UI-RaidTargetingIcon_8\n"
    .. "Else if|target exists|/tm|Skull|Interface\\TargetingFrame\\UI-RaidTargetingIcon_8\n"
    .. "Else||/tm|Skull on you|Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
  expect("chat", "My Mob", 'Do||/wait|emote: wait|nil\nThen||/s|"Noo please!! I\'m only fighting this mob, so I can loot that."|nil')
  local cards = CARDS
  -- Hold to keep casting: a game CVar; the Prowl / Dash cards tell you about it
  local prowl
  for _, m in ipairs(ns_.groups.druid.macros) do if m.name == "Prowl" then prowl = m end end
  CV.ActionButtonUseKeyHeldSpell = "0"; CV.ActionButtonUseKeyDown = "0"
  assert(not ns_.HoldCasting())
  assert(ns_.SetHoldCasting(true) and CV.ActionButtonUseKeyHeldSpell == "1" and CV.ActionButtonUseKeyDown == "1", "hold on")
  assert(ns_.HoldCasting())
  assert(ns_.SetHoldCasting(false) and CV.ActionButtonUseKeyHeldSpell == "0" and CV.ActionButtonUseKeyDown == "1", "hold off keeps key down")
  assert(prowl and prowl.hold, "Prowl has the hold hint")
  ns_.ShowPage("macros")
  -- Consumables: the strongest item you can use, from the bags
  assert(ns_.BestItem("food") == 5002, "best food (the level 60 one is skipped): " .. tostring(ns_.BestItem("food")))
  assert(ns_.BestItem("drink") == 6002, "best drink: " .. tostring(ns_.BestItem("drink")))
  assert(ns_.BestItem("health") == 7001, "best health potion (level 20 one is skipped)")
  assert(ns_.BestItem("mana") == 7003, "best mana potion")
  assert(ns_.ConsumableAmount("Restores 1,235 health over 30 sec.", "health") == 1235)
  assert(ns_.ConsumableAmount("Restores 70 to 90 health.", "health") == 90)
  local eat
  for _, m in ipairs(ns_.groups.consumables.macros) do if m.name == "Eat" then eat = m end end
  ns_.AddOne(ns_.groups.consumables, eat)
  local _, _, b = GetMacroInfo(GetMacroIndexByName("Eat"))
  assert(b == "#showtooltip\n/use item:5002", "Eat macro: " .. tostring(b))
  -- a better food in the bags: the macro is rewritten
  BAGS[0][#BAGS[0] + 1] = 5004
  ITEMS[5004] = {class = 0, sub = 5, level = 10, text = "Restores 2000 health over 30 sec."}
  assert(ns_.Evaluate(ns_.groups.consumables, eat) == "same", "cache keeps the old pick until the bags change")
  ns_.ClearConsumableCache()   -- what BAG_UPDATE_DELAYED does
  assert(ns_.Evaluate(ns_.groups.consumables, eat) == "outdated")
  ns_.UpdateConsumables()
  _, _, b = GetMacroInfo(GetMacroIndexByName("Eat"))
  assert(b == "#showtooltip\n/use item:5004", "Eat macro follows the bags: " .. tostring(b))
  ns_.RemoveOne(ns_.groups.consumables, eat)
  -- hovering a /command or an icon shows a tooltip
  local line
  for _, l in ipairs(CARDS[1].code.lines) do if l.chip:IsShown() then line = l; break end end
  assert(line, "a code line with a command")
  for _, b in ipairs({line.chip, line.nameBtn}) do b.scripts.OnEnter(b); b.scripts.OnLeave(b) end
  ns_.AddOne(ns_.groups.druid, ns_.groups.druid.macros[3])
  ns_.ShowPage("macros")
  SlashCmdList.MACROBUDDY("builder")
  w.action.scripts.OnClick(w.action)          -- New macro
  assert(#MacroBuddyCharDB.builder.macros == 1, "New macro on the builder page")
  ns_.BuilderRefresh()
""")
# icons: creative vs general; spell macros keep the question mark so #showtooltip decides
def icon_of(name):
    return {m.name: m.icon for m in lua.eval("MACROS").values()}[name]
lua.execute('SlashCmdList.MACROBUDDY("make")')
# the game gets numbers only (a text path may be refused): a macro's own picture, else its kind's
assert icon_of("Sorry") == 3000 + 1251, icon_of("Sorry")          # { item = 1251 }
assert icon_of("Hello") == 3000 + 5976, icon_of("Hello")           # no picture of its own: the emote icon
assert icon_of("Rejuv") != 0   # #showtooltip macros carry their spell's picture too
for m in lua.eval("MACROS").values():
    assert isinstance(m.icon, (int, float)), (m.name, m.icon)
lua.execute(r"""
  local g = ns_.groups.herb.macros[1]
  local rows = {}
  for _, r in ipairs(ns_.MacroFlow(g)) do if not r.header then rows[#rows + 1] = r end end
  assert(#rows == 4 and rows[1].mode and rows[4].mode, "gather rows: " .. #rows)
  rows[1].mode.set("toggle"); assert(rows[1].mode.get() == "toggle")
  rows[1].mode.set("on"); assert(ns_.GatherMode("tracking") == "on")
""")
# bar managed: a card's icon makes the macro, a macro on no bar is removed again
lua.execute(r"""
  MacroBuddyDB.barManaged = true
  CURSOR = {nil}
  for k in pairs(MACROS) do MACROS[k] = nil end
  MacroBuddyDB.owned = {}; MacroBuddyCharDB.owned = {}
  ns_.Make(nil, true)
  assert(next(MACROS) == nil, "bar managed: Make creates nothing")
  local g = ns_.groups.general
  local sit
  for _, m in ipairs(g.macros) do if m.name == "Sit" then sit = m end end
  ns_.ShowPage("macros")
  local d = {group = g, macro = sit}
  -- the card icon: drag = create + pick up
  local card = CARDS[1]
  assert(card and card.run and card.run.scripts.OnDragStart, "card drag handler")
  card.data = {group = g, macro = sit}
  card.run.scripts.OnDragStart(card.run)
  local i = ns_.FindMacro("Sit")
  assert(i, "drag made the macro")
  assert(CURSOR[1] == "macro" and CURSOR[2] == i, "macro on the cursor")
  ns_.BarsReady(true)
  BARS[1] = {"spell", 774}            -- the bars are there (something is on them)
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "macro on the cursor is kept")
  CURSOR = {nil}
  ns_.Sweep()
  assert(not ns_.FindMacro("Sit"), "dropped nowhere: removed again")
  card.run.scripts.OnDragStart(card.run)
  i = ns_.FindMacro("Sit"); CURSOR = {nil}
  BARS[5] = i
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "on a bar: kept")
  -- a macro button that casts a spell reports the spell ID, not the macro: the name counts
  BARS[5] = {"macro", 8690, "spell"}
  GetActionText = function(slot) if slot == 5 then return "Sit" end end
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "spell macro on a bar: kept")
  -- a macro button whose name can't be read: nothing is removed
  GetActionText = function() return nil end
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "unreadable button: nothing removed")
  GetActionText = function(slot) local b = BARS[slot]; local m = type(b) == "number" and MACROS[b]; return m and m.name end
  -- dual spec: nothing is removed until the other spec's bars have been seen
  BARS[5] = nil
  GetNumSpecGroups = function() return 2 end
  MacroBuddyDB.barSeen = nil
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "other spec not seen yet: kept")
  MacroBuddyDB.barSeen["?-?"][2] = {Sit = true}
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "on the other spec's bars: kept")
  MacroBuddyDB.barSeen["?-?"][2] = {}
  -- a general macro on another character's bars stays
  MacroBuddyDB.barSeen["Alt-Realm"] = {{Sit = true}}
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "on an alt's bars: kept")
  MacroBuddyDB.barSeen["Alt-Realm"] = nil
  ns_.Sweep()
  assert(not ns_.FindMacro("Sit"), "on no bar anywhere: removed")
  GetNumSpecGroups = nil
  card.run.scripts.OnDragStart(card.run); CURSOR = {nil}
  MacroBuddyDB.barManaged = false
  ns_.Sweep()
  assert(ns_.FindMacro("Sit"), "management off: kept")
""")
lua.execute(r"""
  local g = ns_.groups.general
  local sit
  for _, m in ipairs(g.macros) do if m.name == "Sit" then sit = m end end
  MacroBuddyDB.barManaged = false
  ns_.AddOne(g, sit)
  local i = ns_.FindMacro("Sit")
  assert(i and MACROS[i].name == "Sit")
  -- hidden name: the macro keeps its name, the text on the action button goes invisible
  local alpha = {}
  local function Button(slot)
    local label = {SetAlpha = function(_, a) alpha[slot] = a end}
    return {action = slot, Name = label}
  end
  local buttons = {Button(7), Button(8)}
  ActionBarButtonEventsFrame = {ForEachFrame = function(_, fn) for _, b in ipairs(buttons) do fn(b) end end}
  BARS[7] = i
  BARS[8] = {"spell", 774}
  ns_.SetNameMode("Sit", "hide")
  assert(MACROS[i].name == "Sit" and ns_.FindMacro("Sit") == i, "the macro keeps its name")
  assert(alpha[7] == 0 and alpha[8] == 1, "button text hidden for that macro only")
  ns_.SetNameMode("Sit", "default")
  assert(alpha[7] == 1, "name back on the button")
  BARS[7], BARS[8] = nil, nil
  ActionBarButtonEventsFrame = nil
""")
lua.execute(r"""
  MacroBuddyDB.barManaged = false
  MacroBuddyCharDB.builder.macros = {{name = "Stealth", spells = {cat = "macro:Prowl Off", bear = 8936}}}
  ns_.BuilderApply(true)
  local i = ns_.FindMacro("Stealth")
  assert(i, "builder macro with a macro slot")
  local body = MACROS[i].body
  assert(body:find("/cancelaura [form:2] Prowl", 1, true), body)
  assert(body:find("/cast [form:1] Regrowth", 1, true) or body:find("[form:1]", 1, true), body)
  MacroBuddyCharDB.builder.macros = {}
  ns_.BuilderApply(true)
""")
lua.execute(r"""
  local g = ns_.groups.general
  local sit
  for _, m in ipairs(g.macros) do if m.name == "Sit" then sit = m end end
  MacroBuddyDB.barManaged = false
  ns_.AddOne(g, sit)
  local i = ns_.FindMacro("Sit")
  ns_.SetHideNamesDefault(true)
  assert(MACROS[i].name == "Sit", "default hide: never renamed")
  assert(ns_.NameHidden("Sit") and ns_.FindMacro("Sit") == i)
  ns_.SetNameMode("Sit", "show")     -- forced: shows its name although the default hides
  assert(not ns_.NameHidden("Sit") and ns_.NameMode("Sit") == "show", "forced beats the default")
  ns_.SetHideNamesDefault(false)
  assert(MACROS[i].name == "Sit" and ns_.NameMode("Sit") == "show", "stays forced")
  ns_.SetNameMode("Sit", "hide")
  assert(ns_.NameHidden("Sit") and ns_.ForcedNames() == 1)
  ns_.ClearNameModes()
  assert(ns_.NameMode("Sit") == "default" and not ns_.NameHidden("Sit") and ns_.ForcedNames() == 0, "reset eyes")
""")
lua.execute(r"""
  local g = ns_.groups.general
  local state, body = ns_.Evaluate(g, {name = "T1", body = "#showtooltip\n/cast [form:1] {774}; [form:2] {9634}; {8936}"})
  assert(state ~= "needspell" and not body:find("9634") and not body:find("Dire"), "unlearned part left out: " .. body)
  assert(body:find("%[form:1%]") and body:find("; ?Regrowth") or body:find("Regrowth"), body)
  local s2, b2, why = ns_.Evaluate(g, {name = "T2", body = "#showtooltip\n/cast [@mouseover] {9634}"})
  assert(s2 == "needspell" and why:find("needs"), "all unlearned: " .. tostring(s2))
  -- /castsequence is not /cast: left as it is
  local _, b3 = ns_.Evaluate(g, {name = "T3", body = "/castsequence reset=5 {774}, {8936}"})
  assert(b3 == "/castsequence reset=5 Rejuvenation, Regrowth", "castsequence: " .. b3)
""")
# login: only the macros you have are brought up to date, nothing is made
lua.execute(r"""
  for k in pairs(MACROS) do MACROS[k] = nil end
  MacroBuddyDB.owned = {}; MacroBuddyCharDB.owned = {}
  MacroBuddyDB.barManaged = false
  local g = ns_.groups.druid
  ns_.AddOne(g, g.macros[1])
  local name = g.macros[1].name
  local i = ns_.FindMacro(name)
  MACROS[i].body = "old"
  ns_.Make(nil, true, true)
  local n = 0; for _ in pairs(MACROS) do n = n + 1 end
  assert(n == 1 and MACROS[i].body ~= "old", "login: updated the one you have, made nothing new (" .. n .. ")")
""")
# Form Builder: a macro slot with conditions gets the form added; chat lines are left out
lua.execute(r"""
  MacroBuddyDB.barManaged = false
  CreateMacro("Heal", 134400, "#showtooltip\n/cast [@mouseover,help,nodead][] Rejuvenation\n/s healing!", true)
  MacroBuddyCharDB.builder.macros = {{name = "Forms", spells = {cat = "macro:Heal"}}}
  ns_.BuilderApply(true)
  local i = ns_.FindMacro("Forms")
  local body = MACROS[i].body
  assert(body:find("/cast [form:2,@mouseover,help,nodead][form:2] Rejuvenation", 1, true), body)
  assert(not body:find("/s"), "chat line left out: " .. body)
  -- renamed in the name box: the same macro (same place on the bars), not a new one
  MacroBuddyCharDB.builder.macros[1].name = "Forms 2"
  ns_.BuilderApply(true)
  assert(ns_.FindMacro("Forms 2") == i and not ns_.FindMacro("Forms"), "renamed in place")
  assert(MacroBuddyCharDB.owned["Forms 2"] and not MacroBuddyCharDB.owned["Forms"], "ownership moved")
  -- the name box empty for a moment: the macro stays
  MacroBuddyCharDB.builder.macros[1].name = ""
  ns_.BuilderApply(true)
  assert(ns_.FindMacro("Forms 2") == i, "empty name: kept")
  MacroBuddyCharDB.builder.macros = {}
  ns_.BuilderApply(true)
  assert(not ns_.FindMacro("Forms 2"), "deleted with the builder macro")
""")
# /mab [conditions]
lua.execute(r"""
  local opened = 0
  local toggle = ns_.ToggleWindow
  ns_.ToggleWindow = function() opened = opened + 1 end
  SlashCmdList.MACROBUDDY("[nope] open")
  assert(opened == 0, "no condition fits: nothing")
  SlashCmdList.MACROBUDDY("[form:1] open")
  assert(opened == 1, "condition fits: runs")
  ns_.ToggleWindow = toggle
""")
# auto loot: Shift keeps looting everything while Gather mode has auto loot on
lua.execute(r"""
  local key = "SHIFT"
  GetModifiedClick = function() return key end
  SetModifiedClick = function(_, v) key = v end
  local db = MacroBuddyDB
  db.gatherOn = false
  ns_.SetGatherMode("autoloot", "toggle"); ns_.SetGatherSkip("autoloot", false)
  CV.autoLootDefault = "0"
  SlashCmdList.MACROBUDDY("gather")
  assert(CV.autoLootDefault == "1" and key == "NONE", "auto loot on, no key turns it around")
  SlashCmdList.MACROBUDDY("gather")
  assert(CV.autoLootDefault == "0" and key == "SHIFT" and db.lootKey == nil, "both back")
""")
# New macros window: a spell learned later makes the macro "fresh"; off by default
lua.execute(r"""
  local db = MacroBuddyDB
  assert(not db.newMacros, "off by default")
  MacroBuddyCharDB.seen, MacroBuddyCharDB.fresh = nil, nil
  NOT_KNOWN[8936] = true   -- Regrowth not known yet
  ns_.NewMacrosRefresh()
  assert(MacroBuddyCharDB.seen and next(MacroBuddyCharDB.fresh) == nil, "first look is the baseline")
  db.newMacros = true
  NOT_KNOWN[8936] = nil    -- learned
  ns_.NewMacrosRefresh()
  local n = 0
  for _ in pairs(MacroBuddyCharDB.fresh) do n = n + 1 end
  local cnt = 0; for _ in pairs(MacroBuddyCharDB.seen) do cnt = cnt + 1 end
  assert(n > 0, "a newly learned spell makes macros fresh (seen " .. cnt .. ", regrowth " .. tostring(MacroBuddyCharDB.seen.Regrowth) .. ")")
  assert(not MacroBuddyNewWindow, "not announced on the first look: data may still be unsteady")
  ns_.NewMacrosRefresh()
  assert(MacroBuddyNewWindow, "window made on the second look")
  db.newMacros = false
  ns_.NewMacrosRefresh()

  -- /mab builder warrior on a druid: a preview that writes nothing
  UnitClass = function() return "Druid", "DRUID" end
  NAMES[100], NAMES[2457], NAMES[71] = "Charge", "Battle Stance", "Defensive Stance"
  local own = #MacroBuddyCharDB.builder.macros
  local before = 0; for _ in pairs(MACROS) do before = before + 1 end
  ns_.PreviewBuilder("warrior")
  assert(ns_.BuilderLabel() == "Stance Builder", "preview label")
  local vm = ns_.BuilderMacros()
  assert(#vm == 1 and vm ~= MacroBuddyCharDB.builder.macros, "a macro of its own, in memory")
  vm[1].spells.battle = 100
  ns_.BuilderApply(true)
  local after = 0; for _ in pairs(MACROS) do after = after + 1 end
  assert(after == before, "a preview writes no macro")
  ns_.BuilderRefresh()
  ns_.PreviewBuilder("nosuchclass")
  ns_.ToggleBuilder()
  assert(ns_.BuilderLabel() == "Form Builder" and #MacroBuddyCharDB.builder.macros == own, "back to the druid's own")

  -- sections: deleting one keeps its macros, which move to "Other" at the bottom
  local n = #ns_.BuilderMacros()
  if n == 0 then ns_.BuilderNew(); n = 1 end
  local id = ns_.BuilderNewSection()
  ns_.BuilderRenameSection(id, "PvP")
  ns_.BuilderSetSection(1, id)
  local rows = ns_.BuilderLayout()
  assert(rows[1].section.name == "PvP" and rows[2].macro == 1, "macro listed under its section")
  if n > 1 then assert(rows[3].other, "the rest under Other") end
  ns_.BuilderRefresh()
  ns_.BuilderDeleteSection(id)
  assert(#ns_.BuilderMacros() == n and ns_.BuilderMacros()[1].section == nil, "macros stay")
  assert(#ns_.BuilderLayout() == n, "no headings without sections")
""")
print("OK")
