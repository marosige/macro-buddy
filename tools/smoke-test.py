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
  [5221]="Shred",[9005]="Pounce",[1082]="Claw",[2383]="Find Herbs"}
KNOWN = {[5487]=true}
C_Spell = {GetSpellName=function(id) return NAMES[id] end, GetSpellTexture=function(id) return 1000+id end}
C_SpellBook = {IsSpellKnown=function(id) return KNOWN[id] end}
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
function GetNumMacros() return 0,0 end
function CreateMacro(n,ic,b,pc) MACROS[#MACROS+1]={name=n,icon=ic,body=b,pc=pc} end
function DeleteMacro(i) MACROS[i]=nil end
function InCombatLockdown() return false end
function GetNumShapeshiftForms() return 3 end
function GetShapeshiftFormInfo(i) return 0, false, true, ({5487, 768, 783})[i] end
function GetCursorInfo() return "spell", 1, "spell", 774 end
function ClearCursor() end
function UnitClass() return "Druid","DRUID" end
function strtrim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
C_Timer = {After=function() end}
-- any frame method works and returns the frame; scripts are kept
local proxy = {}
proxy.__index = function(t, k)
  if k == "Text" then return setmetatable({}, proxy) end   -- CheckButton.Text is a fontstring
  return function(self) return self end
end
function CreateFrame(_, name)
  local f = setmetatable({scripts = {}}, proxy)
  if name then _G[name] = f end
  function f:SetScript(script, fn) f.scripts[script] = fn; if script == "OnEvent" then f.fn = fn end end
  FRAME = FRAME or f
  return f
end
UIParent = CreateFrame(); FRAME = nil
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
-- an old "MB " macro (must be renamed in place) and a player macro with a taken name (must stay)
CreateMacro("MB Cat", 134400, "/cast Cat Form", true)
CreateMacro("Thorns", 134400, "/say my own thorns", true)
'''

lua = LuaRuntime()
lua.execute(MOCK)
ns = lua.table()
lua.globals().ns_ = ns
run = lua.eval("function(src, name, ns) return assert(load(src, '@' .. name, 't', _G))('MacroBuddy', ns) end")
for f in ("Macros.lua", "MacroBuddy.lua", "Gather.lua", "UI.lua", "Builder.lua", "SmartCast.lua", "Minimap.lua"):
    with open(os.path.join(ROOT, f), encoding="utf-8") as fh:
        run(fh.read(), f, ns)

lua.execute('FRAME.fn(nil, "ADDON_LOADED", "MacroBuddy")')
lua.execute('SlashCmdList.MACROBUDDY("")')  # opens (builds) the window
lua.execute('SlashCmdList.MACROBUDDY("make")')
for m in lua.eval("MACROS").values():
    print("==", m.name, "(character)" if m.pc else "(general)")
    print(m.body)
    assert len(m.body) <= 255 and len(m.name) <= 16, m.name
macros = {m.name: m for m in lua.eval("MACROS").values()}
assert macros["Thorns"].body == "/say my own thorns", "player macro overwritten"
assert "MB Cat" not in macros and macros["Cat"].body.endswith("!Cat Form"), "legacy macro not renamed"
assert lua.eval("MACROS[1].name") == "Cat", "legacy macro not renamed in place"
assert not any(n.startswith("MB ") for n in macros), "MB prefix left"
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
  print(m.body)
  b.macros[1].name = "Fight"          -- renamed: the old one goes away
  ns_.BuilderApply(true)
  assert(ns_.FindMacro("Attack") == nil and ns_.FindMacro("Fight") ~= nil, "rename")
  b.macros = {}
  ns_.BuilderApply(true)
  assert(ns_.FindMacro("Fight") == nil, "deleted macro removed")
""")
# Smart Cast: a spell in a slot becomes a macro, emptying the slot removes it
lua.execute(r"""
  local s = MacroBuddyCharDB.smart
  assert(s, "smart db")
  s.rows[1] = {spell = 774, mouseover = true, focus = true, alt = true}
  ns_.SmartApply(true)
  local m = MACROS[ns_.FindMacro("Rejuvenation")]
  assert(m.body == "#showtooltip\n/cast [mod:alt,@player][@mouseover,help,nodead][@focus,help,nodead][] Rejuvenation", m.body)
  s.rows[1] = {mouseover = true}
  ns_.SmartApply(true)
  assert(ns_.FindMacro("Rejuvenation") == nil, "emptied slot removes the macro")
""")
lua.execute('SlashCmdList.MACROBUDDY("grass")')
assert lua.eval("CV.groundEffectDist") == "0"
lua.execute('SlashCmdList.MACROBUDDY("grass")')
assert lua.eval("CV.groundEffectDist") == "70"
# Gather mode: everything on, and pressing it again puts everything back
lua.execute(r"""
  local function tracking() for _, t in ipairs(TRACK) do if t.active then return t.name end end end
  SlashCmdList.MACROBUDDY("gather")
  assert(tracking() == "Find Herbs", "herbs on")
  assert(CV.autoLootDefault == "1" and CV.SoftTargetInteract == "3" and CV.groundEffectDist == "0", "all on")
  SlashCmdList.MACROBUDDY("gather")
  assert(tracking() == "Find Minerals", "previous tracker is back: " .. tostring(tracking()))
  assert(CV.autoLootDefault == "0" and CV.SoftTargetInteract == "0" and CV.groundEffectDist == "70", "all restored")
  -- keep Find Herbs on
  ns_.GatherDB().keepHerbs = true
  SlashCmdList.MACROBUDDY("gather"); SlashCmdList.MACROBUDDY("gather")
  assert(tracking() == "Find Herbs", "Find Herbs stays on when leaving Gather mode")
  -- after death nothing is tracked: it comes back by itself, but a manual Find Minerals is left alone
  for _, t in ipairs(TRACK) do t.active = false end
  ns_.EnsureHerbs(); assert(tracking() == "Find Herbs", "restored after death")
  C_Minimap.SetTracking(2, true); ns_.EnsureHerbs(); assert(tracking() == "Find Minerals", "manual choice respected")
  ns_.GatherDB().keepHerbs = false
  -- only the parts that are ticked
  ns_.GatherDB().parts.grass = false; ns_.GatherDB().parts.interact = false
  SlashCmdList.MACROBUDDY("gather")
  assert(CV.groundEffectDist == "70" and CV.SoftTargetInteract == "0" and CV.autoLootDefault == "1", "partial gather")
  SlashCmdList.MACROBUDDY("gather")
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
  b.scripts.OnClick(b, "RightButton"); assert(MacroBuddyDB.gather ~= nil, "right click = Gather on")
  b.scripts.OnClick(b, "RightButton"); assert(MacroBuddyDB.gather == nil, "right click again = off")
  b.scripts.OnClick(b, "LeftButton")
  b.scripts.OnDragStart(b); b.scripts.OnUpdate(); b.scripts.OnDragStop(b)
  assert(math.abs(MacroBuddyDB.minimapAngle - 90) < 0.001, "dragged straight above the centre: " .. tostring(MacroBuddyDB.minimapAngle))
  SlashCmdList.MACROBUDDY("minimap"); assert(MacroBuddyDB.minimapHide == true)
  SlashCmdList.MACROBUDDY("minimap"); assert(MacroBuddyDB.minimapHide == false)
""")
# the first General macro opens the window; the window and the settings page link to each other
lua.execute(r"""
  assert(ns_.groupOrder[1] == "general")
  assert(ns_.groups.general.macros[1].name == "Macro Buddy" and ns_.groups.general.macros[1].body == "/mab")
  ns_.ToggleWindow()
  local w = MacroBuddyWindow
  assert(w.settings and w.settings.scripts.OnClick, "window has a Settings button")
  ns_.RegisterSettings()
  w.settings.scripts.OnClick()   -- hides the window and opens the settings page
""")
# icons: creative vs general; spell macros keep the question mark so #showtooltip decides
def icon_of(name):
    return {m.name: m.icon for m in lua.eval("MACROS").values()}[name]
lua.execute('SlashCmdList.MACROBUDDY("make")')
assert icon_of("Thanks").endswith("INV_Misc_Gift_01"), icon_of("Thanks")
assert icon_of("Hello").endswith("ChatBubbleGossipIcon"), icon_of("Hello")   # no creative icon: the kind's icon
assert icon_of("Rejuv") == 134400 and icon_of("Hearth") == 134400
lua.execute('MacroBuddyDB.creativeIcons = false; ns_.RefreshIcons()')
assert icon_of("Thanks").endswith("ChatBubbleGossipIcon"), icon_of("Thanks")
assert icon_of("Dismount").endswith("INV_Misc_Gear_01"), icon_of("Dismount")
print("OK")
