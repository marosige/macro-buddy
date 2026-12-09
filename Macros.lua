local ADDON, ns = ...

--[[
Macro list. Edit freely, then /reload and /mab make.

A macro:
    name  = macro name (max 16 characters), shown on the action button.
            Macro Buddy only updates or deletes macros it created itself;
            a macro of yours with the same name is left alone (and this one skipped).
    body  = macro text (max 255 characters).
            {774}        -> name of spell 774 in your client's language
            {9634|5487}  -> the first of these spells you know; if none, the last one
            Plain text works too, e.g. "/cast Rejuvenation".

A group:
    label   = name shown in chat
    class   = only for this class (e.g. "DRUID"), optional
    perChar = true: character macro, false: general macro (all your characters)

Spell IDs: the number in a Wowhead Classic URL, e.g. .../spell=774/...
]]

ns.groupOrder = { "druid", "herb", "custom" }

ns.groups = {
    ---------------------------------------------------------------------------
    druid = {
        label = "Druid",
        class = "DRUID",
        perChar = true,
        macros = {
            -- Heals: mouseover friend > target friend > yourself
            { name = "Rejuv",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {774}" },
            { name = "Regrowth",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {8936}" },
            { name = "Healing Touch",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {5185}" },
            { name = "Swiftmend",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {18562}" },
            { name = "Innervate",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {29166}" },
            { name = "Curse",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2782}" },
            { name = "Poison",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2893|8946}" },
            { name = "MotW",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1126}" },
            { name = "Thorns",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {467}" },
            -- Combat res on a dead mouseover / target friend
            { name = "Rebirth",
              body = "#showtooltip\n/cast [@mouseover,help,dead][help,dead] {20484}" },
            -- Out-of-combat res (new in Forever; skipped if the spell ID differs)
            { name = "Revive",
              body = "#showtooltip\n/cast [@mouseover,help,dead][help,dead] {50769}" },
            -- Enemy under the mouse, else your target
            { name = "Roots",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {339}" },

            -- Forms ("!" = never toggles you out of the form you are in)
            { name = "Cat",
              body = "#showtooltip\n/cast !{768}" },
            { name = "Bear",
              body = "#showtooltip\n/cast !{9634|5487}" },
            -- From any form (or none): into Cat Form, then the spell.
            -- Already a cat: one press. From another form: the 1st press shifts,
            -- the 2nd casts (the game applies the form change only after the press).
            -- Prowl never toggles you out of stealth.
            { name = "Prowl",
              body = "#showtooltip {5215}\n/cast !{768}\n/cast [nostealth] {5215}" },
            { name = "Dash",
              body = "#showtooltip {1850}\n/cast !{768}\n/cast {1850}" },
            { name = "Moonkin",
              body = "#showtooltip\n/cast !{24858}" },
            -- Smart travel: water -> Aquatic, outdoors -> Travel, indoors -> Cat.
            -- Never toggles you out either.
            { name = "Travel",
              body = "#showtooltip\n/cast [swimming] !{1066}; [outdoors] !{783}; !{768}" },
            -- "Human form": drops any form (shows the Healing Touch icon)
            { name = "Caster",
              body = "#showtooltip {5185}\n/cancelform" },

            -- Cat openers: the stronger stealth version while prowling, the normal one otherwise
            -- Behind the target: Ravage in stealth, else Shred
            { name = "Behind",
              body = "#showtooltip\n/cast [stealth] {6785}; {5221}" },
            -- In front of the target: Pounce in stealth, else Claw
            { name = "Front",
              body = "#showtooltip\n/cast [stealth] {9005}; {1082}" },
        },
    },

    ---------------------------------------------------------------------------
    herb = {
        label = "Herbalism",
        perChar = false,
        macros = {
            -- Hides grass and other ground clutter so herbs stand out; press again to restore
            { name = "Grass",
              body = "#showtooltip {2383}\n/mab grass" },
            { name = "Find Herbs",
              body = "#showtooltip\n/cast {2383}" },
            { name = "Auto Loot",
              body = "/run local on=GetCVar('autoLootDefault')=='1' SetCVar('autoLootDefault',on and '0' or '1') print('Auto loot: '..(on and 'OFF' or 'ON'))" },
        },
    },

    ---------------------------------------------------------------------------
    -- Your own favourites
    custom = {
        label = "Custom",
        perChar = false,
        macros = {
            -- { name = "Example", body = "#showtooltip\n/cast {774}" },
        },
    },
}
