# Sideline

WoW-Forever-Addon: füllt Lücken in RestedXP-Guides mit Nebenquests in der Nähe.

- **Grind-Schritte** („bis Stufe X grinden“): statt Mobs zu farmen, schlägt Sideline Quests vor, die die fehlenden EP bringen.
- **Zu niedrige Stufe** für die nächsten Quests im Guide: Füllquests vorher.
- Ein Klick macht daraus einen kleinen RestedXP-Guide. RestedXP übernimmt Pfeil, Annehmen und Abgeben und kehrt danach zum Hauptguide zurück.

Benötigt: RestedXP Guides und das Addon QuestieDB (Questdaten über dessen öffentliche API `LibQuestieDB`). Questie selbst ist nicht nötig.

## Befehle
- `/sideline` – Fenster öffnen/schließen
- `/sideline auto` – automatisch öffnen bei Lücken an/aus
- `/sideline help`

## Entwicklung
```
pip install lupa
python3 tests/run_tests.py
python3 tools/package.py   # baut dist/Sideline-<version>.zip
```
Die Tests laden alle Addon-Dateien in einer WoW-Stub-Umgebung (Lua 5.1) und protokollieren jeden Schreibzugriff auf Globals.

Lizenz: MIT
