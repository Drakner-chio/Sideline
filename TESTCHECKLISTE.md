# Sideline – Testcheckliste (im Spiel)

Vorher: RestedXP und QuestieDB aktiv, Sideline 0.2.0 installiert. Einmal mit und einmal ohne Questie testen. Fehleranzeige an (`/console scriptErrors 1` oder BugSack).

## 1. Laden
- [ ] Login ohne Lua-Fehler.
- [ ] `/sideline` öffnet das Fenster, nochmal schließt es.
- [ ] `/sideline help` zeigt die Hilfe, `/sideline auto` schaltet um.
- [ ] Ohne QuestieDB: WoW zeigt die rote Abhängigkeitswarnung, Sideline lädt nicht.
- [ ] Direkt nach dem Login steht kurz „Lese Questgeber aus QuestieDB …“, danach die Liste. Kein Ruckeln beim Einloggen.

## 2. Grind-Lücke
- [ ] Bis zu einem `.xp`-Schritt im Guide spielen (z. B. „Grind to level X“).
- [ ] Fenster geht automatisch auf (außerhalb des Kampfs) und zeigt die fehlenden EP.
- [ ] Fehlende EP stimmen ungefähr mit der EP-Leiste überein.
- [ ] Die Liste enthält keine Quests, die im Guide vorkommen.
- [ ] Entfernungen sind plausibel (Meter/Yards zum Questgeber).
- [ ] Keine Quests anderer Völker/Klassen, keine schon erledigten, keine Beruf-/Ruf-Quests.
- [ ] Angezeigte EP stimmen mit der Belohnung im Questfenster überein (auch bei Quests deutlich unter deiner Stufe).
- [ ] Questnamen auf Deutsch (deutscher Client).

## 3. Unterlevelt
- [ ] Guide-Schritt, nach dem eine Quest kommt, die 3+ Stufen über dir ist: Fenster meldet „Nächste Quest ist Stufe …“.

## 4. Mini-Guide
- [ ] „Mini-Guide starten“ → RestedXP zeigt den Guide „Sideline“ mit Annehmen-, Erledigen- und Abgeben-Schritten.
- [ ] Pfeil zeigt zum Questgeber, Annehmen/Abgeben wird abgehakt.
- [ ] Der „Erledige …“-Schritt hakt sich ab, sobald die Quest fertig ist.
- [ ] Nach dem letzten Abgeben geht RestedXP zurück in den Hauptguide, an derselben Stelle.
- [ ] Ein zweiter Mini-Guide ersetzt den ersten (kein doppelter Eintrag in der Guide-Liste).
- [ ] Mit EUI-RestedXP-Skin: Mini-Guide wird im Skin-Fenster angezeigt.

## 5. Kampf und Taint
- [ ] Im Kampf öffnet sich das Fenster nicht von selbst, „Starten“ tut im Kampf nichts.
- [ ] Nach einer Session mit Sideline: keine „Interface action blocked“- oder Taint-Meldungen (`/console taintLog 1`).

## 6. Sprache
- [ ] Deutscher Client: deutsche Texte, auch im Mini-Guide.
- [ ] Englischer Client: englische Texte.

Ergebnisse bitte mit Client-Version, RestedXP- und Questie-Version notieren.
