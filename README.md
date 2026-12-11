<p align="center"><img src="icon/MacroBuddy_icon_512.png" width="160" alt="Macro Buddy icon"></p>

# Macro Buddy

Your favourite macros, created with one command. No more typing the same `[@mouseover,help,nodead]` macro on every new character.

Made for **World of Warcraft: Forever**.

## Features

- **The Macro Buddy window** (`/mab`; the Settings are a bookmark tab on its right edge), drawn like the game's own Legacy Challenges window: a search box and the groups on the left (General, Druid, Herbalism, ...), a card for every macro on the right with its icon and a short description of what it does. Macros you have are bright, the others dimmed; the list on the left shows how many of each group you have. Drag a card's icon onto an action bar and the macro is made (see "Macros are made for you"); with that switched off, each card has an **Add** / **Update** / **Remove** button and **Add all** does the whole group (or everything the search found).

- **Bookmark tabs on the right edge of the window**: Macros and Settings.
- **Click a card's icon to run the macro** (a live test, even before you add it); **drag the icon onto an action bar**. A macro that pairs an everyday spell with a rarer one, like **Shred (Ravage)**, shows the everyday spell big and the rarer one as a small badge.
- On the right of every card an "under the hood" panel shows what the macro really does, like a bit of code: `if` / `else if` / `else`, the condition in words, the `/command` (hover it to see what it does) and the spell icon and name (hover them for the spell's tooltip). The text on the left stays short, except for the Macro Buddy switches (`/mab gather` ...), where the addon does the work.
- **Categories**: the Settings tab has a **Categories** card with a check box for every group, with its picture: your own class and the professions you have are on by default, other classes off (switch one on to look at its macros; only that class can make them).
- **Class macros** (character macros) for every class, the well-known basics: mouseover heals and buffs that fall back to your target and then to you (Priest, Paladin, Shaman, Druid), mouseover crowd control, interrupts and dots (Mage, Warlock, Rogue, Hunter), pet buttons (Hunter, Warlock), stance buttons for warriors (Charge, Overpower, Intercept, Taunt switch to the right stance first) and form buttons that never toggle you out (Shadowform, Ghost Wolf, Stealth). Only the Druid macros have been tried in game: every other class shows a note above its list (spotted a problem? tell us in the CurseForge comments).
- **Druid macros** (character macros):
  - Form buttons that put you into a form or switch you over, but never toggle you out: Cat, Bear (Dire Bear once you know it), Moonkin, and a smart Travel (water: Aquatic Form, outdoors: Travel Form, indoors: Cat Form).
  - A "Formless" button that drops any form and dismounts you.
  - Prowl and Dash from any form: they shift you into Cat Form first (from another form: 1st press shifts, 2nd press casts; in Forever the shift is on the global cooldown and a macro stops there, so one press can't do both). Or switch on **Hold to keep casting** in the settings (the game's press and hold casting): hold the key and it shifts, then casts, and Prowl never takes you out of stealth.
  - Cat attacks that pick the stealth opener while prowling: **Shred (Ravage)** behind the target, **Rake (Pounce)** from any side. Their icon on the bar follows stealth.
  - Mouseover heals and buffs (Rejuvenation, Regrowth, Healing Touch, Swiftmend, Innervate, Remove Curse, Abolish Poison, Mark of the Wild, Thorns) that fall back to your target and then to yourself; Rebirth and Revive on a dead friend; mouseover Entangling Roots; Prowl; Dash.
  - Forever removed powershifting, so there is no powershift macro.
- **General macros** (for every class): Dismount, Sit, Clear Target, Follow, Assist, Inspect, Trade, Ready Check, Reload. **Markers**: all eight raid markers on the unit under your mouse, else your target, else yourself (a tank marker on you). They are named like the game names them (Skull, Cross, Square, Moon, Triangle, Diamond, Circle, Star); the card lists what each is usually used for. **Emotes**: Thanks, Hello, Bye, Welcome, Congrats, Sorry, Cheer, Dance, Wave, Bow, Laugh. **Consumables**: Eat, Drink, Health Potion, Mana Potion and First Aid (bandages, used on yourself) always use the best one in your bags (the one that restores the most, that you are high enough level for). Macro Buddy rewrites the macro when your bags change, out of combat; with none in your bags it points at a basic item of that kind. The amounts are read from the item's description, so this needs an English client. **Chat** (to your raid, party or instance chat): Drinking, Eating, Need Mana, Need Health, Ready, Wait for Me, AFK, Thanks Group, "Kid Woke Up" (a brb line to your raid / party via `/mab group <text>`) and "My Mob" (`/wait`, then a polite line to someone taking your mob).
- **Herbalism macros** (general macros):
  - **Gather**: the ultimate gathering button. One press turns on Find Herbs, hides grass and ground clutter, switches auto loot on (Shift + click keeps looting everything too: while auto loot is on because of Gather, the game's auto loot key is set to none, and yours comes back when it goes off) and lets you loot and gather with the Interact key (stand next to a node, press the key). Press it again and it all goes off. Gather has an internal on / off state that every press turns around.
  - Find Herbs, Grass, Auto Loot and Key Loot as separate on / off buttons.
  - What Gather does is set on its own card: every line of the "under the hood" panel has a value at its end, a small drop-down. **toggle** (default) follows Gather: on when Gather goes on, off when it goes off. **on** is always switched on by Gather (Find Herbs on also comes back by itself after login and death; a Find Minerals you chose yourself is left alone). **off** is always switched off. The **//** before a line leaves that part out: Gather does not touch it (auto loot is left out by default).
- **Your own macros**: add them to the `custom` group in `Macros.lua`.
- Spell names are filled in from spell IDs (a macro whose spell does not exist is skipped), so the macros work in any client language, and Bear picks Dire Bear Form once you know it.
- Running it again updates the macros. Macro Buddy only ever changes or deletes the macros it created; if you already have a macro with the same name, yours is kept and Macro Buddy's is skipped.
- Macro names are short (Rejuv, Travel, Cat ...) because they show on your action buttons.

## Spells you have not learned yet
A macro with several spells leaves out the ones you haven't learned (the rest still works). A macro that has nothing left to cast shows a grey icon and a red "needs ..." line on its card, and can't be dragged onto a bar until you learn the spell.

Everywhere a spell is shown (the code panel of a card, the Form Builder slots) a spell or form you haven't learned yet is marked in red: "not learned yet". The macro is still made, and works once you learn it. The Form Builder lists every form; the Bear row uses Dire Bear Form when you have it, else Bear Form, and a form you haven't learned is left out of the macro until you do.

## Macros are made for you
The eye next to a card's name (open = the name shows on the action bar, crossed out = hidden) has three states: click it for a small menu. **Follow global setting** (a dim eye: the setting "Hide macro names on bars" decides, default: names shown), **Always show** or **Always hide** (a bright eye: this macro keeps its choice whatever the setting says). **Reset eyes** next to the setting puts every macro back to following it. The macro keeps its name: only the text on the game's action buttons is made invisible.
The macros you have are brought up to date by themselves at every login and `/reload` (nothing new is made: a macro you removed stays removed).
Macro Buddy manages your macros like a spellbook. **Drag a card's icon onto an action bar** and the macro is made and picked up; you never need to open `/macro`. A macro that is on no action bar is removed again a moment later (never during combat). Only the bars of the active specialization can be read, so what is on your bars is remembered per character and spec: a general macro stays while it is on any of your characters' bars, and nothing is removed until Macro Buddy has seen the bars of both specs once. Click the icon to run it. If you prefer adding and removing by hand, switch off "Delete macros that are no longer on the action bars" in the Settings.

## Form Builder (classes with forms or stances)

**Form Builder** in the window (or `/mab builder`) for druids (forms), warriors (stances: the **Stance Builder**), priests (Shadowform), shamans (Ghost Wolf) and rogues (stealth: the **Stealth Builder**); it is the last item of the menu on the left, and its page lists your form macros as cards. Press **New macro**, type a name on the ribbon and drag a spell from your spellbook into the slot next to each form's icon (an item from your bags works too; for a druid No form, Bear, Aquatic, Cat, Cat (Prowl) (the cat in stealth: its slot wins over the Cat slot while you prowl, e.g. Ravage there and Shred in Cat), Travel, Moonkin; a form you haven't learned yet is added once you learn it). Right-click empties a slot. A slot can also hold one of your macros (drag it in, or click an empty slot to browse Macro Buddy's macros and your own): its lines get the form condition, also the ones that already have conditions (`/cast [@mouseover,help][] Rejuvenation` in the Cat slot becomes `/cast [form:2,@mouseover,help][form:2] Rejuvenation`), e.g. "Prowl Off" (`/cancelaura Prowl`) in the Cat slot leaves stealth. Chat and emote lines can't depend on the form and are left out (the card says so). Renaming a macro on the ribbon renames the macro itself, so it stays on your bars. Under the slots a dark panel shows the whole macro text and what it does, like on the cards. Drag the round icon of the card onto an action bar. The result is one macro you can put on any bar: it casts the spell of the form you are in (`[noform] Rejuvenation; [form:1] Maul; [form:2] Claw`). Form spells use `!`, so pressing them never leaves the form. The macro updates by itself when you edit it, learn a form or change spec (after combat if you are fighting). To see what another class gets, type `/mab builder warrior` (or `priest`, `shaman`, `rogue`, `druid`): a preview to click around in, nothing is saved or written; `/mab builder` goes back to your own.

**New section** groups your form macros under headings of your own. The pencil on a heading renames it, **Delete** removes only the section: its macros stay. The button next to a card's Delete moves the macro to another section; macros in none of them are listed last, under **Other**.

## New macros window (optional)

Settings: **New macros window** (off by default; the Settings tab of the window). When you learn a spell that makes a macro possible, or makes one better (for example Pounce for the Rake (Pounce) macro), a small window lists it with its description. Drag the icon onto an action bar: the macro is made for you. The window drops each macro once it is on a bar, goes away when the list is empty, remembers where you put it, and the X closes it. Macros you could already make when you first logged in are not "new".

## Sections

Inside a category of the menu on the left, the macros are grouped under small headings (for example Druid: Healing, Support, Forms, Stealth and openers). A search lists the matches without headings.

## Minimap button

Left click opens the window, right click switches Gather mode on and off (a green check on the button shows it is on), drag moves it around the minimap. It can be hidden in the settings or with `/mab minimap`. It has no tooltip on purpose.

## Commands

| Command | Action |
| --- | --- |
| `/mab` | open the Macro Buddy window |
| `/mab make` | bring the macros you have up to date (with "Delete macros that are no longer on the action bars" off: create them all) |
| `/mab gather` | Gather mode on / off |
| `/mab herbs`, `/mab grass`, `/mab autoloot`, `/mab keyloot` | one of the gathering switches |
| `/mab minimap` | show / hide the minimap button |
| `/mab settings` | open the settings |
| `/mab general`, `/mab markers`, `/mab emotes`, `/mab chat`, `/mab consumables`, `/mab druid`, `/mab herb`, `/mab custom` | only that group |
| `/mab group <text>` | say it in raid chat (raid), party chat (party) or instance chat |
| `/mab list` | show which macros you would get |
| `/mab delete` | delete the macros Macro Buddy created |
| `/mab help` | list all commands |

Macros can't be changed in combat. The `/mab` commands take macro conditions like the game's own: `/mab [form:1] gather`.

## Icons

Macros with a `#showtooltip` show the icon of their spell. The others (emotes, commands, markers, gathering switches) get a fitting picture of their own, or, without one, a general icon per kind (emote, command, marker, gathering). A macro with neither gets the question mark.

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
