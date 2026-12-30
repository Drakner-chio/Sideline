# Sideline – Testcheckliste (im Spiel)

Vorher: RestedXP und QuestieDB aktiv, Sideline 0.4.21 installiert. Einmal mit und einmal ohne Questie testen. Für die Gruppe: Syncline 0.22 bei allen. Fehleranzeige an (`/console scriptErrors 1` oder BugSack).

## 0. Look, Minimap, Einstellungen
- [ ] Mit EllesmereUI: Fenster schwarz-transparent, Expressway-Schrift mit Kontur, Akzent in EUI-Grün (wie Syncline-Leiste).
- [ ] Ohne Skin / `/sdl look`: eigener Look wie Syncline (Hellblau). Umschalten wirkt sofort.
- [ ] Logo in der Addon-Liste, in der Kopfzeile und im Minimap-Button.
- [ ] Minimap-Button: Links öffnet/schließt, Rechts Guide-Check, Umschalt + Links Taschen, Ziehen verschiebt (bleibt nach /reload).
- [ ] Addon-Menü der Minimap: Eintrag „Sideline“ mit Tooltip.
- [ ] Optionen → AddOns → Sideline: fünf Schalter, „Sideline öffnen“; `/sdl optionen` öffnet die Seite.
- [ ] Kettendiagramm im selben Look.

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
- [ ] Schritte sehen aus wie in RestedXP: Sprechblase + „Sprecht mit <grüner Name>“, „Akzeptiert die Quest …“ / „Gebt die Quest … ab“, Ziel-Knopf (.target) wählt den NPC an.
- [ ] Abgeben und nächste Quest annehmen beim selben NPC ist *ein* Schritt.
- [ ] Nachholen über mehrere Zonen ohne bekannten Flugpunkt: Schritt „Reist nach <Zone>“ steht zusammen mit dem nächsten Schritt, Pfeil zeigt auf den Questgeber, Schritt verschwindet beim Betreten der Zone.
- [ ] Nachholen mit fehlender Kette (z. B. Apothekerin Zinge in Tanaris): Nachhol-Guide beginnt beim ersten fehlenden Teil (Kurierdienst Teil 1) und geht die Kette in Reihenfolge durch; keine Quest wird angenommen, bevor ihre Vorquests abgegeben sind.
- [ ] Abgaberunde (Knopf im Guide-Check oder `/sdl abgabe`): Mini-Guide „Sideline: Abgaberunde (n)“ mit allen fertigen Quests, Reise-Schritte zwischen den Gebieten, am Ende zurück zum Haupt-Guide.
- [ ] Abgaberunde mit einer Quest, deren Sammelgegenstände auf der Bank liegen: erster passender Schritt „Sprecht mit <Bankier> – holt aus der Bank: …“, Schritt erledigt sich, sobald die Gegenstände in den Taschen sind; danach wird die Quest abgegeben.
- [ ] Nichts fertig: Chat „Nichts abzugeben …“.
- [ ] Gruppe mit verschiedenen Klassen, Guide mit Klassen-Schritt (z. B. Kriegerlehrer): Beim Betroffenen „Nur für dich: Schritt … – …“ (Chat + Syncline-Karte), bei den anderen „<Name> (<Klasse>) hat einen Schritt, den du nicht hast: …“; jeweils nur einmal.
- [ ] Kettenfenster: jede Box hat unter dem Namen den Questgeber; zu hohe Quest zeigt rot „ab Stufe …“; Tooltip zeigt Questgeber (Zone), Abgabe bei …, Anforderungen (fehlende Vorquest rot).
- [ ] Guides-Tab: „Dämmerungstrickfalle“ laden – Kette Tinkee → Felnok (Everlook) → Tinkee → UBRS-Eier → Leonid → Betina → Scholomance in der richtigen Reihenfolge, Pfeile zu den Questgebern.
- [ ] Guides-Tab: „Geister-Katana (Shen'dralas)“ laden – Pylon → Mordent → Tempel/Manasieb → Kirandis → Vindael; Hinweis zum Sterben mit dem Schwert; Pfeile zu den Zielen.
- [ ] Suche → Quest anklicken → Kette: „Guide bis zu dieser Quest“ baut den Guide (alle fehlenden Vorquests); Umschalt-Klick auf einen offenen Kasten baut den Guide bis dahin.
- [ ] „Reist nach …“ hakt sich ab, sobald man in der Zone ist – auch in einer Höhle, einem Gebäude oder einem Ort mit eigener Karte; kein Reise-Schritt für eine Höhle in der Zone, in der man schon ist.
- [ ] Quest mit zwei Zielen an verschiedenen Orten (z. B. „Die Fragmente der Pylonen“): zwei Schritte, jeder mit eigenem Pfeil.
- [ ] Guides-Tab: „Scharlachrotes Banner“ – Pfeile zu den drei Gräbern, Echos haken sich beim Plündern ab; Mitbringen zeigt die vier Echos; Büsten-Reihenfolge Krieger → Magier → Paladin → Priester.
- [ ] Guides-Tab: „Quel'Shalla“ – Pfeil zu Maerion (Hyjal), Mitbringen zeigt den Mondsichelschlüssel; Schritte abhakbar.
- [ ] Merkliste: Händler-Teil zeigt „verkauft <Händler> (Zone)“; „Farm-Guide“ baut einen Guide mit Pfeil zum Händler/zu den Mobs, Schritte haken sich beim Gegenstand ab; Dungeon-Boss als Hinweis.
- [ ] Craftline „Rezepte finden“ → „Farm-Guide“ startet den Sideline-Guide.
- [ ] Merkliste-Tab: Name tippen → „+ Merken“; Umschalt-Klick auf einen Gegenstand ins Suchfeld fügt den Link ein; `/sdl merk <Link>`.
- [ ] Merkliste: „habe“/„Bank“/„angelegt“/„fehlt“ stimmt; Quelle Quest (Klick → Details → Guide bauen), Craften (mit Craftline), Drop.
- [ ] Merkliste in der Gruppe: die anderen sehen meine fehlenden Teile; Tooltip „Merkliste: du, …“.
- [ ] „Nach Craftline“ (Merkliste und Guide-Details) → Craftline öffnet die Sammelliste „Sideline: …“; nochmal klicken aktualisiert sie.
- [ ] Guide-Details (z. B. Brustplatte): Mitbring-Liste zeigt Namen mit Symbol und Qualitätsfarbe statt „#12871“.
- [ ] Guides-Suche mit einem Gegenstand (Name, z. B. „Brustplatte des Chrom“, oder ID 12895): Zeile „Guide für … bauen“ mit Quest und Anzahl; Klick baut den Guide durch die ganze Kette. `/sdl gegenstand <Link>` geht auch.
- [ ] Guides-Tab: Suchfeld (z. B. „gordok“, „Knochenpanzer“) und Filter Alle/Dungeons/Questreihen/Ausrüstung; Klick auf einen Guide → Details mit Mitbring-Liste, „Guide laden“, „Zurück“.
- [ ] Brustplatte des Chromatischen Drachenschwarms: Kette Awbee (UBRS) → Haleh → Jeziba → Verzeichnis → Brustplatte; Materialien haken sich beim Sammeln ab.
- [ ] Tab heißt jetzt „Guides“; Hyjal: Der Stab des Berges – Guide laden: sechs Quests nacheinander (Annehmen/Abgeben mit Pfeil), Reise-Schritt nach Moonglade und zurück, Schritt Krähenbildnis bei 41/45, am Ende Ve'hans Ende und Gute Arbeit.
- [ ] Tab Dungeons: „Düsterbruch Nord – Tribut-Run“ mit Mitbring-Liste (dabei / auf der Bank / fehlt); Klick oder „Guide laden“ lädt ihn in RestedXP; steht auch in der RestedXP-Guide-Liste unter „Sideline Guides“.
- [ ] Im Guide: Häkchen-Schritte lassen sich in RestedXP abhaken; .collect (Frostöl, Hofschlüssel …) und Quests (Ogeranzug, Falle) haken sich selbst ab; Eingang per Pfeil.
- [ ] Gruppe: Leiter lädt den Dungeon-Guide → Syncline lädt ihn bei allen; Leiter-Skip geht für alle.
- [ ] Route: Nachholen mit mehreren Quests in einem Gebiet → erst alle nahen Quests annehmen, dann die Ziele (nahe Ziele in einem Schritt), dann gesammelt abgeben; erst danach ins nächste Gebiet.
- [ ] Questreihe im Nachhol-Guide: Teil 2 wird erst nach Abgabe von Teil 1 angenommen.
- [ ] Gruppe: Syncline-Karte „Sideline“ zeigt für die nächsten Quests „teilbar – einer holt sie und teilt sie“ bzw. „nicht teilbar – zum Questgeber: …“; hat einer die Quest schon: „… hat sie schon – einfach teilen“. Tooltip zeigt den Stand je Mitspieler.
- [ ] Quest im Guide, die einen alten Gegenstand braucht (liegt auf der Bank): Tab Taschen zeigt oben „auf der Bank“; Chat-Warnung, wenn die Quest in den nächsten Schritten kommt; Bank öffnen → „Für kommende Quests aus der Bank holen: …“.
- [ ] Gegenstand rausgeholt → Taschen-Tab zeigt „dabei“.
- [ ] Mitspieler ohne Vorquest: „Name: Vorquest fehlt“ hinter der Quest.
- [ ] Gruppe: Leiter und Mitspieler stehen an verschiedenen Orten → trotzdem dieselben Schritte (Syncline zeigt alle auf demselben Schritt).
- [ ] Ziel-Schritt: „Tötet <roter Mob>. Plündert sie für <blauer Gegenstand>“, Fortschritt („0/9“), Mobs werden markiert (.mob), Pfeil zu den Mobs.
- [ ] Quest, die über einen Gegenstand startet: Schritt „Benutzt <Gegenstand>, um die Quest zu starten“ mit Benutzen-Knopf.
- [ ] Der Ziel-Schritt bleibt stehen, bis die Quest fertig ist, und hakt sich dann ab (nicht sofort übersprungen).
- [ ] Nach dem letzten Abgeben geht RestedXP zurück in den Hauptguide, an derselben Stelle.
- [ ] Ein zweiter Mini-Guide ersetzt den ersten (kein doppelter Eintrag in der Guide-Liste).
- [ ] Mit EUI-RestedXP-Skin: Mini-Guide wird im Skin-Fenster angezeigt.

## 5. Guide-Check und Nachhol-Guide
- [ ] Einen Guide laden, für den du einen Teil des Gebiets übersprungen hast: Chatzeile „Guide-Check …“.
- [ ] Reiter „Guide-Check“: rote Quests (Vorquest fehlt) mit Schritt und fehlenden Quests, orange übersprungene Quests.
- [ ] „Nachholen“: RestedXP lädt „Sideline N“ mit den fehlenden Quests in sinnvoller Reihenfolge, Wegpunkte auch in anderen Gebieten.
- [ ] Nach dem letzten Schritt zurück im ursprünglichen Guide an derselben Stelle.
- [ ] Nachholen mit Questgeber auf dem anderen Kontinent (z. B. in Feralas eine fehlende Schlingendorntal-Quest): Schritte „Fliegt nach Orgrimmar“ (wenn bekannt), „Nehmt den Zeppelin nach Schlingendorntal“ (Pfeil zum richtigen Turm), Schritt hakt sich bei Ankunft ab, danach weiter.
- [ ] Flug-Schritt: RestedXP wählt am Flugmeister das richtige Ziel automatisch (RestedXP-Einstellung „Flugautomatik“ an).
- [ ] Unbekannter Flugpunkt wird nicht verwendet; kurze Wege ohne Flug.
- [ ] Boote (Ratschet ↔ Beutebucht): Pfeil zum Anleger stimmt? (Positionen aus Classic – bitte melden, wenn er daneben liegt.)
- [ ] Einstellungen: „Reise im Nachhol-Guide“ aus → keine Reise-Schritte.
- [ ] Quest, die Syncline als „Fehlende Quests“ meldet (z. B. Kreischergeister in 44-45 Feralas): steht im Guide-Check orange als „nicht im Questlog“; „Nachholen“ führt zum Questgeber.
- [ ] Quests für andere Völker/Klassen stehen grau als „nicht für dein Volk/deine Klasse“ da und sind nicht im Nachhol-Guide.

## 6. Suche, Taschen, Ketten
- [ ] `/sdl suche Wolf`: Treffer mit Status und „Kette: Schritt x von y“; Suche per ID findet genau die Quest.
- [ ] Taschen: Questgegenstände mit „Behalten“ (mit Grund), „Startet Quest“, „Optional“ (Quest offen, nicht im Guide) und „Kann weg“ (nur wenn alle Quests erledigt). Stichprobe: Gegenstand einer Quest im Log → Behalten.
- [ ] Gegenstand, der eine Quest startet (z. B. eine Rolle vom Boden): „Startet Quest“ mit Questname.
- [ ] Gegenstand, den erst ein späterer Guide braucht (übersprungenes Gebiet): Behalten mit Guide-Name.
- [ ] Ketten: Liste der Ketten im aktuellen Gebiet; Klick öffnet das Diagramm mit Farben und Linien.
- [ ] Klick auf eine Quest im Diagramm: Kartenmarkierung am Questgeber; mit TomTom Pfeil.
- [ ] Lange Ketten (z. B. „Der vermisste Kurier“, 11 Quests) brechen in Zeilen um; die Linie zur nächsten Zeile geht von unten nach oben.
- [ ] Gleichnamige Quests heißen „(Teil 1)“, „(Teil 2)“ … (z. B. Mok'Thardins Verzauberung im Guide-Check).
- [ ] Guide-Check: Zusammenfassung mit Stufen und EP, Tooltip mit allen fehlenden Quests.

## 7. Gruppe (Syncline 0.22)
- [ ] Syncline-Gruppenfenster: Karte „Sideline“ mit Lücken/Nachhol-Quests je Spieler (Ansichten Komplett, Quests, Kompakt; im Ansichts-Menü schaltbar).
- [ ] Syncline-Leiste: Zeile „Sideline: N mit Lücke“ (im Zahnrad-Menü schaltbar); Klick öffnet Sideline.
- [ ] Leiter: „Lücke für alle füllen“ → bei allen erscheint „Alex hat einen Mini-Guide gestartet – er liegt bereit“, und Syncline wechselt alle in denselben Guide (bei Syncline-Einstellung „fragen“: Syncline-Nachfrage). Kein „Guide fehlt“.
- [ ] Leiter: „Nachholen für alle“ → Nachhol-Guide bei allen; was jemand schon erledigt hat, überspringt RestedXP bei ihm.
- [ ] Leiter: auch „Nachholen“ (nur für sich) landet bei allen per Syncline.
- [ ] Syncline-Gruppenfenster: alle im selben Guide („Sideline: Nachholen (12)“), Schritte vergleichbar; Überspringen/Herholen funktioniert.
- [ ] Mitglied macht `/reload` im Mini-Guide: Guide ist danach noch da und geladen.
- [ ] Am Ende springt jeder in seinen Hauptguide zurück, Syncline bleibt synchron.
- [ ] Taschen-Check: Gegenstand, den ein anderer für eine Quest im Log braucht → „Bob braucht es noch“.
- [ ] Gemischte Clients (Deutsch/Englisch): Questnamen jeweils in der eigenen Sprache.
- [ ] Ohne Syncline: kein Fehler, Gruppenknöpfe fehlen.

## 8. Kampf und Taint
- [ ] Im Kampf öffnet sich das Fenster nicht von selbst, „Starten“ tut im Kampf nichts.
- [ ] Nach einer Session mit Sideline: keine „Interface action blocked“- oder Taint-Meldungen (`/console taintLog 1`).

## 9. Sprache
- [ ] Deutscher Client: deutsche Texte, auch im Mini-Guide.
- [ ] Englischer Client: englische Texte.

Ergebnisse bitte mit Client-Version, RestedXP- und Questie-Version notieren.
