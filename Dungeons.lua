local _, ns = ...

-- Dungeon guides: written by hand, loaded into RestedXP like any guide
-- (group "Sideline Dungeons"), so a whole group can follow them with
-- Syncline. Inside a dungeon QuestieDB knows no positions, so most steps
-- are a checklist: tick them in RestedXP's guide window (or the leader
-- skips for everyone in Syncline). Steps that can check themselves do:
-- items in the bags (.collect), quests (.accept/.turnin), the entrance (.goto).
--
-- Every line exists in both languages, so the guide has the same lines on
-- every client (Syncline matches steps by line).
local Dungeons = {}
ns.Dungeons = Dungeons

Dungeons.GROUP = "Sideline Dungeons"

local BUBBLE = "|Tinterface/worldmap/chatbubble_64grey.blp:20|t"
-- a step to tick by hand: an aura nobody has (spell 1) never completes by itself
local function tick(text) return "    .aura 1 >>" .. text end

local function de() return ns.Plain(ns.Call(_G.GetLocale)) == "deDE" end
local function t(german, english) return de() and german or english end
local function warn(s) return "|cRXP_WARN_" .. s .. "|r" end
local function enemy(s) return "|cRXP_ENEMY_" .. s .. "|r" end
local function friend(s) return "|cRXP_FRIENDLY_" .. s .. "|r" end
local function loot(s) return "|cRXP_LOOT_" .. s .. "|r" end
local function pick(s) return "|cRXP_PICK_" .. s .. "|r" end

---------------------------------------------------------------------------
-- Dire Maul North – Tribute run
-- Sources: Classic data (QuestieDB) and the WoW Forever tribute guides
-- (games.gg, icy-veins, warcrafttavern): only King Gordok dies, Cho'Rush
-- too stays alive, Kromcrush is sent away with the Gordok Ogre Suit.
---------------------------------------------------------------------------
local function dmTribute()
    local N = {
        moldar = t("Wache Mol'dar", "Guard Mol'dar"),
        kreeg = t("Stampfer Kreeg", "Stomper Kreeg"),
        fengus = t("Wache Fengus", "Guard Fengus"),
        slipkik = t("Wache Slip'kik", "Guard Slip'kik"),
        kromcrush = t("Captain Kromcrush", "Captain Kromcrush"),
        chorush = t("Cho'Rush der Beobachter", "Cho'Rush the Observer"),
        gordok = t("König Gordok", "King Gordok"),
        knot = "Knot Thimblejack",
        mizzle = t("Mizzle der Gewiefte", "Mizzle the Crafty"),
        suit = t("Ogeranzug der Gordok", "Gordok Ogre Suit"),
        suitQuest = t("Der Ogeranzug der Gordok", "The Gordok Ogre Suit"),
        trapQuest = t("Die beschädigte Falle", "A Broken Trap"),
        trap = t("Beschädigte Falle", "Broken Trap"),
        knotQuest = t("Befreit Knot!", "Free Knot!"),
        tasteQuest = t("Der Gordokgeschmackstest", "The Gordok Taste Test"),
    }
    local steps = {
        -- before the run
        {
            "    >>" .. warn(t("Tribut-Run: Nur König Gordok stirbt – alle anderen Bosse leben lassen, auch Cho'Rush.",
                               "Tribute run: only King Gordok dies – leave every other boss alive, Cho'Rush too.")),
            "    .collect 3829,1 >>" .. t("Für die Falle bei Slip'kik (einer reicht): ", "For the trap at Slip'kik (one of you): ") .. loot(t("Frostöl", "Frost Oil")),
            "    .collect 15994,1 >>" .. loot(t("Thoriumapparat", "Thorium Widget")),
        },
        {
            "    >>" .. t("Für den ", "For the ") .. loot(N.suit) .. t(" (einer reicht; Schneider und Lederer brauchen die Hälfte):",
                                                              " (one of you; tailors and leatherworkers need half):"),
            "    .collect 14048,4",
            "    .collect 8170,8",
            "    .collect 14341,2",
        },
        {
            "    .collect 18249,1 >>" .. t("Eingang: ", "Entrance: ") .. loot(t("Mondsichelschlüssel", "Crescent Key"))
                .. t(" (Pusillin, Düsterbruch Ost) – oder Schurke mit Schlossknacken 300",
                     " (Pusillin, Dire Maul East) – or a rogue with Pick Lock 300"),
            tick(t("Innere Tür: Schurke (Schlossknacken 300), ", "Inner door: rogue (Pick Lock 300), ")
                .. loot(t("Mächtige Zephyriumladung", "Powerful Seaforium Charge"))
                .. t(" (nur Ingenieure, 275) oder ", " (engineers only, 275) or ")
                .. loot(t("Echtsilberdietrich", "Truesilver Skeleton Key")) .. t(" (Schmied) – dabei?", " (blacksmith) – got one?")),
        },
        -- there
        {
            "    .goto 1444,62.50,24.90,25 >>" .. t("Zum Eingang von Düsterbruch Nord (Nordwand des Hofs)",
                                                  "To the Dire Maul North entrance (north wall of the courtyard)"),
        },
        {
            "    >>" .. warn(t("Nicht angreifen: ", "Don't attack: ")) .. enemy(N.moldar),
            tick(t("An der Nordwand entlang – nicht in Mol'dars Hof gehen", "Hug the north wall – don't enter Mol'dar's courtyard")),
        },
        {
            "    >>" .. warn(t("Nicht angreifen: ", "Don't attack: ")) .. enemy(N.kreeg),
            tick(t("Warten, bis er umkippt, dann leise vorbei", "Wait until he passes out, then walk past quietly")),
        },
        {
            "    >>" .. warn(t("Nicht angreifen: ", "Don't attack: ")) .. enemy(N.fengus)
                .. t(" – warten, bis er die Rampe im Süden hinunterläuft", " – wait until he walks down the southern ramp"),
            "    .collect 18266,1 >>" .. t("Seine Truhe plündern (Schleicher oder Jäger mit Aspekt des Geparden): ",
                                          "Loot his chest (a stealther or a hunter with Aspect of the Cheetah): ")
                .. loot(t("Schlüssel für die Gordokhoftür", "Gordok Courtyard Key")),
        },
        {
            "    >>" .. BUBBLE .. t("Sprecht mit ", "Talk to ") .. friend(N.knot),
            "    .accept 5518 >>" .. t("Akzeptiert die Quest ", "Accept ") .. N.suitQuest,
            "    >>" .. warn(t("Knot noch NICHT befreien – sonst ist der Anzug weg", "Don't free Knot yet – the suit would be gone")),
            "    .target " .. N.knot,
        },
        {
            "    .collect 18240,1 >>" .. t("Oben aus dem Korb: ", "From the basket upstairs: ") .. loot(t("Ogergerbemittel", "Ogre Tannin"))
                .. t(" – ein Buschklepper erscheint, tanken", " – a Bushwhacker appears, tank it"),
        },
        {
            "    .turnin 5518 >>" .. t("Gebt die Quest ", "Turn in ") .. N.suitQuest .. t(" ab", ""),
            "    .target " .. N.knot,
        },
        {
            "    >>" .. warn(t("Erst wenn ", "Only once ")) .. enemy(N.slipkik) .. warn(t(" ganz außer Sicht ist", " is completely out of sight")),
            "    .accept 1193 >>" .. t("Klickt auf die ", "Click the ") .. pick(N.trap) .. " – " .. N.trapQuest,
            "    .turnin 1193 >>" .. t("Falle reparieren (Frostöl + Thoriumapparat) – Slip'kik friert ein",
                                     "Repair the trap (Frost Oil + Thorium Widget) – Slip'kik freezes"),
        },
        {
            tick(t("Innere Tür öffnen: Schurke, Zephyriumladung oder Echtsilberdietrich",
                   "Open the inner door: rogue, Seaforium Charge or Truesilver Skeleton Key")),
        },
        {
            "    >>" .. warn(t("Nicht angreifen: ", "Don't attack: ")) .. enemy(N.kromcrush),
            tick(t("Außer Sicht den ", "Out of his sight put on the ") .. loot(N.suit)
                .. t(" anziehen, dann mit Kromcrush sprechen – er geht weg", ", then talk to Kromcrush – he storms off")),
        },
        {
            "    >>" .. warn(enemy(N.chorush) .. t(" NICHT vorher töten", " must NOT die first"))
                .. t(" – tanken und unterbrechen (Fluch der Sprachen hilft)", " – tank and interrupt him (Curse of Tongues helps)"),
            tick(enemy(N.gordok) .. t(" töten – nur ihn", " – kill him, and only him")),
            "    .mob " .. N.gordok,
        },
        {
            "    >>" .. t("Zweimal mit ", "Talk to ") .. friend(N.mizzle) .. t(" sprechen – ihr werdet König der Gordok –, dann die ",
                                                                         " twice – you become King of the Gordok – then open the ")
                .. pick(t("Tributtruhe", "Gordok Tribute")) .. t(" öffnen", ""),
            tick(t("Tributtruhe geöffnet", "Tribute chest opened")),
            "    .target " .. N.mizzle,
        },
        {
            "    >>" .. t("Mit den Wachen sprechen – Buffs für 2 Std. (weg beim Tod): Mol'dar +15% Ausdauer, Fengus +200 Angriffskraft, Slip'kik +3% Zauberkrit",
                         "Talk to the guards – buffs for 2 h (lost on death): Mol'dar +15% Stamina, Fengus +200 attack power, Slip'kik +3% spell crit"),
            tick(t("Buffs geholt", "Buffs taken")),
        },
        {
            "    >>" .. t("Optional, erst jetzt: ", "Optional, only now: ") .. friend(N.knot) .. t(" mit einem ", " with a ")
                .. loot(t("Gordokfesselschlüssel", "Gordok Shackle Key")) .. t(" (von Ogern) befreien", " (from ogres) – free him"),
            "    .accept 7429 >>" .. t("Akzeptiert die Quest ", "Accept ") .. N.knotQuest,
            "    .turnin 7429 >>" .. t("Gebt die Quest ", "Turn in ") .. N.knotQuest .. t(" ab", ""),
            "    .target " .. N.knot,
        },
        {
            "    >>" .. t("Optional: bei ", "Optional: at ") .. friend(N.kreeg) .. t(" (er verkauft jetzt Getränke)", " (he sells drinks now)"),
            "    .accept 5528 >>" .. t("Akzeptiert die Quest ", "Accept ") .. N.tasteQuest,
            "    .turnin 5528 >>" .. t("Gebt die Quest ", "Turn in ") .. N.tasteQuest .. t(" ab", ""),
            "    .target " .. N.kreeg,
        },
    }
    return steps
end

-- What to bring, for the checklist in the Dungeons tab: { item, count, who }
-- who = "one": one in the group is enough
local DM_BRING = {
    { item = 18249, count = 1, one = true },       -- Crescent Key
    { item = 3829, count = 1, one = true },        -- Frost Oil
    { item = 15994, count = 1, one = true },       -- Thorium Widget
    { item = 14048, count = 4, one = true },       -- Bolt of Runecloth
    { item = 8170, count = 8, one = true },        -- Rugged Leather
    { item = 14341, count = 2, one = true },       -- Rune Thread
    { item = 18594, count = 1, one = true, door = true }, -- Powerful Seaforium Charge
    { item = 15871, count = 1, one = true, door = true }, -- Truesilver Skeleton Key
}

Dungeons.LIST = {
    {
        key = "dmn-tribute",
        name = "Dire Maul North - Tribute",          -- the same on every client
        title = function() return t("Düsterbruch Nord – Tribut-Run", "Dire Maul North – Tribute run") end,
        about = function() return t("Nur König Gordok töten, alle anderen Bosse leben lassen: Tributtruhe, Buffs der Wachen.",
                                    "Kill only King Gordok, leave every other boss alive: tribute chest, the guards' buffs.") end,
        level = "56–60",
        steps = dmTribute,
        bring = DM_BRING,
    },
}

function Dungeons.Get(key)
    for _, d in ipairs(Dungeons.LIST) do if d.key == key then return d end end
end

function Dungeons.Text(d)
    local lines = {
        "#forever",
        "#name " .. d.name,
        "#version 1",
        "#group " .. Dungeons.GROUP,
        "#displayname " .. d.title(),
    }
    for _, step in ipairs(d.steps()) do
        lines[#lines + 1] = "step"
        for _, l in ipairs(step) do lines[#lines + 1] = l end
    end
    return table.concat(ns.GuideBuilder.Pad(lines), "\n") .. "\n"
end

-- into RestedXP's guide list (also so Syncline finds it for the group)
function Dungeons.RegisterAll()
    for _, d in ipairs(Dungeons.LIST) do
        ns.RXPAdapter.RegisterGuide(Dungeons.Text(d), d.name, Dungeons.GROUP)
    end
end

function Dungeons.Start(key)
    local d = Dungeons.Get(key)
    if not d then return false end
    local ok = ns.RXPAdapter.StartGuide(Dungeons.Text(d), d.name, Dungeons.GROUP)
    ns.Print(ok and string.format(ns.L.DUNGEON_STARTED, d.title()) or ns.L.NO_RXP)
    return ok
end

-- checklist: { { item, count, have (bags), bank, door } }
function Dungeons.Bring(d)
    local out = {}
    for _, b in ipairs(d.bring or {}) do
        local bags, bank = ns.Needs.Where(b.item)
        out[#out + 1] = { item = b.item, count = b.count, have = bags, bank = bank, door = b.door, one = b.one }
    end
    return out
end

return Dungeons
