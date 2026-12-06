# Sideline

![Sideline](docs/images/sideline-1.jpg)

WoW-Forever-Addon rund um RestedXP-Guides: füllt Lücken mit Nebenquests, holt übersprungene Questketten nach, prüft die Taschen und zeigt Questketten als Diagramm. In der Gruppe über [Syncline](https://github.com/Drakner-chio/syncline).

Sieht aus wie Syncline und übernimmt den Look von **EllesmereUI**, **ElvUI** oder dem **RestedXP-Theme**. Minimap-Button, Eintrag im Addon-Menü der Minimap und eine Einstellungsseite (*Optionen → AddOns → Sideline*).

Benötigt: **RestedXP Guides** und das Addon **QuestieDB** (Questdaten über dessen öffentliche API `LibQuestieDB`). Questie selbst ist nicht nötig. Optional: **Syncline** (ab 0.22) für die Gruppe, **TomTom** für Pfeile.

## Was es kann

**Lücken** – Grind-Schritte („bis Stufe X“) und Quests, die zu hoch für dich sind, erkennt Sideline und schlägt Nebenquests in der Nähe vor, nach EP pro Minute sortiert. Ein Klick macht daraus einen kleinen RestedXP-Guide; danach geht es im Hauptguide weiter.

**Guide-Check** – Beim Laden eines Guides: welche Quests noch nicht gehen, weil eine frühere Quest fehlt, und welche du unterwegs nicht angenommen hast. Der **Nachhol-Guide** macht die fehlenden Quests in der richtigen Reihenfolge – mit Flug, Zeppelin oder Schiff als eigenen Schritten, wenn der Questgeber weit weg ist – und springt zurück.

**Suche** – Quest nach Name oder ID: erledigt? Wo steht sie in ihrer Kette?

**Taschen** – Für jeden Questgegenstand: kann weg, oder welche Quest, welcher kommende Guide oder wer in der Gruppe ihn noch braucht.

**Ketten** – Die Questketten deines Gebiets, jede als Diagramm. Ein Klick auf eine Quest markiert den Questgeber auf der Karte (mit TomTom auch als Pfeil).

**Gruppe (mit Syncline)** – Karte im Syncline-Gruppenfenster und Zeile in der Leiste: wer eine Lücke hat, wer Quests nachholen muss. Der Leiter plant für alle („Lücke für alle füllen“, „Nachholen für alle“), die anderen übernehmen den Plan mit einem Klick. Jeder kann auch allein planen.

## Befehle
- `/sideline` oder `/sdl` – Fenster öffnen/schließen
- `/sdl prüfen` (`check`) – Guide-Check
- `/sdl taschen` (`bags`) – Taschen-Check
- `/sdl ketten` (`chains`) – Questketten im Gebiet
- `/sdl <Text>` oder `/sdl suche <Text>` – Questsuche
- `/sdl auto` – bei neuen Lücken automatisch öffnen an/aus
- `/sdl minimap` – Minimap-Button an/aus
- `/sdl look` – eigener Look oder der des Skins
- `/sdl optionen` (`options`) – Einstellungen
- `/sdl abgabe` (`turnin`) – Abgaberunde: alle fertigen Quests mit Route, Reise und Bank-Schritt
- `/sdl version` – Versionen von Sideline, QuestieDB, RestedXP, Syncline und TomTom (für Fehlermeldungen)
- `/sdl hilfe` (`help`)

## Entwicklung
```
pip install lupa
python3 tests/run_tests.py
python3 tools/package.py   # baut dist/Sideline-<version>.zip
```
Die Tests laden alle Addon-Dateien in einer WoW-Stub-Umgebung (Lua 5.1) und protokollieren jeden Schreibzugriff auf Globals.

CurseForge: Texte in `docs/curseforge.md`, Einrichtung in `docs/CURSEFORGE-EINRICHTEN.md`, Logo `media/icon-400.png` (Quelle `docs/logo-source/`), Banner `docs/images/` (Quelle `docs/banner-source/`). Release: *Actions → Release → Run workflow*.

Lizenz: MIT
