local ADDON, ns = ...

--[[
Macro list. Edit freely, then /reload and /mab make.

A macro:
    name  = macro name (max 16 characters), shown on the action button.
            Macro Buddy only updates or deletes macros it created itself;
            a macro of yours with the same name is left alone (and this one skipped).
    desc  = short description shown in the Macro Buddy window
    icon  = spell ID whose icon the window shows (optional)
    item  = item ID whose icon the window shows (optional)
    icon2 = a second spell ID: the card shows icon2 big and icon as a small badge (optional)
    section = a heading in the list that groups similar macros (optional);
    texture = a fitting icon of its own for the macro (optional): a file ID, { item = id } or { spell = id } (never a path: the game may not take one);
              used when the macro has no #showtooltip
    cat   = the kind of macro (emote, command, marker, gather): the general icon of
            that kind is used when there is no texture (see ns.categoryIcons); no
            #showtooltip, no texture and no kind: the question mark
    body  = macro text (max 255 characters).
            {774}        -> name of spell 774 in your client's language
            {9634|5487}  -> the first of these spells you know; if none, the last one
            Plain text works too, e.g. "/cast Rejuvenation".

A group:
    label   = name shown in the window and in chat
    icon    = the category's picture in the menu and the settings: a texture path, or
              { spell = ID } / { item = ID }; class groups show their class circle instead
    kind    = "class" (with class = "DRUID" ...): shown for that class by default; other
              classes can switch it on in the settings to look at it
              "profession" (with profession = a spell ID the profession teaches): shown when
              you know that spell; anything else: shown for everyone
    class   = only for this class (e.g. "DRUID"): only that class can make its macros
    untested = true: a note above the list says the macros are not tested in game yet
    icon    = the group's picture in the settings (a file ID, { item = id } or { spell = id })
    perChar = true: character macro, false: general macro (all your characters)

Spell IDs: the number in a Wowhead Classic URL, e.g. .../spell=774/...
]]

-- One general icon per kind of macro; used for macros without a #showtooltip and without
-- an icon of their own (texture).
-- A file ID, or { item = id } / { spell = id }. Anything else gets the question mark.
ns.categoryIcons = {
    emote   = { item = 5976 },
    command = { item = 2901 },
    marker  = 137008,
    chat    = { spell = 1459 },
    gather  = { item = 2447 },
}

ns.groupOrder = { "general", "markers", "emotes", "chat", "consumables",
                  "druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior",
                  "herb", "custom" }

ns.groups = {
    ---------------------------------------------------------------------------
    druid = {
        label = "Druid",
        kind = "class",
        class = "DRUID",
        perChar = true,
        macros = {
            -- Heals: mouseover friend > target friend > yourself
            { name = "Rejuv", section = "Healing", icon = 774,
              desc = "Mouseover heal over time.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {774}" },
            { name = "Regrowth", section = "Healing", icon = 8936,
              desc = "Mouseover heal, plus heal over time.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {8936}" },
            { name = "Healing Touch", section = "Healing", icon = 5185,
              desc = "Mouseover big heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {5185}" },
            { name = "Swiftmend", section = "Healing", icon = 18562,
              desc = "Mouseover instant heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {18562}" },
            { name = "Innervate", section = "Support", icon = 29166,
              desc = "Mouseover mana for a healer.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {29166}" },
            { name = "Curse", section = "Support", icon = 2782,
              desc = "Mouseover curse removal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2782}" },
            { name = "Poison", section = "Support", icon = 2893,
              desc = "Mouseover poison cure: Abolish Poison once you know it, else Cure Poison.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2893|8946}" },
            { name = "MotW", section = "Support", icon = 1126,
              desc = "Mouseover buff.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1126}" },
            { name = "Thorns", section = "Support", icon = 467,
              desc = "Mouseover buff.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {467}" },
            -- Combat res on a dead mouseover / target friend
            { name = "Rebirth", section = "Healing", icon = 20484,
              desc = "Mouseover combat resurrection.",
              body = "#showtooltip {20484}\n/cast [@mouseover,help,dead][help,dead] {20484}" },
            -- Out-of-combat res (new in Forever; skipped if the spell ID differs)
            { name = "Revive", section = "Healing", icon = "Revive", iconFallback = 132132,
              desc = "Mouseover resurrection, out of combat.",
              body = "#showtooltip {Revive}\n/cast [@mouseover,help,dead][help,dead] {Revive}" },
            -- Enemy under the mouse, else your target
            { name = "Roots", section = "Support", icon = 339,
              desc = "Mouseover root.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {339}" },

            -- Forms: "[noform:N] Form" casts only when you are not in that form already (the "!" did
            -- not stop Forever from casting it again, which cost mana and redrew the bars)
            { name = "Cat", section = "Forms", icon = 768,
              desc = "Shifts into Cat Form; pressed again in the form it does nothing.",
              body = "#showtooltip\n/cast [noform:{form:768}] {768}" },
            { name = "Bear", section = "Forms", icon = 5487,
              desc = "Dire Bear once you know it. Pressed again in the form it does nothing.",
              body = "#showtooltip\n/cast [noform:{form:9634|5487}] {9634|5487}" },
            -- From any form (or none): into Cat Form, then the spell.
            -- Already a cat: one press. From another form: the 1st press shifts,
            -- the 2nd casts (Forever: Cat Form is on the global cooldown and a macro
            -- stops after its first global-cooldown spell; no macro or addon can wait).
            -- Prowl never toggles you out of stealth. hold = the card tells you about
            -- the "Hold to keep casting" setting (hold the key: shift, then cast).
            -- (Prowl Off, just above it: Prowl stays on when you press it again, this takes it off)
            { name = "Prowl Off", section = "Stealth and openers", texture = { spell = 1856 },
              desc = "Takes Prowl off.\nPut it in the Form Builder to leave stealth from any form.",
              body = "/cancelaura {5215}" },
            { name = "Prowl", section = "Stealth and openers", icon = 5215, hold = true,
              desc = "From another form it takes two presses (the shift is on the global cooldown).",
              body = "#showtooltip {5215}\n/cast [noform:{form:768}] {768}\n/cast [nostealth] {5215}" },
            { name = "Dash", section = "Stealth and openers", icon = 1850, hold = true,
              desc = "From another form it takes two presses (the shift is on the global cooldown).",
              body = "#showtooltip {1850}\n/cast [noform:{form:768}] {768}\n/cast {1850}" },
            { name = "Moonkin", section = "Forms", icon = 24858,
              desc = "Pressed again in the form it does nothing.",
              body = "#showtooltip\n/cast [noform:{form:24858}] {24858}" },
            -- Smart travel: water -> Aquatic, outdoors -> Travel, indoors -> Cat.
            -- Never toggles you out, and does nothing when you are already in the right form (an empty
            -- "[form:N] ;" clause: pressing it again in Travel does not cast Travel again).
            { name = "Travel", section = "Forms", icon = 783,
              desc = "One button for water, outdoors and indoors. Never shifts you out.",
              body = "#showtooltip [swimming] {1066}; [outdoors] {783}; {768}\n/cast [swimming,form:{form:1066}] ; [swimming] {1066}; [outdoors,form:{form:783}] ; [outdoors] {783}; [form:{form:768}] ; {768}" },
            -- Drops any form and dismounts (its own blue leaf icon, not a spell's)
            { name = "Formless", section = "Forms", texture = { race = true, fallback = { spell = 740 } },   -- your own race icon
              desc = "Back to plain druid.",
              body = "/dismount\n/cancelform" },

            -- Cat openers: the stronger stealth version while prowling, the normal one otherwise
            -- Shred, and Ravage in stealth (both need you behind the target)
            { name = "Shred (Ravage)", section = "Stealth and openers", icon = 6785, icon2 = 5221, iconFallback = 5221,
              desc = "Shred, and Ravage from stealth: both need you behind the target.",
              body = "#showtooltip [stealth] {6785}; {5221}\n/cast [stealth] {6785}; {5221}" },
            -- Rake, and Pounce in stealth (from any side; the usual pair)
            { name = "Rake (Pounce)", section = "Stealth and openers", icon = 9005, icon2 = 1822,
              desc = "Rake, and Pounce from stealth: from any side.",
              body = "#showtooltip [stealth] {9005}; {1822}\n/cast [stealth] {9005}; {1822}" },
        },
    },

    ---------------------------------------------------------------------------
    -- Priest: mouseover heals and buffs, falling back to your target, then you
    priest = {
        label = "Priest",
        kind = "class",
        class = "PRIEST",
        untested = true,
        perChar = true,
        macros = {
            { name = "Heal", section = "Healing", icon = 2060,
              desc = "Mouseover heal: Greater Heal once you know it, else Heal, else Lesser Heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2060|2054|2050}" },
            { name = "Flash Heal", section = "Healing", icon = 2061,
              desc = "Mouseover fast heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2061}" },
            { name = "Renew", section = "Healing", icon = 139,
              desc = "Mouseover heal over time.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {139}" },
            { name = "Shield", section = "Healing", icon = 17,
              desc = "Mouseover Power Word: Shield.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {17}" },
            { name = "Resurrection", section = "Healing", icon = 2006,
              desc = "Mouseover resurrection, out of combat.",
              body = "#showtooltip {2006}\n/cast [@mouseover,help,dead][help,dead] {2006}" },
            { name = "Dispel", section = "Support", icon = 527,
              desc = "Mouseover magic removal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {527}" },
            { name = "Disease", section = "Support", icon = 552,
              desc = "Mouseover disease cure (Abolish Disease once you know it).",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {552|528}" },
            { name = "Fortitude", section = "Support", icon = 1243,
              desc = "Mouseover buff.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1243}" },
            { name = "SW: Pain", section = "Combat", icon = 589,
              desc = "Mouseover damage over time: dot a second enemy without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {589}" },
            { name = "Shadowform", section = "Combat", icon = 15473,
              desc = "Pressed again in the form it does nothing.",
              body = "#showtooltip\n/cast [noform:{form:15473}] {15473}" },
            -- Shadowform stays on when you press it again: this takes it off (your race picture, like
            -- the druid's Formless: back to the plain priest)
            { name = "Shadowform Off", section = "Combat", texture = { race = true, fallback = { spell = 2050 } },
              desc = "Takes Shadowform off.",
              body = "/cancelaura {15473}" },
        },
    },
    ---------------------------------------------------------------------------
    -- Paladin: mouseover heals and blessings
    paladin = {
        label = "Paladin",
        kind = "class",
        class = "PALADIN",
        untested = true,
        perChar = true,
        macros = {
            { name = "Holy Light", section = "Healing", icon = 635,
              desc = "Mouseover big heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {635}" },
            { name = "Flash of Light", section = "Healing", icon = 19750,
              desc = "Mouseover fast heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {19750}" },
            { name = "Holy Shock", section = "Healing", icon = 20473,
              desc = "Mouseover instant heal (talent).",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {20473}" },
            { name = "Lay on Hands", section = "Healing", icon = 633,
              desc = "Mouseover full heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {633}" },
            { name = "Redemption", section = "Healing", icon = 7328,
              desc = "Mouseover resurrection, out of combat.",
              body = "#showtooltip {7328}\n/cast [@mouseover,help,dead][help,dead] {7328}" },
            { name = "Cleanse", section = "Support", icon = 4987,
              desc = "Mouseover poison, disease and magic removal (Purify before you know Cleanse).",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {4987|1152}" },
            { name = "BoP", section = "Support", icon = 1022,
              desc = "Mouseover Blessing of Protection.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1022}" },
            { name = "Might", section = "Blessings", icon = 19740,
              desc = "Mouseover Blessing of Might.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {19740}" },
            { name = "Wisdom", section = "Blessings", icon = 19742,
              desc = "Mouseover Blessing of Wisdom.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {19742}" },
            { name = "Kings", section = "Blessings", icon = 20217,
              desc = "Mouseover Blessing of Kings (talent).",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {20217}" },
            { name = "HoJ", section = "Combat", icon = 853,
              desc = "Mouseover Hammer of Justice: stun without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {853}" },
        },
    },
    ---------------------------------------------------------------------------
    -- Shaman: mouseover heals, cures and shocks
    shaman = {
        label = "Shaman",
        kind = "class",
        class = "SHAMAN",
        untested = true,
        perChar = true,
        macros = {
            { name = "Healing Wave", section = "Healing", icon = 331,
              desc = "Mouseover big heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {331}" },
            { name = "Lesser Wave", section = "Healing", icon = 8004,
              desc = "Mouseover Lesser Healing Wave: the fast heal.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {8004}" },
            { name = "Chain Heal", section = "Healing", icon = 1064,
              desc = "Mouseover heal that jumps to hurt friends nearby.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1064}" },
            { name = "Ancestral Spirit", section = "Healing", icon = 2008,
              desc = "Mouseover resurrection, out of combat.",
              body = "#showtooltip {2008}\n/cast [@mouseover,help,dead][help,dead] {2008}" },
            { name = "Cure Poison", section = "Support", icon = 526,
              desc = "Mouseover poison cure.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {526}" },
            { name = "Cure Disease", section = "Support", icon = 2870,
              desc = "Mouseover disease cure.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2870}" },
            { name = "Water Walking", section = "Support", icon = 546,
              desc = "Mouseover buff.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {546}" },
            { name = "Earth Shock", section = "Combat", icon = 8042,
              desc = "Mouseover interrupt without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {8042}" },
            { name = "Purge", section = "Combat", icon = 370,
              desc = "Mouseover: takes a magic buff off an enemy.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {370}" },
            { name = "Ghost Wolf", section = "Combat", icon = 2645,
              desc = "Pressed again in the form it does nothing.",
              body = "#showtooltip\n/cast [noform:{form:2645}] {2645}" },
            -- Ghost Wolf stays on when you press it again: this takes you out of it and off your mount,
            -- like the druid's Formless (your race picture)
            { name = "Formless", section = "Combat", texture = { race = true, fallback = { spell = 331 } },
              desc = "Out of Ghost Wolf and off your mount.",
              body = "/dismount\n/cancelform" },
        },
    },
    ---------------------------------------------------------------------------
    -- Mage: buffs and crowd control on the unit under your mouse
    mage = {
        label = "Mage",
        kind = "class",
        class = "MAGE",
        untested = true,
        perChar = true,
        macros = {
            { name = "Intellect", section = "Support", icon = 1459,
              desc = "Mouseover Arcane Intellect.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1459}" },
            { name = "Remove Curse", section = "Support", icon = 475,
              desc = "Mouseover Remove Lesser Curse.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {475}" },
            { name = "Slow Fall", section = "Support", icon = 130,
              desc = "Mouseover buff.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {130}" },
            { name = "Polymorph", section = "Combat", icon = 118,
              desc = "Mouseover sheep without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {118}" },
            { name = "Counterspell", section = "Combat", icon = 2139,
              desc = "Mouseover interrupt without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {2139}" },
        },
    },
    ---------------------------------------------------------------------------
    -- Warlock: dots and crowd control on the unit under your mouse
    warlock = {
        label = "Warlock",
        kind = "class",
        class = "WARLOCK",
        untested = true,
        perChar = true,
        macros = {
            { name = "Corruption", section = "Combat", icon = 172,
              desc = "Mouseover damage over time: dot several enemies without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {172}" },
            { name = "Agony", section = "Combat", icon = 980,
              desc = "Mouseover Curse of Agony.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {980}" },
            { name = "Fear", section = "Combat", icon = 5782,
              desc = "Mouseover fear without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {5782}" },
            { name = "Banish", section = "Combat", icon = 710,
              desc = "Mouseover banish (demons and elementals).",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {710}" },
            { name = "Pet Attack", section = "Pet", icon = 6603, texture = { spell = 6603 },
              desc = "Sends your pet at the enemy under your mouse, else at your target.",
              body = "/petattack [@mouseover,harm,nodead][]" },
            { name = "Breath", section = "Support", icon = 5697,
              desc = "Mouseover Unending Breath.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {5697}" },
        },
    },
    ---------------------------------------------------------------------------
    -- Hunter: your pet and marks
    hunter = {
        label = "Hunter",
        kind = "class",
        class = "HUNTER",
        untested = true,
        perChar = true,
        macros = {
            { name = "Attack", section = "Combat", icon = 75,
              desc = "Auto Shot and sends your pet in, with one button.",
              body = "#showtooltip {75}\n/petattack\n/cast !{75}" },
            { name = "Mark", section = "Combat", icon = 1130,
              desc = "Mouseover Hunter's Mark without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {1130}" },
            { name = "Pet Attack", section = "Pet", icon = 6603, texture = { spell = 6603 },
              desc = "Sends your pet at the enemy under your mouse, else at your target.",
              body = "/petattack [@mouseover,harm,nodead][]" },
            { name = "Pet", section = "Pet", icon = 136,
              desc = "Revives a dead pet, calls a missing one, else Mend Pet.",
              body = "#showtooltip\n/cast [@pet,dead] {982}; [nopet] {883}; {136}" },
        },
    },
    ---------------------------------------------------------------------------
    -- Rogue: stealth and interrupts on the unit under your mouse
    rogue = {
        label = "Rogue",
        kind = "class",
        class = "ROGUE",
        untested = true,
        perChar = true,
        macros = {
            { name = "Stealth", section = "Stealth", icon = 1856,   -- the fog picture (Vanish), the one players know as stealth
              desc = "Pressed again in stealth it does nothing.",
              body = "#showtooltip\n/cast [nostealth] {1784}" },
            -- Stealth stays on when you press it again: this takes it off (Prowl's picture: the druid's
            -- Prowl Off has the rogue's fog, this one the druid's cat)
            { name = "Stealth Off", section = "Stealth", texture = { spell = 5215 },
              desc = "Takes Stealth off.",
              body = "/cancelaura {1784}" },
            { name = "Sap", section = "Stealth", icon = 6770,
              desc = "Mouseover Sap without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {6770}" },
            { name = "Kick", section = "Combat", icon = 1766,
              desc = "Mouseover interrupt without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {1766}" },
            { name = "Blind", section = "Combat", icon = 2094,
              desc = "Mouseover Blind without changing target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {2094}" },
        },
    },
    ---------------------------------------------------------------------------
    -- Warrior: the right stance first: in another stance the first press switches, the second casts
    warrior = {
        label = "Warrior",
        kind = "class",
        class = "WARRIOR",
        untested = true,
        perChar = true,
        macros = {
            { name = "Charge", section = "Stances", icon = 100,
              desc = "Charge; from another stance the first press goes to Battle Stance.",
              body = "#showtooltip {100}\n/cast [form:{form:2457}] {100}; {2457}" },
            { name = "Overpower", section = "Stances", icon = 7384,
              desc = "Overpower; from another stance the first press goes to Battle Stance.",
              body = "#showtooltip {7384}\n/cast [form:{form:2457}] {7384}; {2457}" },
            { name = "Intercept", section = "Stances", icon = 20252,
              desc = "Intercept; from another stance the first press goes to Berserker Stance.",
              body = "#showtooltip {20252}\n/cast [form:{form:2458}] {20252}; {2458}" },
            { name = "Taunt", section = "Stances", icon = 355,
              desc = "Taunt; from another stance the first press goes to Defensive Stance.",
              body = "#showtooltip {355}\n/cast [form:{form:71}] {355}; {71}" },
            { name = "Interrupt", section = "Combat", icon = 6552,
              desc = "Pummel in Berserker Stance, Shield Bash in the others (needs a shield).",
              body = "#showtooltip\n/cast [form:{form:2458}] {6552}; {72}" },
        },
    },

    ---------------------------------------------------------------------------
    herb = {
        label = "Herbalism",
        kind = "profession",
        profession = 2383,   -- Find Herbs: every herbalist has it
        icon = { spell = 2383 },
        perChar = false,
        macros = {
            -- Everything for gathering in one button; press again to go back to how you were.
            -- What it does: the value at the end of each line of its card (toggle / on / off).
            { name = "Gather", icon = 2383,
              desc = "Ultimate gathering. Click // on a line to leave it out. Each line also has a value: toggle follows Gather, on / off force it. Press again to switch it all off.",
              body = "#showtooltip {2383}\n/mab gather" },
            { name = "Find Herbs", icon = 2383,
              desc = "Turns the Find Herbs minimap tracking on or off.",
              body = "#showtooltip {2383}\n/mab herbs" },
            -- Hides grass and other ground clutter so herbs stand out; press again to restore
            { name = "Grass", icon = 2383,
              desc = "Hides grass and small ground clutter so herbs stand out. Press again to get your own settings back.",
              body = "#showtooltip {2383}\n/mab grass" },
            { name = "Auto Loot", cat = "gather", texture = { item = 4496 },
              desc = "Switches auto loot on or off.",
              body = "/mab autoloot" },
            { name = "Key Loot", cat = "gather", texture = { item = 15869 },
              desc = "Loot and gather with your Interact key: stand next to a node and press the key. Switches it on or off.",
              body = "/mab keyloot" },
        },
    },

    ---------------------------------------------------------------------------
    -- Useful for every class: handy commands
    general = {
        label = "General",
        icon = "Interface\\Icons\\INV_Misc_Rune_01",   -- the hearthstone
        perChar = false,
        macros = {
            { name = "Dismount", section = "Movement and party", cat = "command", texture = { item = 2411 },
              desc = "Off the mount.",
              body = "/dismount" },
            { name = "Sit", section = "Target and window", cat = "command",
              desc = "Sits down.",
              body = "/sit" },
            { name = "Clear Target", section = "Target and window", cat = "command", texture = 130775,
              desc = "No target.",
              body = "/cleartarget" },
            { name = "Follow", section = "Movement and party", cat = "command",
              desc = "Follows your target.",
              body = "/follow" },
            { name = "Assist", section = "Movement and party", cat = "command",
              desc = "Attack what your friend attacks.",
              body = "/assist" },
            { name = "Inspect", section = "Target and window", cat = "command",
              desc = "Inspects your target.",
              body = "/inspect" },
            { name = "Trade", section = "Target and window", cat = "command", texture = 133784,
              desc = "Opens a trade with your target.",
              body = "/trade" },
            { name = "Ready Check", section = "Movement and party", cat = "command",
              desc = "Group leader or assistant only.",
              body = "/readycheck" },
            { name = "Reload", section = "Target and window", cat = "command", texture = 134063,
              desc = "After changing addons.",
              body = "/reload" },
        },
    },

    ---------------------------------------------------------------------------
    -- Raid markers for every class: the unit under your mouse, else your target,
    -- else yourself (e.g. a tank marker on you). Pressing again takes it off.
    markers = {
        label = "Markers",
        icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",   -- the skull
        perChar = false,
        -- Named like the game names the marker; the card's description lists what it is
        -- usually used for (raid / dungeon conventions; guilds differ).
        macros = {
            { name = "Skull", section = "Marks", cat = "marker", texture = 137008,
              desc = "• Kill this first.\n• Main pull target.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 8" },
            { name = "Cross", section = "Marks", cat = "marker", texture = 137007,
              desc = "• Kill this second.\n• Second target.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 7" },
            { name = "Square", section = "Marks", cat = "marker", texture = 137006,
              desc = "• Hunter trap target.\n• Group meet-up spot.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 6" },
            { name = "Moon", section = "Marks", cat = "marker", texture = 137005,
              desc = "• Polymorph target.\n• Crowd control.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 5" },
            { name = "Triangle", section = "Marks", cat = "marker", texture = 137004,
              desc = "• Crowd control target.\n• Shackle, banish, sap.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 4" },
            { name = "Diamond", section = "Marks", cat = "marker", texture = 137003,
              desc = "• Marks a healer.\n• Third crowd control.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 3" },
            { name = "Circle", section = "Marks", cat = "marker", texture = 137002,
              desc = "• Marks the off tank.\n• Second kill target.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 2" },
            { name = "Star", section = "Marks", cat = "marker", texture = 137001,
              desc = "• Marks the main tank.\n• Put it on yourself.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 1" },
            { name = "Clear Marks", section = "Cleanup", cat = "marker", texture = 255352,
              desc = "Takes the marker off.",
              body = "/tm [@mouseover,exists][@target,exists][@player] 0" },
        },
    },

    ---------------------------------------------------------------------------
    -- Emotes for every class
    emotes = {
        label = "Emotes",
        icon = "Interface\\Icons\\INV_Mask_01",
        perChar = false,
        macros = {
            { name = "Thanks", section = "Greetings", cat = "emote",
              desc = "Thanks the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/thank\n/targetlasttarget [@mouseover,exists]" },
            { name = "Hello", section = "Greetings", cat = "emote",
              desc = "Greets the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/hello\n/targetlasttarget [@mouseover,exists]" },
            { name = "Bye", section = "Greetings", cat = "emote",
              desc = "Says goodbye to the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/bye\n/targetlasttarget [@mouseover,exists]" },
            { name = "Welcome", section = "Greetings", cat = "emote",
              desc = "Welcomes the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/welcome\n/targetlasttarget [@mouseover,exists]" },
            { name = "Congrats", section = "Greetings", cat = "emote",
              desc = "Congratulates the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/congratulate\n/targetlasttarget [@mouseover,exists]" },
            { name = "Sorry", section = "Greetings", cat = "emote", texture = { item = 1251 },
              desc = "Says sorry to the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/sorry\n/targetlasttarget [@mouseover,exists]" },
            { name = "Cheer", section = "Fun", cat = "emote",
              desc = "Cheers at the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/cheer\n/targetlasttarget [@mouseover,exists]" },
            { name = "Dance", section = "Fun", cat = "emote",
              desc = "Dances for the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/dance\n/targetlasttarget [@mouseover,exists]" },
            { name = "Wave", section = "Fun", cat = "emote",
              desc = "Waves at the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/wave\n/targetlasttarget [@mouseover,exists]" },
            { name = "Bow", section = "Fun", cat = "emote",
              desc = "Bows to the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/bow\n/targetlasttarget [@mouseover,exists]" },
            { name = "Laugh", section = "Fun", cat = "emote",
              desc = "Laughs at the unit under your mouse, else your target, else everyone nearby.",
              body = "/target [@mouseover,exists]\n/laugh\n/targetlasttarget [@mouseover,exists]" },
        },
    },

    ---------------------------------------------------------------------------
    -- Food, drink and potions: always the best one in your bags. `best` = what to
    -- pick; Macro Buddy rewrites the macro when your bags change (Consumables.lua)
    consumables = {
        label = "Consumables",
        icon = { item = 118 },   -- Minor Healing Potion, the most basic one
        perChar = false,
        macros = {
            { name = "Eat", best = "food",
              desc = "Uses the food in your bags that heals the most.",
              body = "#showtooltip\n/use {best:food}" },
            { name = "Drink", best = "drink",
              desc = "Uses the drink in your bags that restores the most mana.",
              body = "#showtooltip\n/use {best:drink}" },
            { name = "Health Potion", best = "health",
              desc = "Uses the strongest health potion in your bags.",
              body = "#showtooltip\n/use {best:health}" },
            { name = "Mana Potion", best = "mana",
              desc = "Uses the strongest mana potion in your bags.",
              body = "#showtooltip\n/use {best:mana}" },
            { name = "First Aid", best = "bandage",
              desc = "Bandages yourself with the best bandage in your bags.",
              body = "#showtooltip\n/use [@player] {best:bandage}" },
        },
    },

    ---------------------------------------------------------------------------
    -- Chat lines you type often
    chat = {
        label = "Chat",
        icon = "Interface\\GossipFrame\\GossipGossipIcon",   -- a speech bubble
        perChar = false,
        macros = {
            -- /mab group: raid chat in a raid, party chat in a party (/p in a raid
            -- only reaches your sub-group)
            { name = "Kid Woke Up", section = "Messages", cat = "chat", texture = { spell = 2637 },
              desc = "Be right back: tell the group and go AFK.",
              body = "/mab group Sorry, my kid woke up, brb!\n/afk" },
            { name = "Drinking", section = "Status", cat = "chat", texture = { item = 159 },
              desc = "Tell the group you are drinking.",
              body = "/mab group Drinking, one moment!" },
            { name = "Eating", section = "Status", cat = "chat", texture = { item = 117 },
              desc = "Tell the group you are eating.",
              body = "/mab group Eating, one moment!" },
            { name = "Need Mana", section = "Status", cat = "chat", texture = { item = 2455 },
              desc = "Ask the group for a mana break.",
              body = "/mab group I'm low on mana, can we take a drink break?" },
            { name = "Need Health", section = "Status", cat = "chat", texture = { item = 118 },
              desc = "Ask the group for a break to heal.",
              body = "/mab group I'm low on health, can we take a break to heal?" },
            { name = "Ready", section = "Status", cat = "chat", texture = 132482,
              desc = "Tell the group you are ready.",
              body = "/mab group Ready when you are!" },
            { name = "Wait for Me", section = "Status", cat = "chat", texture = 134376,
              desc = "Ask the group to wait for you.",
              body = "/mab group Please wait for me, I'm coming!" },
            { name = "AFK", section = "Status", cat = "chat", texture = 136090,
              desc = "Tell the group and go AFK. Press again to be back.",
              body = "/mab group AFK for a minute, back soon!\n/afk" },
            { name = "Thanks Group", section = "Messages", cat = "chat", texture = 135942,
              desc = "Thank the group when you leave.",
              body = "/mab group Thanks for the group, see you around!" },
            { name = "My Mob", section = "Messages", cat = "chat", texture = { item = 25 },
              desc = "When someone tries to take the mob you need.",
              body = "/wait\n/s Noo please!! I'm only fighting this mob, so I can loot that." },
        },
    },

    ---------------------------------------------------------------------------
    -- Your own favourites
    custom = {
        label = "Custom",
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        perChar = false,
        macros = {
            -- { name = "Example", body = "#showtooltip\n/cast {774}" },
        },
    },
}
