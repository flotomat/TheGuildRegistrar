-- The Guild Registrar - default settings (pure Lua 5.1)
-- Settings are stored per guild. Lists can be edited in the options tab.

local _, ns = ...

-- German players say "Twink", English players "alt": the default term and note template follow the game language.
local GERMAN = (ns.activeLocale == "deDE")
local L = ns.L

-- Game actions the addon could perform, but which Blizzard reserves for its own UI.
-- WoW: Forever (1.60.x) blocks addons from writing guild notes (C_GuildInfo.SetNote - refused
-- even on a direct click, "blocked from an action only available to the Blizzard UI") and from
-- changing guild ranks (C_GuildInfo.Promote/Demote are #protected, SetGuildRankOrder carries the
-- same restriction as SetNote). The code stays in Data/Notes.lua and Data/RankChange.lua; the
-- menu entries are shown greyed out. Set a flag to true only if a client allows it again.
ns.FEATURES = {
    writeNotes = false,
    changeRank = false,
}

ns.DEFAULT_SETTINGS = {
    -- which guild notes are read
    useNote = true,
    useOfficerNote = true,

    -- what alternative characters are called in the addon: "twink" | "alt"
    altTerm = GERMAN and "twink" or "alt",


    -- optional naming rule for Discord display names, e.g. "Nickname | Main character"
    nameRule = {
        enabled = false,
        separator = "|",
        order = "nick_main", -- "nick_main" | "main_nick" | "any"
    },

    -- twink detection
    twinkByRank = true,
    twinkByNote = true,
    -- grouping by notes: lowest certainty of a twink -> main link that is applied
    -- ("sure" = "@Ref" with exactly one hit, "likely" = pattern or unique prefix, "unlikely" = any note word)
    groupMinLevel = "sure",
    -- twinks whose main is not found (member view): "row" = own row, "hide" = not shown
    orphanDisplay = "row",
    -- own tab in the guild window (Communities frame)
    guildTab = true,
    twinkRankNames = { "Twink", "Twinks", "Twinkie", "Alt", "Alts" },
    twinkPatterns = {
        "twink von {main}",
        "twink vom {main}",
        "twink: {main}",
        "twink {main}",
        "{main}s twink",
        "{main}'s twink",
        "{main} twink",
        "alt von {main}",
        "alt of {main}",
        "alt: {main}",
        "alt {main}",
        "{main}'s alt",
        "{main}s alt",
        "main: {main}",
        "main {main}",
        "twink",
        "alt",
    },

    -- Discord roles that mark guests (not expected to be in the guild)
    guestRoleNames = { "Gast", "Gäste", "Guest", "Guests", "Besucher", "Visitor" },

    -- words that are ignored when comparing names and notes (roles, classes, professions, ...)
    stopwords = {
        -- general
        "twink", "twinks", "twinkie", "alt", "alts", "main", "mains", "aka", "dc", "discord", "von", "vom", "of",
        "the", "der", "die", "das", "und", "and", "char", "charakter", "character", "name", "nick", "officer", "offi",
        -- roles
        "heiler", "heal", "heals", "healer", "tank", "tanks", "dd", "dps", "damage", "melee", "nahkampf",
        "range", "ranged", "fernkampf", "caster", "support", "raid", "raider", "pvp", "pve",
        -- classes
        "krieger", "warrior", "magier", "mage", "priester", "priest", "schurke", "rogue", "druide", "druid",
        "jäger", "hunter", "hexenmeister", "hexer", "warlock", "paladin", "pala", "schamane", "schami", "shaman",
        -- specs
        "holy", "heilig", "schatten", "shadow", "feral", "wildheit", "resto", "wiederherstellung", "frost", "feuer",
        "fire", "arkan", "arcane", "schutz", "protection", "prot", "waffen", "arms", "furor", "fury",
        "vergeltung", "ret", "gleichgewicht", "balance", "eule", "moonkin",
        -- professions
        "schmied", "schmiedekunst", "bs", "blacksmith", "blacksmithing", "bb", "bergbau", "mining", "miner",
        "kräuter", "kräuterkunde", "kraut", "herb", "herbalism", "alchemie", "alchi", "alchemist", "alchemy",
        "vz", "verzauberer", "verzauberkunst", "enchanter", "enchanting", "ingi", "ingenieur", "ingenieurskunst",
        "engineer", "engineering", "schneider", "schneiderei", "tailor", "tailoring", "lederer",
        "lederverarbeitung", "lw", "leatherworking", "kürschner", "kürschnerei", "skinning", "skinner",
        "kochen", "koch", "cooking", "angeln", "fishing", "ehs", "firstaid",
    },

    -- search in the Comparison tab: words of 4+ letters are also found with one typo
    searchTypos = true,

    -- dungeon roles: sources in order of priority (each can be switched off)
    dungeonRoleSources = {
        { key = "manual", on = true },
        { key = "discord", on = true },
        { key = "officer", on = true },
        { key = "public", on = true },
    },
    -- words that name a dungeon role in Discord roles and guild notes ("dd" = damage dealer of any kind)
    dungeonRoleKeywords = {
        tank = { "Tank", "Tanks", "Maintank", "Offtank", "Tanker" },
        heal = { "Heal", "Heals", "Healer", "Healers", "Heiler", "Heilerin", "Heilung", "Healing" },
        melee = { "Melee", "Nahkampf", "Nahkämpfer", "Nahkämpferin", "MDD", "MDPS", "Melee DD", "Melee DPS",
            "Nahkampf DD" },
        ranged = { "Ranged", "Range", "Fernkampf", "Fernkämpfer", "Fernkämpferin", "RDD", "RDPS", "Range DD",
            "Ranged DD", "Ranged DPS", "Fernkampf DD", "Caster" },
        dd = { "DD", "DPS", "Damage", "Schaden", "Damagedealer", "Schadensverursacher" },
    },

    -- classification thresholds
    thresholds = { sure = 0.85, likely = 0.70, unlikely = 0.40, margin = 0.15 },

    -- rank check: Discord role name -> guild rank number (1 = guild master)
    roleMapping = {},
    rankCheckMinStatus = "likely", -- "sure" | "likely" | "unlikely"
    acceptTwinkRanks = true,

    -- note templates per character type and note: used for suggestions and the note check.
    -- The officer note links the Discord account (kept up to date by officers), the public note
    -- shows dungeon roles and professions.
    -- The public note is all a guild member can read: it carries the tag of a main ({tag} = "#Wursti",
    -- only when needed) and the reference of a twink to its main ({ref} = "@Wursti").
    noteTemplates = {
        mainPublic = "{tag} {roles} | {professions}",
        mainOfficer = "DC: {discord}",
        twinkPublic = "{ref} {roles} | {professions}",
        twinkOfficer = GERMAN and "Twink {discord}" or "Alt {discord}",
    },
    -- revision of the defaults above: older saved defaults are updated (see DB.lua)
    defaultsRev = 4,

    -- prepared notes (guild window companion, copy box, tick-off feedback, mass preparation)
    notesCompanion = true,
    notesCopyBox = true,
    notesTickFeedback = true,
    notesMinStatus = "sure", -- "confirmed" | "sure" | "likely" | "unlikely"
    -- check whether the notes of assigned members contain the template text (switches the templates on/off)
    noteCheckPublic = true,
    noteCheckOfficer = true,

    -- abbreviations for the placeholders {roles} and {professions}; defaults follow the game language
    abbreviations = {
        roles = {
            tank = L.ABBR_ROLE_TANK, heal = L.ABBR_ROLE_HEAL, melee = L.ABBR_ROLE_MELEE, ranged = L.ABBR_ROLE_RANGED,
        },
        professions = {
            alchemy = L.ABBR_PROF_ALCHEMY, blacksmithing = L.ABBR_PROF_BLACKSMITHING,
            enchanting = L.ABBR_PROF_ENCHANTING, engineering = L.ABBR_PROF_ENGINEERING,
            herbalism = L.ABBR_PROF_HERBALISM, leatherworking = L.ABBR_PROF_LEATHERWORKING,
            mining = L.ABBR_PROF_MINING, skinning = L.ABBR_PROF_SKINNING, tailoring = L.ABBR_PROF_TAILORING,
            cooking = L.ABBR_PROF_COOKING, fishing = L.ABBR_PROF_FISHING, firstaid = L.ABBR_PROF_FIRSTAID,
        },
    },
    noteWriteMode = "append", -- "append" | "replace"
}

ns.DEFAULT_FILTERS = {
    status = { confirmed = true, sure = true, likely = true, unlikely = true, unassigned = true, guest = false, ignored = false },
    side = "all", -- "all" | "both" | "discordOnly" | "wowOnly"
    rankMismatch = false,
    ruleIssues = false,
    onlineOnly = false,
    onlineAllChars = false, -- with onlineOnly: also the offline characters of online players
    dungeonRole = "all", -- "all" | "tank" | "heal" | "melee" | "ranged" | "none"
    profession = "all", -- "all" | profession key | "none"
    search = "",
    sortKey = "status",
    sortAsc = true,
}
