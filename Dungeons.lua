local _, ns = ...

-- Extra guides – dungeons and quest lines: written by hand, loaded into
-- RestedXP like any guide (group "Sideline Guides"), so a whole group can follow them with
-- Syncline. Inside a dungeon QuestieDB knows no positions, so most steps
-- are a checklist: tick them in RestedXP's guide window (or the leader
-- skips for everyone in Syncline). Steps that can check themselves do:
-- items in the bags (.collect), quests (.accept/.turnin), the entrance (.goto).
--
-- Every line exists in both languages, so the guide has the same lines on
-- every client (Syncline matches steps by line).
local Dungeons = {}
ns.Dungeons = Dungeons

Dungeons.GROUP = "Sideline Guides"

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
            "    >>" .. t("Zweimal mit ", "Talk to ") .. friend(N.mizzle) .. t(" sprechen – ihr werdet König der Gordok –, dann die Truhe ",
                                                                         " twice – you become King of the Gordok – then open the ")
                .. pick(t("Tribut der Gordok", "Gordok Tribute")) .. t(" öffnen", ""),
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

---------------------------------------------------------------------------
-- Mount Hyjal – The Staff of the Mountain (WoW Forever quest line).
-- Only the order is written here (from a players' guide); quest givers,
-- positions and objectives come from QuestieDB when the guide is built.
-- A = accept, D = do the objectives, T = turn in, N = a step written by hand
---------------------------------------------------------------------------
local HYJAL = 2482

local function hyjalScript()
    local s = {}
    local function A(id) s[#s + 1] = { "A", id } end
    local function D(id) s[#s + 1] = { "D", id } end
    local function T(id) s[#s + 1] = { "T", id } end
    local function N(lines, point) s[#s + 1] = { "N", lines = lines, point = point } end
    -- 1: six quests, one after the other
    for _, id in ipairs({ 96321, 96131, 92612, 96209, 95006, 93773 }) do A(id); T(id) end
    -- 2: two at Ketharas
    A(96930); A(92171)
    -- 3: Skylord Omnuron, the jewel from the harpy nests (keep it for now)
    T(92171); A(92500); D(92500)
    -- the crow
    T(96930); A(96931)
    -- 4: the Crow Effigy on the bridge
    N({ "    >>" .. t("Rechtsklick auf das ", "Right-click the ") .. pick(t("Krähenbildnis", "Crow Effigy"))
            .. t(" auf der Brücke – Jereman erscheint", " on the bridge – Jereman appears") },
      { map = HYJAL, x = 41.0, y = 45.0 })
    T(96931)
    -- 5: two wild gods (Kala'th's venison is only for completion)
    A(96939); A(96964)
    N({ "    >>" .. t("Optional: ", "Optional: ") .. t("„Aggressives Wildbret“ braucht ihr nur, wenn ihr alles machen wollt",
                                                  "\"Violent Venison\" is only needed for completion"),
        tick(t("Weiter", "Go on")) })
    -- 6, 7: Marrosis and Renalard, the drop of life and the ashes (keep them)
    T(96939); A(92317); D(92317)
    T(96964); A(92335); D(92335)
    -- 8: fly back
    N({ tick(t("Fliegt vom Gipfel der Ewigkeit ins Besudelte Vorgebirge", "Fly from Summit of Eternity to Tainted Foothills")) })
    -- 9: hand in all three at Ketharas
    T(92500); T(92317); T(92335)
    -- 10: the last quest line, one at a time
    A(90647)
    N({ tick(t("Zurück zum Gipfel der Ewigkeit – zu Tiala Weißmähne", "Back to Summit of Eternity – to Tiala Whitemane")) })
    T(90647)
    A(92169); D(92169); T(92169)
    A(92833); D(92833); T(92833)
    A(93848); T(93848)
    return s
end

---------------------------------------------------------------------------
-- Breastplate of the Chromatic Flight (quest 5166): Awbee in UBRS ->
-- Haleh (Winterspring) -> Jeziba (Andorhal) -> Catalogue of the Wayward.
---------------------------------------------------------------------------
local function chromaticScript()
    local s = {}
    local function A(id) s[#s + 1] = { "A", id } end
    local function D(id) s[#s + 1] = { "D", id } end
    local function T(id) s[#s + 1] = { "T", id } end
    local function N(lines, point) s[#s + 1] = { "N", lines = lines, point = point } end
    N({ "    >>" .. t("Ab Stufe 57, mit Gruppe für UBRS und Stratholme. Mitbringen: 1 Chromatischer Knochenpanzer (Gyth, sehr selten), 10 Glänzende chromatische Schuppen, 10 Blut von Helden, 10 Ausgefranste Monstrositätenstickereien",
                     "From level 57, with a group for UBRS and Stratholme. Bring: 1 Chromatic Carapace (Gyth, very rare), 10 Brilliant Chromatic Scales, 10 Blood of Heroes, 10 Frayed Abomination Stitchings"),
        tick(t("Los geht's", "Let's go")) })
    N({ "    >>" .. t("In der Oberen Blackrockspitze: ", "In Upper Blackrock Spire: ") .. "|cRXP_FRIENDLY_Awbee|r"
            .. t(" auf dem Vorsprung hinter der Arena", " on the ledge behind the arena"),
        tick(t("Bei Awbee", "At Awbee")) })
    A(5160)
    N({ "    >>" .. t("Haleh steht oben auf Mazthoril (Winterspring) – in der Höhle über die Rune nach oben",
                     "Haleh stands on top of Mazthoril (Winterspring) – up through the rune in the cave"),
        tick(t("Bei Haleh", "At Haleh")) })
    T(5160); A(5161); T(5161); A(5162)
    T(5162); A(5164); T(5164); A(5166); D(5166); T(5166)
    return s
end

-- Dawn's Gambit: Tinkee (Burning Steppes) – Felnok (Everlook) – eggs in UBRS –
-- Leonid and Betina (Light's Hope). The item clears the students in
-- Scholomance's Viewing Room.
local function dawnScript()
    local s = {}
    local function A(id) s[#s + 1] = { "A", id } end
    local function D(id) s[#s + 1] = { "D", id } end
    local function T(id) s[#s + 1] = { "T", id } end
    local function N(lines, point) s[#s + 1] = { "N", lines = lines, point = point } end
    N({ "    >>" .. t("Ab Stufe 52. Für die Dracheneier brauchst du eine Gruppe für die Obere Blackrockspitze (Stufe 60), für die Falle eine für Scholomance.",
                     "From level 52. For the dragon eggs you need a group for Upper Blackrock Spire (level 60), for the trap one for Scholomance."),
        tick(t("Los geht's", "Let's go")) })
    A(4726)
    N({ "    >>" .. t("Benutze Tinkees Gerät auf die Brutlinge, töte sie und plündere die Brutlingessenz",
                     "Use Tinkee's device on the broodlings, kill them and loot the Broodling Essence"),
        tick(t("Gerät benutzt", "Device used")) })
    D(4726); T(4726); A(4808)
    N({ "    >>" .. t("Weiter nach Winterspring: Felnok steht in Everlook",
                     "On to Winterspring: Felnok is in Everlook"),
        tick(t("In Everlook", "In Everlook")) })
    T(4808); A(4809); D(4809); T(4809); A(4810)
    N({ "    >>" .. t("Zurück zu Tinkee in die Brennende Steppe",
                     "Back to Tinkee in the Burning Steppes"),
        tick(t("Bei Tinkee", "At Tinkee")) })
    T(4810)
    N({ "    >>" .. t("Bist du noch nicht 60, gibt Tinkee die nächste Quest später: dann holt dich die Quest „Tinkee Steamboil“ zurück",
                     "Not level 60 yet? Tinkee gives the next quest later – the quest \"Tinkee Steamboil\" brings you back"),
        tick(t("Stufe 60", "Level 60")) })
    A(4734)
    N({ "    >>" .. t("In der Oberen Blackrockspitze: teste den Prototyp an einem Ei im Horst (der Raum mit dem Ei-Event)",
                     "In Upper Blackrock Spire: test the prototype on an egg in the rookery (the room with the egg event)"),
        tick(t("Ei getestet", "Egg tested")) })
    D(4734); T(4734); A(4735)
    N({ "    >>" .. t("Wieder in den Horst der Oberen Blackrockspitze: 8 Dracheneier einsammeln",
                     "Back into the Upper Blackrock Spire rookery: collect 8 dragon eggs"),
        tick(t("8 Eier", "8 eggs")) })
    D(4735); T(4735); A(5522)
    N({ "    >>" .. t("In die Östlichen Pestländer zur Kapelle des hoffnungsvollen Lichts",
                     "To Light's Hope Chapel in the Eastern Plaguelands"),
        tick(t("An der Kapelle", "At the chapel")) })
    T(5522); A(5531); T(5531); A(4771)
    N({ "    >>" .. t("In Scholomance, im Vorführraum (Vectus und Marduk Blackpool mit den Studenten): stell die Dämmerungstrickfalle auf. Die Studenten verlieren fast alle Lebenspunkte – mit Flächenschaden wegmachen, dann Vectus töten",
                     "In Scholomance, in the Viewing Room (Vectus and Marduk Blackpool with the students): place Dawn's Gambit. The students lose most of their health – clear them with AoE, then kill Vectus"),
        tick(t("Falle gestellt", "Trap placed")) })
    D(4771); T(4771)
    N({ "    >>" .. t("Die Falle hat nur eine Ladung. Für den nächsten Run holst du dir bei Betina Bigglezink an der Kapelle eine neue",
                     "The trap has a single charge. For the next run, get a new one from Betina Bigglezink at the chapel"),
        tick(t("Fertig", "Done")) })
    return s
end

-- The ghost katana (Forever): the pylon chain in Shen'dralas leads to Vindael,
-- the ghost smith. His unfinished sword only crosses into the spirit realm
-- when you die carrying it and release your spirit.
local function katanaScript()
    local s = {}
    local function A(id) s[#s + 1] = { "A", id } end
    local function D(id) s[#s + 1] = { "D", id } end
    local function T(id) s[#s + 1] = { "T", id } end
    local function N(lines, point) s[#s + 1] = { "N", lines = lines, point = point } end
    N({ "    >>" .. t("Ab Stufe 35, alles in Shen'dralas. Am Ende wählst du: Einhandschwert (das Geister-Katana), Dolch oder Zweihänder",
                     "From level 35, all in Shen'dralas. At the end you pick: one-hand sword (the ghost katana), dagger or two-hander"),
        tick(t("Los geht's", "Let's go")) })
    N({ "    >>" .. t("Die Reihe beginnt an einem ", "The chain starts at a ") .. pick(t("Pylon der Shen'dralar", "Shen'dralar Pylon"))
            .. t(" – Rechtsklick darauf", " – right-click it"),
        tick(t("Pylon gefunden", "Pylon found")) })
    A(92914)
    -- three pylons to find (QuestieDB only knows the temple one): west, east, temple
    local SHEN = 2652
    N({ "    .complete 92914,1 >>" .. t("Findet den westlichen ", "Find the western ") .. pick(t("Pylon der Shen'dralar", "Shen'dralar Pylon")) },
      { map = SHEN, x = 43.56, y = 34.29 })
    N({ "    .complete 92914,2 >>" .. t("Findet den östlichen ", "Find the eastern ") .. pick(t("Pylon der Shen'dralar", "Shen'dralar Pylon")) },
      { map = SHEN, x = 73.33, y = 23.09 })
    N({ "    .complete 92914,3 >>" .. t("Findet den Pylon am Tempel", "Find the pylon at the temple") },
      { map = SHEN, x = 47.38, y = 77.31 })
    T(92914)
    A(96010); D(96010); T(96010)
    A(96018)
    N({ "    >>" .. t("Hol das ", "Get the ") .. loot(t("Manasieb", "Mana Sieve")) .. t(" im Tempel von Shen'dralas, sammle damit die Manakristalle und lade die Pylonen auf",
                     " inside the temple of Shen'dralas, collect the mana crystals with it and charge the pylons"),
        tick(t("Pylonen geladen", "Pylons charged")) })
    D(96018); T(96018)
    A(93016); D(93016); T(93016)
    A(93394); T(93394)
    A(93450)
    N({ "    >>" .. t("Nimm das ", "Take the ") .. pick(t("Unvollendete meisterliche Schwert", "Unfinished Masterwork Sword"))
            .. t(" von Vindaels Amboss", " from Vindael's anvil"),
        tick(t("Schwert genommen", "Sword taken")) })
    N({ "    >>" .. warn(t("Stirb mit dem Schwert in der Tasche und lass deinen Geist frei", "Die with the sword in your bags and release your spirit"))
            .. t(" – als Geist wird es zur geisterhaften Klinge. Dann zurück zur Leiche und wiederbeleben",
                 " – as a ghost it turns into the Phantasmal Blade. Then run back to your corpse and resurrect"),
        tick(t("Klinge geholt", "Blade claimed")) })
    D(93450); T(93450)
    A(93546); D(93546); T(93546)
    A(96060)
    N({ "    >>" .. t("Benutze die geisterhafte Klinge auf Wildtiere in Shen'dralas (Bären, Blinde Kreischer) – 8 Stück",
                     "Use the Phantasmal Blade on wildlife in Shen'dralas (bears, Blind Screechers) – 8 of them"),
        tick(t("8 Wildtiere", "8 wildlife")) })
    D(96060); T(96060)
    N({ "    >>" .. t("Belohnung wählen: das Einhandschwert ist das Geister-Katana",
                     "Pick your reward: the one-hand sword is the ghost katana"),
        tick(t("Fertig", "Done")) })
    return s
end

local CHROMATIC_BRING = {
    { item = 12871, count = 1 },    -- Chromatic Carapace (Gyth)
    { item = 12607, count = 10 },   -- Brilliant Chromatic Scale
    { item = 12938, count = 10 },   -- Blood of Heroes
    { item = 12735, count = 10 },   -- Frayed Abomination Stitching
}

-- the guide text from a script: quest givers, places and objectives from QuestieDB
local function scriptText(d)
    local QS = ns.QuestSource
    if not (QS and QS.Ready()) then return nil end
    local picks, byId = {}, {}
    local function P(id)
        if byId[id] then return byId[id] end
        local st = QS.PickGiver(id, "s", nil, true)
        local fin = QS.PickGiver(id, "f", nil, true)
        if fin and not fin.map then fin = nil end
        local p = { questId = id, name = ns.QuestLabel(id), starter = st, finisher = fin }
        p.obj = QS.Objectives(id, st and st.map and st or nil)
        byId[id] = p
        picks[#picks + 1] = p
        return p
    end
    local route = {}
    for _, a in ipairs(d.script()) do
        if a[1] == "N" then
            route[#route + 1] = { kind = "note", lines = a.lines, point = a.point }
        else
            local p = P(a[2])
            if a[1] == "A" then
                route[#route + 1] = { kind = "accept", quest = p, point = p.starter and p.starter.map and p.starter or nil }
            elseif a[1] == "D" then
                local o = p.obj
                route[#route + 1] = { kind = "do", quest = p, point = o and o.targets and o.targets[1] and o.targets[1].point }
            else
                route[#route + 1] = { kind = "turnin", quest = p, point = p.finisher or (p.starter and p.starter.map and p.starter) }
            end
        end
    end
    return (ns.GuideBuilder.Build(picks, nil, d.name, ns.L, { route = route, display = d.title(), group = Dungeons.GROUP }))
end

-- What to bring, for the checklist in the Dungeons tab: { item, count, who }
-- who = "one": one in the group is enough
---------------------------------------------------------------------------
-- Quel'Shalla (Forever secret): Sonya's Darkened Glaive from the Barrow Deeps
-- is cleansed via Maerion (Hyjal) and Lydros (Dire Maul), then filled with
-- demon power at Umbrinoth. The quests aren't in QuestieDB yet, so the steps
-- are hand-written (sources: icy-veins, kami-labs / wowforever.be, Dec 2026).
---------------------------------------------------------------------------
local function quelShalla()
    local glaive = loot(t("Sonyas verdunkelte Gleve", "Sonya's Darkened Glaive"))
    local maerion = friend("Maerion Thaelemaches")
    local steps = {
        {
            "    >>" .. t("Geheime Questreihe (Stufe 60). Du brauchst die ", "Secret quest line (level 60). You need ") .. glaive
                .. t(" – Beute von Sonya Darkhallow, dem letzten Boss der Barrow Deeps (Raid). Selten, und mit −11 Ausdauer sieht sie wie Müll aus: nicht entzaubern!",
                     " – loot from Sonya Darkhallow, the last boss of the Barrow Deeps raid. Rare, and with −11 Stamina it looks like junk: don't disenchant it!"),
            tick(t("Gleve im Gepäck", "Got the glaive")),
        },
        {
            "    .goto 2482,63.41,26.10 >>" .. t("Leg die Gleve an und sprich mit ", "Equip the glaive and talk to ") .. maerion
                .. t(" am Berg Hyjal, bei Dae'gun", " on Mount Hyjal, at Dae'gun"),
            tick(t("Mit Maerion gesprochen", "Talked to Maerion")),
        },
        {
            "    >>" .. t("Düsterbruch West, Bibliothek: ", "Dire Maul West, the library: ") .. friend(t("Hüter des Wissens Lydros", "Lorekeeper Lydros"))
                .. t(" untersucht die Klinge. Für die Tür brauchst du den ", " studies the blade. For the door you need the ")
                .. loot(t("Mondsichelschlüssel", "Crescent Key")) .. t(" (Pusillin, Düsterbruch Ost)", " (Pusillin, Dire Maul East)"),
            tick(t("Bei Lydros", "At Lydros")),
        },
        {
            "    .goto 2482,63.41,26.10 >>" .. t("Zurück zu ", "Back to ") .. maerion .. t(" – er schickt dich zum Dämon, der die Klinge verdorben hat",
                                                                                    " – he sends you to the demon that corrupted the blade"),
            tick(t("Kampfquest von Maerion", "Combat quest from Maerion")),
        },
        {
            "    >>" .. t("Barrow Deeps: Sonya besiegen, dann ", "Barrow Deeps: defeat Sonya, then ") .. warn(t("Sonya mit einem normalen Wiederbelebungszauber anvisieren", "target Sonya with a standard resurrection spell"))
                .. t(" (Priester, Paladin, Schamane, Druide). Sprich mit ihr – sie öffnet den Weg zu ", " (priest, paladin, shaman, druid). Talk to her – she opens the way to ") .. enemy("Umbrinoth"),
            tick(t("Weg zu Umbrinoth offen", "Way to Umbrinoth open")),
        },
        {
            "    >>" .. warn(t("Gleve im ganzen Kampf angelegt lassen", "Keep the glaive equipped for the whole fight"))
                .. t(" und damit die Diener töten, die ", " and kill the minions ") .. enemy("Umbrinoth")
                .. t(" ruft – bis die Klinge sagt, dass sie genug Dämonenkraft hat. Dann Umbrinoth töten",
                     " summons with it – until the blade tells you it has enough demon power. Then kill Umbrinoth"),
            tick(t("Umbrinoth besiegt", "Umbrinoth defeated")),
        },
        {
            "    .goto 2482,63.41,26.10 >>" .. t("Zurück zu ", "Back to ") .. maerion .. t(" (wo die letzte Quest abgegeben wird, ist noch nicht sicher)",
                                                                                    " (where the last quest is turned in isn't confirmed yet)"),
            tick(t("Quel'Shalla, die vollkommene Finsternis", "Quel'Shalla, the Perfect Darkness")),
        },
    }
    return steps
end

---------------------------------------------------------------------------
-- Scarlet Banner (Forever secret): four Echoes from graves, then the four
-- archivist busts in the Scarlet Monastery Library in a fixed order.
-- Sources: wowhead, mmo-champion, wowhandbook (Nov/Dec 2026).
---------------------------------------------------------------------------
local function scarletBanner()
    local function echo(id, de, en) return loot(t(de, en)) end
    local swamp = echo(215425, "Echo des Sumpfes", "Swamp Echo")
    local grave = echo(215426, "Echo des Friedhofs", "Graveyard Echo")
    local arathi = echo(215427, "Echo von Arathi", "Arathi Echo")
    local theramore = echo(215428, "Echo von Theramore", "Theramore Echo")
    return {
        {
            "    >>" .. t("Geheimes Lagerfeuer-Deko: das ", "Secret campsite decoration: the ") .. loot(t("Scharlachrote Banner", "Scarlet Banner"))
                .. t(". Vier Echos von Gräbern holen (Reihenfolge egal), dann in der Bibliothek des Scharlachroten Klosters an vier Büsten – dort zählt die Reihenfolge!",
                     ". Get four Echoes from graves (any order), then use them at four busts in the Scarlet Monastery Library – there the order matters!"),
            tick(t("Los geht's", "Let's go")),
        },
        {
            "    .goto 1417,62.2,54.4",
            "    .collect 215427,1 >>" .. t("Plündert das Grab hinter der Scheune von Go'sheks Hof für ", "Loot the grave behind the barn at Go'shek Farm for ") .. arathi,
        },
        {
            "    .goto 1445,63.7,42.4",
            "    .collect 215428,1 >>" .. t("Plündert das Grab für ", "Loot the grave for ") .. theramore,
        },
        {
            "    .goto 1435,16.8,53.8",
            "    .collect 215425,1 >>" .. t("Plündert das Grab für ", "Loot the grave for ") .. swamp,
        },
        {
            "    .goto 1420,85.1,31.4 >>" .. t("Scharlachrotes Kloster, Flügel Friedhof: das Grab im eingezäunten Bereich links, etwa auf halber Strecke (eine Quelle sagt: am Ende) – für ",
                                              "Scarlet Monastery, Graveyard wing: the grave in the fenced plot on the left, about halfway down (one source says: at the end) – for ") .. grave,
            "    .collect 215426,1",
        },
        {
            "    >>" .. t("Bibliothek: nach Hundemeister Loksey der Raum mit den vier Büsten. Gleich rechts der Krieger, dann der Priester, auf halber Strecke rechts der Magier, ganz hinten der Paladin",
                         "Library: after Houndmaster Loksey, the room with the four busts. Right at the entrance the warrior, then the priest, halfway down on the right the mage, at the far end the paladin"),
            "    >>" .. warn(t("Falsche Reihenfolge = Instanz zurücksetzen", "Wrong order = reset the instance")),
            tick(t("Im Raum mit den Büsten", "In the room with the busts")),
        },
        { "    >>1. " .. swamp .. t(" am Krieger (Blake Godwyn)", " at the warrior (Blake Godwyn)"), tick(t("Krieger", "Warrior")) },
        { "    >>2. " .. arathi .. t(" am Magier (Primwell Skye)", " at the mage (Primwell Skye)"), tick(t("Magier", "Mage")) },
        { "    >>3. " .. theramore .. t(" am Paladin (Janet Kaitway)", " at the paladin (Janet Kaitway)"), tick(t("Paladin", "Paladin")) },
        { "    >>4. " .. grave .. t(" am Priester (William Powell – manche schreiben Bruder Paxwell)", " at the priest (William Powell – some say Brother Paxwell)"), tick(t("Priester", "Priest")) },
        {
            "    .collect 278030,1 >>" .. t("In der Mitte des Raums erscheint ein leuchtendes Objekt – plündern für das ", "A glowing object appears in the middle of the room – loot it for the ")
                .. loot(t("Scharlachrote Banner", "Scarlet Banner")),
        },
    }
end

local BANNER_BRING = {
    { item = 215427, count = 1, one = true },   -- Arathi Echo
    { item = 215428, count = 1, one = true },   -- Theramore Echo
    { item = 215425, count = 1, one = true },   -- Swamp Echo
    { item = 215426, count = 1, one = true },   -- Graveyard Echo
}

local QUEL_BRING = {
    { item = 18249, count = 1, one = true },       -- Crescent Key (Dire Maul library door)
}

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
        kind = "dungeon",
    },
    {
        key = "hyjal-staff",
        name = "Mount Hyjal - The Staff of the Mountain",
        title = function() return t("Hyjal: Der Stab des Berges", "Mount Hyjal: The Staff of the Mountain") end,
        about = function() return t("Die Questreihe um den schwach leuchtenden Stab: Moonglade, die Wilden Götter, Ve'han.",
                                    "The quest line of the Faintly Glowing Staff: Moonglade, the Wild Gods, Ve'han.") end,
        level = "54+",
        script = hyjalScript,
        kind = "quests",
    },
    {
        key = "chromatic-breastplate",
        name = "Breastplate of the Chromatic Flight",
        title = function() return t("Brustplatte des Chromatischen Drachenschwarms", "Breastplate of the Chromatic Flight") end,
        about = function() return t("Epische Platten-Brust (Stufe 62): Kette ab Awbee in UBRS über Haleh zu Jeziba in Andorhal – dazu Gyths seltener Knochenpanzer.",
                                    "Epic plate chest (item level 62): the chain from Awbee in UBRS via Haleh to Jeziba in Andorhal – plus Gyth's rare carapace.") end,
        level = "57–60",
        script = chromaticScript,
        bring = CHROMATIC_BRING,
        kind = "gear",
    },
    {
        key = "dawns-gambit",
        name = "Dawn's Gambit",
        title = function() return t("Dämmerungstrickfalle", "Dawn's Gambit") end,
        about = function() return t("Questreihe ab Tinkee in der Brennenden Steppe über Winterspring und UBRS zur Kapelle – die Falle macht die Studenten im Vorführraum von Scholomance fast tot.",
                                    "Quest line from Tinkee in the Burning Steppes via Winterspring and UBRS to Light's Hope – the trap nearly kills the students in Scholomance's Viewing Room.") end,
        level = "52–60",
        script = dawnScript,
        kind = "quests",
    },
    {
        key = "ghost-katana",
        name = "Ghost Katana - Shen'dralas",
        title = function() return t("Geister-Katana (Shen'dralas)", "Ghost Katana (Shen'dralas)") end,
        about = function() return t("Die Pylonen-Reihe in Shen'dralas bis zu Vindael, dem Geisterschmied: sein Schwert kommt nur mit dir in die Geisterwelt, wenn du stirbst. Belohnung: Katana, Dolch oder Zweihänder.",
                                    "The pylon chain in Shen'dralas up to Vindael, the ghost smith: his sword only crosses into the spirit realm if you die carrying it. Reward: katana, dagger or two-hander.") end,
        level = "35–43",
        script = katanaScript,
        kind = "gear",
    },
    {
        key = "quel-shalla",
        name = "Quel'Shalla - The Darkened Glaive",
        title = function() return t("Quel'Shalla (Sonyas verdunkelte Gleve)", "Quel'Shalla (Sonya's Darkened Glaive)") end,
        about = function() return t("Geheime Reihe: die verfluchte Gleve aus den Barrow Deeps über Maerion (Hyjal) und Lydros (Düsterbruch) reinigen, dann Umbrinoth – der geheime Endboss.",
                                    "Secret chain: cleanse the cursed glaive from the Barrow Deeps via Maerion (Hyjal) and Lydros (Dire Maul), then Umbrinoth – the secret last boss.") end,
        level = "60",
        steps = quelShalla,
        bring = QUEL_BRING,
        kind = "gear",
    },
    {
        key = "scarlet-banner",
        name = "Scarlet Banner - Scarlet Monastery",
        title = function() return t("Scharlachrotes Banner (Kloster)", "Scarlet Banner (Monastery)") end,
        about = function() return t("Geheimes Lagerfeuer-Deko: vier Echos von Gräbern (Arathi, bei Theramore, im Sumpf, auf dem Klosterfriedhof), dann die vier Büsten in der Bibliothek – in der richtigen Reihenfolge.",
                                    "Secret campsite decoration: four Echoes from Arathi, Dustwallow Marsh, Swamp of Sorrows and the Monastery graveyard, then the four busts in the Library – in the right order.") end,
        level = "28+",
        steps = scarletBanner,
        bring = BANNER_BRING,
        kind = "dungeon",
    },
}

-- for the search in the Guides tab: title, description, what to bring
function Dungeons.SearchText(d)
    local parts = { d.title(), d.about(), d.name, d.kind or "" }
    for _, b in ipairs(d.bring or {}) do parts[#parts + 1] = ns.Needs.ItemPlainName(b.item) or "" end
    return table.concat(parts, " "):lower()
end

function Dungeons.Get(key)
    for _, d in ipairs(Dungeons.LIST) do if d.key == key then return d end end
end

function Dungeons.Text(d)
    if d.script then return scriptText(d) end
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
-- guides built from QuestieDB data wait until it's ready (Refresh calls again)
local done = {}
function Dungeons.RegisterAll()
    for _, d in ipairs(Dungeons.LIST) do
        if not done[d.key] then
            local text = Dungeons.Text(d)
            if text and ns.RXPAdapter.RegisterGuide(text, d.name, Dungeons.GROUP) then done[d.key] = true end
        end
    end
end

function Dungeons.Ready(d) return not d.script or (ns.QuestSource and ns.QuestSource.Ready()) end

function Dungeons.Start(key)
    local d = Dungeons.Get(key)
    if not d then return false end
    local text = Dungeons.Text(d)
    if not text then ns.Print(ns.L.NOT_READY); return false end
    local ok = ns.RXPAdapter.StartGuide(text, d.name, Dungeons.GROUP)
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
