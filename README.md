# Macro Buddy

Your favourite macros, created with one command. No more typing the same `[@mouseover,help,nodead]` macro on every new character.

Made for **World of Warcraft: Forever**.

## Features

- **Druid macros** (character macros): mouseover heals and buffs (Rejuvenation, Regrowth, Healing Touch, Swiftmend, Innervate, Remove Curse, Abolish Poison, Mark of the Wild, Thorns) that fall back to your target and then to yourself, Rebirth and Revive on a dead friend, mouseover Entangling Roots, Cat / Bear forms that never toggle you out, Prowl, Dash, a smart travel macro (water: Aquatic Form, outdoors: Travel Form, indoors: Cat Form) (Forever removed powershifting, so there is no powershift macro).
- **Herbalism macros** (general macros): Find Herbs and an auto loot toggle.
- **Your own macros**: add them to the `custom` group in `Macros.lua`.
- Spell names are filled in from spell IDs (a macro whose spell does not exist is skipped), so the macros work in any client language, and Bear picks Dire Bear Form once you know it.
- Running it again updates the macros. Only macros named in `Macros.lua` (the `MB ` ones) are ever changed or deleted.

## Commands

| Command | Action |
| --- | --- |
| `/mab make` | create / update all macros for your class |
| `/mab druid`, `/mab herb`, `/mab custom` | only that group |
| `/mab list` | show which macros you would get |
| `/mab delete` | delete the Macro Buddy macros |
| `/mab auto` | update the macros at every login |
| `/mab help` | list all commands |

Macros can't be changed in combat.

## Adding macros

Open `Macros.lua` and add a line to a group, e.g.

```lua
{ name = "MB Example", body = "#showtooltip\n/cast [@mouseover,help,nodead][] {774}" },
```

`{774}` becomes the spell's name. `{9634|5487}` means the first of these spells you know, otherwise the last one. Then `/reload` and `/mab make`.

## Install

Copy this folder into `_forever_/Interface/AddOns/` and name it `MacroBuddy`, so that `MacroBuddy/MacroBuddy.toc` exists. Then `/reload`.

## Notes

- Made for WoW: Forever (`## Interface: 16001`). If the game flags it as out of date, check your build with `/dump (select(4, GetBuildInfo()))` and adjust the TOC.

## For developers

`./make-zip.sh` builds `dist/MacroBuddy-<version>.zip` with a single `MacroBuddy/` folder holding only the game files. Add new files to `FILES` in the script.
