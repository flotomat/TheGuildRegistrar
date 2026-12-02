# Privacy / Datenschutz

*Deutsche Version: [unten](#deutsch).*

## English

### Summary

The Guild Registrar has no server, no telemetry and no analytics. The developer never receives, stores or sees any data. Everything happens on your own computer and in your own WoW installation. **You** decide what happens with the data of your members - please read [Your responsibility](#your-responsibility).

### What Peasant (the helper app) reads

Peasant, the helper app, uses *your own* Discord bot to read, for one server you choose:

- the server name,
- the role names and their order,
- the member list.

For the member list Discord sends the bot the **complete member data** (among others user ID, user name, global display name, server nickname, avatar, join date and role IDs). Peasant processes this **only in memory** and takes from it only:

- the **display name** of each member - the server nickname, otherwise the global display name, otherwise the Discord **user name** (which is unique and can be found on Discord),
- the **names of the member's roles**.

Member and role IDs are used only internally to put this together and are **not exported**. Bot accounts are left out unless you choose "Include bot accounts".

### Where data goes

- **Network:** Peasant talks only to the official Discord API (`discord.com`). Its user interface runs in your browser but is only reachable from your own PC (`127.0.0.1`, protected by a random key).
- **Export:** the list is copied to your clipboard and shown on the app's page. It is **not saved to a file** and is gone when you close the app. (Version 0.1.0 saved it as `last-export.txt`; newer versions delete that file on start.) Only if you use the command line yourself (`export -out FILE`) is a file written - where you say.
- **Clipboard:** Windows clipboard history (Win+V) or clipboard sync between devices (Windows cloud clipboard, Apple Universal Clipboard, clipboard managers) can capture the copied list. If you use such features, clear the clipboard after the import or turn them off for this.
- **In the game:** the imported list, your settings and your decisions (which Discord name belongs to which character, rejected matches, ignored entries, which character is an alt/twink of which main) are stored in the addon's saved variables (`WTF/Account/<account>/SavedVariables/TheGuildRegistrar.lua`), separately for each guild. They belong to your WoW account on the PC you play on and are shared by all characters of that account - so data of a guild you have left, or of a guild only another character of yours is in, stays there until you delete it. Saved variables stay on your PC; the addon does not send any addon messages to other players. Other guild members only have such data if they import a list themselves.
- **Guild notes and ranks:** the addon does not change guild notes or ranks - WoW: Forever reserves this for the Blizzard UI. It can show a note suggestion that you copy and paste in the guild window yourself. A **public note** can be read by **every guild member**, an officer note only by those whose rank may see officer notes. Suggested public notes contain dungeon roles, professions and - for alts - the name or tag of the main. A suggested **tag** (`#Wursti`) may be built from the start of the Discord name in the officer note; change it before you write it into the note if that is too much.
- **Member view** (tab in the guild window, for everyone): it is built only from what the game shows every guild member (roster, ranks, public notes) - for officers, too, without officer notes, Discord data and their own assignments. Nothing is imported, stored beyond the addon's settings, or sent.
- **Exported result list:** the export in the Member list tab contains statuses, Discord names, mains, alts, rank mismatches and hints. Where it goes is up to you.
- **Shared matching:** *Share matching* (Matching data tab or Member list tab) creates a code with your matching work (Discord names, character names, which character belongs to which Discord account, alts, ignored entries, manual dungeon roles and professions, prepared public and officer notes). The addon does not send it anywhere; it is shown for copying. Whoever pastes it into their Matching data tab stores these entries in their own saved variables.
- **Shared settings:** *Prepare guild info* (Options > Share settings) prepares a guild info text with a short line of settings (rank names, words, abbreviations, *Group from* - no Discord names, no notes). The addon cannot write the guild info; you paste it yourself, and then **every guild member** can read it (people outside the guild cannot). Every member's addon reads the guild info once per session to offer these settings; it sends nothing. *Export settings* shows a settings code (no Discord names, no assignments, no note templates) for you to pass on. *Export officer settings* (officers only) shows a second code with all shared settings including the officer settings; it contains the **names of your Discord roles** (role to rank mapping, guest roles) and your note templates, but no Discord names of members and no assignments - pass it on among officers only.

### What is stored, and how to delete it

| What | Where | How to delete |
|---|---|---|
| Bot token | Windows: encrypted with DPAPI in the config folder; macOS: keychain; Linux: file readable only by you in the config folder | "Remove token" in the app. If the token may have leaked, reset it in the Discord Developer Portal. |
| Settings (selected server ID, bot option, whether the token came from an invite code) | `config.json` in the config folder | Delete the config folder. |
| Invite codes for other officers | not stored by Peasant - code and password are only shown once; where they go is up to you | Reset the token in the Discord Developer Portal: every code given out stops working. |
| Imported Discord list and decisions | WoW saved variables, per guild | Matching data tab → **Delete imported data** (current guild) or **Delete data of all guilds** / `/tgr wipe` (every guild on this WoW account, also guilds you have left). The Matching data tab shows for which guilds data is stored. To remove the settings too: with the game closed, delete `WTF/Account/<account>/SavedVariables/TheGuildRegistrar.lua`. |
| Assignments and prepared notes taken over from another officer's code | WoW saved variables, per guild, together with your own decisions | Like your own decisions (see above). |
| Settings taken over from the guild info or a settings code; whether you took over or declined the guild info line; a prepared guild info text | WoW saved variables, per guild, with your settings | *Discard* (Options > Share settings) removes a prepared text; *Restore default settings* resets the settings; everything else goes with the saved variables file (see above). |
| Online conflicts (officer view: two characters of one player that were online at the same time - both character names, first and last time seen) | WoW saved variables, per guild | Removed by themselves once the assignment no longer groups both characters; otherwise together with the imported data (see above). |
| Guild notes you entered (e.g. from a suggestion) | in the game, visible to the guild | Edit or delete them in the guild window. |

The config folder is `%AppData%\TheGuildRegistrar` on Windows, `~/Library/Application Support/TheGuildRegistrar` on macOS and `~/.config/TheGuildRegistrar` on Linux.

To remove everything: "Remove token" in the app, delete the config folder and the saved variables file, delete the application in the Discord Developer Portal and remove the bot from your server.

### Your responsibility

The Guild Registrar is a tool. Whoever uses it for a guild decides about purpose and scope - and may therefore be the **controller** within the meaning of the GDPR or similar laws. Discord names are personal data, and linking them to characters (main and alts) creates new information about your members.

Recommendations:

- **Inform your members**, e.g. in a rules or info channel: that Discord names and roles are compared with the guild roster, why (guild management) and who has access (including the officers you gave an invite code).
- **Only as much as needed:** prefer the *officer note* for Discord names. A public note is visible to all guild members.
- **Share the bot with care:** an invite code gives another officer the same bot token (encrypted with a password; after redeeming it is stored protected on their PC like your own). Whoever has it can read the member list and do what `@everyone` may do on your server. Only give codes to officers who need them, send code and password by different ways, and reset the token when someone should no longer have access. The developer is not involved; the code never passes through any server of the project.
- **Share assignment codes with care:** they contain Discord names and assignments including alts. Only give them to officers who need them.
- **Share exports with care:** the exported list contains assignments and alts. Only post what the people concerned really need (e.g. just the names, without alts).
- **Delete when no longer needed**, e.g. when you are no longer an officer or leave the guild.
- Follow the [Discord Developer Terms of Service](https://discord.com/developers/docs/policies-and-agreements/developer-terms-of-service) and the [Discord Developer Policy](https://discord.com/developers/docs/policies-and-agreements/developer-policy), which also apply to your own bot.

### Notice

The Guild Registrar is an independent fan project and is not affiliated with, endorsed or sponsored by Blizzard Entertainment, Inc. or Discord Inc. World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc.; Discord is a trademark of Discord Inc. The software is provided without any warranty and without liability to the extent permitted by law (see [GPL-3.0](../LICENSE), sections 15-16). This text is not legal advice.

---

## Deutsch

### Zusammenfassung

The Guild Registrar hat keinen Server, keine Telemetrie und keine Analyse. Der Entwickler erhält, speichert oder sieht keine Daten. Alles geschieht auf deinem eigenen Rechner und in deiner eigenen WoW-Installation. **Du** entscheidest, was mit den Daten deiner Mitglieder geschieht - bitte lies [Deine Verantwortung](#deine-verantwortung).

### Was das Hilfsprogramm Peasant liest

Das Hilfsprogramm Peasant liest mit *deinem eigenen* Discord-Bot für einen von dir gewählten Server:

- den Servernamen,
- die Rollennamen und deren Reihenfolge,
- die Mitgliederliste.

Für die Mitgliederliste liefert Discord dem Bot **vollständige Mitgliedsdaten** (u. a. Benutzer-ID, Benutzername, globaler Anzeigename, Server-Spitzname, Avatar, Beitrittsdatum und Rollen-IDs). Das Programm verarbeitet diese **nur im Arbeitsspeicher** und übernimmt daraus ausschließlich:

- den **Anzeigenamen** jedes Mitglieds - den Server-Spitznamen, sonst den globalen Anzeigenamen, sonst den Discord-**Benutzernamen** (der eindeutig ist und sich auf Discord finden lässt),
- die **Namen der Rollen** des Mitglieds.

Mitglieds- und Rollen-IDs werden nur intern zum Zusammenstellen genutzt und **nicht exportiert**. Bot-Konten werden weggelassen, außer du wählst "Bot-Konten mit exportieren".

### Wohin die Daten gehen

- **Netzwerk:** Das Programm spricht ausschließlich mit der offiziellen Discord-API (`discord.com`). Die Oberfläche läuft im Browser, ist aber nur von deinem eigenen PC aus erreichbar (`127.0.0.1`, geschützt durch einen Zufallsschlüssel).
- **Export:** Die Liste wird in die Zwischenablage kopiert und auf der Seite des Programms angezeigt. Sie wird **nicht in einer Datei gespeichert** und ist nach dem Beenden des Programms weg. (Version 0.1.0 hat sie als `last-export.txt` gespeichert; neuere Versionen löschen diese Datei beim Start.) Nur wenn du selbst die Kommandozeile nutzt (`export -out DATEI`), wird eine Datei geschrieben - dort, wo du es angibst.
- **Zwischenablage:** Der Windows-Zwischenablageverlauf (Win+V) oder eine geräteübergreifende Synchronisierung der Zwischenablage (Windows-Cloud-Zwischenablage, Apple Universal Clipboard, Zwischenablage-Manager) können die kopierte Liste erfassen. Wenn du solche Funktionen nutzt, leere die Zwischenablage nach dem Import oder schalte sie dafür ab.
- **Im Spiel:** Importliste, Einstellungen und deine Entscheidungen (welcher Discord-Name zu welchem Charakter gehört, abgelehnte Zuordnungen, ignorierte Einträge, welcher Charakter Twink/Alt welches Mains ist) liegen in den gespeicherten Variablen des Addons (`WTF/Account/<Account>/SavedVariables/TheGuildRegistrar.lua`), getrennt nach Gilde. Sie gehören zu deinem WoW-Account auf dem PC, auf dem du spielst, und gelten für alle Charaktere dieses Accounts - Daten einer Gilde, die du verlassen hast oder in der nur ein anderer deiner Charaktere ist, bleiben also erhalten, bis du sie löschst. Die gespeicherten Variablen bleiben auf deinem PC; das Addon sendet keine Addon-Nachrichten an andere Spieler. Andere Gildenmitglieder haben solche Daten nur, wenn sie selbst eine Liste importieren.
- **Gildennotizen und Ränge:** Das Addon ändert keine Gildennotizen und keine Ränge - WoW: Forever behält das dem Blizzard-Interface vor. Es kann einen Notiz-Vorschlag anzeigen, den du selbst kopierst und im Gildenfenster einfügst. Eine **öffentliche Notiz** kann **jedes Gildenmitglied** lesen, eine Offiziersnotiz nur, wessen Rang Offiziersnotizen sehen darf. Vorgeschlagene öffentliche Notizen enthalten Dungeonrollen, Berufe und - bei Twinks - Name oder Kürzel des Mains. Ein vorgeschlagenes **Kürzel** (`#Wursti`) kann aus dem Anfang des Discord-Namens in der Offiziersnotiz gebildet sein; ändere es vor dem Eintragen, wenn dir das zu viel ist.
- **Mitgliederansicht** (Reiter im Gildenfenster, für alle): Sie entsteht nur aus dem, was das Spiel jedem Gildenmitglied zeigt (Gildenliste, Ränge, öffentliche Notizen) - auch bei Offizieren ohne Offiziersnotizen, Discord-Daten und eigene Zuweisungen. Es wird nichts importiert, über die Einstellungen des Addons hinaus nichts gespeichert und nichts gesendet.
- **Exportierte Ergebnisliste:** Der Export im Tab Mitgliederliste enthält Status, Discord-Namen, Mains, Twinks, Rangabweichungen und Hinweise. Wohin er geht, entscheidest du.
- **Geteilter Abgleich:** *Abgleich teilen* (Reiter Abgleichsdaten oder Mitgliederliste) erzeugt einen Code mit deiner Abgleichs-Arbeit (Discord-Namen, Charakternamen, welcher Charakter zu welchem Discord-Account gehört, Twinks, ignorierte Einträge, manuelle Dungeonrollen und Berufe, vorbereitete öffentliche Notizen und Offiziersnotizen). Das Addon versendet ihn nicht; er wird zum Kopieren angezeigt. Wer ihn in seinem Reiter Abgleichsdaten einfügt, speichert diese Einträge in seinen eigenen gespeicherten Variablen.
- **Geteilte Einstellungen:** *Vormerkung erstellen* (Einstellungen > Einstellungen teilen) bereitet einen Gildeninformationstext mit einer kurzen Zeile Einstellungen vor (Rangnamen, Wörter, Abkürzungen, *Gruppieren ab* - keine Discord-Namen, keine Notizen). Das Addon kann die Gildeninformation nicht schreiben; du fügst sie selbst ein, danach kann sie **jedes Gildenmitglied** lesen (Außenstehende nicht). Das Addon jedes Mitglieds liest die Gildeninformation einmal pro Sitzung, um diese Einstellungen anzubieten; es sendet nichts. *Einstellungen exportieren* zeigt einen Einstellungs-Code (keine Discord-Namen, keine Zuweisungen, keine Notizvorlagen), den du weitergibst. *Offiziers-Einstellungen exportieren* (nur Offiziere) zeigt einen zweiten Code mit allen gemeinsamen Einstellungen samt Offiziers-Einstellungen; er enthält die **Namen eurer Discord-Rollen** (Zuordnung zu Rängen, Gastrollen) und eure Notizvorlagen, aber keine Discord-Namen von Mitgliedern und keine Zuweisungen - gib ihn nur unter Offizieren weiter.

### Was gespeichert wird und wie du es löschst

| Was | Wo | Löschen |
|---|---|---|
| Bot-Token | Windows: mit DPAPI verschlüsselt im Konfigurationsordner; macOS: Schlüsselbund; Linux: nur für dich lesbare Datei im Konfigurationsordner | Im Programm "Token entfernen". Falls das Token bekannt geworden sein könnte, im Discord Developer Portal zurücksetzen. |
| Einstellungen (gewählte Server-ID, Bot-Option, ob das Token aus einem Einladungscode stammt) | `config.json` im Konfigurationsordner | Konfigurationsordner löschen. |
| Einladungscodes für weitere Offiziere | von Peasant nicht gespeichert - Code und Passwort werden nur einmal angezeigt; wohin sie gehen, entscheidest du | Token im Discord Developer Portal zurücksetzen: Alle ausgegebenen Codes funktionieren dann nicht mehr. |
| Importierte Discord-Liste und Entscheidungen | Gespeicherte Variablen von WoW, je Gilde | Reiter Abgleichsdaten → **Importierte Daten löschen** (aktuelle Gilde) oder **Daten aller Gilden löschen** / `/tgr wipe` (alle Gilden dieses WoW-Accounts, auch verlassene). Der Reiter Abgleichsdaten zeigt, für welche Gilden Daten gespeichert sind. Auch die Einstellungen entfernen: bei beendetem Spiel `WTF/Account/<Account>/SavedVariables/TheGuildRegistrar.lua` löschen. |
| Aus dem Code eines anderen Offiziers übernommene Zuweisungen und vorbereitete Notizen | Gespeicherte Variablen von WoW, je Gilde, zusammen mit deinen eigenen Entscheidungen | Wie deine eigenen Entscheidungen (siehe oben). |
| Aus der Gildeninformation oder einem Einstellungs-Code übernommene Einstellungen; ob du die Zeile der Gildeninformation übernommen oder abgelehnt hast; ein vorgemerkter Gildeninformationstext | Gespeicherte Variablen von WoW, je Gilde, bei deinen Einstellungen | *Verwerfen* (Einstellungen > Einstellungen teilen) entfernt einen vorgemerkten Text; *Standardeinstellungen* setzt die Einstellungen zurück; alles andere mit der Datei der gespeicherten Variablen (siehe oben). |
| Online-Konflikte (Offiziersansicht: zwei Charaktere eines Spielers, die gleichzeitig online waren - beide Charakternamen, erster und letzter Zeitpunkt) | Gespeicherte Variablen von WoW, je Gilde | Verschwinden von selbst, sobald die Zuordnung die beiden Charaktere nicht mehr zusammenfasst; sonst zusammen mit den importierten Daten (siehe oben). |
| Von dir eingetragene Gildennotizen (z. B. aus einem Vorschlag) | im Spiel, für die Gilde sichtbar | Im Gildenfenster bearbeiten oder löschen. |

Der Konfigurationsordner ist unter Windows `%AppData%\TheGuildRegistrar`, unter macOS `~/Library/Application Support/TheGuildRegistrar` und unter Linux `~/.config/TheGuildRegistrar`.

Alles entfernen: im Programm "Token entfernen", Konfigurationsordner und die Datei der gespeicherten Variablen löschen, die Anwendung im Discord Developer Portal löschen und den Bot vom Server entfernen.

### Deine Verantwortung

The Guild Registrar ist ein Werkzeug. Wer das Tool für eine Gilde einsetzt, entscheidet selbst über Zweck und Umfang - und ist damit gegebenenfalls **Verantwortlicher** im Sinne der DSGVO bzw. vergleichbarer Gesetze. Discord-Namen sind personenbezogene Daten, und ihre Verknüpfung mit Charakteren (Main und Twinks) erzeugt neue Informationen über deine Mitglieder.

Empfehlungen:

- **Informiere deine Mitglieder**, z. B. im Regel- oder Info-Kanal: dass Discord-Namen und Rollen mit der Gildenliste abgeglichen werden, wozu (Gildenverwaltung) und wer Zugriff hat (auch die Offiziere, denen du einen Einladungscode gegeben hast).
- **Nur so viel wie nötig:** Schreibe Discord-Namen bevorzugt in die *Offiziersnotiz*. Eine öffentliche Notiz ist für alle Gildenmitglieder sichtbar.
- **Bot bedacht teilen:** Ein Einladungscode gibt einem anderen Offizier dasselbe Bot-Token (verschlüsselt mit einem Passwort; nach dem Einlösen wie dein eigenes geschützt auf seinem PC gespeichert). Wer es hat, kann die Mitgliederliste lesen und tun, was `@everyone` auf eurem Server darf. Gib Codes nur an Offiziere, die sie brauchen, gib Code und Passwort auf verschiedenen Wegen weiter und setze das Token zurück, wenn jemand keinen Zugriff mehr haben soll. Der Entwickler ist nicht beteiligt; der Code läuft über keinen Server des Projekts.
- **Zuweisungs-Codes bedacht teilen:** Sie enthalten Discord-Namen und Zuordnungen inklusive Twinks. Gib sie nur an Offiziere, die sie brauchen.
- **Exporte bedacht teilen:** Die exportierte Liste enthält Zuordnungen und Twinks. Poste nur, was die Betroffenen wirklich brauchen (z. B. nur die Namen ohne Twinks).
- **Löschen, wenn nicht mehr nötig**, etwa wenn du kein Offizier mehr bist oder die Gilde verlässt.
- Halte dich an die [Discord Developer Terms of Service](https://discord.com/developers/docs/policies-and-agreements/developer-terms-of-service) und die [Discord Developer Policy](https://discord.com/developers/docs/policies-and-agreements/developer-policy), die auch für deinen eigenen Bot gelten.

### Hinweis

The Guild Registrar ist ein unabhängiges Fan-Projekt und steht in keiner Verbindung zu Blizzard Entertainment, Inc. oder Discord Inc.; es wird von diesen weder unterstützt noch gesponsert. World of Warcraft und Blizzard Entertainment sind Marken oder eingetragene Marken von Blizzard Entertainment, Inc.; Discord ist eine Marke von Discord Inc. Die Software wird ohne Gewährleistung und, soweit gesetzlich zulässig, ohne Haftung bereitgestellt (siehe [GPL-3.0](../LICENSE), Abschnitte 15-16). Dieser Text ist keine Rechtsberatung.
