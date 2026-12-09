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
    texture = icon of the macro itself (optional), e.g. "INV_Misc_Note_01" or a path
            under Interface/Icons; default: the #showtooltip icon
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

ns.groupOrder = { "general", "druid", "herb", "custom" }

ns.groups = {
    ---------------------------------------------------------------------------
    druid = {
        label = "Druid",
        class = "DRUID",
        perChar = true,
        macros = {
            -- Heals: mouseover friend > target friend > yourself
            { name = "Rejuv", icon = 774,
              desc = "Casts Rejuvenation on the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {774}" },
            { name = "Regrowth", icon = 8936,
              desc = "Casts Regrowth on the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {8936}" },
            { name = "Healing Touch", icon = 5185,
              desc = "Casts Healing Touch on the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {5185}" },
            { name = "Swiftmend", icon = 18562,
              desc = "Casts Swiftmend on the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {18562}" },
            { name = "Innervate", icon = 29166,
              desc = "Casts Innervate on the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {29166}" },
            { name = "Curse", icon = 2782,
              desc = "Removes a curse from the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2782}" },
            { name = "Poison", icon = 2893,
              desc = "Removes a poison from the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {2893|8946}" },
            { name = "MotW", icon = 1126,
              desc = "Buffs the friend under your mouse, else your target, else yourself, with Mark of the Wild.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {1126}" },
            { name = "Thorns", icon = 467,
              desc = "Casts Thorns on the friend under your mouse, else your target, else yourself.",
              body = "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {467}" },
            -- Combat res on a dead mouseover / target friend
            { name = "Rebirth", icon = 20484,
              desc = "Combat resurrection for the dead friend under your mouse or your dead target.",
              body = "#showtooltip\n/cast [@mouseover,help,dead][help,dead] {20484}" },
            -- Out-of-combat res (new in Forever; skipped if the spell ID differs)
            { name = "Revive", icon = 50769,
              desc = "Resurrects the dead friend under your mouse or your dead target (out of combat).",
              body = "#showtooltip\n/cast [@mouseover,help,dead][help,dead] {50769}" },
            -- Enemy under the mouse, else your target
            { name = "Roots", icon = 339,
              desc = "Entangling Roots on the enemy under your mouse, else your target.",
              body = "#showtooltip\n/cast [@mouseover,harm,nodead][] {339}" },

            -- Forms ("!" = never toggles you out of the form you are in)
            { name = "Cat", icon = 768,
              desc = "Puts you in Cat Form, or switches you into it from another form. Never takes you out of it.",
              body = "#showtooltip\n/cast !{768}" },
            { name = "Bear", icon = 5487,
              desc = "Puts you in Bear Form (Dire Bear once you know it), or switches you into it. Never takes you out of it.",
              body = "#showtooltip\n/cast !{9634|5487}" },
            -- From any form (or none): into Cat Form, then the spell.
            -- Already a cat: one press. From another form: the 1st press shifts,
            -- the 2nd casts (the game applies the form change only after the press).
            -- Prowl never toggles you out of stealth.
            { name = "Prowl", icon = 5215,
              desc = "Switches you into Cat Form from any form, then Prowls. Never takes you out of stealth.",
              body = "#showtooltip {5215}\n/cast !{768}\n/cast [nostealth] {5215}" },
            { name = "Dash", icon = 1850,
              desc = "Switches you into Cat Form from any form, then Dashes.",
              body = "#showtooltip {1850}\n/cast !{768}\n/cast {1850}" },
            { name = "Moonkin", icon = 24858,
              desc = "Puts you in Moonkin Form, or switches you into it. Never takes you out of it.",
              body = "#showtooltip\n/cast !{24858}" },
            -- Smart travel: water -> Aquatic, outdoors -> Travel, indoors -> Cat.
            -- Never toggles you out either.
            { name = "Travel", icon = 783,
              desc = "Water: Aquatic Form. Outside: Travel Form. Indoors: Cat Form. Never takes you out of a form.",
              body = "#showtooltip\n/cast [swimming] !{1066}; [outdoors] !{783}; !{768}" },
            -- "Human form": drops any form and dismounts (shows the Healing Touch icon)
            { name = "Caster", icon = 5185,
              desc = "Your true human form button: takes you out of any form and off your mount.",
              body = "#showtooltip {5185}\n/dismount\n/cancelform" },

            -- Cat openers: the stronger stealth version while prowling, the normal one otherwise
            -- Behind the target: Ravage in stealth, else Shred
            { name = "Behind", icon = 5221,
              desc = "Cat opener from behind: Ravage while stealthed, Shred otherwise.",
              body = "#showtooltip\n/cast [stealth] {6785}; {5221}" },
            -- In front of the target: Pounce in stealth, else Claw
            { name = "Front", icon = 1082,
              desc = "Cat opener from the front: Pounce while stealthed, Claw otherwise.",
              body = "#showtooltip\n/cast [stealth] {9005}; {1082}" },
        },
    },

    ---------------------------------------------------------------------------
    herb = {
        label = "Herbalism",
        perChar = false,
        macros = {
            -- Hides grass and other ground clutter so herbs stand out; press again to restore
            { name = "Grass", icon = 2383,
              desc = "Hides grass and small ground clutter so herbs stand out. Press again to get your own settings back.",
              body = "#showtooltip {2383}\n/mab grass" },
            { name = "Find Herbs", icon = 2383,
              desc = "Turns the Find Herbs minimap tracking on.",
              body = "#showtooltip\n/cast {2383}" },
            { name = "Auto Loot", 
              desc = "Switches auto loot on or off, handy while gathering.",
              body = "/run local on=GetCVar('autoLootDefault')=='1' SetCVar('autoLootDefault',on and '0' or '1') print('Auto loot: '..(on and 'OFF' or 'ON'))" },
        },
    },

    ---------------------------------------------------------------------------
    -- Useful for every class: handy commands, raid markers and emotes
    general = {
        label = "General",
        perChar = false,
        macros = {
            { name = "Hearth", item = 6948,
              desc = "Uses your Hearthstone.",
              body = "#showtooltip\n/use item:6948" },
            { name = "Dismount", texture = "INV_Misc_Note_01",
              desc = "Gets you off your mount.",
              body = "/dismount" },
            { name = "Sit", texture = "INV_Misc_Note_01",
              desc = "Sits down.",
              body = "/sit" },
            { name = "Mark Skull", texture = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
              desc = "Marks the enemy under your mouse (else your target) with the skull.",
              body = "/tm [@mouseover,harm,nodead][] 8" },
            { name = "Mark Cross", texture = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_7",
              desc = "Marks the enemy under your mouse (else your target) with the cross.",
              body = "/tm [@mouseover,harm,nodead][] 7" },
            { name = "Clear Marks", texture = "INV_Misc_Note_01",
              desc = "Removes the mark from the unit under your mouse, else from your target.",
              body = "/tm [@mouseover,exists][] 0" },
            { name = "Clear Target", texture = "INV_Misc_Note_01",
              desc = "Drops your current target.",
              body = "/cleartarget" },
            { name = "Follow", texture = "INV_Misc_Note_01",
              desc = "Follows your target.",
              body = "/follow" },
            { name = "Assist", texture = "INV_Misc_Note_01",
              desc = "Targets what your target is attacking.",
              body = "/assist" },
            { name = "Inspect", texture = "INV_Misc_Note_01",
              desc = "Inspects your target.",
              body = "/inspect" },
            { name = "Trade", texture = "INV_Misc_Note_01",
              desc = "Opens a trade with your target.",
              body = "/trade" },
            { name = "Ready Check", texture = "INV_Misc_Note_01",
              desc = "Starts a ready check (group leader or assistant).",
              body = "/readycheck" },
            { name = "Reload", texture = "INV_Misc_Note_01",
              desc = "Reloads the UI.",
              body = "/reload" },
            { name = "Thanks", texture = "INV_Misc_Note_01",
              desc = "Thanks your target.",
              body = "/thank" },
            { name = "Hello", texture = "INV_Misc_Note_01",
              desc = "Greets your target.",
              body = "/hello" },
            { name = "Bye", texture = "INV_Misc_Note_01",
              desc = "Says goodbye to your target.",
              body = "/bye" },
            { name = "Welcome", texture = "INV_Misc_Note_01",
              desc = "Welcomes your target.",
              body = "/welcome" },
            { name = "Congrats", texture = "INV_Misc_Note_01",
              desc = "Congratulates your target.",
              body = "/congratulate" },
            { name = "Sorry", texture = "INV_Misc_Note_01",
              desc = "Says sorry to your target.",
              body = "/sorry" },
            { name = "Cheer", texture = "INV_Misc_Note_01",
              desc = "Cheers.",
              body = "/cheer" },
            { name = "Dance", texture = "INV_Misc_Note_01",
              desc = "Dances.",
              body = "/dance" },
            { name = "Wave", texture = "INV_Misc_Note_01",
              desc = "Waves at your target.",
              body = "/wave" },
            { name = "Bow", texture = "INV_Misc_Note_01",
              desc = "Bows to your target.",
              body = "/bow" },
            { name = "Laugh", texture = "INV_Misc_Note_01",
              desc = "Laughs.",
              body = "/laugh" },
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
