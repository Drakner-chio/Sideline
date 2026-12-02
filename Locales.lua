local _, ns = ...

local enUS = {
    TITLE = "Sideline",
    THOUSANDS = ",",
    NO_RXP = "RestedXP is not loaded.",
    NO_GUIDE = "No RestedXP guide is active.",
    NO_QUESTIEDB = "The QuestieDB addon is needed for quest data.",
    OLD_QUESTIEDB = "QuestieDB is too old for Sideline. Please update QuestieDB.",
    INDEXING = "Reading quest givers from QuestieDB …",
    NO_POSITION = "Your position is unknown here (instance?).",
    NO_GAP = "No gap in the current step.",
    GAP_GRIND = "Grind step: %s XP missing to level %d.",
    GAP_UNDERLEVEL = "Next quest is level %d (you are %d): %s XP missing to level %d.",
    NO_QUESTS = "No fitting quests nearby.",
    NEARBY = "Fitting quests nearby:",
    ROW = "[%d] %s",
    ROW_INFO = "%s XP  ·  %s  ·  %s XP/min",
    DIST_YD = "%d yd",
    DIST_UNKNOWN = "far",
    COVERS = "Plan: %d quests, %s of %s XP.",
    COVERS_FREE = "Plan: %d quests, %s XP.",
    START = "Start mini guide",
    REFRESH = "Refresh",
    CLOSE = "Close",
    STARTED = "Mini guide started. RestedXP returns to \"%s\" afterwards.",
    START_FAILED = "RestedXP did not accept the mini guide.",
    IN_SIDELINE = "Mini guide running. Your main guide continues afterwards.",
    HELP = "/sideline – open window   /sideline auto – toggle auto-open on gaps",
    AUTO_ON = "Auto-open on gaps: on",
    AUTO_OFF = "Auto-open on gaps: off",
    -- texts inside the generated RestedXP guide
    G_ACCEPT = "Accept %s",
    G_COMPLETE = "Complete %s",
    G_TURNIN = "Turn in %s",
    G_BACK = "Back to the main guide",
}

local deDE = {
    THOUSANDS = ".",
    NO_RXP = "RestedXP ist nicht geladen.",
    NO_GUIDE = "Kein RestedXP-Guide aktiv.",
    NO_QUESTIEDB = "Für Questdaten wird das Addon QuestieDB gebraucht.",
    OLD_QUESTIEDB = "QuestieDB ist zu alt für Sideline. Bitte QuestieDB aktualisieren.",
    INDEXING = "Lese Questgeber aus QuestieDB …",
    NO_POSITION = "Deine Position ist hier unbekannt (Instanz?).",
    NO_GAP = "Keine Lücke im aktuellen Schritt.",
    GAP_GRIND = "Grind-Schritt: %s EP fehlen bis Stufe %d.",
    GAP_UNDERLEVEL = "Nächste Quest ist Stufe %d (du bist %d): %s EP fehlen bis Stufe %d.",
    NO_QUESTS = "Keine passenden Quests in der Nähe.",
    NEARBY = "Passende Quests in der Nähe:",
    ROW_INFO = "%s EP  ·  %s  ·  %s EP/Min",
    DIST_YD = "%d m",
    DIST_UNKNOWN = "weit",
    COVERS = "Plan: %d Quests, %s von %s EP.",
    COVERS_FREE = "Plan: %d Quests, %s EP.",
    START = "Mini-Guide starten",
    REFRESH = "Aktualisieren",
    CLOSE = "Schließen",
    STARTED = "Mini-Guide gestartet. Danach geht RestedXP zurück zu „%s“.",
    START_FAILED = "RestedXP hat den Mini-Guide nicht angenommen.",
    IN_SIDELINE = "Mini-Guide läuft. Danach geht dein Hauptguide weiter.",
    HELP = "/sideline – Fenster öffnen   /sideline auto – automatisch öffnen bei Lücken an/aus",
    AUTO_ON = "Automatisch öffnen bei Lücken: an",
    AUTO_OFF = "Automatisch öffnen bei Lücken: aus",
    G_ACCEPT = "Nimm %s an",
    G_COMPLETE = "Erledige %s",
    G_TURNIN = "Gib %s ab",
    G_BACK = "Zurück zum Hauptguide",
}

ns.locales = { enUS = enUS, deDE = deDE }

function ns.SetLocale(code)
    local chosen = ns.locales[code] or enUS
    ns.L = setmetatable({}, {
        __index = function(_, key)
            return chosen[key] or enUS[key] or key
        end,
    })
end

ns.SetLocale(GetLocale and GetLocale() or "enUS")
