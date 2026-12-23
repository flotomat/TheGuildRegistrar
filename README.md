# The Guild Registrar

**A World of Warcraft: Forever addon that compares your Discord member list with your guild roster.**
It shows which Discord account each main and alt belongs to, how certain each match is, who is missing on which side, and whether Discord roles and guild ranks fit together. The mapping is done automatically using the names, ranks and roles, and the guild notes. For every entry it says what should probably be changed - guild rank, alt/twink status, guild note, Discord name or assignment - so officers know exactly what to fix.

*Deutsch: siehe [unten](#deutsch).*

## Getting started

- **Guild members:** install the addon and open the guild window (J). No setup needed.
- **Officers:** follow the **setup guide** ([English](https://github.com/Flotomat/TheGuildRegistrar/blob/main/docs/setup-guide.md) | [Deutsch](https://github.com/Flotomat/TheGuildRegistrar/blob/main/docs/setup-guide.de.md)). It takes about 10 minutes, once, and includes the helper app Peasant.
- **Officers with an invite code:** you do not need your own bot, see **Other officers** ([English](https://github.com/Flotomat/TheGuildRegistrar/blob/main/docs/setup-guide.md#8-other-officers) | [Deutsch](https://github.com/Flotomat/TheGuildRegistrar/blob/main/docs/setup-guide.de.md#8-weitere-offiziere)).

---

## Who is it for?
The Guild Registrar is mainly built for guild officers, with three goals:
- Guild members do not need any extra tools.
- No data is shared outside the guild.
- Officers keep track of who is who, which character belongs to which Discord account, and more information about the members such as dungeon roles and professions.

Any guild member, that:
- wants to see guild member information at a glance, including mains, alts, professions and dungeon roles,
- wants to get rid of the ingame member list and use a proper search and filter instead.

---

## The idea and best practices

The focus is the game itself - members should not have to use any extra tools. Still, officers need to keep track of who is who and which character belongs to which Discord account. The Guild Registrar helps with that. **The addon is built for officers, but any guild member can use it** as well: the member view gives an overview of the guild members, their mains, alts, professions and dungeon roles. The idea is that this information is publicly available in the guild notes.

**Assignments should happen automatically.** Every Discord account can own several characters: one main and any number of alts. The addon finds them by itself if the guild keeps a few simple rules:

1. Write the **Discord name into the officer note** (or the public note) of the main, e.g. `DC: Jens`. (Be aware that in some countries making these information publicly available may be illegal.)
2. Let **alts name their main in the public note**: `@Wurstinator` (first, last or full name) or `@Wursti`, where the main carries the tag `#Wursti`. Guild members only see the public note, so this is how they see who belongs together. Alt ranks and notes such as `alt of Wurstinator` keep working but count as less certain; by default only sure references group characters - no grouping is better than a wrong one.
3. Optional: a **naming rule** for Discord names, e.g. `Nickname | Main`.
4. Optional: Let your members add professions and dungeon roles to their notes. You can check them against a template and get hints if they are missing or wrong.

Which notes are read is shown above the list and can be switched there (public note, officer note, both or none).

**Manual assignment is the fallback** for the few cases the rules cannot cover: right-click an entry to confirm it, separate it, or add a character to a Discord account. Confirmed assignments stay fixed until you remove them. With **Share matching** you turn your manual decisions and prepared notes into a code that other officers paste into their *Matching data* tab - e.g. as a text file in Discord.

## Features

- **Matching** of Discord display names against character names, public notes and officer notes. Handles umlauts and accents (`Hänge` = `Haenge` = `Hange`), emojis, CamelCase names and missing separators.
- **One Discord account, several characters**: the main and all alts of a person are listed under one Discord account. Characters that only the Discord name connects (no alt rank or note) are shown as alts with a hint to mark them in the game.
- **Four levels of certainty**: *certain*, *likely*, *unlikely*, *unassigned*, plus *confirmed* (fixed by an officer), *guest* and *ignored*. "Certain" really means certain: if two candidates are similarly good, the match is downgraded. Results do not change by themselves when the roster is refreshed.
- **Reasons**: the tooltip explains every match ("Wurstinator" matches character name "Wurstinator", exact, 100%) and lists alternative candidates.
- **Alts** are recognized by guild rank (configurable) and/or note text ("alt of Rolf", "Twink von Rolf", ...) and assigned to the same Discord member as their main. Officers can also assign a character as alt of a main by hand or mark it as main. Alts are shown as a tree below their main (click **+**). They are called "Alts" in English and "Twinks" in German; this can be changed in the options.
- **Hints what to change** for each player and character: different guild rank, mark as alt in the game, assign to a player, missing in Discord or in the guild, wrong or missing guild note (optional note check against a template), Discord name not following the naming rule.
- **Optional naming rule**, e.g. `Nickname | Main`. Names breaking the rule or with swapped parts get a hint.
- **Rank check**: map Discord roles to guild ranks; the highest Discord role counts. Mismatches are shown and can be filtered.
- **Guest roles** (e.g. "Guest") are listed but hidden by default.
- **Filters & sorting**: by status, side (only in Discord / only in guild), rank mismatch, hints, online, and a **fuzzy search** over all columns (several words, umlauts/accents/apostrophes ignored, parts of words, one typo tolerated).
- **Officer actions** (right-click): confirm (fix), remove the confirmation, **separate** a character from a Discord account (fixed ones only after a confirmation), assign another candidate, add a character or a Discord member by name, assign as alt of / mark as main, ignore, whisper, copy names, **copy a note suggestion** to paste into the guild window. The menu always shows every action; actions that do not fit an entry are greyed out and say why.
- **Share matching** with other officers as a code (manual decisions, dungeon roles, professions and prepared notes), taken over in the *Matching data* tab.
- **Share settings** with the whole guild (Options > Share settings): a short entry in the **guild info** (`TGR={...}`) that every member's addon reads once per session, when the addon is first opened, and offers to take over with one click (nothing is sent), or a **settings code** to copy, e.g. into Discord, that anybody can paste. See [docs/import-format.md](docs/import-format.md#guild-info-entry-tgr).
- **Dungeon roles** (Tank, Healer, Melee DD, Ranged DD, up to two per character) from manual settings, Discord roles (members with one character), officer and public notes - priority configurable; generic "DD" resolved by class; class default for rogue, mage, warlock and hunter if nothing is given; own icons, column, filter and hints for contradictions.
- **Delete protection**: whenever an action would remove or overwrite manual work (fixed or separated assignments, alt/main decisions, ignored entries, changed settings), a warning lists what would be lost and asks first.
- **Prepared guild notes**: WoW: Forever does not let addons write guild notes, so the addon prepares them (by hand, from four templates for main/alt x public/officer note, or for many characters at once). A panel next to Blizzard's guild window shows them, a copy box with the selected text appears when you open a note there, and prepared notes are ticked off automatically once the roster shows them.
- **Panel at the guild window**: while the member list of Blizzard's guild window is open, a small panel shows the selected member's dungeon roles and professions, and **Expand** opens the addon window (the button comes back when you close it).
- **Member view in Blizzard's guild window** for everyone: an own tab (note icon) below the guild window's tabs shows the guild roster with mains and alts, dungeon roles, professions, public notes and ranks, with search and filters, sized to the guild window so that every entry fits in one line - no statuses, Discord names, hints or officer actions (right-click: whisper, copy names). It replaces Blizzard's member list without changing Blizzard's window. It is built only from what every member sees - names, ranks and public notes, for officers too (no officer notes, Discord data or manual assignments; those are for the officer view). Members get the settings pages that matter for the grouping (member view with alt detection, patterns and ignored words; alt ranks; dungeon role words; abbreviations) plus *Share settings* - the Discord side (role mapping, rank check, name rule, thresholds, note templates) stays with the officers. Nothing is imported and nothing is sent: the addon only reads what the game shows anyway. Officers open the **officer view** (the addon window) with the button in the tab. Try it with `/tgr demo member` and the guild window (key J).
- **Role view** in the guild window: characters grouped by dungeon role, filtered by level (around your own level, a range or a minimum) and online, with the player they belong to. Filters are saved per character.
- **Group suggestions** in the role view: dungeons that fit your level, each with a possible group from the guild (tank, healer, damage; one character per player), the roles still missing and who else could fill them. Either for yourself or, with enough players, several groups at once, each with its own colour.
- **Professions** read from the notes or set manually, with a filter; columns with own icons for dungeon roles and professions; the right-click menu offers what fits the clicked column.
- **Changing guild ranks** is reserved for the Blizzard UI; the menu entry is greyed out.
- **Export** of the whole list (filters only change what is shown), e.g. to post "please update your nickname" in Discord.
- **Demo mode** (`/tgr demo`) to try everything without a guild.
- English and German; ready for more languages ([how to translate](docs/translating.md)).

## How it works

A game addon cannot access the internet. So there are two parts:

1. **Peasant** - the small helper app for Windows, macOS and Linux ([download and first start](https://github.com/Flotomat/TheGuildRegistrar/blob/main/docs/setup-guide.md#1-download-and-start-peasant-helper-app)). With **your own Discord bot** it reads the display names and role names of your server members and copies them to the clipboard. It runs locally in your browser; nothing is sent anywhere else. Other officers do not need their own bot: the guild master creates an **invite code** in Peasant (the bot token, encrypted with a password) and the officers simply redeem it.
2. **The addon** - paste the text into the *Matching data* tab (`/tgr`) and the comparison starts.

Setup takes about 10 minutes and is described step by step in the app, in the addon's Setup tab and in the **[setup guide](docs/setup-guide.md)**.

## Commands

| Command | Action |
|---|---|
| `/tgr` | open / close the window |
| `/tgr import` | open the Matching data tab |
| `/tgr demo` / `/tgr demo off` | start / end demo mode |
| `/tgr demo member` | demo mode in the member view (as a member without officer rights sees it) |
| `/tgr refresh` | reload the roster and compare again |
| `/tgr wipe` | delete the Discord data of all guilds on this account (with confirmation) |

The addon is also listed in the game under **Options → AddOns**; from there you can open its window or its options.

## Privacy

Only Discord display names and role names are exported - no user IDs, no messages. The export is not saved to a file; it is gone when you close Peasant. The bot token is stored protected on your PC. All data stays on your computer and in your WoW saved variables; the project has no server and no telemetry. The imported data can be deleted at any time - for the current guild or for all guilds on your account, including guilds you have left (*Matching data* tab, or `/tgr wipe`).

**You decide what happens with your members' data and are responsible for it** (e.g. under the GDPR). Please tell your members that their Discord names and roles are compared with the guild roster. Details, storage locations and recommendations: [docs/privacy.md](docs/privacy.md).

## Development

- `TheGuildRegistrar.toc` and the Lua folders in the repository root form the addon. The matching core (`Matching/`, `Data/Import.lua`) is plain Lua 5.1 without WoW API.
- `peasant/` is the Go source of Peasant, the helper app (no external dependencies): `cd peasant && go test ./... && go run .`
- Local checks before a push (same as the CI, plus addon tests with a stubbed WoW API): `powershell -ExecutionPolicy Bypass -File tools\check.ps1` (needs Lua 5.1 and Go)
- Import format: [docs/import-format.md](docs/import-format.md)
- Releases are automatic: every push to `main` runs the checks, derives the next version from the commit messages since the last tag, tags it and builds the addon zip (CurseForge + GitHub) and Peasant for all platforms. The release notes are generated from the same commit messages.
  - `feat!: ...` or `BREAKING CHANGE:` in the body - new major version (`A`.0.0)
  - `feat: ...` - new feature (x.`B`.0)
  - `fix:`, `docs:`, `ui:`, `style:`, `perf:`, `refactor:`, `l10n:` or no prefix - fix / small change (x.x.`C`)
  - `ci:`, `build:`, `chore:`, `test:` - no release on their own
  - A scope is optional: `feat(peasant): ...`. One push = one release, the highest level wins. Pushing a tag `vX.Y.Z` by hand still works (see `.github/workflows/version.yml` and `release.yml`).

## License and notice

GPL-3.0-or-later - see [LICENSE](LICENSE). Provided without warranty and without liability to the extent permitted by law.

The Guild Registrar is an independent fan project and is not affiliated with, endorsed or sponsored by Blizzard Entertainment, Inc. or Discord Inc. World of Warcraft and Blizzard Entertainment are trademarks or registered trademarks of Blizzard Entertainment, Inc.; Discord is a trademark of Discord Inc.

---

## Deutsch

**The Guild Registrar** gleicht die Mitgliederliste eures Discord-Servers mit der Gildenliste in WoW: Forever ab. Es ist vor allem für Offiziere gedacht: Gildenmitglieder brauchen keine zusätzlichen Programme, keine Daten verlassen die Gilde, und Offiziere behalten den Überblick, welcher Charakter zu welchem Discord-Account gehört - samt Dungeonrollen und Berufen. Nutzen kann es aber jedes Gildenmitglied (Mitgliederansicht); die Idee ist, dass diese Angaben öffentlich in den Gildennotizen stehen. Das Addon zeigt, wer zu wem gehört, wie sicher die Zuordnung ist (*eindeutig*, *wahrscheinlich*, *unwahrscheinlich*, *nicht zugewiesen*), wer auf welcher Seite fehlt und ob Discord-Rollen und Gildenränge zusammenpassen.

**Die Idee:** Zuordnungen sollen automatisch passieren. Ein Discord-Account kann mehrere Charaktere haben - einen Main und beliebig viele Twinks/Alts. Das Addon findet sie selbst, wenn die Gilde ein paar einfache Regeln einhält: **Discord-Name in die Offiziersnotiz** (oder öffentliche Notiz) des Mains, z. B. `DC: Jens`; **Twinks nennen ihren Main in der öffentlichen Notiz** mit `@Wurstinator` (Vor-, Nach- oder voller Name) oder `@Wursti`, wenn der Main das Kürzel `#Wursti` trägt - so sehen auch Gildenmitglieder, wer zusammengehört (Twink-Rang und Notizen wie `Twink von Wurstinator` funktionieren weiter, gelten aber als weniger sicher; standardmäßig gruppieren nur eindeutige Verweise); optional eine **Namensregel** wie `Spitzname | Main`. Welche Notizen gelesen werden, steht über der Liste und lässt sich dort umschalten. **Die manuelle Zuweisung ist der Ausweichweg** für Einzelfälle: per Rechtsklick bestätigen (fest), lösen oder einen Charakter einem Discord-Account hinzufügen. Mit **Abgleich teilen** wird daraus (zusammen mit vorbereiteten Notizen) ein Code, den andere Offiziere in ihrem Reiter *Abgleichsdaten* einfügen - z. B. als Textdatei in Discord.

- Vergleicht Discord-Anzeigenamen mit Charakternamen, öffentlicher Notiz und Offiziersnotiz (Umlaute, Emojis, CamelCase und fehlende Trennzeichen werden berücksichtigt). Die Ergebnisse ändern sich beim Aktualisieren der Gildenliste nicht von selbst.
- Erkennt Twinks über Gildenrang und/oder Notiztext und ordnet sie dem Discord-Mitglied des Mains zu. Charaktere lassen sich auch von Hand als Twink eines Mains zuordnen oder als Main markieren. Twinks werden als Baum unter ihrem Main angezeigt (Klick auf **+**); ob sie „Twinks“ oder „Alts“ heißen, ist einstellbar.
- Hinweise, was angepasst werden sollte: anderer Gildenrang, im Spiel als Twink kennzeichnen, Zuordnung zu einem Spieler, fehlt im Discord oder in der Gilde, falsche oder fehlende Gildennotiz (optionale Prüfung gegen eine Vorlage), Discord-Name entspricht nicht der Namensregel.
- Optionale Namensregel (z. B. `Spitzname | Main`) mit Hinweis bei Verstößen.
- Rang-Abgleich: Discord-Rolle → Gildenrang, die höchste Rolle zählt.
- Gast-Rollen werden aufgelistet, aber standardmäßig ausgeblendet.
- Filter, Sortierung, Tooltips mit Begründung, Export.
- Rechtsklick-Aktionen: bestätigen (fest), Bestätigung aufheben, **Verbindung lösen** (bei festen Zuweisungen erst nach Rückfrage), anderen Kandidaten oder per Name zuweisen, als Twink zuordnen / als Main markieren, ignorieren, Notiz-Vorschlag kopieren. Das Menü zeigt immer alle Aktionen; was für einen Eintrag nicht passt, ist ausgegraut und sagt, warum.
- **Abgleich teilen**: manuelle Zuweisungen, Dungeonrollen, Berufe und vorbereitete Notizen als Code mit anderen Offizieren teilen (Reiter *Abgleichsdaten*).
- **Einstellungen teilen** (Einstellungen > Einstellungen teilen): ein kurzer Eintrag in der **Gildeninformation** (`TGR={...}`), den das Addon jedes Mitglieds einmal pro Sitzung beim ersten Öffnen liest und mit einem Klick zum Übernehmen anbietet (es wird nichts gesendet), oder ein **Einstellungs-Code** zum Kopieren, z. B. in Discord, den jeder einfügen kann.
- **Rollenansicht** im Gildenfenster: Charaktere nach Dungeonrollen gruppiert, gefiltert nach Stufe (um die eigene Stufe, Bereich oder Mindeststufe) und Online, mit dem zugehörigen Spieler. Die Filter werden je Charakter gespeichert.
- **Gruppenvorschläge** in der Rollenansicht: passende Dungeons für deine Stufe, jeweils mit einer möglichen Gruppe aus der Gilde (Tank, Heiler, Schaden; je Spieler ein Charakter), den noch fehlenden Rollen und weiteren Kandidaten dafür. Entweder für dich oder, wenn genug Spieler da sind, mehrere Gruppen gleichzeitig, jede in einer eigenen Farbe.
- Dungeonrollen und Berufe (aus Discord-Rollen und Notizen oder manuell; ohne Angabe gilt bei Schurke, Magier, Hexenmeister und Jäger ein Standard der Klasse) mit eigenen Symbolen; das Rechtsklick-Menü richtet sich nach der angeklickten Spalte.
- Gildennotizen vormerken (von Hand, aus Vorlagen oder für viele auf einmal): ein Begleitfenster am Blizzard-Gildenfenster und ein Kopierfeld beim Bearbeiten einer Notiz helfen beim Einfügen, danach wird automatisch abgehakt. Gildenränge ändern bleibt dem Blizzard-Interface vorbehalten.
- Begleitfenster am Gildenfenster: Solange die Mitgliederliste des Blizzard-Gildenfensters offen ist, zeigt ein kleines Fenster Dungeonrollen und Berufe des ausgewählten Mitglieds; **Aufklappen** öffnet das Addon-Fenster (der Knopf erscheint wieder, wenn du es schließt).
- **Mitgliederansicht im Blizzard-Gildenfenster** für alle: Ein eigener Reiter (Notiz-Symbol) unter den Reitern des Gildenfensters zeigt die Gildenliste mit Mains und Twinks, Dungeonrollen, Berufen, öffentlichen Notizen und Rängen, mit Suche und Filtern, passend zur Größe des Gildenfensters, sodass jeder Eintrag in eine Zeile passt - ohne Status, Discord-Namen, Hinweise und Offiziersaktionen (Rechtsklick: anflüstern, Namen kopieren). Sie ersetzt Blizzards Mitgliederliste, ohne Blizzards Fenster zu verändern. Sie entsteht nur aus dem, was jedes Mitglied sieht - Namen, Ränge und öffentliche Notizen, auch bei Offizieren (keine Offiziersnotizen, Discord-Daten oder manuellen Zuweisungen; die gehören in die Offiziersansicht). Mitglieder haben die Einstellungsseiten, die für die Gruppierung zählen (Mitgliederansicht mit Twink-Erkennung, Mustern und ignorierten Wörtern; Twink-Ränge; Wörter für Dungeonrollen; Abkürzungen) und *Einstellungen teilen* - die Discord-Seite (Rollenzuordnung, Rangprüfung, Namensregel, Schwellwerte, Notizvorlagen) bleibt bei den Offizieren. Es wird nichts importiert und nichts gesendet: Das Addon liest nur, was das Spiel ohnehin anzeigt. Offiziere öffnen mit dem Knopf im Reiter die **Offiziersansicht** (das Addon-Fenster). Ausprobieren mit `/tgr demo member` und dem Gildenfenster (Taste J).

Weil ein Addon nicht ins Internet kann, liest das kleine Hilfsprogramm **Peasant** ([Download und erster Start](https://github.com/Flotomat/TheGuildRegistrar/blob/main/docs/setup-guide.de.md#1-hilfsprogramm-peasant-herunterladen-und-starten)) mit **eurem eigenen Discord-Bot** die Mitgliederliste aus und legt sie in die Zwischenablage. Im Spiel fügt ihr sie mit `/tgr` → *Abgleichsdaten* ein (das Fenster lässt sich auch über **Optionen → AddOns** öffnen). Weitere Offiziere brauchen keinen eigenen Bot: Der Gildenmeister erzeugt in Peasant einen **Einladungscode** (das mit einem Passwort verschlüsselte Bot-Token), den die Offiziere einlösen.

**Datenschutz:** Exportiert werden nur Anzeigenamen und Rollennamen, keine IDs. Der Export wird nicht in einer Datei gespeichert, alle Daten bleiben auf deinem PC, es gibt keinen Server und keine Telemetrie. Importierte Daten lassen sich jederzeit löschen - für die aktuelle Gilde oder für alle Gilden deines Accounts, auch verlassene (Reiter Abgleichsdaten oder `/tgr wipe`). **Du entscheidest, was mit den Daten deiner Mitglieder geschieht, und bist dafür verantwortlich** (z. B. nach der DSGVO) - bitte informiere deine Mitglieder über den Abgleich. Details: [docs/privacy.md](docs/privacy.md#deutsch).

**Anleitung:** [docs/setup-guide.de.md](docs/setup-guide.de.md)

**Hinweis:** The Guild Registrar ist ein unabhängiges Fan-Projekt und steht in keiner Verbindung zu Blizzard Entertainment, Inc. oder Discord Inc. World of Warcraft und Blizzard Entertainment sind Marken oder eingetragene Marken von Blizzard Entertainment, Inc.; Discord ist eine Marke von Discord Inc. Lizenz: GPL-3.0-or-later, ohne Gewährleistung und, soweit gesetzlich zulässig, ohne Haftung.
