# Macro Buddy - project notes (for Claude sessions)

WoW addon for **WoW Forever** (Blizzard's "Camelot" client: Classic-Era-origin content on the modern Midnight engine, `## Interface: 16001`). To be published on CurseForge.
Owner plays a Druid with Herbalism, writes Hungarian in chat; **everything in the addon (UI, chat output, code comments, README) is English.**

## Conventions (same as the sibling addons)
- Siblings: `marosige/trainer-buddy` (slash `/trb`, the finished reference: follow its README layout, `make-zip.sh`, `.gitignore`, `.gitattributes`, MIT license) and `marosige/TankBuddy` (`/tkb`). Macro Buddy slash: `/mab`, `/macrobuddy`.
- Repo root IS the addon folder (owner `git pull`s into `Interface/AddOns/MacroBuddy`). Push straight to `main`. Bump `## Version:` in the TOC for each release.
- `make-zip.sh` builds the CurseForge zip into `dist/` (ignored). New game files go into its `FILES` list. Don't hand the owner zips - he pulls.
- **It must look like Blizzard made it.** If UI is ever added: the game's own art (atlases), Blizzard's own settings list (`Settings.RegisterVerticalLayoutCategory` like Tank Buddy, canvas page like Trainer Buddy), no minimap button.
- Few settings. **No tooltips** - everything readable from the visuals.
- Output that needs copying never goes to chat (`CopyToClipboard` is protected): use an edit box (Ctrl+C).
- Chat prefix `|cff66ccffMacro Buddy|r: ` (same colour as Trainer Buddy).
- License: MIT (copied from Trainer Buddy).
- **Icon rules** (apply to every icon this addon gets, generator: `tools/make-icon.py`): worn painted style like the siblings; a character has **eyes and eyebrows only, no mouth, but leave the space where a mouth would be** (the eyes sit in the upper part of the face, a blank area stays below them); other objects in the picture have no faces; light colours; same-size objects, laid out like the real thing (keys staggered like a real keyboard); the game's own macro icon is a keyboard, so the motif is a keyboard key. Always look at the rendered PNG before committing.
- No game access here: run `python3 tools/smoke-test.py` (lupa mock of the WoW API) after every change; the owner tests in game.

## Forever / Midnight API notes
- `_G.GetSpellInfo` is missing -> `C_Spell.GetSpellName`; spell-known check `C_SpellBook.IsSpellKnown` (fallbacks `IsPlayerSpell`, `IsSpellKnown`).
- Forever detection: `WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`.
- Spells and class tables are vanilla-based, but every class was revamped: **powershifting was removed** (no powershift macro), druids got **Revive** (ID unverified; retail 50769), Dual Spec at 40. Verify spell IDs when the owner reports a "skipped ... (unknown spell N)" line.
- Macros can't be created / edited in combat (`InCombatLockdown`). Body max 255 characters, name max 16.
- `CreateMacro(name, icon, body, perCharacter)`; icon 134400 = question mark, so the macro shows its `#showtooltip` spell.

## Design
- `UI.lua` = the window (`/mab`): PortraitFrameTemplate + Trainer Buddy's `paper.tga` page, tab buttons on the left (one per group that has macros for this character, `Druid 3/21`), 5 rows on the right (icon, name, `desc`, Add / Update / Remove button), mouse wheel + slider, `Add all` = `Make(group)`. Rows come from `ns.Evaluate` (states new / outdated / same / taken / unknown / toolong / full). Also a canvas page in Settings > AddOns with an "Open Macro Buddy" button. Window position in `MacroBuddyDB.windowPos`.
- Icon (see the icon rules above): a light 80s/90s keyboard section: all keys the same big size, rows staggered like a real keyboard, only the centre key has a face (eyes and eyebrows, no mouth), the others are blank and hang off the edges (the game's own macro icon is a keyboard; owner rejected the scroll), same worn painted style as the siblings (`icon/MacroBuddy_icon.svg` reuses the Trainer Buddy filters; SVG -> Playwright PNG -> `convert ... -resize 128x128 -alpha on -depth 8 -define tga:rle=false -flip icon.tga` (the `-flip` is needed: the TGA rows must be stored bottom-up like Trainer Buddy's, otherwise the game shows the icon upside down)). `paper.tga` is copied from Trainer Buddy.
- `Macros.lua` = data only: groups (`druid` class DRUID per character, `herb`, `general` = handy commands / raid markers / emotes for every class, `custom`; all but druid are general macros) with `{ name, desc, icon, item, texture, body }` (`icon` spell ID / `item` item ID = icon shown in the window; `texture` = icon of the macro itself, default the question mark so `#showtooltip` decides). `{id}` in a body becomes the spell's localized name; `{a|b|c}` = first known, else the last one. A macro whose spell can't be resolved is skipped with a chat line.
- No name prefix (owner doesn't want "MB" on every action button). Ownership is remembered: `MacroBuddyDB.owned` (general) / `MacroBuddyCharDB.owned` (character); only owned macros are edited / deleted, a same-named macro of the player makes ours skip. Old `MB <name>` macros (<= 1.1.1) are renamed in place so action buttons stay.
- `MacroBuddyDB` (account): `auto` (update at login), `welcomed`, `grass` (the player's own ground clutter CVars while clutter is hidden), `owned`. `MacroBuddyCharDB` (character): `owned`.
- Owner's favourites (keep them working): ground clutter toggle for herbing (`/mab grass`, CVars `groundEffectDensity` / `groundEffectDist`), smart Travel (water / outdoors / indoors), form buttons with `!` that only shift in / across and never out, a "human form" button `Caster` (`/dismount` + `/cancelform`: out of any form AND off the mount), stealth openers (behind: Ravage / Shred, front: Pounce / Claw).

## Open questions (verify in game)
Revive spell ID; the window (tabs, rows, slider, `MinimalSliderTemplate`, `PortraitFrameTemplate` in Forever; the smoke test only runs it against a do-nothing mock); whether the ground clutter CVars exist and accept 16 / 0 in Forever; whether Forever renamed or re-IDed any druid spell (Moonkin Form, Aquatic Form, Ravage, Pounce).
