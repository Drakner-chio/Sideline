# Changelog

## 0.2.0 – 2026-12-02

- Questdaten kommen jetzt über die öffentliche QuestieDB-API (`LibQuestieDB`), wie es der QuestieDB-Autor empfiehlt. Questie selbst wird nicht mehr gebraucht, QuestieDB ist Pflicht-Abhängigkeit (TOC und `.pkgmeta`).
- Sideline prüft selbst, ob eine Quest verfügbar ist: erledigt/im Log, Stufe, Volk/Klasse (Masken aus QuestieDB, auch über 32 Bit), Vorquests, Ketten, exklusive Quests, Brotkrumen. Quests mit Beruf-, Ruf-, Zauber- oder Gegenstandsvoraussetzung und wiederholbare Quests werden übersprungen.
- Quest-EP aus QuestieDBs EP-Daten mit der Forever-Kürzung (volle EP bis 5 Stufen darunter, dann 80/60/50 %).
- Questgeber-Index (NPCs und Objekte) wird nach dem Einloggen in kleinen Stücken aufgebaut, damit nichts ruckelt.
- Positionen und Entfernungen über die Karten-API des Spiels statt HereBeDragons.
- Mini-Guide: Erledigen-Schritt nutzt `.isQuestComplete` (fertig, sobald die Quest erledigt ist).
- Jeder Mini-Guide bekommt einen eigenen Namen („Sideline 1“, „Sideline 2“ …), weil RestedXP einen gleichnamigen Guide nicht ersetzt.
- Prüft die QuestieDB-Vertragsversion (Contract 4) und meldet ein zu altes QuestieDB.

## 0.1.0 – 2026-12-02

Erste Version (nicht veröffentlicht).

- Erkennt Grind-Schritte im aktiven RestedXP-Schritt (`.xp 7`, `.xp 4-610`, `.xp 7+3520`, `.xp 7.5`) und rechnet die fehlenden EP aus, auch über mehrere Stufen.
- Erkennt Quests in den nächsten Schritten, die 3 oder mehr Stufen über dir liegen (orange/rot), und rechnet die EP bis zur passenden Stufe aus.
- Sucht verfügbare Quests aus Questie (Forever mit QuestieDB), die nicht im Guide vorkommen und nicht wiederholbar sind, und sortiert sie nach EP pro Minute (Quest-EP gegen Laufweg zum Questgeber).
- Wählt so viele Quests, bis die Lücke gefüllt ist (höchstens 5), Reihenfolge: nächster Questgeber zuerst.
- Ein Klick baut daraus einen kleinen RestedXP-Guide (annehmen → erledigen → abgeben). RestedXP übernimmt Pfeil und Schritte und geht danach per `#next` zurück in den Hauptguide.
- Eigenes Fenster (keine Blizzard-Popups), öffnet sich bei einer neuen Lücke automatisch (nicht im Kampf), `/sideline auto` schaltet das ab.
- Lernt die echten EP pro Stufe im Spiel (Forever kann von Classic abweichen).
- Deutsch und Englisch.
