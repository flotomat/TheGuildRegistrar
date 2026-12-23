# Einrichtungsanleitung

*English version: [setup-guide.md](setup-guide.md)*

Die einmalige Einrichtung dauert etwa 10 Minuten. Du brauchst:

- das Addon **The Guild Registrar** (CurseForge),
- einen PC mit Windows, macOS oder Linux,
- auf eurem Discord-Server das Recht **Server verwalten** - oder jemanden, der es hat und einmal einen Link für dich öffnet.

> **Du bist Offizier und dein Gildenmeister hat den Bot schon eingerichtet?** Dann brauchst du keinen eigenen Bot: Schritt 1 ausführen, danach direkt zu [Weitere Offiziere](#8-weitere-offiziere).

## 1. Hilfsprogramm Peasant herunterladen und starten

1. Öffne das [aktuelle Release](https://github.com/Flotomat/TheGuildRegistrar/releases/latest) und lade die Datei für dein System herunter:
   - Windows: `TheGuildRegistrar-Peasant-windows-x64.zip`
   - Mac mit Apple-Chip (M1 und neuer): `TheGuildRegistrar-Peasant-macos-apple-silicon.zip`
   - Mac mit Intel-Chip: `TheGuildRegistrar-Peasant-macos-intel.zip`
   - Linux: `TheGuildRegistrar-Peasant-linux-x64.tar.gz`
2. In einen beliebigen Ordner entpacken und `TheGuildRegistrar-Peasant` starten.
3. **Sicherheitswarnung:** Das Programm ist nicht mit einem kostenpflichtigen Zertifikat signiert, deshalb warnt dein System beim ersten Start.
   - **Windows SmartScreen** („Der Computer wurde durch Windows geschützt“): **Weitere Informationen** → **Trotzdem ausführen**.
   - **macOS** („kann nicht geöffnet werden, da der Entwickler nicht verifiziert werden kann“): Rechtsklick auf die Datei → **Öffnen** → **Öffnen**. Alternativ im Terminal: `xattr -d com.apple.quarantine TheGuildRegistrar-Peasant`.
   - Das Programm ist Open Source; der Quellcode liegt in diesem Repository.
4. Es öffnet sich ein kleines Konsolenfenster und im Browser der Assistent. Lass das Konsolenfenster offen, solange du das Programm benutzt.

## 2. Eigenen Discord-Bot anlegen

1. Öffne das [Discord Developer Portal](https://discord.com/developers/applications) und melde dich mit deinem Discord-Konto an.
2. Klicke auf **New Application**, gib einen Namen ein (z. B. *Guild Registrar*), akzeptiere die Bedingungen und klicke auf **Create**.
3. Klicke links im Menü auf **Bot**.
4. Unter **Privileged Gateway Intents** den Schalter **Server Members Intent** einschalten und **Save Changes** klicken.
   *(Ohne diesen Schalter darf der Bot die Mitgliederliste nicht sehen.)*
5. Optional, aber empfohlen: **Public Bot** ausschalten, damit nur du ihn einladen kannst.
6. **Reset Token** klicken, bestätigen und das Token **kopieren**.
   ⚠️ Das Token ist wie ein Passwort für den Bot. Niemals irgendwo posten.

## 3. Programm verbinden

1. Token in den Assistenten einfügen und **Prüfen & speichern** klicken.
2. Das Programm prüft das Token bei Discord und speichert es geschützt auf deinem PC (Windows: verschlüsselt, macOS: Schlüsselbund, Linux: nur für dich lesbare Datei).
3. Meldet es, dass *Server Members Intent* aus ist: zurück zu Schritt 2.4, speichern und die Seite neu laden.

## 4. Bot auf den Server einladen

1. Im Programm auf **Einladungslink öffnen** klicken.
2. Server auswählen und **Autorisieren** klicken. Der Bot verlangt **keine Rechte** - er sieht nur, was jedes Mitglied in der Mitgliederliste sieht.
3. Hast du das Recht *Server verwalten* nicht, schick den Link an jemanden, der es hat.
4. **Eingeladen - Server neu laden** klicken.

## 5. Exportieren und importieren

1. Server auswählen und **In die Zwischenablage exportieren** klicken.
2. In WoW `/tgr` eingeben (oder über **Optionen → AddOns → The Guild Registrar** öffnen), den Reiter **Abgleichsdaten** öffnen, ins Textfeld klicken, **Strg+V** (Mac: **Cmd+V**) drücken und **Importieren** klicken.
3. Der Tab **Mitgliederliste** zeigt das Ergebnis.

Der Export wird **nicht in einer Datei gespeichert**: Er liegt nur in der Zwischenablage und auf der Seite des Programms und ist nach dem Beenden weg.

Später aktualisieren: Programm starten → **In die Zwischenablage exportieren** → im Spiel einfügen. Die Schritte 2-4 sind nicht mehr nötig.

## 6. Addon einstellen

**Ziel: Alles wird automatisch zugeordnet.** Ein Discord-Account kann mehrere Charaktere haben - einen Main und seine Twinks/Alts. Das Addon findet sie selbst, wenn die Gildendaten ein paar Regeln folgen:

- der **Discord-Name steht in der Offiziersnotiz** (oder öffentlichen Notiz) des Mains, z. B. `DC: Jens`,
- **Twinks nennen ihren Main in der öffentlichen Notiz** mit `@`: `@Wurstinator`, `@Schlongdong` (Vor- oder Nachname) oder `@Wursti` (ein Kürzel, das der Main als `#Wursti` trägt), siehe *Notizformat für Gildenmitglieder* unten; ein Twink-Rang oder eine Notiz wie `Twink von Wurstinator` funktioniert ebenfalls, gilt aber als weniger sicher,
- optional folgen die Discord-Namen einer **Namensregel** wie `Spitzname | Main`.

Welche Notizen gelesen werden, steht im Tab Mitgliederliste über der Liste (*Zuordnung über Charakternamen und: ...*) und lässt sich dort oder unter Einstellungen > Allgemein umschalten. Nicht verwendete Notizen werden grau angezeigt. Manuelle Zuweisungen sind der **Ausweichweg** für Einzelfälle (siehe unten) und lassen sich mit anderen Offizieren teilen.

Der Tab **Einstellungen** hat vier Unterreiter:

- **Allgemein**: Namensregel (z. B. `Spitzname | Main`), verwendete Notizen, Bezeichnung „Twinks“ oder „Alts“, Twink-Muster, ignorierte Wörter, Schwellwerte, Suche.
- **Ränge**: jede Discord-Rolle dem passenden Gildenrang zuordnen, Discord-Rollen für Gäste (z. B. *Gast*, *Austauschschüler*) und Twink-Ränge markieren.
- **Dungeonrollen**: Quellen und ihre Reihenfolge, Schlüsselwörter, Übersicht der Klassen (siehe unten).
- **Notizen**: vier Vorlagen (Main/Twink × öffentliche/Offiziersnotiz) mit je einem Häkchen „prüfen“ pro Notiz (abgeschaltet: keine Prüfung, keine Vorschläge) und das Vormerken von Notizen. Voreinstellung: Offiziersnotiz `DC: {discord}` bzw. `Twink {discord}` (die Discord-Verknüpfung pflegt einmalig ein Offizier), öffentliche Notiz `{tag} {roles} | {professions}` für Mains und `{ref} {roles} | {professions}` für Twinks, z. B. `T/M | Schm/BB` und `@Wurstinator H`; leere Platzhalter hinterlassen keine Trennzeichen. Wird eine Notiz länger als 31 Bytes, fallen zuerst Nebenberufe weg, dann Berufe über zwei hinaus; Kürzel und Verweis bleiben immer vollständig.
- **Abkürzungen**: die Kurzformen für Dungeonrollen und Berufe (Platzhalter `{roles}` und `{professions}`). Sie folgen der Spielsprache (Deutsch oder Englisch) und lassen sich ändern; das Addon erkennt sie auch in Notizen. Berufe liest das Addon aus den Notizen (deutsche und englische Namen und übliche Abkürzungen); die Notiz-Prüfung erkennt Dungeonrollen und Berufe in jeder bekannten Schreibweise.
- Im Tab **Mitgliederliste** zeigt die Spalte *Anpassen* (und der Tooltip), was zu ändern ist: Gildenrang, Twink-Kennzeichnung, Gildennotiz, Zuordnung, Discord-Name. Ein Klick auf **+** klappt die Twinks eines Spielers aus.
- Der Filter **Online** zeigt nur Charaktere, die gerade online sind. Ist ein Spieler mit einem Twink online, steht sein Main ausgegraut darüber (mit allen Infos); seine übrigen Twinks werden ausgeblendet. Der Schalter daneben wechselt per Klick zwischen **Alle Charaktere**, **Nur Twinks** (ihr Main steht ausgegraut darüber) und **Nur Mains**; er wirkt auch ohne *Online* und zusammen mit der Suche. Die Filter wirken nur auf die Anzeige - der Export enthält immer die ganze Liste.
- **Gleichzeitig online:** Sind zwei Charaktere, die das Addon demselben Spieler zuordnet, gleichzeitig online, stimmt die Zuordnung vermutlich nicht. Das Addon merkt sich das (auch bei geschlossenem Fenster, sobald die Liste einmal geladen war) und zeigt es als Hinweis, bis die Zuordnung korrigiert ist. Gehören beide wirklich zusammen (z. B. zweiter Account), per Rechtsklick als geklärt markieren.
- Die **Suche** im Tab Mitgliederliste durchsucht alle Spalten (Discord-Name und -Rollen, Charakter, Realm, Dungeonrollen, beide Notizen, Rang, Klasse, Stufe, Ort, Status, Hinweise). Bei mehreren Wörtern müssen alle vorkommen. Groß-/Kleinschreibung, Umlaute (`koerper` findet *Körper*), Akzente und Apostrophe spielen keine Rolle, Wortteile werden gefunden, und ab 4 Buchstaben wird ein Tippfehler toleriert (unter Einstellungen > Allgemein abschaltbar). Treffer, die andere Filter ausblenden, werden über der Liste gezählt und lassen sich per Klick anzeigen; der Tooltip zeigt, wo der Treffer liegt.
- **Rechtsklick** auf einen Eintrag (oder einen Twink darunter). Was das Menü anbietet, hängt von der Spalte ab:
  - *Status*, *Discord*, *Charakter*: Zuweisungen (Discord-Mitglied, Twink/Main),
  - *Dungeon* und *Berufe*: nur die Dungeonrollen bzw. Berufe dieses Charakters,
  - *Notizen*: nur Notizen vormerken und Notiz-Vorschläge,
  - *Rang* und *Anpassen*: alle Aktionen.

  Was für den Eintrag nicht passt, ist ausgegraut; der Tooltip sagt, warum.
  - **Zuweisung bestätigen (fest)**: Die Zuweisung ändert sich nicht mehr automatisch.
  - **Bestätigung aufheben**: wieder automatische Zuordnung.
  - **Verbindung zum Discord-Mitglied lösen**: Der Charakter (als Main mit seinen Twinks) wird diesem Discord-Account nicht mehr zugeordnet. Bei einer festen Zuweisung fragt vorher ein Hinweisfenster. Rückgängig über *Manuelle Entscheidungen zurücksetzen*.
  - **Charakter per Name hinzufügen** / **Discord-Mitglied per Name zuweisen**, **Anderen Kandidaten zuordnen**, **Als Twink zuordnen von** / **Als Main markieren**, ignorieren, anflüstern, Notiz-Vorschlag kopieren.
- **Berufe**: aus den Notizen gelesen (deutsche und englische Namen und übliche Abkürzungen) oder per Rechtsklick in der Spalte *Berufe* festgelegt (höchstens zwei Hauptberufe, dazu Kochkunst, Angeln, Erste Hilfe). Spalte mit Symbolen, Filter über das Menü oben rechts; manuelle Berufe werden wie Dungeonrollen geteilt.
- **Dungeonrollen** (Tank, Heiler, Nahkampf-DD, Fernkampf-DD): jeder Charakter kann bis zu zwei haben, eine Angabe für Dungeons und Raids. Spalte *Dungeon* mit Symbolen (Schild, grünes Plus, gekreuzte Schwerter, Bogen), Filter oben rechts (ein Menü für Dungeonrolle und Beruf, beides kombinierbar), Zählung in der Statuszeile. Das Addon liest sie aus diesen Quellen, die erste mit einer Angabe gilt (Reihenfolge und An/Aus unter Einstellungen > Dungeonrollen):
  1. **manuell**: Rechtsklick > *Dungeonrolle festlegen* (nur die Rollen, die die Klasse hat),
  2. **Discord-Rollen** wie *Tank* oder *Heiler* - nur wenn das Discord-Mitglied genau einen Charakter hat, sonst ein Hinweis,
  3. **Offiziersnotiz**, 4. **öffentliche Notiz**, z. B. `DC: Jens, Tank` oder `Heiler/Tank`.

  Ein allgemeines „DD“/„DPS“ wird über die Klasse aufgelöst, wenn sie nur eine Art DD hat (z. B. Schurke → Nahkampf, Magier → Fernkampf); beim Jäger gilt es als Fernkampf, bei Druide und Schamane gibt es einen Hinweis. **Ohne jede Angabe** gilt ein Standard der Klasse: Schurke → Nahkampf, Magier, Hexenmeister und Jäger → Fernkampf (im Tooltip *Standard der Klasse*). Jede Rolle in einer Quelle geht vor, z. B. `Melee` in der Notiz eines Jägers. In vorgeschlagene Notizen und die Notiz-Prüfung geht der Standard nicht ein. Spezialisierungen werden nicht ausgewertet. Widersprüche zwischen Quellen und Rollen, die die Klasse nicht hat, erscheinen als Hinweis. Manuelle Dungeonrollen werden mit *Abgleich teilen* weitergegeben und bleiben beim Löschen der Discord-Daten erhalten (außer *Auch manuelle Dungeonrollen löschen* ist angehakt).
- **Löschschutz**: Bevor eine Aktion manuelle Arbeit entfernt oder überschreibt, zeigt ein Warnfenster, was verloren geht (z. B. *Feste Zuweisungen: 3*, *Ignorierte Charaktere: 1*, *Geänderte Einstellungen*), mit nur zwei Knöpfen: Abbrechen und z. B. Löschen. Das gilt für Löschen der importierten Daten, Zurücksetzen (Discord-Mitglied, Twink/Main, Einstellungen), Bestätigung aufheben, Verbindung lösen, Ersetzen einer festen Zuweisung durch ein anderes Discord-Mitglied und das Übernehmen eines geteilten Codes, der eigene Entscheidungen überschreibt.
- **Abgleich teilen** (Reiter Abgleichsdaten oder Mitgliederliste) erzeugt einen Code mit deiner Abgleichs-Arbeit: manuelle Entscheidungen, manuell gesetzte Dungeonrollen und Berufe sowie vorbereitete öffentliche Notizen und Offiziersnotizen. Gib ihn anderen Offizieren, z. B. als Textdatei in Discord; sie fügen ihn in ihrem Reiter **Abgleichsdaten** ein und bestätigen. Geteilte Einträge ersetzen ihre eigenen Einträge für dieselben Charaktere; vorbereitete Notizen, die die Gildenliste schon zeigt, werden sofort abgehakt. Der Code enthält Discord-Namen, Zuweisungen und Offiziersnotizen - gib ihn nur an Personen weiter, die sie sehen dürfen.
- **Einstellungen teilen** (Einstellungen > Einstellungen teilen) gibt deine Einstellungen an die ganze Gilde weiter - siehe *Gildeneinstellungen für Mitglieder* in Abschnitt 7.
- **Gildennotizen vorbereiten**: Addons dürfen in WoW: Forever keine Gildennotizen schreiben. Das Addon bereitet den Text vor, du fügst ihn im Blizzard-Gildenfenster ein:
  1. In der Spalte *Notizen* hat jeder Charakter drei Knöpfe: öffentliche Notiz vormerken, Offiziersnotiz vormerken (je in einem Fenster mit 31-Byte-Zähler und Vorschlag aus der Vorlage) oder beide automatisch aus den Vorlagen. **Notizen vormerken ...** unten macht das für alle Charaktere, deren Notiz nicht zur Vorlage passt (ab einem wählbaren Status, Standard *eindeutig*); schon vorgemerkte Notizen bleiben. Vorgemerkte Texte erscheinen in Gold.
  2. Öffne das Gildenfenster (Mitglieder). Daneben zeigt ein Fenster die vorgemerkten Notizen des ausgewählten Mitglieds (Klick: bearbeiten) und wer sonst noch Vormerkungen hat.
  3. Öffne im Gildenfenster die Notiz: Unter Blizzards Fenster erscheint ein Feld mit dem vorgemerkten, bereits markierten Text. **Strg+C**, ins Blizzard-Feld klicken, **Strg+A**, **Strg+V**, **Enter**.
  4. Sobald die Gildenliste die neue Notiz zeigt, wird sie abgehakt (Ton + kurze Meldung). Begleitfenster, Kopierfeld und Meldung lassen sich unter Einstellungen > Notizen abschalten.

  Gildenränge ändern behält WoW: Forever ebenfalls dem Blizzard-Interface vor; der Menüpunkt ist ausgegraut.

## 7. Gildenmitglieder

### Notizformat für Gildenmitglieder

Gildenmitglieder sehen nur die **öffentliche Notiz** und den Rang - die Offiziersnotiz schickt das Spiel nur an Ränge mit dem Recht, sie anzusehen, und eure manuellen Zuweisungen bleiben in euren eigenen Addon-Daten. Alles, was Mitglieder brauchen, steht deshalb in der öffentlichen Notiz (31 Bytes):

| Charakter | Öffentliche Notiz | Bedeutung |
|---|---|---|
| Main | `T/H \| Schm/BB` | Dungeonrollen \| Berufe |
| Main mit Kürzel | `#Wursti T/H \| Schm/BB` | `#Wursti` ist ein Kurzname, auf den Twinks verweisen können |
| Twink | `@Wursti H` oder `@Schlongdong H` | `@` + Kürzel, Vorname, Nachname oder voller Name des Mains |

- Ein Verweis ist **eindeutig**, wenn er genau einen Charakter trifft. Namen können aus Vor- und Nachname bestehen; jeder Teil zählt. Groß-/Kleinschreibung und Akzente spielen keine Rolle - *Schlongdong* und *Schlôngdông* sind also gleich. Teilen sich zwei Charaktere einen Namensteil, gebt den Mains Kürzel (`#Wursti`, `#Schlong`) und lasst die Twinks darauf verweisen. Ein Kürzel hat Vorrang vor Namen: `@Silver` meint den Main mit `#Silver`, auch wenn weitere Charaktere *Silver* heißen.
- Ohne `@`: Ein Charakter mit Twink-Rang wird seinem Main **eindeutig** zugeordnet, wenn sein Name und seine Notiz zu **genau einem** Main führen - über ein Notizwort, das ein Namensteil eines Mains ist oder dessen Anfang (ab 3 Buchstaben: Notiz `Flo` → *Flotomat Derfläger*), über ein Notizwort, das nur ein Main ebenfalls in seiner Notiz hat (der Name des Spielers: `Norman` bei Twink und Main), oder über einen gemeinsamen Namensteil (*Hotte Bärnhard* → *Hotte Wutbert*, dem einzigen Main namens Hotte). Haben mehrere Mains denselben Namensteil (*Gummibaer Jenkins*, *Puzzleshock Jenkins*), entscheidet die Notiz. Wörter für Dungeonrollen und Berufe zählen nicht (`Tank` nennt nie *Tankred*). Passt etwas auf mehrere Mains, wird nichts zugeordnet und Offiziere bekommen einen Hinweis.
- Muster wie `Twink von Wurstinator` gelten wie `@` als **eindeutig**, wenn sie genau einen Charakter treffen. **Wahrscheinlich** sind Verweise über einen Namensanfang (`@Wurs`, ab 4 Buchstaben) und Twinks, die nur über ein Notizwort wie „Twink“ (nicht über den Rang) erkannt werden.
- *Gruppieren ab* (Einstellungen > Allgemein und Mitgliederseite) legt fest, wie sicher ein Verweis sein muss. Voreinstellung: *eindeutig* - **keine Zuordnung ist besser als eine falsche**. Widersprüchliche Verweise (zwei Mains, ein Name passt auf mehrere Charaktere, doppeltes Kürzel, Kürzel an einem Twink mit `@`-Verweis) ergeben nie eine Zuordnung; Offiziere sehen sie unter *Anzupassen*.
- **Von manuellen Zuweisungen zu Notizen:** Das Addon vergleicht eure Gruppierung (inkl. manueller Zuweisungen) mit dem, was Mitglieder allein aus den öffentlichen Notizen sehen. Weicht das ab, steht unter *Anzupassen* „Mitglieder sehen diesen Charakter nicht als Twink von ...“ mit einem Notiz-Vorschlag; wäre ein Verweis mehrdeutig, schlägt es dem Main ein Kürzel vor: aus dem Discord-Namen in der Offiziersnotiz (hinter `DC:`), sonst aus einem Teil des Charakternamens, sonst mit angehängter Zahl (`Wursti2`, `Wursti3`, ...). Ein `@` macht einen Charakter immer zum Twink, unabhängig vom Rang; ein Charakter ohne `@` ist ein Main, solange Rang oder Notiz nichts anderes sagen. Bereitet die Notizen wie oben beschrieben vor - sobald sie im Spiel stehen, sieht jedes Mitglied dieselbe Gruppierung.
- Mitglieder sehen nie Status oder wie sicher eine Zuordnung ist. Twinks ohne erkannten Main erscheinen als eigene Zeile (auf der Mitglieder-Einstellungsseite ausblendbar).
- **Zuletzt online** (Reiter im Gildenfenster; in der Offiziersansicht über *Spalten* einblendbar): Die schmale letzte Spalte (Uhr-Symbol) zeigt, wie lange der Spieler nicht eingeloggt war - gemessen am zuletzt gespielten Charakter, bei aufgeklappten Twinks je Charakter: `5h`, `3T`, `2M`, `1J`, grün `jetzt` für online. Der Tooltip zeigt es ausgeschrieben ("vor 3 Tagen"). Klick auf die Spalte sortiert. In der Suche zeigt `1T`, `1 Tag` oder `3 Monate` genau diesen Wert; `> 1 Monat`, `< 2 Wochen`, `>= 1J`, `<= 3T` vergleichen (Einheiten h, T, W, M, J bzw. ausgeschrieben, auch englisch). Verglichen wird der angezeigte Wert: `> 1 Monat` findet `2M`, aber nicht `1M`.
- **Stufe:** die Spalte hinter dem Charakternamen; Klick sortiert (nach der Stufe des Mains). In der Suche zeigt `20-30` die Charaktere dieser Stufen; `> 40`, `<= 20` oder `=60` gehen auch.
- **Ort** (über *Spalten* einblendbar): wo sich der Charakter aufhält, grau der Ort, an dem er sich ausgeloggt hat. Steht immer auch im Tooltip; die Suche findet Ortsnamen, Klick auf die Spalte sortiert.
- **Spalten ein- und ausblenden:** Knopf *Spalten* oder Rechtsklick auf die Kopfzeile. Ausgeblendete Werte stehen im Mouseover. Die Auswahl gilt nur für dich, getrennt für Mitglieder- und Offiziersansicht, und wird nicht geteilt.
- **Suche allgemein:** Gezeigt werden nur die Zeilen, die selbst ein Treffer sind. Ist ein Twink ein Treffer, steht sein Main ausgegraut darüber; die übrigen Twinks bleiben ausgeblendet. Ist der Main selbst ein Treffer, erscheint er normal. Mehrere Wörter müssen in derselben Zeile vorkommen. Ein Tippfehler wird ab 4 Buchstaben toleriert, aber nicht im ersten Buchstaben.

### Rollenansicht

Der zweite Reiter des Addons im Gildenfenster (Symbole für Tank, Heiler und Nahkampf) zeigt die Charaktere **nach Dungeonrollen gruppiert**, um Mitspieler für einen Dungeon zu finden. Wer zwei Rollen hat, steht unter beiden; ohne Rolle in der öffentlichen Notiz gilt der Standard der Klasse (Schurke Nahkampf, Magier, Hexenmeister und Jäger Fernkampf), alle anderen stehen unter *Keine Dungeonrolle*. Die Spalte *Spieler* nennt den Main, der Tooltip alle Charaktere des Spielers. Rechtsklick: anflüstern, Namen kopieren. Ein Klick auf eine Rolle klappt sie ein.

- **Stufe:** Der Knopf wechselt zwischen *± zu meiner* (Standard 3, wächst mit deinem Charakter mit), *von - bis*, *mindestens* und *Alle Stufen*; die Zahlen daneben sind frei wählbar.
- **Online** ist anfangs an.
- Die Filter werden **für jeden deiner Charaktere getrennt** gespeichert und bleiben nach einem Neustart erhalten.

### Gruppenvorschläge

**Gruppenvorschläge** oben rechts in der Rollenansicht wechselt zu einer Liste von Dungeons, jeweils mit einer möglichen Gruppe aus der Gilde; **Nach Rollen** führt zurück. Oben stehen die Gruppen mit den wenigsten offenen Plätzen, danach die Dungeons, deren Stufen am besten passen. Ein Klick auf einen Dungeon klappt die Gruppe ein oder aus.

- **Wer vorgeschlagen wird:** Charaktere, die zum Stufenfilter und zu *Online* passen und im empfohlenen Stufenbereich des Dungeons liegen. Jeder Spieler ist nur mit einem Charakter dabei. Eine Gruppe besteht aus 1 Tank, 1 Heiler und 3 Schadensklassen, bei zehn Spielern (Obere Blackrockspitze) aus 2, 2 und 6.
- **Für mich** (anfangs): Dungeons für die Stufe deines Charakters, und er ist in jeder Gruppe dabei. Je Dungeon eine Gruppe.
- **Mehrere Gruppen** (ein Klick auf den Knopf wechselt): Gruppen aus allen Charakteren, die zu den Filtern passen, je Dungeon so viele, wie gleichzeitig möglich sind (höchstens 8). Sie heißen *Gruppe 1*, *Gruppe 2*, ... und haben je eine eigene Hintergrundfarbe; niemand ist in zwei Gruppen desselben Dungeons. Eine weitere Gruppe erscheint, sobald sie mindestens halb voll ist und einen Tank oder Heiler hat. Die Dungeons sind Alternativen: Derselbe Spieler kann in mehreren vorgeschlagen werden. Für andere Stufen stellst du auch den Stufenfilter um.
- **Meine Rolle:** *Notiz* nimmt die Rolle aus deiner öffentlichen Notiz - bei zwei Rollen die, mit der die Gruppe voller wird, ohne Angabe Schaden. Oder du wählst selbst.
- **Fehlende Rollen** stehen in der Gruppe, zusammen mit passenden Charakteren, die offline sind. Der Tooltip eines Charakters nennt, wer den Platz sonst noch übernehmen könnte. Rechtsklick: anflüstern, Namen kopieren.
- **Die Rollen kommen aus den öffentlichen Notizen.** Ohne Rolle werden nur Schurken, Magier, Hexenmeister und Jäger vorgeschlagen, mit dem Standard ihrer Klasse (Schaden). Je mehr Mitglieder ihre Rolle eintragen, desto besser die Vorschläge.

Die Dungeons heißen wie in der Gruppensuche des Spiels; der Tooltip nennt den englischen Namen. Die empfohlenen Stufen sind die der Gruppensuche des Spiels. Das Addon schlägt nur vor: Es lädt niemanden ein und trägt keine Gruppe ein. Ob jemand Zeit hat oder den Dungeon betreten kann (Quests, Schlüssel), weiß es nicht. Auch diese Auswahl wird je Charakter gespeichert.

### Gildeneinstellungen für Mitglieder

Mitglieder sehen nur dann dieselbe Gruppierung wie ihr, wenn ihr Addon dieselben Regeln nutzt (Twink-Ränge, *Gruppieren ab*, eigene Abkürzungen, ...). Zwei Wege, beide unter **Einstellungen > Einstellungen teilen**:

1. **Über die Gildeninformation (empfohlen, kein Aufwand für Mitglieder):** Klicke auf **Vormerkung erstellen**. Das Addon nimmt die aktuelle Gildeninformation und hängt als letzte Zeile einen kurzen Eintrag mit den Einstellungen an, die vom Standard abweichen, z. B. `TGR={g2;r+Zweitchar}`. Öffne das Gildenfenster, **Gildeninformation > Bearbeiten**: Daneben zeigt ein Feld den vorgemerkten, bereits markierten Text - **Strg+C**, ins Blizzard-Feld klicken, **Strg+A**, **Strg+V**, **Annehmen**. Sobald die Gildeninformation den Eintrag enthält, wird die Vormerkung abgehakt. Das Addon jedes Mitglieds liest die Gildeninformation **einmal pro Sitzung, sobald es zum ersten Mal geöffnet wird** (Reiter im Gildenfenster oder Addon-Fenster), listet auf, was sich ändern würde, und fragt: **Übernehmen** oder **Ablehnen**. Direkt nach dem Login erscheint nichts. Ein abgelehnter Eintrag wird erst wieder angeboten, wenn ihr ihn ändert; *Jetzt prüfen* auf derselben Seite bietet sie erneut an. Es gilt der Eintrag, der in der Gildeninformation steht - Offiziere mit unterschiedlichen Einstellungen kommen sich nicht in die Quere; wer die Gildeninformation ändern darf, legen die Gildenränge fest. Es wird nichts gesendet: Das Addon liest nur die Gildeninformation, die nur Gildenmitglieder sehen. Einzelheiten und alle Angaben des Eintrags: [import-format.md](import-format.md#guild-info-entry-tgr) (englisch).
2. **Einstellungs-Code für Mitglieder:** **Einstellungen exportieren** zeigt die Einstellungen, die auch Mitglieder sehen und ändern können (Twink-Erkennung, Twink-Ränge, Muster, ignorierte Wörter, Dungeonrollen, Abkürzungen), als Code - keine Discord-Namen, keine Zuweisungen, keine persönlichen Einstellungen. Stellt ihn z. B. in Discord ein; jeder fügt ihn auf derselben Seite ein und bestätigt. Praktisch, wenn der Eintrag für die Gildeninformation zu lang ist.

**Unter Offizieren:** Weiter unten auf derselben Seite, deutlich abgetrennt und nur für Offiziere sichtbar, steht **Einstellungen nur für Offiziere**: ein eigener Code (`#TGRO1`) mit **allen** gemeinsamen Einstellungen, damit ihr euch unter Offizieren abstimmen könnt, bevor es per Code oder Gildeninformation an die Gilde geht: die Mitglieder-Einstellungen und alles, was nur auf den Offiziersseiten steht - gelesene Notizen, Namensregel, Schwellwerte, Gastrollen, Zuordnung von Discord-Rollen zu Rängen, Rangprüfung, Notizvorlagen und ihre Prüfung, Mindeststatus für vorbereitete Notizen. Er enthält die Namen eurer Discord-Rollen, gebt ihn also nur unter Offizieren weiter.

Bereitet eure Gilde die Notizen mit dem Addon vor (`@`/`#`-Verweise) und nutzt die Standardwörter, brauchen Mitglieder keins von beiden - die Standardeinstellungen gruppieren dann schon gleich.

### Mitgliederansicht

Die **Mitgliederansicht** ist ein eigener Reiter im Blizzard-Gildenfenster (Taste J) und braucht keine Einrichtung - die Gildenliste mit Mains und Twinks, Dungeonrollen, Berufen, öffentlichen Notizen und Rängen, mit Suche und Filtern (z. B. „Wer ist Tank und online?“, „Wer ist Alchemist?“). Status, Discord-Namen, Hinweise und Offiziersaktionen sind ausgeblendet; per Rechtsklick kann man anflüstern und Namen kopieren. Die Liste passt sich der Größe des Gildenfensters an: Jeder Eintrag passt in eine Zeile, nichts muss seitlich gescrollt werden; ist das Fenster schmal, entfällt die Notizspalte (die Notiz steht dann im Tooltip). Über *Einstellungen* im Reiter finden Mitglieder ihre eigene Seite (Twink/Alt, Tippfehler in der Suche, Begleitfenster und Reiter am Gildenfenster, *Gruppieren ab*, Twinks ohne Main, Twink-Erkennung mit Mustern und ignorierten Wörtern) sowie die Seiten *Ränge* (nur die Twink-Ränge), *Dungeonrollen*, *Abkürzungen* und *Einstellungen teilen* - alles, was entscheidet, wie Charaktere gruppiert und Rollen und Berufe gelesen werden. Die Discord-Seite (Rollenzuordnung, Rangprüfung, Namensregel, Schwellwerte, Notizvorlagen) gibt es nur für Offiziere. Normalerweise stellen Mitglieder nichts von Hand ein, sondern übernehmen die Einstellungen der Offiziere (siehe *Gildeneinstellungen für Mitglieder*). Die Liste entsteht nur aus dem, was jedes Mitglied sieht (Namen, Ränge, öffentliche Notizen) - auch bei Offizieren: Offiziersnotizen, Discord-Daten und manuelle Zuweisungen nutzt nur die Offiziersansicht. Damit sehen Offiziere im Reiter genau das, was ihre Mitglieder sehen.

**Reiter im Gildenfenster:** Der Reiter (Notiz-Symbol) reiht sich unter Blizzards Reitern ein. Die Liste liegt im Inhaltsbereich des Fensters; die Community-Liste links und Blizzards Knöpfe unten (z. B. *Mitglied einladen*) bleiben nutzbar. Ein Klick auf einen Blizzard-Reiter zeigt wieder Blizzards Ansicht; das Gildenfenster merkt sich die letzte Wahl. Das Addon verändert Blizzards Fenster nicht - Notizen und Ränge funktionieren dort weiter. `/tgr` öffnet bei Mitgliedern den Reiter (ist das Gildenfenster zu, erscheint er beim nächsten Öffnen). Offiziere öffnen mit *Offiziersansicht* das Addon-Fenster mit Discord-Abgleich und allen Aktionen; ein Umschalten zwischen den Ansichten gibt es nicht mehr. Der Reiter lässt sich in den Einstellungen abschalten.

Die Mitgliederansicht ist so gut wie eure Gildennotizen: Tragt Dungeonrollen und Berufe in die **öffentliche Notiz** ein (die Standardvorlagen machen genau das, zusammen mit dem `@`-Verweis der Twinks, siehe *Notizformat für Gildenmitglieder* und *Gildennotizen vorbereiten*), dann sieht sie jedes Mitglied. Neben dem Blizzard-Gildenfenster zeigt ein kleines Fenster Rollen und Berufe des ausgewählten Mitglieds; **Aufklappen** öffnet die ganze Liste. `/tgr demo member` zeigt, wie es aussieht (Gildenfenster öffnen).

## 8. Weitere Offiziere

Damit nicht jeder Offizier einen eigenen Bot braucht, kann der Gildenmeister (oder wer den Bot eingerichtet hat) den Bot mit einem **Einladungscode** teilen. Der Code enthält das Bot-Token, verschlüsselt mit einem Passwort; angezeigt wird das Token nie.

**Gildenmeister - Code erzeugen (einmal pro Offizier oder für alle gemeinsam):**

1. Peasant starten, im Abschnitt **Weitere Offiziere** die Art des Passworts wählen:
   - **Starkes Passwort erzeugen (empfohlen)** - z. B. `K7QF-2MXP-...`, gut zum Kopieren.
   - **Passwort selbst festlegen** - z. B. wenn du es im Sprachchat durchsagen willst. Peasant zeigt dabei grob an, wie stark es ist (Länge, Groß-/Kleinbuchstaben, Ziffern, Sonderzeichen, Vielfalt). Wie stark es sein soll, entscheidest du; bei einem schwachen Passwort fragt Peasant nach.
2. **Einladungscode erzeugen** klicken.
3. Code und Passwort **auf verschiedenen Wegen** weitergeben, z. B. den Code als Discord-Direktnachricht und das Passwort im Sprachchat oder per Flüstern im Spiel. Nie in einen Kanal posten. Peasant speichert weder Code noch Passwort.

**Offizier - Code einlösen:**

1. Peasant herunterladen und starten (Schritt 1).
2. Im Abschnitt **Offizier mit Einladungscode?** Code und Passwort einfügen und **Einlösen** klicken.
3. Fertig - weiter mit Schritt 5 (Exportieren). Der Server ist schon ausgewählt. Das Token wird wie in Schritt 3 geschützt auf deinem PC gespeichert.

**Zugriff entziehen** (z. B. wenn ein Offizier die Gilde verlässt): Token im Developer Portal zurücksetzen (Schritt 2.6), das neue Token in Peasant einfügen und den verbleibenden Offizieren neue Codes geben. Alte Codes funktionieren danach nicht mehr.

Gut zu wissen: Wer einen Code hat, kann den Bot vollständig nutzen - die Mitgliederliste lesen und alles tun, was die Rolle `@everyone` auf eurem Server darf. Gib Codes daher nur an Personen, denen du auch das Token geben würdest.

## Datenschutz

Alle Daten bleiben auf deinem PC; das Projekt hat keinen Server und keine Telemetrie. **Du entscheidest, was mit den Daten deiner Mitglieder geschieht, und bist dafür verantwortlich** (z. B. nach der DSGVO):

- Informiere deine Mitglieder, dass ihre Discord-Namen und Rollen mit der Gildenliste abgeglichen werden - und wer Zugriff hat (z. B. welche Offiziere einen Einladungscode haben).
- Schreibe Discord-Namen bevorzugt in Offiziersnotizen - öffentliche Notizen sieht die ganze Gilde.
- Nutzt du einen Zwischenablageverlauf oder eine Synchronisierung der Zwischenablage, leere sie nach dem Import.
- Lösche die Daten, wenn du sie nicht mehr brauchst: Reiter Abgleichsdaten → **Importierte Daten löschen** (aktuelle Gilde) oder **Daten aller Gilden löschen** (auch verlassene Gilden; oder `/tgr wipe` eingeben).

Details: [privacy.md](privacy.md#deutsch).

## Probleme und Lösungen

| Problem | Lösung |
|---|---|
| „Discord akzeptiert dieses Token nicht“ | Token auf der Bot-Seite zurücksetzen und das neue einfügen. |
| „Der Bot darf die Mitgliederliste nicht lesen“ | *Server Members Intent* einschalten (Schritt 2.4) und speichern. |
| Kein Server in der Liste | Der Bot wurde noch nicht eingeladen oder auf einen anderen Server. |
| „Kein gültiger Einladungscode“ | Den ganzen Code kopieren - er beginnt mit `TGRK1-`. |
| „Falsches Passwort“ | Passwort prüfen (bei selbst festgelegten Passwörtern auf Groß-/Kleinschreibung achten) oder einen neuen Code anfordern. |
| Offizier: „Token aus deinem Einladungscode ist nicht mehr gültig“ | Der Gildenmeister hat das Token zurückgesetzt - beim Gildenmeister einen neuen Code anfordern. |
| Einfügen in WoW passiert nichts | Erst in das große Textfeld klicken. Das Programm zeigt den Text zusätzlich in einem Feld zum manuellen Kopieren. |
| Viele Mitglieder „nicht zugewiesen“ | Namensregel und Rang-Zuordnung prüfen, Twink-Ränge markieren, Zuordnungen manuell bestätigen. |
| Alles wieder entfernen | Im Addon: Reiter Abgleichsdaten → **Daten aller Gilden löschen** oder `/tgr wipe` (um auch die Einstellungen zu entfernen, bei beendetem Spiel `WTF/Account/<Account>/SavedVariables/TheGuildRegistrar.lua` löschen). Im Programm **Token entfernen** und den Konfigurationsordner löschen ([privacy.md](privacy.md#deutsch)); im Developer Portal die Anwendung löschen; den Bot vom Server werfen. |
