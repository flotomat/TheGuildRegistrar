# Setup guide

*Deutsche Version: [setup-guide.de.md](setup-guide.de.md)*

One-time setup takes about 10 minutes. You need:

- the addon **The Guild Registrar** (CurseForge),
- a PC with Windows, macOS or Linux,
- on your Discord server: the permission **Manage Server** - or someone who has it and opens one link for you.

> **You are an officer and your guild master already set up the bot?** Then you do not need your own bot: do step 1, then go straight to [Other officers](#8-other-officers).

## 1. Download and start Peasant (helper app)

1. Open the [latest release](https://github.com/Flotomat/TheGuildRegistrar/releases/latest) and download the file for your system:
   - Windows: `TheGuildRegistrar-Peasant-windows-x64.zip`
   - Mac with Apple chip (M1 and newer): `TheGuildRegistrar-Peasant-macos-apple-silicon.zip`
   - Mac with Intel chip: `TheGuildRegistrar-Peasant-macos-intel.zip`
   - Linux: `TheGuildRegistrar-Peasant-linux-x64.tar.gz`
2. Unpack it into a folder of your choice and start `TheGuildRegistrar-Peasant`.
3. **Security warning:** the app is not signed with a paid certificate, so your system warns you the first time.
   - **Windows SmartScreen** ("Windows protected your PC"): click **More info** → **Run anyway**.
   - **macOS** ("cannot be opened because the developer cannot be verified"): right-click the file → **Open** → **Open**. Alternatively, in Terminal: `xattr -d com.apple.quarantine TheGuildRegistrar-Peasant`.
   - The app is open source; you can read the code in this repository.
4. A small console window opens and your browser shows the assistant. Leave the console window open while you use the app.

## 2. Create your own Discord bot

1. Open the [Discord Developer Portal](https://discord.com/developers/applications) and log in with your Discord account.
2. Click **New Application**, enter a name (e.g. *Guild Registrar*), accept the terms and click **Create**.
3. In the menu on the left, click **Bot**.
4. Under **Privileged Gateway Intents**, switch on **Server Members Intent** and click **Save Changes**.
   *(Without it the bot is not allowed to see the member list.)*
5. Optional but recommended: switch off **Public Bot**, so only you can invite it.
6. Click **Reset Token**, confirm, and **copy** the token.
   ⚠️ The token is like a password for the bot. Never post it anywhere.

## 3. Connect the app

1. Paste the token into the assistant and click **Check & save**.
2. The app checks the token with Discord and stores it protected on your PC (Windows: encrypted, macOS: keychain, Linux: file readable only by you).
3. If it says that *Server Members Intent* is off, go back to step 2.4, save, and reload the page.

## 4. Invite the bot to your server

1. Click **Open invite link** in the app.
2. Choose your server and click **Authorize**. The bot asks for **no permissions** - it can only see what every member sees in the member list.
3. If you do not have the *Manage Server* permission, send the link to someone who has it.
4. Click **I invited it - reload servers**.

## 5. Export and import

1. Choose your server and click **Export to clipboard**.
2. In WoW, type `/tgr` (or open it via **Options → AddOns → The Guild Registrar**), open the **Matching data** tab, click into the text field, press **Ctrl+V** (Mac: **Cmd+V**) and click **Import**.
3. The **Member list** tab shows the result.

The export is **not saved to a file**: it is only in your clipboard and on the app's page and is gone when you close the app.

To update the list later: start the app → **Export to clipboard** → paste in the game. Steps 2-4 are not needed again.

## 6. Configure the addon

**The goal: everything is assigned automatically.** A Discord account can own several characters - one main and its alts/twinks. The addon finds them by itself when the guild data follows a few rules:

- the **Discord name is in the officer note** (or the public note) of the main, e.g. `DC: Jens`,
- **alts name their main in the public note** with `@`: `@Wurstinator`, `@Schlongdong` (first or last name) or `@Wursti` (a tag the main carries as `#Wursti`), see *Note format for guild members* below; an alt rank or a note like `alt of Wurstinator` works as well, but counts as less certain,
- optionally the Discord names follow a **naming rule** such as `Nickname | Main`.

Which notes are read is shown above the list in the Member list tab (*Assignment by character names and: ...*) and can be switched there or under Options > General. Notes that are not used are shown in grey. Manual assignments are the **fallback** for single cases (see below) and can be shared with other officers.

The **Options** tab has four sub tabs:

- **General**: naming rule (e.g. `Nickname | Main`), which notes to use, whether alts are called "Alts" or "Twinks", alt patterns, ignored words, thresholds, search.
- **Ranks**: assign each Discord role to the guild rank it stands for, mark the Discord roles of guests (e.g. *Guest*) and alt ranks.
- **Dungeon roles**: sources and their order, keywords, overview of the classes (see below).
- **Notes**: four templates (main/alt × public/officer note) with one "check" box per note (off: no check, no suggestions) and preparing notes. Defaults: officer note `DC: {discord}` or `Alt {discord}` (an officer keeps the Discord link up to date once), public note `{tag} {roles} | {professions}` for mains and `{ref} {roles} | {professions}` for alts, e.g. `T/M | BS/Min` and `@Wurstinator H`; empty placeholders leave no separators behind. If a note gets longer than 31 bytes, secondary professions are dropped first, then professions beyond two; tag and reference always stay complete.
- **Abbreviations**: the short forms of dungeon roles and professions (placeholders `{roles}` and `{professions}`). They follow the game language (English or German) and can be changed; the addon also recognizes them in notes. Professions are read from the notes (English and German names and common abbreviations); the note check recognizes dungeon roles and professions in any known spelling.
- In the **Member list** tab, the column *To change* (and the tooltip) tells you what to fix: guild rank, alt status, guild note, assignment, Discord name. Click **+** to show the alts of a player.
- The **Online** filter only shows characters that are online right now. If a player is online on an alt, their main is shown greyed out above it (with all details); their other alts are hidden. The switch next to it changes on click between **All characters**, **Alts only** (their main shown greyed out above them) and **Mains only**; it also works without *Online* and together with the search. Filters only change the list - the export always contains the whole list.
- **Online at the same time:** if two characters that the addon counts as the same player are online at the same time, the assignment is probably wrong. The addon remembers this (also with the window closed, once the list was loaded) and shows it as a hint until the assignment is fixed. If both really belong together (e.g. a second account), mark it as clarified by right-click.
- The **search** in the Member list tab covers all columns (Discord name and roles, character, realm, dungeon roles, both notes, rank, class, level, location, status, hints). With several words, all of them must appear. Upper/lower case, umlauts (`koerper` finds *Körper*), accents and apostrophes do not matter, parts of words are found, and from 4 letters on one typo is tolerated (can be switched off under Options > General). Hits hidden by other filters are counted above the list and can be shown with a click; the tooltip tells where the hit is.
- **Right-click** an entry (or an alt below it). What the menu offers depends on the column:
  - *Status*, *Discord*, *Character*: assignments (Discord member, alt / main),
  - *Dungeon* and *Professions*: only the dungeon roles or professions of that character,
  - *Notes*: only preparing notes and note suggestions,
  - *Rank* and *To change*: all actions.

  Actions that do not fit the entry are greyed out; the tooltip says why.
  - **Confirm assignment (fix it)**: the assignment no longer changes automatically.
  - **Remove confirmation**: back to automatic assignment.
  - **Separate from this Discord member**: the character (with its alts, if it is a main) is no longer assigned to this Discord account. For a confirmed assignment a window asks first. Undo with *Reset manual decisions*.
  - **Add character by name** / **Assign to Discord member by name**, **Assign other candidate**, **Assign as alt of** / **Mark as main**, ignore, whisper, copy a note suggestion.
- **Professions**: read from the notes (English and German names and common abbreviations) or set by right-click in the *Professions* column (at most two main professions plus Cooking, Fishing, First Aid). Column with icons, filter in the menu at the top right; manual professions are shared like dungeon roles.
- **Dungeon roles** (Tank, Healer, Melee DD, Ranged DD): every character can have up to two, one set for dungeons and raids. Column *Dungeon* with icons (shield, green plus, crossed swords, bow), filter at the top right (one menu for dungeon role and profession, both can be combined), counts in the status line. The addon reads them from these sources; the first one that names a role wins (order and on/off under Options > Dungeon roles):
  1. **manual**: right-click > *Set dungeon role* (only roles the class has),
  2. **Discord roles** such as *Tank* or *Healer* - only if the Discord member has exactly one character, otherwise a hint,
  3. **officer note**, 4. **public note**, e.g. `DC: Jens, Tank` or `Healer/Tank`.

  A generic "DD"/"DPS" is resolved by the class if it has only one kind of DD (e.g. Rogue → melee, Mage → ranged); for a Hunter it counts as ranged, for Druid and Shaman you get a hint. **Without any entry** a class default applies: Rogue → melee; Mage, Warlock and Hunter → ranged (*class default* in the tooltip). A role in any source takes precedence, e.g. `Melee` in the note of a hunter. Suggested notes and the note check ignore the default. Specializations are not evaluated. Contradicting sources and roles the class does not have show up as hints. Manual dungeon roles are passed on with *Share matching* and are kept when the Discord data is deleted (unless *Also delete manual dungeon roles* is checked).
- **Delete protection**: before an action removes or overwrites manual work, a warning lists what would be lost (e.g. *Fixed assignments: 3*, *Ignored characters: 1*, *changed settings*), with only two buttons: Cancel and e.g. Delete. This covers deleting imported data, resets (Discord member, alt/main, settings), removing a confirmation, separating, replacing a fixed assignment by another Discord member and taking over a shared code that overwrites your own decisions.
- **Share matching** (Matching data tab or Member list tab) creates a code with your matching work: manual decisions, manually set dungeon roles and professions, and prepared public and officer notes. Give it to other officers, e.g. as a text file in Discord; they paste it into their **Matching data** tab and confirm. Shared entries replace their own entries for the same characters; prepared notes the roster already shows are ticked off at once. The code contains Discord names, assignments and officer notes - only share it with people who may see them.
- **Share settings** (Options > Share settings) passes your settings on to the whole guild - see *Guild settings for members* in section 7.
- **Preparing guild notes**: addons may not write guild notes in WoW: Forever, so the addon prepares the text and you paste it in Blizzard's guild window:
  1. In the *Notes* column, every character has three buttons: prepare the public note, the officer note (each in a dialog with a 31-byte counter and the template suggestion), or both automatically from the templates. **Prepare notes ...** at the bottom does this for all characters whose note does not fit the template (from a chosen status, default *certain*); prepared notes are kept. Prepared texts are shown in gold.
  2. Open the guild window (Roster). A panel next to it shows the prepared notes of the selected member (click to edit) and who else has prepared notes.
  3. Open the note in the guild window: below Blizzard's dialog a box with the prepared text appears, already selected. **Ctrl+C**, click into Blizzard's field, **Ctrl+A**, **Ctrl+V**, **Enter**.
  4. As soon as the roster shows the new note, it is ticked off (sound + short message). Panel, copy box and feedback can be switched off under Options > Notes.

  Changing guild ranks is reserved for the Blizzard UI as well; that menu entry is greyed out.

## 7. Guild members

### Note format for guild members

Guild members only see the **public note** and the rank - the officer note is only sent to ranks with the right to view it, and your manual assignments stay in your own addon data. So everything members need is written into the public note (31 bytes):

| Character | Public note | Meaning |
|---|---|---|
| Main | `T/H \| BS/Min` | dungeon roles \| professions |
| Main with a tag | `#Wursti T/H \| BS/Min` | `#Wursti` is a short name alts can refer to |
| Alt | `@Wursti H` or `@Schlongdong H` | `@` + the main's tag, first name, last name or full name |

- A reference is **sure** when it names exactly one character. Names may have a first and a last name; every part counts. Upper/lower case and accents do not matter - so *Schlongdong* and *Schlôngdông* are the same. If two characters share a name part, give the mains tags (`#Wursti`, `#Schlong`) and let the alts refer to them. A tag takes precedence over names: `@Silver` means the main with `#Silver`, even if other characters are called *Silver* too.
- Without `@`: a character on the alt rank is grouped with its main as **sure** when its name and note lead to **exactly one** main - by a note word that is a name part of a main or its beginning (3+ letters: note `Flo` → *Flotomat Derflaeger*), by a note word only one main has in its note as well (the player's name: `Norman` on alt and main), or by a shared name part (*Hotte Baernhard* → *Hotte Wutbert*, the only main called Hotte). If several mains share the name part (*Gummibaer Jenkins*, *Puzzleshock Jenkins*), the note decides. Words for dungeon roles and professions do not count (`Tank` never names *Tankred*). If something fits several mains, nothing is grouped and officers get a hint.
- Patterns like `alt of Wurstinator` count as **sure** like `@` when they hit exactly one character. **Likely** are references by a name beginning (`@Wurs`, 4+ letters) and alts recognized only by a note word such as "alt" (not by the rank).
- *Group from* (Options > General, and the member page) sets how certain a reference must be. Default: *sure* - **no grouping is better than a wrong one**. References that contradict each other (two mains, a name that fits several characters, a tag used twice, a tag on an alt with an `@` reference) never group; officers see them under *To change*.
- **From your manual assignments to notes:** the addon compares your grouping (incl. manual assignments) with what members would see from the public notes alone. Where they differ, *To change* shows "Members do not see this character as an alt of ..." with a suggested note; if a reference would be ambiguous, it suggests a tag for the main: from the Discord name in the officer note (after `DC:`), else from a part of the character name, else with a number added (`Wursti2`, `Wursti3`, ...). An `@` always makes a character an alt, whatever its rank; a character without `@` is a main unless its rank or note says alt. Prepare the notes as described above - once they are in the game, every member sees the same grouping.
- Members never see statuses or how certain a grouping is. Alts whose main is not found appear as rows of their own (can be hidden on the member settings page).
- **Last online** (guild window tab; can be shown in the officer view via *Columns*): the narrow last column (clock icon) shows how long the player has not logged in - measured by the most recently played character, per character for unfolded alts: `5h`, `3d`, `2mo`, `1y`, green `now` when online. The tooltip spells it out ("3 days ago"). Click the column to sort. In the search, `1d`, `1 day` or `3 months` shows exactly that value; `> 1 month`, `< 2 weeks`, `>= 1y`, `<= 3d` compare (units h, d, w, mo, y or spelled out, German works too). The shown value is compared: `> 1 month` finds `2mo` but not `1mo`.
- **Level:** the column after the character name; click it to sort (by the main's level). In the search, `20-30` shows the characters of these levels; `> 40`, `<= 20` or `=60` work as well.
- **Location** (can be shown via *Columns*): where the character is, in grey where it logged out. It is always in the tooltip as well; the search finds zone names, a click on the column sorts.
- **Show and hide columns:** button *Columns* or right-click on the header. Hidden values are in the mouse-over information. The selection only applies to you, separately for the member and the officer view, and is not shared.
- **Search in general:** only the lines that are hits themselves are shown. If an alt is a hit, its main is shown greyed out above it; the other alts stay hidden. If the main is a hit itself, it is shown normally. Several words must appear in the same line. One typo is tolerated from 4 letters on, but not in the first letter.

### Role view

The addon's second tab in the guild window (icons for tank, healer and melee) shows the characters **grouped by dungeon role**, to find others for a dungeon. A character with two roles is listed under both; without a role in the public note the class default applies (rogue melee; mage, warlock and hunter ranged), all others are listed under *No dungeon role*. The column *Player* names the main, the tooltip all characters of the player. Right-click: whisper, copy the name. A click on a role folds it.

- **Level:** the button switches between *± mine* (default 3, moves along with your character), *from - to*, *at least* and *All levels*; the numbers next to it can be changed.
- **Online** is on at first.
- The filters are saved **separately for each of your characters** and survive a restart.

### Group suggestions

**Group suggestions** at the top right of the role view switches to a list of dungeons, each with a possible group from the guild; **By role** leads back. Best first: the groups with the fewest open places, then the dungeons whose levels fit best. A click on a dungeon folds or unfolds its group.

- **Who is suggested:** characters that match the level filter and *Online* and are within the recommended levels of the dungeon. Every player takes part with one character only. A group has 1 tank, 1 healer and 3 damage dealers, with ten players (Upper Blackrock Spire) 2, 2 and 6.
- **For me** (at first): dungeons for the level of your character, which is part of every group. One group per dungeon.
- **Several groups** (click the button to switch): groups from all characters that match the filters, as many per dungeon as are possible at the same time (up to 8). They are headed *Group 1*, *Group 2*, ... and have a background colour each; nobody is in two groups of the same dungeon. A further group appears once it is at least half full and has a tank or a healer. The dungeons are alternatives: the same player can be suggested in several of them. To plan for other levels, change the level filter as well.
- **My role:** *note* takes the role from your public note - with two roles the one that gives the fuller group, without a role damage. Or choose a role yourself.
- **Missing roles** are named in the group, with matching characters that are offline. The tooltip of a character lists who else could take the place. Right-click: whisper, copy the name.
- **Roles come from the public notes.** Without a role there, only rogues, mages, warlocks and hunters are suggested, with their class default (damage). The more members note their role, the better the suggestions.

Dungeons are named as in the game's group finder; in other languages the tooltip also has the English name. The recommended levels are those of the game's group finder. The addon only suggests: it does not invite anybody and does not list a group. Whether somebody has time or can enter the dungeon (quests, keys) is not known to it. This selection is saved per character, too.

### Guild settings for members

Members see the same grouping as you only if their addon uses the same rules (alt ranks, *Group from*, own abbreviations, ...). Two ways, both under **Options > Share settings**:

1. **Through the guild info (recommended, no effort for members):** click **Prepare guild info**. The addon takes the current guild info and appends a short entry with the settings that differ from the defaults as the last line, e.g. `TGR={g2;r+Zweitchar}`. Open the guild window, **Guild Information > Edit**: next to it a box shows the prepared text, already selected - **Ctrl+C**, click into Blizzard's field, **Ctrl+A**, **Ctrl+V**, **Accept**. Once the guild info holds the entry, the preparation is ticked off. Every member's addon reads the guild info **once per session, when the addon is first opened** (tab in the guild window or addon window), lists what would change and asks: **Take over** or **Decline**. Nothing pops up right after login. A declined entry is not offered again until you change it; *Check now* on the same page offers it again. Whatever entry is in the guild info counts - officers with different settings do not compete; who may edit the guild info is set by the guild ranks. Nothing is sent: the addon only reads the guild info, which only guild members can see. Details and everything the entry can hold: [import-format.md](import-format.md#guild-info-entry-tgr).
2. **Settings code for members:** **Export settings** shows the settings members can see and change as well (alt detection, alt ranks, patterns, ignored words, dungeon roles, abbreviations) as a code - no Discord names, no assignments, no personal settings. Post it e.g. in Discord; anybody pastes it on the same page and confirms. Useful when the entry is too long for the guild info.

**Among officers:** further down on the same page, clearly set apart and visible to officers only, is **Officer-only settings**: a code of its own (`#TGRO1`) with **all** shared settings, so officers can agree on everything before it goes to the guild by code or guild info: the member settings plus everything only the officer pages hold - notes read, naming rule, thresholds, guest roles, Discord role to rank mapping, rank check, note templates and their check, minimum status for prepared notes. It holds the names of your Discord roles, so pass it on among officers only.

If your guild prepares its notes with the addon (`@`/`#` references) and uses the default words, members need neither - the defaults already group the same way.

### Member view

The **member view** is an own tab in Blizzard's guild window (key J) and needs no setup - the guild roster with mains and alts, dungeon roles, professions, public notes and ranks, with search and filters (e.g. "who is a tank and online?", "who is an alchemist?"). Statuses, Discord names, hints and officer actions are hidden; right-click offers whisper and copy names. The list adapts to the size of the guild window: every entry fits in one line, nothing scrolls sideways; in a narrow window the notes column is left out (the note is then in the tooltip). Under *Settings* in the tab members find their own page (alt term, search typos, panel and tab at the guild window, *Group from*, alts without a main, alt detection with patterns and ignored words) and the pages *Ranks* (only the alt ranks), *Dungeon roles*, *Abbreviations* and *Share settings* - everything that decides how characters are grouped and how roles and professions are read. The Discord side (role mapping, rank check, name rule, thresholds, note templates) is for officers only. Members normally do not set anything by hand: they take the settings over from the officers (see *Guild settings for members*). The list is built only from what every member sees (names, ranks, public notes) - for officers, too: officer notes, Discord data and manual assignments are used by the officer view only. So officers see in the tab exactly what their members see.

**Tab in the guild window:** the tab (note icon) lines up below Blizzard's tabs. The list sits in the window's content area; the community list on the left and Blizzard's buttons at the bottom (e.g. *Invite member*) stay usable. A click on one of Blizzard's tabs brings Blizzard's view back; the guild window remembers the last choice. The addon does not change Blizzard's window - notes and ranks keep working there. For members `/tgr` opens the tab (if the guild window is closed, it appears the next time it opens). Officers open the addon window with the Discord comparison and all actions with *Officer view*; there is no switch between the views any more. The tab can be switched off in the options.

The member view is only as good as your guild notes: write dungeon roles and professions into the **public note** (the default templates do exactly that, together with the `@` reference of alts, see *Note format for guild members* and *Preparing guild notes*), then every member sees them. Next to Blizzard's guild window a small panel shows the selected member's roles and professions; **Expand** opens the whole list. `/tgr demo member` shows how it looks (open the guild window).

## 8. Other officers

So that not every officer needs their own bot, the guild master (or whoever set up the bot) can share it with an **invite code**. The code contains the bot token, encrypted with a password; the token itself is never shown.

**Guild master - create a code (once per officer, or one for all):**

1. Start Peasant and choose the kind of password in the **Other officers** section:
   - **Generate a strong password (recommended)** - e.g. `K7QF-2MXP-...`, easy to copy.
   - **Choose my own password** - e.g. if you want to say it in voice chat. Peasant gives a rough rating of its strength (length, upper/lower case, digits, special characters, variety). How strong it has to be is your decision; for a weak password Peasant asks you to confirm.
2. Click **Create invite code**.
3. Give code and password **by different ways**, e.g. the code as a Discord direct message and the password by voice or an in-game whisper. Never post them in a channel. Peasant saves neither the code nor the password.

**Officer - redeem the code:**

1. Download and start Peasant (step 1).
2. In the section **Officer with an invite code?**, paste code and password and click **Redeem**.
3. Done - continue with step 5 (export). The server is already selected. The token is stored protected on your PC as in step 3.

**Take access away** (e.g. when an officer leaves the guild): reset the token in the Developer Portal (step 2.6), paste the new token into Peasant and give new codes to the remaining officers. Old codes stop working.

Good to know: whoever has a code can fully use the bot - read the member list and do everything the `@everyone` role may do on your server. Only give codes to people you would also give the token to.

## Privacy

All data stays on your PC; the project has no server and no telemetry. **You decide what happens with your members' data and are responsible for it** (e.g. under the GDPR):

- Tell your members that their Discord names and roles are compared with the guild roster - and who has access (e.g. which officers have an invite code).
- Prefer officer notes for Discord names - public notes are visible to the whole guild.
- If you use clipboard history or clipboard sync, clear the clipboard after the import.
- Delete the data when you no longer need it: Matching data tab → **Delete imported data** (current guild) or **Delete data of all guilds** (also guilds you have left; or type `/tgr wipe`).

Details: [privacy.md](privacy.md).

## Troubleshooting

| Problem | Solution |
|---|---|
| "Discord does not accept this token" | Reset the token on the Bot page and paste the new one. |
| "The bot may not read the member list" | Switch on *Server Members Intent* (step 2.4) and save. |
| No server in the list | The bot was not invited yet, or the invite went to another server. |
| "This is not a valid invite code" | Copy the whole code - it starts with `TGRK1-`. |
| "Wrong password" | Check the password (own passwords are case sensitive) or ask for a new code. |
| Officer: "The token from your invite code is no longer valid" | The guild master reset the token - ask them for a new code. |
| Pasting in WoW does nothing | Click into the big text field first. The app also shows the text in a field to copy manually. |
| Many members "unassigned" | Check the naming rule and the rank mapping; add alt ranks; confirm matches manually. |
| I want to remove everything | In the addon: Matching data tab → **Delete data of all guilds** or `/tgr wipe` (to remove the settings too, delete `WTF/Account/<account>/SavedVariables/TheGuildRegistrar.lua` with the game closed). In the app click **Remove token** and delete the config folder ([privacy.md](privacy.md)); in the Developer Portal delete the application; kick the bot from your server. |
