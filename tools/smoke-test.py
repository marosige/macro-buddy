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
C_Spell = {GetSpellName=function(id) return NAMES[id] end}
C_SpellBook = {IsSpellKnown=function(id) return KNOWN[id] end}
MACROS = {}
CV = {groundEffectDensity="64", groundEffectDist="70"}
C_CVar = {GetCVar=function(n) return CV[n] end, SetCVar=function(n,v) CV[n]=v end}
function GetMacroIndexByName(n) for i,m in pairs(MACROS) do if m.name==n then return i end end return 0 end
function GetMacroInfo(i) local m=MACROS[i]; if m then return m.name,m.icon,m.body end end
function EditMacro(i,n,ic,b) MACROS[i]={name=n,icon=ic,body=b} end
function GetNumMacros() return 0,0 end
function CreateMacro(n,ic,b,pc) MACROS[#MACROS+1]={name=n,icon=ic,body=b,pc=pc} end
function DeleteMacro(i) MACROS[i]=nil end
function InCombatLockdown() return false end
function UnitClass() return "Druid","DRUID" end
function strtrim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
C_Timer = {After=function() end}
function CreateFrame() local f={} function f:RegisterEvent() end function f:SetScript(_,fn) f.fn=fn end FRAME=f return f end
SlashCmdList = {}
'''

lua = LuaRuntime()
lua.execute(MOCK)
ns = lua.table()
run = lua.eval("function(src, name, ns) return assert(load(src, '@' .. name, 't', _G))('MacroBuddy', ns) end")
for f in ("Macros.lua", "MacroBuddy.lua"):
    with open(os.path.join(ROOT, f), encoding="utf-8") as fh:
        run(fh.read(), f, ns)

lua.execute('FRAME.fn(nil, "ADDON_LOADED", "MacroBuddy")')
lua.execute('SlashCmdList.MACROBUDDY("make")')
for m in lua.eval("MACROS").values():
    print("==", m.name, "(character)" if m.pc else "(general)")
    print(m.body)
    assert len(m.body) <= 255 and len(m.name) <= 16, m.name
lua.execute('SlashCmdList.MACROBUDDY("grass")')
assert lua.eval("CV.groundEffectDist") == "0"
lua.execute('SlashCmdList.MACROBUDDY("grass")')
assert lua.eval("CV.groundEffectDist") == "70"
print("OK")
