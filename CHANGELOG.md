# Changelog

## 0.4.10 – 2026-12-09

- **Ketten mit Questgeber und Anforderungen:** Jede Box im Kettenfenster zeigt unter dem Questnamen den **Questgeber**, und wenn dich etwas aufhält, kurz rot dahinter (z. B. „ab Stufe 54“, „nur Krieger“, „braucht …“). Der Tooltip zeigt alles: Questgeber mit Zone, Abgabe-NPC (wenn es ein anderer ist), Anforderungen – Stufe, Klasse, Volk, Vorquests (alle bzw. eine von), Beruf, Ruf, nötige Gegenstände, teilbar in der Gruppe. Was du nicht erfüllst, ist rot. Die Boxen sind dafür etwas größer.

## 0.4.9 – 2026-12-06

- **Extra-Schritte in der Gruppe:** RestedXP gibt manche Schritte nur bestimmten Klassen oder Völkern („step << Warrior“) – die anderen haben sie gar nicht im Guide. Sideline merkt das jetzt: Jeder schickt die Zeilen seiner nächsten Schritte (so ordnet auch Syncline Schritte zu); hat einer eine Zeile, die beim anderen im selben Abschnitt fehlt, ist das ein Extra-Schritt.
  - Syncline-Karte: „Nur für dich: Schritt 34 – Sprecht mit …“ bzw. „Bob (Krieger) hat einen Extra-Schritt: …“ (Tooltip: alle Extra-Schritte, bei wem sie fehlen).
  - Chat, einmal pro Schritt: „Nur für dich: Schritt 34 – … (nicht für Bob). Die anderen haben ihn nicht.“ und „Bob (Krieger) hat einen Schritt, den du nicht hast: …“.
  - Abschaltbar in den Einstellungen („Vor Extra-Schritten in der Gruppe warnen“).
- Gruppenprotokoll 9: 0.4.8 und älter arbeiten in der Gruppe nicht mit 0.4.9 zusammen (Sideline warnt im Chat).

## 0.4.8 – 2026-12-06

- **Fenster liegen sauber übereinander:** Neben einem anderen Addon-Fenster (z. B. Syncline) schienen Texte und Knöpfe des einen durch das andere durch. Jetzt kommt das Fenster, das du anklickst, öffnest oder ziehst, komplett nach vorne.

## 0.4.7 – 2026-12-06

- **Abgaberunde:** Neuer Knopf „Abgaberunde“ (Tabs Guide-Check und Taschen) und `/sdl abgabe`. Sideline nimmt alle fertigen Quests aus dem Questlog und baut daraus einen Mini-Guide „Sideline: Abgaberunde (n)“:
  - Route über alle Questabgeber (nächster zuerst, danach verkürzt), mit Reise-Schritten: Flug, Zeppelin/Boot, „Reist nach …“.
  - Quests, denen nur noch Gegenstände fehlen, die auf der Bank liegen, kommen mit: Vorher ein Bank-Schritt beim nächsten Bankier – „Sprecht mit … – holt aus der Bank: …“ mit `.collect` (erledigt, sobald die Gegenstände in den Taschen sind). Die Route geht zur Bank, bevor eine dieser Quests abgegeben wird.
  - Quests, denen noch mehr fehlt als Gegenstände von der Bank, bleiben draußen.
  - Am Ende geht RestedXP zurück zum Haupt-Guide. Die Abgaberunde ist nur für dich (dein Questlog) und wird nicht an die Gruppe geschickt.
- Das Sideline-Fenster hat jetzt Platz für vier Knöpfe.

## 0.4.6 – 2026-12-05

- **Reise-Schritte sagen, wohin:** Liegt die nächste Station in einer anderen Zone und es gibt keinen Flug/Zeppelin dorthin, kommt ein Schritt „Reist nach |Tanaris|“ – wie in RestedXP zusammen mit dem nächsten Schritt angezeigt (`#completewith next`), der Pfeil zeigt schon auf den Questgeber. Erledigt sich beim Betreten der Zone; ist man schon dort, fällt er weg. Nach Flug oder Zeppelin in die richtige Zone gibt es keinen extra Schritt.
- **Nachholen kennt die ganze Kette:** Der Guide-Check hat eine Quest als „wird noch erledigt“ gezählt, sobald der RestedXP-Guide sie später *abgibt* – auch wenn man sie nie angenommen hatte. Dann fehlte im Nachhol-Guide alles davor (z. B. „Kehrt zu Apothekerin Zinge zurück“ ohne Tanaris-Feldproben, Kraftquelle, Durstlöscher, Auf ins Feld, Kurierdienst 1 + 2). Jetzt zählt eine Abgabe nur, wenn man die Quest bis dahin hat (im Log oder vorher im Guide angenommen); fehlt sie, kommt ihre ganze Kette in den Nachhol-Guide.
- Gruppenprotokoll 8: 0.4.5 und älter arbeiten in der Gruppe nicht mit 0.4.6 zusammen (Sideline warnt im Chat).

## 0.4.5 – 2026-12-05

- **Teilbare Quests in der Gruppe:** Die Syncline-Karte von Sideline zeigt für die nächsten Quests des Guides, wer zum Questgeber muss:
  - „teilbar – einer holt sie und teilt sie“ – nur einer macht den Umweg.
  - „Bob hat sie schon – einfach teilen“ – keiner muss hin.
  - „nicht teilbar – zum Questgeber: Bob, Tim“ – alle, die sie brauchen, müssen selbst hin.
  - Dazu, wer sie gar nicht annehmen kann: „Tim: Vorquest fehlt“, „Tim: falsches Level“. Der Tooltip zeigt den Stand jedes Mitspielers (kann annehmen, hat sie, schon erledigt, …).
  - Jeder prüft das für sich (Level, Vorquests, Volk/Klasse, schon erledigt) und schickt es über Syncline; ob eine Quest teilbar ist, kommt aus QuestieDB.
- **Questgegenstände mitbringen:** Manche Quests wollen einen Gegenstand, den man früher bekommen hat (zum Annehmen oder als Questziel, das kein Mob fallen lässt) – und der liegt oft auf der Bank. Sideline prüft das für die kommenden Quests des Guides (aktueller und die nächsten Guides):
  - Tab **Taschen** zeigt oben „Für kommende Quests mitbringen“: Gegenstand, Quest und ob er *dabei*, *auf der Bank*, *zu wenig* da ist oder *fehlt* (Tooltip: gebraucht / Taschen / Bank).
  - Chat-Warnung, sobald eine Quest in den nächsten Schritten so einen Gegenstand braucht und er auf der Bank liegt oder fehlt (einmal pro Gegenstand).
  - Beim Öffnen der Bank: „Für kommende Quests aus der Bank holen: …“. Sideline merkt sich dabei, was auf der Bank liegt.
  - In der Gruppe: „Tim: Gegenstand auf der Bank“ / „Tim: Gegenstand fehlt“ bei den nächsten Quests.
  - Abschaltbar in den Einstellungen („Vor Questgegenständen auf der Bank warnen“).
- In Sideline-Guides steht bei teilbaren Quests „Akzeptiert die Quest … (teilbar)“.
- **Mobs markieren repariert:** Mehrere Mobs in einem Schritt standen mit Komma in der `.mob`-Zeile; RestedXP trennt dort aber mit Semikolon und hat alle Namen als *einen* Mob gelesen („Pirat der Südmeerfreibeuter,Seeräuber der …“) – markiert wurde nichts. Jetzt ist jeder Mob einzeln anwählbar.
- Gruppenprotokoll 7: 0.4.4 und älter arbeiten in der Gruppe nicht mit 0.4.5 zusammen (Sideline warnt im Chat).

## 0.4.4 – 2026-12-04

- **Routenplanung:** Mini-Guides gehen nicht mehr stur Quest für Quest vor. Jede Quest besteht aus drei Stationen (annehmen, erledigen, abgeben), und die Route nimmt immer die nächstgelegene Station, die schon dran sein darf. Danach wird sie noch einmal verkürzt, indem einzelne Stationen an bessere Stellen rücken.
  - Questgeber nah beieinander → mehrere Quests auf einmal annehmen, Ziele in derselben Gegend nebeneinander erledigen, dann gesammelt abgeben.
  - Ziele, die nah beieinander liegen (bis 150 Meter), stehen in *einem* Schritt („Tötet A“ + „Tötet B“, beide Fortschritte).
  - Questreihen bleiben in Ordnung: Teil 2 erst nach der Abgabe von Teil 1.
  - Reise-Schritte (Flug, Zeppelin, Boot) kommen zwischen die Stationen, wo der Weg weit ist.
  - In der Gruppe schickt der Leiter seinen Startpunkt mit; alle bauen daraus dieselbe Route.
- Gruppenprotokoll 5: 0.4.3 und älter arbeiten in der Gruppe nicht mit 0.4.4 zusammen (Sideline warnt im Chat).

## 0.4.3 – 2026-12-04

- **Mini-Guides wie RestedXP:** Schritte sind jetzt so aufgebaut und formuliert wie in den RestedXP-Guides:
  - Sprechblase + „Sprecht mit |grüner Name|“, „Akzeptiert die Quest …“, „Gebt die Quest … ab“ und `.target` zum Anwählen des NPCs.
  - Abgeben und Annehmen beim selben Questgeber in *einem* Schritt (z. B. Teil 1 abgeben, Teil 2 annehmen); bei Nebenquests werden alle Quests eines Questgebers zusammen angenommen und abgegeben.
  - Ziele in RestedXP-Farben: „Tötet |Mob|. Plündert sie für |Gegenstand|“, „Plündert |Truhe| für …“, „Klickt auf …“, „Sammelt …“; die Mobs werden mit `.mob` markiert.
  - Quests, die ein Gegenstand startet: „Benutzt |Gegenstand|, um die Quest zu starten“ mit Benutzen-Knopf; Objekte: „Klickt auf …“.
  - Zeppelin und Boot: „Nehmt den Zeppelin/das Boot nach …“, der Schritt fällt weg, wenn man schon dort ist (`.zoneskip`).
  - In der Gruppe nimmt jeder denselben Questgeber, wenn eine Quest mehrere hat – sonst wären die Schritte nicht bei allen gleich.
- **Gruppe auf denselben Schritten:** Syncline ordnet Schritte über ihre Zeile im Guide zu. Jeder baut den Mini-Guide selbst, und Zeilen, die nur ein Client hatte (z. B. `#next` zum eigenen Haupt-Guide oder „Bei:“), haben bei den anderen alle folgenden Schritte verschoben. Jetzt hat jeder Schritt auf jedem Client genau gleich viele Zeilen.
- Mini-Guides tragen das Guide-Format im Namen: Nach einem Update baut niemand mehr einen alten, gemerkten Text unter demselben Namen nach.
- **Versionswarnung:** Hat jemand in der Gruppe eine ältere oder neuere Sideline-Version, sagt Sideline das einmal im Chat. Mini-Guides von anderen Versionen werden nicht mehr übernommen, weil sie nicht zusammenpassen würden.
- **Gruppe:** Kommt ein Mini-Guide vom Leiter, sagt Sideline, wie viele Quests darin man selbst schon abgegeben hat – deren Schritte überspringt RestedXP von selbst. Vorher sah das so aus, als würden Schritte grundlos übersprungen.
- **`/sdl version`** zeigt die Version von Sideline und dazu QuestieDB, RestedXP, Syncline und TomTom (oder „nicht geladen“) – praktisch für Fehlermeldungen. Steht auch in `/sdl hilfe`.

## 0.4.2 – 2026-12-03

- **Kürzerer „Erledige“-Schritt:** Die Zeile am Pfeil zeigt nur noch Quest und Ziel („Die Suche nach Yenniku: 9× Hauer der Bloodscalp“) statt des ganzen Questtexts, darunter kurz „Bei: Bloodscalp-Krieger, …“. Höchstens 70 Zeichen; den Fortschritt („0/9“) zeigt RestedXP wie gehabt.
- Release- und Test-Workflow laufen auf Node 24 (`actions/checkout@v5`, `actions/setup-python@v6`); die Node-20-Warnung bei GitHub Actions ist weg.

## 0.4.1 – 2026-12-03

- **„Erledige …“-Schritt mit Inhalt:** Statt nur „Erledige Kopfjägerei“ zeigt der Schritt den Zieltext der Quest („Bringt 30 Halsketten der Bloodscalp …“), wo die Mobs oder Gegenstände zu finden sind (mit Namen, bei Gegenständen auch wer sie fallen lässt), einen Pfeil zur nächsten Stelle und den Fortschritt je Questziel („0/30“) über RestedXPs `.complete`. Gilt für Nachhol- und Nebenquest-Guides.

## 0.4.0 – 2026-12-02

- **Neuer Look wie Syncline:** dunkle Fenster mit Haarlinien, flache Knöpfe, Reiter mit Akzentfarbe, Kopfzeile mit Logo. Übernimmt automatisch den Look von **EllesmereUI** (mit EUI-RestedXP), **ElvUI** oder dem **RestedXP-Theme** – Schrift, Hintergrund, Rand und Akzentfarbe. Mit `/sdl look` oder in den Einstellungen auf den eigenen Look umschalten. Auch das Kettendiagramm.
- **Minimap-Button** (ziehbar; Linksklick Fenster, Rechtsklick Guide-Check, Umschalt + Links Taschen), Eintrag im **Addon-Menü der Minimap** und eine **Einstellungsseite** unter *Optionen → AddOns → Sideline* (Minimap-Button, bei Lücke öffnen, Guide-Check im Chat, Plan des Leiters sofort übernehmen, eigener Look).
- **Logo** im Spiel (Addon-Liste, Fenster, Minimap) und für CurseForge.
- Release über GitHub Actions wie bei Syncline (Version eintragen, Workflow lädt zu CurseForge hoch), Tests laufen bei jedem Push.
- Neue Befehle: `/sdl minimap`, `/sdl look`, `/sdl optionen`.
- **Gruppe ohne Klicken:** Startet der Leiter einen Mini-Guide (Nebenquests oder Nachholen, für die Gruppe oder nur für sich), schickt Sideline vorher die Questliste an die Gruppe. Jeder baut denselben Guide unter demselben Namen, und **Syncline lädt ihn bei allen** wie jeden anderen Guide des Leiters (mit der eigenen Syncline-Einstellung: sofort wechseln oder fragen). Das „Übernehmen“-Banner und die Einstellung dafür sind weg. Vorher bekamen die anderen nur „Guide fehlt“.
- Mini-Guides heißen jetzt nach ihrem Inhalt („Sideline C-3f2a1b“) – auf allen Rechnern und in allen Sprachen gleich, damit Syncline sie als denselben Guide erkennt. RestedXP zeigt als Titel „Sideline: Nachholen (12)“ bzw. „Sideline: Nebenquests (3)“.
- Fehler behoben: Nach `/reload` oder Login war ein geladener Mini-Guide weg. Die letzten sechs Mini-Guides werden jetzt gespeichert und wieder angemeldet.
- Gruppenprotokoll 2: Mitglieder brauchen alle Sideline 0.4.0.
- **Reise im Nachhol-Guide:** Liegt der nächste Questgeber weit weg oder auf dem anderen Kontinent, baut Sideline die Reise als eigene Schritte ein: zum Flugmeister und `.fly` (nur Flugpunkte, die du kennst, und nur wenn es mindestens ein Viertel Zeit spart; Flugzeiten aus RestedXPs Forever-Daten), Zeppelin (Orgrimmar ↔ Unterstadt ↔ Grom'gol, Türme über die Zeppelinmeister aus QuestieDB) oder Schiff (Ratschet ↔ Beutebucht; Allianz: Menethil ↔ Auberdine/Theramore) mit `.zone`, das sich bei Ankunft abhakt. In der Gruppe plant der Leiter die Reise und schickt sie mit, damit alle dieselben Schritte haben. Abschaltbar in den Einstellungen.
- Guide-Check: Quests, die der Guide noch erledigen oder abgeben will, die aber nicht im Questlog sind, werden jetzt immer gemeldet („fehlen im Questlog“) – auch wenn sie in einem früheren Guide angenommen werden sollten (z. B. Kreischergeister in „44-45 Feralas“). Vorher nur, wenn das Annehmen im selben Guide stand. „Nachholen“ führt dann zum Questgeber. Das passt zu Syncline: Syncline meldet die fehlende Quest, Sideline holt sie.
- Taschen: Questbeute (z. B. Gnollmähnen, Flügel, Köpfe) wurde als „Optional – keine Quest dazu bekannt“ gezeigt, weil QuestieDB die Verbindung oft nur bei der Quest einträgt (Questziele, mitgegebene und zum Annehmen nötige Gegenstände). Sideline liest jetzt beide Seiten – solche Gegenstände stehen bei „Behalten“ mit Quest oder Guide.
- Der Minimap-Button heißt `SidelineMinimapButton` und wird damit von Button-Sammlern (EllesmereUI, MinimapButtonBag, SexyMap …) eingesammelt.
- Leere Reiter zeigen Logo, Meldung und einen Hinweis, was zu tun ist, mittig statt einer grauen Zeile oben.
- Heller Akzent (z. B. EllesmereUI in Pfirsich): Der offene Reiter hat dunkle Schrift ohne Kontur und bleibt lesbar.

## 0.3.1 – 2026-12-02

- **Taschen:** „Kann weg“ nur noch, wenn alle Quests zum Gegenstand erledigt sind. Neu: **„Optional“** für Gegenstände, deren Quest offen ist, aber in deinen kommenden Guides nicht vorkommt (mit Questname; nur löschen, wenn du die Quest nicht mehr machen willst). Gegenstände, die eine Quest starten, werden jetzt auch erkannt, wenn QuestieDB das nur bei der Quest einträgt. Die Kopfzeile zählt je Status („4 behalten, 2 können weg, 8 optional“).
- **Diagramm:** Lange Ketten brechen in Zeilen um, statt rechts aus dem Fenster zu laufen.
- **Gleichnamige Quests** einer Kette heißen jetzt „(Teil 1)“, „(Teil 2)“ … – im Guide-Check, in der Suche, im Diagramm, in den Ketten und im Nachhol-Guide.
- **Nachholen:** Die Zusammenfassung zeigt Stufen und EP für dich („12 Quests (Stufe 32–44, für dich ca. 4.000 EP)“), damit du siehst, ob sich der Umweg lohnt. Im Tooltip stehen die fehlenden Quests mit Stufe; abgeschnittene Listen zeigen „+3 (Maus drüber: alle)“.
- Einzahl-Texte („1 Quest gefunden“, „1 kann weg“).

## 0.3.0 – 2026-12-02

Neues Fenster mit fünf Reitern: **Lücken**, **Guide-Check**, **Suche**, **Taschen**, **Ketten**.

- **Guide-Check:** Wird ein RestedXP-Guide geladen, prüft Sideline ihn: welche kommenden Quests noch nicht gehen, weil eine frühere Quest der Kette fehlt (z. B. Teil eines Gebiets übersprungen), und welche Quests du unterwegs nicht angenommen hast, obwohl der Guide sie später noch braucht. Eine Chatzeile sagt Bescheid, `/sideline prüfen` zeigt die Liste.
- **Nachhol-Guide:** Ein Klick baut einen RestedXP-Guide, der die fehlenden früheren Quests in der richtigen Reihenfolge macht (Quest für Quest, mit Wegpunkten auch in andere Gebiete) und danach in deinen Guide zurückspringt. Quests, die nicht für dein Volk oder deine Klasse sind, stehen extra da.
- **Questsuche:** Teil des Namens oder die ID eingeben: erledigt, im Log, annehmbar oder gesperrt, und an welcher Stelle der Kette sie steht. `/sideline <Text>` sucht direkt.
- **Taschen-Check:** Für jeden Questgegenstand: kann weg, startet eine Quest, oder wer ihn noch braucht (Quest im Log, Quest oder Gegenstand in deinem Guide und den nächsten 3 Guides, ein Gruppenmitglied). Liest die kommenden Guides vorab, also auch nach übersprungenen Gebieten.
- **Questketten:** die Ketten des Gebiets, in dem du bist, und jede Kette als Diagramm (erledigt, im Log, annehmbar, gesperrt). Ein Klick auf eine Quest markiert den Questgeber auf der Karte, mit TomTom gibt es auch einen Pfeil.
- **Gruppe über Syncline** (ab Syncline 0.22): Sideline erscheint als Karte im Syncline-Gruppenfenster und als Zeile in der Leiste. Jeder sieht die Lücken und Nachhol-Quests der anderen. Der Leiter kann „Lücke für alle füllen“ (nur Quests, die alle mit Sideline in der Nähe haben, genug für die größte Lücke) oder „Nachholen für alle“ starten; die anderen bekommen den Plan und übernehmen ihn mit einem Klick. Jeder kann weiter auch nur für sich planen. Der Taschen-Check sagt, wenn ein Gruppenmitglied einen Gegenstand noch braucht.
- Fehler behoben: Der „Erledige …“-Schritt im Mini-Guide nutzte `.isQuestComplete`; das heißt bei RestedXP „Schritt nur, wenn die Quest schon fertig ist“, der Schritt wurde also übersprungen. Jetzt `.isQuestNotComplete`: Der Schritt bleibt, bis die Quest fertig ist.
- Neuer Kurzbefehl `/sdl`; Unterbefehle `prüfen`, `taschen`, `ketten`, `suche` (auch englisch).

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
