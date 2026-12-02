# Import format `TGR1`

Peasant (the helper app) produces this text; the addon reads it. It is simple enough to write by hand.

```
#TGR1;2026-11-24T20:15:00Z;My Server
@roles;Guild Master,Officer,Raider,Member,Guest
Jens | Wurstinator;Raider,Member
Anna | Gamblergirl;Raider
KörperKlaus;Member
Visitor Bob;Guest
```

| Line | Meaning |
|---|---|
| `#TGR1;<time>;<server>` | Header: format version, export time (UTC, ISO 8601), server name. Optional for hand-written lists. |
| `@roles;<role>,<role>,...` | All roles in Discord order, **highest first**. Used to decide which role is the "highest" one of a member. Optional. |
| `<display name>;<role>,<role>,...` | One Discord member: the display name (server nickname, else global display name, else user name) and the names of their roles. Roles are optional. |

Rules:

- `\` escapes the next character: `\;`, `\,`, `\\`.
- Empty lines and lines starting with `--` are ignored.
- Duplicate display names are kept and get an internal suffix (`Name #2`).
- No IDs are part of the format.
- New versions of the format get a new header (`#TGR2`, ...). The addon rejects unknown versions with a message asking to update.

## Matching code `TGRD1`

**Share matching** (Matching data tab or Member list tab) turns the matching work of an officer into a code that other officers paste into their **Matching data** tab: manual decisions, manually set dungeon roles and professions, and prepared guild notes. The entries are merged: shared entries replace own entries for the same characters, everything else is kept. Same escaping as above.

```
#TGRD1;2026-11-25T12:00:00Z;My Guild
L;Wurstinator-Realm;Jens | Wurstinator
R;Jens | Wurstinator;Heilkraut-Realm
T;Wurstbrot-Realm;Wurstinator-Realm
M;Rolfine-Realm
ID;Besucher Bob
IC;Ohnediscord-Realm
DR;Wurstinator-Realm;tank;heal
PR;Wurstinator-Realm;mining;blacksmithing
NP;Wurstbrot-Realm;@Wursti H | Alch
NO;Wurstinator-Realm;DC: Jens
```

| Line | Meaning |
|---|---|
| `#TGRD1;<created>;<guild>` | header (required) |
| `L;<character>;<Discord name>` | character fixed to a Discord member (confirmed) |
| `R;<Discord name>;<character>` | character separated from a Discord member |
| `T;<character>;<main>` | character is an alt/twink of a main |
| `M;<character>` | character is a main (never an alt) |
| `ID;<Discord name>` / `IC;<character>` | Discord member / character ignored |
| `DR;<character>[;<role>[;<role>]]` | manual dungeon roles (`tank`, `heal`, `melee`, `ranged`; no role = "none") |
| `PR;<character>[;<profession>...]` | manual professions (`alchemy`, `blacksmithing`, `enchanting`, `engineering`, `herbalism`, `leatherworking`, `mining`, `skinning`, `tailoring`, `cooking`, `fishing`, `firstaid`; none = "no profession") |
| `NP;<character>;<text>` / `NO;<character>;<text>` | prepared public / officer note |

Characters are full names (`Name-Realm`), Discord names the display names of the Discord export. Prepared notes that the roster already shows are ticked off right after the import. Older versions of the addon skip the lines they do not know (with a warning). The code contains Discord names, assignments and officer notes: only share it with people who may see them.

## Settings codes `TGRS1` and `TGRO1`

Two codes on the page Options > Share settings:

- **Member settings `#TGRS1`** - **Export settings** (officers); **everybody** (members too) pastes it in the same section. It holds only what the settings pages of members show as well: alt detection (`twinkByRank`, `twinkByNote`, `groupMinLevel`), alt ranks, alt patterns, ignored words, dungeon role sources and words, abbreviations.
- **Officer settings `#TGRO1`** - section *Officer-only settings* below, officers only (export and import). It holds **all** shared settings, so that officers can agree on everything before the member part goes to the guild (member code or guild info entry): the member settings above plus what only the officer pages show: notes read (`useNote`, `useOfficerNote`), naming rule, thresholds, guest roles, the mapping of Discord roles to ranks (`roleMapping`), rank check (`rankCheckMinStatus`, `acceptTwinkRanks`), all four note templates and their checks, minimum status for prepared notes (`notesMinStatus`). It contains the names of your Discord roles: share it among officers only.

Personal settings are in neither code (alt term, alts without a main, tab at the guild window, companion, copy box and tick-off message, search typos, write mode). Before a code is taken over, the addon shows how many settings change (delete protection). A code pasted in the wrong section is rejected with a hint. Same escaping as above.

```
#TGRS1;2026-12-01T12:00:00Z;My Guild
S;groupMinLevel;likely
B;twinkByNote;0
L;twinkRankNames;Twink;Twinks;Zweitchar
RS;manual;1;discord;1;officer;1;public;0
```

```
#TGRO1;2026-12-02T12:00:00Z;My Guild
N;thresholds.sure;0.85
S;noteTemplates.mainOfficer;DC: {discord}
RM;Officer;2;Raider;3
```

| Line | Meaning |
|---|---|
| `#TGRS1;<created>;<guild>` / `#TGRO1;...` | header (required): member / officer settings |
| `B;<path>;1\|0` | switch on / off |
| `N;<path>;<number>` | number (thresholds, 0 to 1) |
| `S;<path>;<text>` | text (choices are checked, e.g. `groupMinLevel` = `sure`, `likely`, `unlikely`) |
| `L;<path>;<word>;<word>...` | list of words (replaces the whole list) |
| `RS;<source>;1\|0;...` | sources of the dungeon roles in their order (`manual`, `discord`, `officer`, `public`) |
| `RM;<Discord role>;<rank>;...` | officer code: Discord role -> guild rank number (1 = guild master); replaces the whole mapping, an empty `RM` clears it |

`<path>` are the keys of the settings joined by `.`, e.g. `nameRule.separator` or `abbreviations.professions.tailoring`. Officer-only settings in a member code and personal settings are skipped with a warning if a hand-edited code contains them; so are unknown settings and invalid values.

## Guild info entry `TGR={...}`

So that guild members see the same grouping as the officers without any setup, the **guild information** can hold a short entry with the few settings the member view needs - only where they differ from the defaults. Every member's addon reads it **once per session, when the player first opens the addon** (the tab in the guild window or the addon window; or with *Check now* under Options > Share settings), shows what would change and asks: *Take over* or *Decline*. Nothing pops up right after login. A declined entry is not offered again until it changes. Nothing is sent; the guild info is only read (it is visible to guild members only).

The entry is `TGR=` followed by the settings in curly brackets and may stand anywhere in the guild info, e.g. `TGR={g2;r+Zweitchar;aTA=Schnei}` as the last line or `Welcome! TGR={g2} Raids on Thursday`. "TGR" inside a longer word does not count; spaces around `=` and the case of `TGR` do not matter. A later version of the format would be written `TGR2={...}` (older addons then ask to be updated). If the guild info holds several entries, only the first counts.

Entries are separated by `;`, list items by `,`; spaces around them do not matter. The switches `-R`, `-N`, `-P` may also follow another entry directly, as one writes them by hand: `TGR={r+Vertretung-P}` is the same as `TGR={-P;r+Vertretung}`. They are only split off when what stays in front is complete (`r-P` removes the rank "P"). Entries the addon does not understand are skipped.

| Entry | Meaning |
|---|---|
| `g1` / `g2` / `g3` | *Group from*: unlikely / likely / sure (default `g3`) |
| `-R` / `-N` | alt detection by rank / by note text switched off |
| `-P` | dungeon roles from the public note switched off (the order of the sources is kept) |
| `r+a,b` / `r-c` | alt ranks added / removed |
| `p+a,b` / `p-c` | alt patterns; `*` stands for `{main}` (curly brackets would end the entry), e.g. `p+zweit von *` |
| `w+a,b` / `w-c` | ignored words |
| `kT+a` `kH+a` `kM+a` `kR+a` `kD+a` (or `-`) | words for a dungeon role: Tank, Heal, Melee, Ranged, any DD |
| `aCODE=text,CODE=text` | own abbreviation (defaults: `T`, `H`, `M`, `R` and the professions of the game language; `mDD`/`rDD` are recognized in notes as well); roles `T` `H` `M` `R`, professions `AL` alchemy, `BS` blacksmithing, `EN` enchanting, `EG` engineering, `HB` herbalism, `LW` leatherworking, `MI` mining, `SK` skinning, `TA` tailoring, `CO` cooking, `FI` fishing, `FA` first aid; empty = no abbreviation |

The entry carries everything the member view needs to group characters and read roles and professions: alt detection (ranks, patterns, ignored words, both switches), *Group from*, dungeon role words, the public note as source of dungeon roles, and the abbreviations. Not part of it: what only matters for the Discord comparison (role mapping, rank check, name rule, thresholds) and note templates - those are in the settings code.

Lists are only changed (added / removed), never replaced: the entry stays short, and the default lists of every language and of later versions keep working. *Take over* sets the member view settings to the defaults plus the changes of the entry - a setting the entry does not name goes back to the default. Words containing `;` `,` `{` `}` or ending with `-R`, `-N`, `-P` cannot be in the entry; the officer page lists them, use the settings code for them.

Realistic lengths: a guild that prepares its notes with the addon (`@`/`#`) and uses the default words needs no entry at all; typical is 15-25 characters (`TGR={g2;r+Zweitchar}`), a lot of changes 50-80, all abbreviations changed plus several ranks, patterns and words about 230. The guild info of WoW: Forever holds 497 characters; the officer page shows the length.

**Officers** create the entry under Options > Share settings with **Prepare guild info**: the addon takes the current guild info without an old TGR entry and appends the entry of their own settings as the last line. Addons may not write the guild info, so it is pasted by hand: open Guild Information > Edit in the guild window, a box next to it shows the prepared text (selected) - Ctrl+C, click into Blizzard's field, Ctrl+A, Ctrl+V, Accept. As soon as the guild info holds the entry, the preparation is ticked off. Who may change the guild info is decided by the guild ranks; whatever entry is in the guild info counts, so officers with different settings never compete.
