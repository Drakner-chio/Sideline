# Sideline auf CurseForge einrichten

Alles, was für das CurseForge-Projekt gebraucht wird, liegt im Repo. Die Einrichtung läuft wie bei Syncline.

## 1. Projekt anlegen

[authors.curseforge.com](https://authors.curseforge.com) → **Create Project** → World of Warcraft → Addon.

| Feld | Inhalt |
|---|---|
| **Project name** | `Sideline` |
| **Summary** | `Fills RestedXP guide gaps with side quests, catches up skipped quest chains, checks your bags – alone or with your group via Syncline.` |
| **Main category** | Quests & Leveling |
| **Additional categories** | Map & Minimap, Bags & Inventory |
| **Logo / Avatar** | `media/icon-400.png` (400 × 400) |
| **License** | MIT License |
| **Description** | Inhalt von `docs/curseforge.md` (Editor auf **Markdown** stellen, dann einfügen; die Bilder werden direkt von GitHub geladen) |
| **Source** | GitHub → `https://github.com/Drakner-chio/Sideline` |
| **Issues** | `https://github.com/Drakner-chio/Sideline/issues` |

Kürzere Summary-Variante, falls das Feld zu kurz ist: `Side quests for RestedXP's grind steps, catch-up guides, bag check and quest chains. Group play via Syncline.`

## 2. Bilder

- **Logo:** `media/icon-400.png`
- **Images/Screenshots** (Reiter *Images* im Projekt): `docs/images/sideline-1.jpg` … `sideline-6.jpg`, in dieser Reihenfolge; Bild 1 als Hauptbild. Titel jeweils:
  1. Grind step? Quest instead.
  2. Skipped a zone? Catch it up.
  3. See the chain. Not one quest.
  4. Delete it? Ask first.
  5. One group. One plan.
  6. Your skin. Your colours.

Die Banner sind Illustrationen im Sideline-Look (Quelle: `docs/banner-source/`), keine Spiel-Screenshots. Echte Screenshots aus dem Spiel kannst du zusätzlich hochladen.

## 3. Projekt-ID ins Addon

Nach dem Anlegen steht rechts auf der Projektseite die **Project ID**. Die kommt in `Sideline.toc` unter `## X-License: MIT`:

```
## X-Curse-Project-ID: <ID>
```

Ohne diese Zeile baut der Release-Workflow zwar das Paket und das GitHub-Release, lädt aber nichts zu CurseForge hoch.

## 4. Upload-Schlüssel

CurseForge → Profil → **API Tokens** → neuen Token anlegen (falls du den von Syncline nicht wiederverwenden willst).
GitHub → Repo **Sideline** → *Settings → Secrets and variables → Actions* → **New repository secret**: Name `CF_API_KEY`, Wert = Token.

## 5. Abhängigkeiten (Relations)

Setzt der Workflow aus `.pkgmeta` bei jedem Upload selbst: **QuestieDB** und **RestedXP Guides** als Pflicht, **Syncline** und **TomTom** optional. Nichts von Hand nötig.

## 6. Erstes Release

GitHub → Repo → **Actions → Release → Run workflow** → Version eintragen, z. B. `0.4.0` (oder `0.4.0-beta1` für eine Testversion). Der Workflow legt den Tag an, baut das Paket mit dem Changelog und lädt es zu CurseForge und GitHub hoch.

**Vorher:** Syncline 0.22 veröffentlichen (dort ebenso *Run workflow* mit `0.22.0`), sonst fehlt der Gruppe die neue Schnittstelle.
