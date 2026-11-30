# Plan & Stand: „The Guild Registrar“

Stand: 2026-11-29 · Status: **v1.1.0 veröffentlicht** (1.0.0: Suche, Löschschutz, Dungeonrollen, Berufe, Notizen vorbereiten; 1.1.0: Mitgliederansicht, Begleitfenster mit Aufklappen)

## Ziel

Öffentlich verteilbares Addon für **WoW: Forever** (CurseForge + GitHub), das die Discord-Mitgliederliste (Anzeigenamen + Rollen) mit der Gildenliste (Charaktername, öffentliche Notiz, Offiziersnotiz) abgleicht, die Zuordnungen in Stufen einteilt (eindeutig / wahrscheinlich / unwahrscheinlich / nicht zugewiesen), fehlende Mitglieder auf beiden Seiten zeigt und Discord-Rollen gegen Gildenränge prüft. Filterbare Liste, damit Offiziere gezielt Leute ansprechen können.

## Getroffene Entscheidungen

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Discord-Namen | Optionale Namensregel (Trennzeichen + Reihenfolge `Spitzname \| Main`, `Main \| Spitzname`, beliebig). Ohne Regel funktioniert alles. Verstöße/vertauschte Teile → Hinweis. |
| 2 | Notizen | Inhalte wie Name, Rolle, Klasse, Beruf → umfangreiche, editierbare Liste ignorierter Wörter (DE+EN). |
| 3 | Notizquellen | Öffentliche Notiz und Offiziersnotiz, einzeln abschaltbar. |
| 4 | Notizen schreiben | Nur lesen. Schreiben ist in Forever der Blizzard-UI vorbehalten (seit v0.3.0 abgeschaltet); stattdessen werden Notizen vorbereitet und im Blizzard-Gildenfenster eingefügt. |
| 5 | Twinks | Erkennung über Twink-Ränge (einstellbar) und/oder Notiz-Muster (einstellbar); werden dem Discord-Mitglied des Mains zugeordnet. |
| 6 | Twinks & Ränge | Werden wie der Main geprüft; Option „Twink-Ränge sind für Twinks in Ordnung“ (Standard an). |
| 7 | Rang-Abgleich | Mapping Discord-Rolle → Gildenrang; höchste Rolle nach Discord-Reihenfolge zählt. |
| 8 | Gäste | Gast-Rollen einstellbar (Standard: Gast, Gäste, Guest, Guests, Besucher, Visitor); werden gelistet, aber standardmäßig ausgefiltert. |
| 9 | Hilfsprogramm „Peasant“ (früher „Companion“) | Go, keine Fremdabhängigkeiten, lokale Weboberfläche im Browser. |
| 10 | VS-Projekt | Entfernt (`.vs/` war noch von Visual Studio gesperrt → manuell löschen). |
| 11 | GitHub | Konto `Flotomat`, Repository `TheGuildRegistrar`. |
| 12 | Lizenz | GPL-3.0-or-later. |
| 13 | Signierung | Keine; Hinweise für SmartScreen/Gatekeeper in Anleitung + README im Download. |
| 14 | Name | „The Guild Registrar“ (Ordner/TOC `TheGuildRegistrar`, Befehl `/tgr`). |
| 15 | Plattformen | CurseForge + GitHub. |
| 16 | Sprachen | Englisch (Basis) + Deutsch, Locale-System für weitere Sprachen. |

## Architektur

```
Discord-Server ──(eigener Bot, REST, nur lesen)──> Peasant (lokal, Browser-UI)
                                                      │ Text im Format TGR1 → Zwischenablage
                                                      ▼
WoW: Forever ── /tgr → Import ── Abgleich ── Ergebnisliste / Ränge / Notizen
```

- **Addon (Repository-Wurzel)**: `Locales/`, `Core/` (Defaults, DB, Engine, Demo, Init), `Data/` (Import-Parser, Roster, Notizen), `Matching/` (Text-Normalisierung, Ähnlichkeit, Twink-Gruppierung, Matcher, Rang-Check – reines Lua 5.1), `UI/` (eigene Widgets ohne veraltete Dropdown-APIs).
- **Peasant (`peasant/`)**: Discord-REST-Client, Export, Token-Speicherung (Windows DPAPI / macOS Keychain / Linux 0600-Datei), lokaler Webserver auf 127.0.0.1 mit Zufallsschlüssel und Host-Prüfung.
- **Releases**: automatisch bei jedem Push auf `main` – Version aus den Commit-Präfixen (`feat!:` → A, `feat:` → B, `fix:`/`docs:`/`ui:`/ohne Präfix → C, `ci:`/`build:`/`chore:`/`test:` → kein Release), Tag `vX.Y.Z` → GitHub Actions: Addon-Zip via BigWigsMods/packager (CurseForge + GitHub Release), Peasant-Builds für Windows/macOS/Linux werden an dasselbe Release gehängt.

## Abgleich (Kurzfassung)

Normalisierung (Umlaute doppelt: ä→a und ä→ae, Emojis/Symbole weg, CamelCase- und Bindestrich-Teile als Nebenwörter) → Vergleich nur innerhalb gleicher Anfangsbuchstaben (Performance) → Signale: exakt / Wortanfang / Jaro-Winkler, gewichtet nach Quelle (Charaktername > Notiz, Main-Teil der Namensregel > Spitzname, Twink leicht abgewertet) → Kombination Name+Notiz → gierige Zuordnung → Einstufung mit Vorsprung gegenüber dem nächsten Kandidaten. Schwellwerte einstellbar (Standard 85 / 70 / 40, Vorsprung 15; bis 1.2.0: 90 / 70 / 45).

## Getestet (außerhalb des Spiels)

- Kernlogik mit Demo-Daten (Beispiele aus dem Chat) in einem Lua-5.1-Interpreter.
- Komplettes Addon mit nachgebauter WoW-API: alle Tabs, Filter, Sortierung, Suche, Tooltips, Kontextmenüs, Bestätigen/Ablehnen/Ignorieren, Notiz-Dialog, Import, Ränge, Einstellungen; Sprachen enUS/deDE/Fallback.
- Performance: 1000 Charaktere × 1500 Discord-Mitglieder ≈ 5 s im langsamen Test-Interpreter, im Spiel über Frames verteilt.
- Peasant: `go vet`, Unit-Tests (Export-Format, DPAPI), Builds für 4 Plattformen, Live-Test der Web-API (Schlüssel, Host-Prüfung, ungültiges Token, Beenden).

## Offen / beim Testen im Spiel prüfen

1. ~~TOC-Interface `16001` verifizieren~~ (erledigt: Addon wird als WoW: Forever-Addon erkannt).
2. ~~Optik der Fenster (Positionen, Schriftgrößen) im echten Client~~ (passt vorerst; generelle Überarbeitung der Optik folgt später).
3. ~~Schreiben von Notizen mit echter Gilde~~ (geklärt: in Forever für Addons gesperrt, siehe Erkenntnisse unten – wird so hingenommen).
4. Echte Discord-Daten des eigenen Servers: Schwellwerte nach dem Test auf 85 / 70 / 40 gesetzt (2026-11-30).
5. ~~CurseForge-Projekt anlegen, `## X-Curse-Project-ID` in die TOC eintragen, API-Token als GitHub-Secret `CF_API_KEY` hinterlegen~~ (erledigt: 1829301, Secret hinterlegt).

## Erweiterungen (Plan vom 2026-11-28)

Vier Releases nacheinander, jeweils mit Tests außerhalb des Spiels und Testhinweisen fürs Spiel.

1. **Unscharfe Suche** *(umgesetzt)*: durchsucht alle Spalten (Discord-Name/-Rollen, Charakter, Realm, beide Notizen, Rang, Klasse, Stufe, Status, Hinweise). Alle Wörter müssen vorkommen; Umlaute (a/ae), Akzente, Apostrophe und Latin-Extended-A werden vereinheitlicht; Treffer auch mitten im Wort; ab 4 Buchstaben ein Tippfehler (Ersetzen, Einfügen, Löschen, Vertauschen) ab Wortanfang, abschaltbar. Treffer, die andere Filter ausblenden, werden gezählt und lassen sich anzeigen; Tooltip „Gefunden in“. Code: `Matching/Search.lua`, `Text.searchForms`.
2. **Löschschutz** *(umgesetzt)*: Warnfenster (nur Abbrechen und die Aktion, z. B. Löschen/Zurücksetzen/Überschreiben) mit Aufzählung, sobald eine Aktion manuelle Arbeit löscht oder überschreibt (feste/gelöste Zuweisungen, Twink/Main, Ignorierte, manuelle Dungeonrollen, vorgemerkte Notizen, Discord-Rolle→Gildenrang, geänderte Einstellungen) – bei Import-Daten löschen (eine/alle Gilden), Zurücksetzen (Mitglied, Twink/Main, Einstellungen), Entscheidungen/Ignorierliste leeren, Bestätigung aufheben, Lösen, Ersetzen einer festen Zuweisung, Freigabecode-Import. Ohne manuelle Arbeit bleibt die einfache Rückfrage. Code: `Core/Protect.lua` (zählt bereits `g.pendingNotes` und `g.dungeonRoles.manual` für Release 3/4), `Dialogs.ShowDeleteWarning`.
3. **Dungeonrollen** *(umgesetzt)* (Tank, Heiler, Nahkampf, Fernkampf; je Charakter bis zu zwei; eigene Symbole: Schild, grünes Plus, gekreuzte Schwerter, Pfeil & Bogen). Quellen manuell > Discord > Offiziersnotiz > öffentliche Notiz, Reihenfolge und An/Aus einstellbar. Discord nur bei genau einem Charakter, sonst Hinweis. Klassen: Krieger T/N, Schurke N, Paladin T/H/N, Priester H/F, Magier F, Hexenmeister F, Jäger N/F, Druide T/H/N/F, Schamane H/N/F. „DD“ wird über die Klasse aufgelöst, wenn sie nur eine DD-Art hat, sonst Hinweis; Spezialisierungen werden nicht ausgewertet. Widersprüche als Hinweis. Eigener Speicher (DB v3), Freigabecode-Zeile `DR`. Tab Einstellungen bekommt Unterreiter: Allgemein · Ränge · Dungeonrollen · Notizen. Im UI immer „Dungeonrolle“ bzw. „Discord-Rolle“. Code: `Matching/DungeonRoles.lua` (Erkennung über editierbare Schlüsselwörter, Wortpaare wie „Nahkampf DD“), `UI/DungeonRolesTab.lua`, Symbole `Media/Role*.tga` (64×64, gezeichnet per Skript). Notiz-Vorlagen liegen jetzt unter Einstellungen > Notizen: vier Vorlagen (Main/Twink × öffentlich/Offizier, Standard siehe Punkt 5), Häkchen „prüfen“ je Notiz statt des Schalters „Gildennotiz prüfen“ (graut die Vorlagen aus), Abkürzungen für Dungeonrollen (mDD/rDD) und Berufe editierbar, Voreinstellungen aus der Sprachdatei des Clients. Berufe werden aus den Notizen gelesen (`Matching/Professions.lua`). Alte Einstellungen werden automatisch umgestellt. Zusätzlich: Löschschutz-Warnung beim Entfernen einer manuellen Dungeonrolle, Haken „Auch manuelle Dungeonrollen löschen“ im Tab Import.
4. **Notizen vorbereiten** *(umgesetzt, zusammen mit Berufen und Spalten-Menüs als Version 1.0.0)*: je Charakterzeile drei Icon-Knöpfe (öffentlich manuell, Offizier manuell, automatisch aus den Zuweisungen und Vorlagen für die im Abgleich genutzten Notizen). Begleitfenster am Blizzard-Gildenfenster (Mitglieder-Reiter) mit den vorgemerkten Notizen des ausgewählten Charakters. Beim Öffnen einer Blizzard-Notiz erscheint ein Kopierfeld mit markiertem Text: Strg+C → in Blizzards Feld klicken → Strg+A → Strg+V → Enter. Danach automatisch abhaken (Ton + Hinweis). Code: `Data/PendingNotes.lua`, `UI/GuildCompanion.lua`, Dialoge in `UI/Dialogs.lua`.
5. **Berufe und Spalten-Menüs** *(umgesetzt)*: Berufe aus Notizen oder manuell (höchstens zwei Hauptberufe), 12 eigene Symbole, Spalten Dungeon/Berufe; Rechtsklick je Spalte: Status/Discord/Charakter = Zuweisungen, Dungeon/Berufe/Notizen = nur diese, Rang/Anpassen = alles. Freigabecode-Zeile `PR`. Vorlagen-Standard: öffentlich `{roles} | {professions}`, Offizier `DC: {discord}` / `Twink {discord}`; leere Platzhalter hinterlassen keine Trennzeichen; „Heal“ auch im deutschen Client.

Erkenntnisse aus Tests im Spiel (2026-11-28):

- `GuildRosterSetPublicNote`/`GuildRosterSetOfficerNote` gibt es in Forever nicht; `C_GuildInfo.SetNote` ist für Addons gesperrt.
- `CopyToClipboard` existiert, tut aber nichts.
- Das Befüllen von Blizzards Notizfeld durch ein Addon (`SetText`) führt beim Speichern zu „der Blizzard-UI vorbehalten“ → Blizzard-Fenster nur lesen.
- Unbedenklich: `hooksecurefunc(CommunitiesFrame.GuildMemberDetailFrame, "DisplayMember", …)` und reines Abfragen von `StaticPopup1`. Der Notizdialog heißt `SET_GUILD_COMMUNITIY_NOTE` (Schreibfehler von Blizzard), `data = { currentNote, isPublic, guid }`.
- Im Notizfeld markiert Strg+A bzw. Umschalt+Pos1 den alten Text.

## Version 1.3.0: Gruppierung aus der öffentlichen Notiz, Reiter im Gildenfenster (Plan vom 2026-11-30)

- **Grundsatz:** Gildenmitglieder sehen nur öffentliche Notiz und Rang (Offiziersnotiz nur mit Rangrecht „Offiziersnotiz ansehen“; manuelle Zuweisungen liegen nur in den Addon-Daten der Offiziere). Alles, was Mitglieder brauchen, steht in der öffentlichen Notiz. **Keine Zuordnung ist besser als eine falsche.** Mitglieder sehen keine Zuordnungsstatus.
- **Notizformat:** Main `#Kürzel {roles} | {professions}` (Kürzel optional), Twink `@Verweis {roles} | {professions}`. `@X` trifft Kürzel, Vor-, Nach- oder vollen Namen (Namen mit Vor- und Nachname). Genau ein Treffer = eindeutig; mehrere = Widerspruch. Akzente werden gefaltet (Schlongdong = Schlôngdông), Kürzel lösen das auf. Discord-Namen gehören nicht in die öffentliche Notiz.
- **Sicherheitsstufen:** eindeutig (`@`), wahrscheinlich (Muster wie „Twink von X“, eindeutiger Namensanfang ab 4 Buchstaben), unwahrscheinlich (Twink-Rang + Notizwort). Einstellung `groupMinLevel` (Standard eindeutig). Widersprüche (verschiedene Mains, mehrdeutiger Verweis, doppeltes Kürzel, Kürzel = Namensteil eines anderen, Kürzel + Verweis an einem Charakter) ergeben nie eine Zuordnung; Offiziere sehen Hinweise unter „Anzupassen“.
- **Notizen aus Offiziersentscheidungen:** Das Addon vergleicht die Offiziersgruppierung mit der Mitgliedersicht (`Players.memberView`) und schlägt öffentliche Notizen vor (`{tag}`, `{ref}`, neues Kürzel aus dem Discord-Namen hinter „DC:“ in der Offiziersnotiz, sonst aus einem Namensteil, sonst mit hochgezählter Zahl; `@` macht immer zum Twink, unabhängig vom Rang).
- **Reiter im Gildenfenster:** eigener Seitenreiter + Panel als Kinder von `CommunitiesFrame`, nur Nachher-Hooks, kein `SetDisplayMode` (Taint). Die Mitgliederliste des Hauptfensters wird ausgeliehen (schmales Layout). Letzte Wahl wird gemerkt.
- **Ansichten getrennt (Nutzerwunsch nach Test 7):** Der Reiter im Gildenfenster ist die Mitgliederansicht (für alle), das Addon-Fenster die Offiziersansicht (Knopf *Offiziersansicht* im Reiter, nur für Offiziere); der Umschalter Mitglieder-/Offiziersansicht entfällt. Mitglieder sehen im Addon-Fenster nur die Einstellungen, `/tgr` öffnet für sie den Reiter. Das Panel liegt im Inhaltsbereich (rechts der Community-Liste, über Blizzards Knopfleiste), undurchsichtig. Spaltenbreiten werden aus der verfügbaren Breite berechnet (Icons fest, Name/Notiz/Rang teilen den Rest, schmale Fenster ohne Notizspalte), größere Schrift. Addon-Fenster und Dialoge verkleinern sich, wenn sie bei kleinem Bildschirm oder großer UI-Skalierung nicht passen.
- **Reine Mitgliederansicht (Nutzerentscheidung):** Der Reiter im Gildenfenster nutzt auch bei Offizieren nur Namen, Ränge und öffentliche Notizen - keine Offiziersnotizen, keine Discord-Daten, keine manuellen Zuweisungen, Rollen oder Berufe aus den lokalen Dateien (eigener Lauf `state.memberResults`). Nur die Offiziersansicht nutzt diese Daten.
- **Einstellungen:** Abkürzungen auf eigener Seite *Abkürzungen*; *Notizen vorbereiten* bleibt unter *Notizen*.
- **"Sicher" ohne @ (Nutzerdefinition nach Test 9):** Twink (Rang/Notiz) ohne Verweis, dessen Name einen Namensteil mit genau einem Main teilt, gilt als sicher (Beispiel Hotte Bärnhard -> Hotte Wutbert). Name und Notizwort mit verschiedenen Mains: Widerspruch, keine Zuordnung.
- **Nach Test 10:** Schwellwerte Discord-Abgleich 85 / 70 / 40 (Migration defaultsRev 4, eigene Werte bleiben). Twink-Rang + Notizwort, das Namensteil eines Mains ist oder dessen Anfang (ab 3 Buchstaben, "Flo" -> Flotomat), gilt als sicher, wenn alles zu genau einem Main führt; Rollen-/Berufswörter zählen nicht. Muster mit eindeutigem Treffer ebenfalls sicher; wahrscheinlich: Namensanfang-Verweise und Twinks nur per Notiz-Schlüsselwort. Liste der Offiziersansicht lief über Zusammenfassung/Knöpfe: Liste zählt Zeilen bei Größenänderung neu und schneidet ab, Platz für zweizeilige Zusammenfassung.
- **Nach Test 11:** Notizwort, das nur ein Main ebenfalls in seiner Notiz hat (Name des Spielers, "Norman"), führt ebenfalls zum Main und entscheidet bei mehrdeutigem Namensteil ("Jenkins": Puzzledin/Puzzlelore -> Puzzleshock, Gummibaer bleibt). Ein Wort in mehreren Main-Notizen sagt nichts; Name und Notiz mit verschiedenen eindeutigen Mains: Widerspruch.
- **Filter getrennt:** Mitgliederansicht (Gildenreiter) und Offiziersansicht merken Filter, Suche und Sortierung getrennt (`ui.memberFilters` / `ui.filters`; Mitgliederansicht sortiert standardmäßig nach Charakter).
- **Reiter über Blizzards Mitgliederliste (nach Test 13):** Bei offener Blizzard-Mitgliederliste blieb das Panel verdeckt (Klick schaltete scheinbar nur das Begleitfenster). Das Panel prüft beim Öffnen und alle 5 s auch Frames außerhalb der Fenster-Kinder, die im Gildenfenster liegen, und stellt sich darüber; die leichten Prüfungen dazwischen heben nur an. Begleitfenster: Schließen gilt nur, bis Blizzards Mitgliederliste das nächste Mal erscheint.
- **Überlagerung im Gildenfenster (Test 9):** Blizzards Chat-Scrollbalken und Eingabefeld lagen über dem Panel. Das Panel stellt sich jetzt über den höchsten sichtbaren Frame des Fensters, der es überlappt (Strata und Ebene, nur gelesen); `/tgr debug` zeigt `top=` und `panel=`.
- **Fehler behoben:** Twink-Muster mit `{main}` haben den Namen nie erfasst (`%` im gsub-Ersatz) – gruppiert wurde bisher nur über den Wort-Fallback.

## Ideen für später

- Mehrere Discord-Server pro Gilde, Verlauf/Änderungen zwischen zwei Importen.
- Massenaktion „Notizen für alle eindeutigen Zuordnungen vorschlagen“.
- Weitere Sprachen.
