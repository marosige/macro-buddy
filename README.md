<p align="center"><img src="icon/MacroBuddy_icon_512.png" width="160" alt="Macro Buddy icon"></p>

# Macro Buddy

Your favourite macros, created with one command. No more typing the same `[@mouseover,help,nodead]` macro on every new character.

Made for **World of Warcraft: Forever**.

## Features

- **The Macro Buddy window** (`/mab`, or Settings > AddOns > Macro Buddy): one tab per group (General, Druid, Herbalism, ...), every macro with its icon and a short description of what it does, and an **Add** / **Update** / **Remove** button for each. **Add all** does a whole tab at once. The **Settings** button in the window opens the settings page, and the settings page has an **Open Macro Buddy** button back. Then drag the macro from `/macro` onto your action bar.

- Spell names in the descriptions are links: hover one to see the spell. Macros you already have (added or outdated) are listed first in each tab; switch that off in the settings if you prefer the fixed order.
- **Druid macros** (character macros):
  - Form buttons that put you into a form or switch you over, but never toggle you out: Cat, Bear (Dire Bear once you know it), Moonkin, and a smart Travel (water: Aquatic Form, outdoors: Travel Form, indoors: Cat Form).
  - A "Formless" button that drops any form and dismounts you.
  - Prowl and Dash from any form: they shift you into Cat Form first (from another form: 1st press shifts, 2nd press casts), and Prowl never takes you out of stealth.
  - Cat openers that pick the stealth version while prowling: behind the target Ravage / Shred, in front Pounce / Claw.
  - Mouseover heals and buffs (Rejuvenation, Regrowth, Healing Touch, Swiftmend, Innervate, Remove Curse, Abolish Poison, Mark of the Wild, Thorns) that fall back to your target and then to yourself; Rebirth and Revive on a dead friend; mouseover Entangling Roots; Prowl; Dash.
  - Forever removed powershifting, so there is no powershift macro.
- **General macros** (for every class): Macro Buddy (opens this window, so you can put it on your action bar), Hearth, Dismount, Sit, raid markers (Mark Skull / Mark Cross / Clear Marks on the unit under your mouse), Clear Target, Follow, Assist, Inspect, Trade, Ready Check, Reload and the basic emotes (Thanks, Hello, Bye, Welcome, Congrats, Sorry, Cheer, Dance, Wave, Bow, Laugh).
- **Herbalism macros** (general macros):
  - **Gather**: the ultimate gathering button. One press turns on Find Herbs, hides grass and ground clutter, switches auto loot on and lets you loot and gather with the Interact key (stand next to a node, press the key). Press it again and every setting goes back the way it was, including the tracking you had before.
  - Find Herbs, Grass, Auto Loot and Key Loot as separate on / off buttons.
  - In Settings > AddOns > Macro Buddy you choose what Gather includes, and whether Find Herbs should always stay on: it then stays on when you leave Gather mode and comes back by itself after login and after death (a Find Minerals you chose yourself is left alone).
- **Your own macros**: add them to the `custom` group in `Macros.lua`.
- Spell names are filled in from spell IDs (a macro whose spell does not exist is skipped), so the macros work in any client language, and Bear picks Dire Bear Form once you know it.
- Running it again updates the macros. Macro Buddy only ever changes or deletes the macros it created; if you already have a macro with the same name, yours is kept and Macro Buddy's is skipped.
- Macro names are short (Rejuv, Travel, Cat ...) because they show on your action buttons.

## Smart Cast (every class)

The **Smart Cast** tab (any class): four rows, each one macro. Drag a spell from your spellbook into the slot, then tick who it should go to: **Mouseover**, **Focus**, **Alt: me** (yourself while Alt is held) and **Enemy spell** (otherwise a friendly / heal spell). You get e.g. `/cast [mod:alt,@player][@mouseover,help,nodead][@focus,help,nodead][] Rejuvenation`, named after the spell (or any name you type). Right-click empties a slot and removes the macro.

## Minimap button

## Form Builder (druids)

The **Form Builder** tab of the window (or `/mab builder`). Press **New macro**, give it a name and drag a spell from your spellbook into the slot next to each form (No form, Bear, Aquatic, Cat, Travel, Moonkin - only the forms you know). Right-click empties a slot. The result is one macro you can put on any bar: it casts the spell of the form you are in (`[noform] Rejuvenation; [form:1] Maul; [form:2] Claw`). Form spells use `!`, so pressing them never leaves the form. The macro updates by itself when you edit it, learn a form or change spec (after combat if you are fighting).

Left click opens the window, right click switches Gather mode on and off (a green check on the button shows it is on), drag moves it around the minimap. It can be hidden in the settings or with `/mab minimap`. It has no tooltip on purpose.

## Commands

| Command | Action |
| --- | --- |
| `/mab` | open the Macro Buddy window |
| `/mab make` | create / update all macros for your class |
| `/mab gather` | Gather mode on / off |
| `/mab herbs`, `/mab grass`, `/mab autoloot`, `/mab keyloot` | one of the gathering switches |
| `/mab minimap` | show / hide the minimap button |
| `/mab settings` | open the settings |
| `/mab druid`, `/mab herb`, `/mab general`, `/mab custom` | only that group |
| `/mab list` | show which macros you would get |
| `/mab delete` | delete the macros Macro Buddy created |
| `/mab grass` | hide / show grass and ground clutter |
| `/mab auto` | update the macros at every login |
| `/mab help` | list all commands |

Macros can't be changed in combat.

## Icons

Macros with a `#showtooltip` show the icon of their spell. The others (emotes, commands, markers, gathering switches) get a fitting picture of their own, or, with **Creative icons** switched off in the settings, one general icon per kind (emote, command, marker, gathering). A macro with neither gets the question mark.

## Adding macros

Add a `desc` (shown in the window) and optionally an `icon` (a spell ID) to each macro.

Open `Macros.lua` and add a line to a group, e.g.

```lua
{ name = "Example", body = "#showtooltip\n/cast [@mouseover,help,nodead][] {774}" },
```

`{774}` becomes the spell's name. `{9634|5487}` means the first of these spells you know, otherwise the last one. Then `/reload` and `/mab make`.

## Install

Copy this folder into `_forever_/Interface/AddOns/` and name it `MacroBuddy`, so that `MacroBuddy/MacroBuddy.toc` exists. Then `/reload`.

## Notes

- Made for WoW: Forever (`## Interface: 16001`). If the game flags it as out of date, check your build with `/dump (select(4, GetBuildInfo()))` and adjust the TOC.

## For developers

`./make-zip.sh` builds `dist/MacroBuddy-<version>.zip` with a single `MacroBuddy/` folder holding only the game files. Add new files to `FILES` in the script.

`python3 tools/smoke-test.py` (needs `pip install lupa`) runs the addon against a mocked game API and prints every macro it would create.
