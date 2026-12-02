-- The Guild Registrar - guild settings: the short block in the guild info and the settings code
-- (pure Lua 5.1, no WoW API)
--
-- 1) Block in the guild info (for guild members, read when the player first opens the addon in a
--    session): only the few settings the member view needs to group like the officers, and only
--    where they differ from the defaults. Form: "TGR={...}" anywhere in the guild info (a later
--    version of the format would be "TGR2={...}").
--    Entries are separated by ";", list items by ",". Spaces around separators do not matter.
--      g1 | g2 | g3       group from unlikely | likely | sure (default 3)
--      -R | -N            {alt} detection by rank | by note switched off
--      -P                 dungeon roles from the public note switched off
--      r+a,b  r-c         {alt} ranks added | removed
--      p+a,b  p-c         {alt} patterns ("*" stands for {main}, because "{}" end the block)
--      w+a,b  w-c         ignored words
--      kT+a  kH-b ...     dungeon role keywords (T tank, H heal, M melee, R ranged, D any DD)
--      aTA=Schnei,M=Nk    own abbreviation (roles T H M R, professions see PROF_CODES; empty = none)
--    The switches -R -N -P (capital letters) may also follow an entry without ";", as people write
--    them by hand: "r+Vertretung-P" = "r+Vertretung;-P".
--    Lists are only changed (added / removed), never replaced: the block stays short and the
--    default lists of every language and later versions keep working. Unknown entries are skipped.
--    Example: "TGR={g2;r+Zweitchar;aTA=Schnei}"
--
-- 2) Settings codes (copy & paste), two kinds:
--      #TGRS1  member settings: everything on the settings pages guild members see (alt detection,
--              alt ranks, patterns, ignored words, dungeon roles, abbreviations). Officers export,
--              everybody imports.
--      #TGRO1  officer settings: all shared settings - the member settings plus what only the
--              officer pages hold (notes read, naming rule, thresholds, guest roles, Discord role ->
--              rank mapping, rank check, note templates and their checks, minimum status for
--              prepared notes). Officers only: they agree on everything before the member part goes
--              to the guild.
--    Personal settings (windows, companion, search, alt term, display of orphans) are in neither.
--      #<version>;<created>;<guild>
--      B;<path>;1|0          switch
--      N;<path>;<number>     number
--      S;<path>;<text>       text
--      L;<path>;<item>;...   list of words
--      RS;<key>;1|0;...      sources of the dungeon roles in their order
--      RM;<role>;<rank>;...  Discord role -> guild rank number (an empty line clears the mapping)
--    <path> are the keys of the settings joined by "." (e.g. "noteTemplates.mainPublic").

local _, ns = ...

local GS = {}
ns.GuildSettings = GS

GS.BLOCK_VERSION = 1
GS.CODE_VERSION = "TGRS1"
GS.OFFICER_CODE_VERSION = "TGRO1"
-- longest guild info the edit window of WoW: Forever accepts (measured 2026-12-02)
GS.INFO_MAX = 497

local ROLE_KW = { T = "tank", H = "heal", M = "melee", R = "ranged", D = "dd" }
local ROLE_KW_ORDER = { "T", "H", "M", "R", "D" }
local ROLE_ABBR = { T = "tank", H = "heal", M = "melee", R = "ranged" }
local ROLE_ABBR_ORDER = { "T", "H", "M", "R" }
GS.PROF_CODES = {
    AL = "alchemy", BS = "blacksmithing", EN = "enchanting", EG = "engineering", HB = "herbalism",
    LW = "leatherworking", MI = "mining", SK = "skinning", TA = "tailoring", CO = "cooking",
    FI = "fishing", FA = "firstaid",
}
local PROF_ORDER = { "AL", "BS", "EN", "EG", "HB", "LW", "MI", "SK", "TA", "CO", "FI", "FA" }
local PROF_CODES = GS.PROF_CODES

local LEVEL_BY_DIGIT = { ["1"] = "unlikely", ["2"] = "likely", ["3"] = "sure" }
local DIGIT_BY_LEVEL = { unlikely = "1", likely = "2", sure = "3" }

-- list settings of the block: letter -> settings key
local LIST_KEYS = { r = "twinkRankNames", p = "twinkPatterns", w = "stopwords" }
local LIST_ORDER = { "r", "p", "w" }
GS.LIST_KEYS = LIST_KEYS

local function trim(s)
    return ns.Util.trim(s)
end

local function lower(s)
    return ns.Text and ns.Text.lower(trim(s)) or trim(s):lower()
end

local function defaults()
    return ns.DEFAULT_SETTINGS
end

-- Block ------------------------------------------------------------------------------------------

-- A list item / value that can stand in the block (no separators, no brackets, one line, and no
-- ending that would read as a switch glued to the entry).
local function blockSafe(s)
    return not s:find("[;,{}\r\n]") and not s:find("%-[RNP]$")
end

local function emptyDiff()
    return { add = {}, remove = {} }
end

-- Difference of two word lists (case-insensitive): words added to and removed from `base`.
local function listDiff(cur, base)
    local d = emptyDiff()
    local inBase, inCur = {}, {}
    for _, w in ipairs(base or {}) do
        inBase[lower(w)] = true
    end
    for _, w in ipairs(cur or {}) do
        local k = lower(w)
        if k ~= "" and not inBase[k] and not inCur[k] then
            d.add[#d.add + 1] = trim(w)
        end
        inCur[k] = true
    end
    for _, w in ipairs(base or {}) do
        if not inCur[lower(w)] then
            d.remove[#d.remove + 1] = trim(w)
        end
    end
    return d
end

-- `base` with the words of a diff added / removed (a new table).
local function applyDiff(base, d)
    local out, seen, drop = {}, {}, {}
    for _, w in ipairs(d and d.remove or {}) do
        drop[lower(w)] = true
    end
    for _, w in ipairs(base or {}) do
        local k = lower(w)
        if not drop[k] and not seen[k] then
            out[#out + 1] = w
            seen[k] = true
        end
    end
    for _, w in ipairs(d and d.add or {}) do
        local k = lower(w)
        if k ~= "" and not seen[k] then
            out[#out + 1] = w
            seen[k] = true
        end
    end
    return out
end

local function newSpec()
    local spec = { lists = {}, kw = {}, abbr = { roles = {}, professions = {} } }
    for _, letter in ipairs(LIST_ORDER) do
        spec.lists[letter] = emptyDiff()
    end
    for _, code in ipairs(ROLE_KW_ORDER) do
        spec.kw[ROLE_KW[code]] = emptyDiff()
    end
    return spec
end

-- Pattern of the settings <-> pattern in the block ("{main}" <-> "*").
local function patternToBlock(p)
    if p:find("*", 1, true) then
        return nil
    end
    local out = p:gsub("{main}", "*")
    return out
end
local function patternFromBlock(p)
    return (p:gsub("%*", "{main}"))
end

-- Are dungeon roles read from the public note?
function GS.PublicRolesOn(s)
    for _, src in ipairs(s.dungeonRoleSources or defaults().dungeonRoleSources) do
        if src.key == "public" then
            return src.on ~= false
        end
    end
    return true
end

-- Block content (spec) for settings: everything the member view needs that differs from the
-- defaults. Returns spec, skipped (values that cannot stand in the block: { what, value }).
function GS.SpecFromSettings(s)
    local def = defaults()
    local spec, skipped = newSpec(), {}
    if s.groupMinLevel and s.groupMinLevel ~= def.groupMinLevel and DIGIT_BY_LEVEL[s.groupMinLevel] then
        spec.g = s.groupMinLevel
    end
    spec.noRank = (s.twinkByRank == false) or nil
    spec.noNote = (s.twinkByNote == false) or nil
    spec.noPublic = (not GS.PublicRolesOn(s)) or nil
    -- the spec keeps the settings form ({main}); only the block text uses "*"
    local function keep(list, what, convert)
        local out = {}
        for _, w in ipairs(list) do
            local v = convert and convert(w) or w
            if v and blockSafe(v) then
                out[#out + 1] = w
            else
                skipped[#skipped + 1] = { what = what, value = w }
            end
        end
        return out
    end
    for _, letter in ipairs(LIST_ORDER) do
        local key = LIST_KEYS[letter]
        local d = listDiff(s[key], def[key])
        local convert = (letter == "p") and patternToBlock or nil
        spec.lists[letter] = { add = keep(d.add, letter, convert), remove = keep(d.remove, letter, convert) }
    end
    for _, code in ipairs(ROLE_KW_ORDER) do
        local role = ROLE_KW[code]
        local d = listDiff(s.dungeonRoleKeywords and s.dungeonRoleKeywords[role], def.dungeonRoleKeywords[role])
        spec.kw[role] = { add = keep(d.add, "k" .. code), remove = keep(d.remove, "k" .. code) }
    end
    local abbr = s.abbreviations or {}
    for _, code in ipairs(ROLE_ABBR_ORDER) do
        local role = ROLE_ABBR[code]
        local v = trim(abbr.roles and abbr.roles[role])
        if v ~= trim(def.abbreviations.roles[role]) then
            if blockSafe(v) and not v:find("=", 1, true) then
                spec.abbr.roles[role] = v
            else
                skipped[#skipped + 1] = { what = "a" .. code, value = v }
            end
        end
    end
    for _, code in ipairs(PROF_ORDER) do
        local p = PROF_CODES[code]
        local v = trim(abbr.professions and abbr.professions[p])
        if v ~= trim(def.abbreviations.professions[p]) then
            if blockSafe(v) and not v:find("=", 1, true) then
                spec.abbr.professions[p] = v
            else
                skipped[#skipped + 1] = { what = "a" .. code, value = v }
            end
        end
    end
    return spec, skipped
end

-- The block text of a spec (canonical: same spec -> same text). Without entries: "TGR={}".
function GS.EncodeSpec(spec)
    local parts = {}
    if spec.g and DIGIT_BY_LEVEL[spec.g] then
        parts[#parts + 1] = "g" .. DIGIT_BY_LEVEL[spec.g]
    end
    if spec.noRank then
        parts[#parts + 1] = "-R"
    end
    if spec.noNote then
        parts[#parts + 1] = "-N"
    end
    if spec.noPublic then
        parts[#parts + 1] = "-P"
    end
    local function diff(prefix, d, convert)
        for _, sign in ipairs({ "+", "-" }) do
            local items = {}
            for _, w in ipairs(d and ((sign == "+") and d.add or d.remove) or {}) do
                items[#items + 1] = convert and convert(w) or w
            end
            if #items > 0 then
                parts[#parts + 1] = prefix .. sign .. table.concat(items, ",")
            end
        end
    end
    for _, letter in ipairs(LIST_ORDER) do
        diff(letter, spec.lists[letter], (letter == "p") and patternToBlock or nil)
    end
    for _, code in ipairs(ROLE_KW_ORDER) do
        diff("k" .. code, spec.kw[ROLE_KW[code]])
    end
    local pairs_ = {}
    for _, code in ipairs(ROLE_ABBR_ORDER) do
        local v = spec.abbr.roles[ROLE_ABBR[code]]
        if v then
            pairs_[#pairs_ + 1] = code .. "=" .. v
        end
    end
    for _, code in ipairs(PROF_ORDER) do
        local v = spec.abbr.professions[PROF_CODES[code]]
        if v then
            pairs_[#pairs_ + 1] = code .. "=" .. v
        end
    end
    if #pairs_ > 0 then
        parts[#parts + 1] = "a" .. table.concat(pairs_, ",")
    end
    return "TGR={" .. table.concat(parts, ";") .. "}"
end

local function splitItems(s)
    local out = {}
    for item in (s .. ","):gmatch("([^,]*),") do
        item = trim(item)
        if item ~= "" then
            out[#out + 1] = item
        end
    end
    return out
end

-- Does an entry (without switches) carry a value? Only then can switches be glued to its end.
local function hasValue(body)
    local key = body:sub(1, 1):lower()
    if key == "g" then
        return body:match("^.%s*%d$") ~= nil
    elseif LIST_KEYS[key] then
        return body:match("^.[+-].*[^,%s+-]$") ~= nil
    elseif key == "k" then
        return body:match("^..[+-].*[^,%s+-]$") ~= nil
    elseif key == "a" then
        return body:find("=", 1, true) ~= nil
    end
    return false
end

-- Split switches glued to the end of an entry: "r+Vertretung-P" -> "r+Vertretung", { "P" };
-- "g2-R-P" -> "g2", { "R", "P" }; "-R-P" -> "", { "R", "P" }. Switches are only split off when what
-- stays in front is a complete entry ("r-P" removes the rank "P").
local function splitGlued(entry)
    local best, bestFlags
    local body, flags = entry, {}
    while true do
        local rest, flag = body:match("^(.-)%s*%-([RNP])$")
        if not rest then
            break
        end
        body = rest
        table.insert(flags, 1, flag)
        if body == "" or hasValue(body) then
            best, bestFlags = body, { unpack(flags) }
        end
    end
    if best then
        return best, bestFlags
    end
    return entry, {}
end

-- Parse the content of a block (the text between the brackets). Returns spec, warnings (entries
-- skipped).
function GS.ParseBlock(content)
    local spec, warnings = newSpec(), {}
    local function setFlag(flag)
        if flag == "R" then
            spec.noRank = true
        elseif flag == "N" then
            spec.noNote = true
        elseif flag == "P" then
            spec.noPublic = true
        else
            return false
        end
        return true
    end
    local function addTo(d, sign, items, convert)
        local list = (sign == "+") and d.add or d.remove
        for _, w in ipairs(items) do
            list[#list + 1] = convert and convert(w) or w
        end
    end
    for entry in ((content or "") .. ";"):gmatch("([^;]*);") do
        local glued
        entry, glued = splitGlued(trim(entry))
        for _, flag in ipairs(glued) do
            setFlag(flag)
        end
        local ok = true
        if entry == "" then
            -- skip
        elseif entry:sub(1, 1) == "-" then
            ok = setFlag(trim(entry:sub(2)):upper())
        else
            local key = entry:sub(1, 1):lower()
            if key == "g" then
                local level = LEVEL_BY_DIGIT[trim(entry:sub(2))]
                if level then
                    spec.g = level
                else
                    ok = false
                end
            elseif LIST_KEYS[key] then
                local sign = entry:sub(2, 2)
                if sign == "+" or sign == "-" then
                    addTo(spec.lists[key], sign, splitItems(entry:sub(3)), (key == "p") and patternFromBlock or nil)
                else
                    ok = false
                end
            elseif key == "k" then
                local role = ROLE_KW[entry:sub(2, 2):upper()]
                local sign = entry:sub(3, 3)
                if role and (sign == "+" or sign == "-") then
                    addTo(spec.kw[role], sign, splitItems(entry:sub(4)))
                else
                    ok = false
                end
            elseif key == "a" then
                for item in (entry:sub(2) .. ","):gmatch("([^,]*),") do
                    local code, value = item:match("^%s*(%w+)%s*=(.*)$")
                    code = code and code:upper()
                    if code and ROLE_ABBR[code] then
                        spec.abbr.roles[ROLE_ABBR[code]] = trim(value)
                    elseif code and PROF_CODES[code] then
                        spec.abbr.professions[PROF_CODES[code]] = trim(value)
                    elseif trim(item) ~= "" then
                        warnings[#warnings + 1] = trim(item)
                    end
                end
            else
                ok = false
            end
        end
        if not ok then
            warnings[#warnings + 1] = entry
        end
    end
    return spec, warnings
end

-- All blocks in a text: { { version, content, s, e } } sorted by position (s/e = byte range of
-- "TGR={...}"). "TGR" must not be the end of a longer word.
function GS.FindBlocks(text)
    text = (text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    local found = {}
    local pos = 1
    while true do
        local s, e, ver, content = text:find("%f[%w][Tt][Gg][Rr](%d*)%s*=%s*{([^{}]*)}", pos)
        if not s then
            break
        end
        found[#found + 1] = { version = tonumber(ver) or 1, content = trim(content), s = s, e = e }
        pos = e + 1
    end
    return found
end

-- The first block of a text (or nil) and the number of blocks.
function GS.FindBlock(text)
    local all = GS.FindBlocks(text)
    return all[1], #all
end

-- The text without any block; a line that only held the block goes with it, trailing spaces and
-- empty lines at the end are removed.
function GS.StripBlocks(text)
    text = (text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    local all = GS.FindBlocks(text)
    for i = #all, 1, -1 do
        local b = all[i]
        local before, after = text:sub(1, b.s - 1), text:sub(b.e + 1)
        local aloneBefore = before == "" or before:match("\n[ \t]*$") or before:match("^[ \t]*$")
        local aloneAfter = after:match("^[ \t]*\n") or after:match("^[ \t]*$")
        if aloneBefore and aloneAfter then
            -- the block was alone on its line: remove the whole line
            before = before:gsub("[ \t]*$", "")
            after = after:gsub("^[ \t]*\n?", "", 1)
        elseif before:match(" $") then
            -- one space next to the block goes with it
            before = before:sub(1, -2)
        elseif after:match("^ ") then
            after = after:sub(2)
        end
        text = before .. after
    end
    text = text:gsub("[ \t]+\n", "\n"):gsub("\n\n\n+", "\n\n")
    return (text:gsub("%s+$", ""))
end

-- New guild info: the current text without old blocks, the block appended as the last line.
function GS.ComposeInfo(current, block)
    local base = GS.StripBlocks(current)
    if base == "" then
        return block
    end
    return base .. "\n" .. block
end

-- Settings with a block applied: the member view settings are set to the defaults plus the
-- changes of the block (a setting the block does not name goes back to the default).
function GS.ApplySpec(s, spec)
    local def = defaults()
    s.groupMinLevel = spec.g or def.groupMinLevel
    s.twinkByRank = (not spec.noRank) and def.twinkByRank or false
    s.twinkByNote = (not spec.noNote) and def.twinkByNote or false
    -- the member view reads dungeon roles only from the public note: only that source is switched,
    -- the order of the sources stays as it is
    s.dungeonRoleSources = s.dungeonRoleSources or ns.Util.copy(def.dungeonRoleSources)
    local found = false
    for _, src in ipairs(s.dungeonRoleSources) do
        if src.key == "public" then
            src.on = not spec.noPublic
            found = true
        end
    end
    if not found then
        s.dungeonRoleSources[#s.dungeonRoleSources + 1] = { key = "public", on = not spec.noPublic }
    end
    for _, letter in ipairs(LIST_ORDER) do
        local key = LIST_KEYS[letter]
        s[key] = applyDiff(def[key], spec.lists[letter])
    end
    s.dungeonRoleKeywords = s.dungeonRoleKeywords or {}
    for _, code in ipairs(ROLE_KW_ORDER) do
        local role = ROLE_KW[code]
        s.dungeonRoleKeywords[role] = applyDiff(def.dungeonRoleKeywords[role], spec.kw[role])
    end
    s.abbreviations = s.abbreviations or {}
    s.abbreviations.roles = s.abbreviations.roles or {}
    s.abbreviations.professions = s.abbreviations.professions or {}
    for _, code in ipairs(ROLE_ABBR_ORDER) do
        local role = ROLE_ABBR[code]
        s.abbreviations.roles[role] = spec.abbr.roles[role] or def.abbreviations.roles[role]
    end
    for _, code in ipairs(PROF_ORDER) do
        local p = PROF_CODES[code]
        s.abbreviations.professions[p] = spec.abbr.professions[p] or def.abbreviations.professions[p]
    end
    return s
end

-- What applying a block would change: { { what, ... } } in display order.
--   { what = "group", old, new }      { what = "byRank" | "byNote", new = bool }
--   { what = "list", key = "r"|"p"|"w", add, remove }
--   { what = "keywords", role, add, remove }
--   { what = "abbrRole", role, old, new }   { what = "abbrProf", prof, old, new }
function GS.Changes(s, spec)
    local new = GS.ApplySpec(ns.Util.copy(s), spec)
    local out = {}
    if (s.groupMinLevel or "sure") ~= new.groupMinLevel then
        out[#out + 1] = { what = "group", old = s.groupMinLevel or "sure", new = new.groupMinLevel }
    end
    if (s.twinkByRank ~= false) ~= new.twinkByRank then
        out[#out + 1] = { what = "byRank", new = new.twinkByRank }
    end
    if (s.twinkByNote ~= false) ~= new.twinkByNote then
        out[#out + 1] = { what = "byNote", new = new.twinkByNote }
    end
    if GS.PublicRolesOn(s) ~= GS.PublicRolesOn(new) then
        out[#out + 1] = { what = "publicRoles", new = GS.PublicRolesOn(new) }
    end
    for _, letter in ipairs(LIST_ORDER) do
        local key = LIST_KEYS[letter]
        local d = listDiff(new[key], s[key])
        if #d.add > 0 or #d.remove > 0 then
            out[#out + 1] = { what = "list", key = letter, add = d.add, remove = d.remove }
        end
    end
    for _, code in ipairs(ROLE_KW_ORDER) do
        local role = ROLE_KW[code]
        local d = listDiff(new.dungeonRoleKeywords[role], s.dungeonRoleKeywords and s.dungeonRoleKeywords[role])
        if #d.add > 0 or #d.remove > 0 then
            out[#out + 1] = { what = "keywords", role = role, add = d.add, remove = d.remove }
        end
    end
    local abbr = s.abbreviations or {}
    for _, code in ipairs(ROLE_ABBR_ORDER) do
        local role = ROLE_ABBR[code]
        local old = trim(abbr.roles and abbr.roles[role])
        if old ~= trim(new.abbreviations.roles[role]) then
            out[#out + 1] = { what = "abbrRole", role = role, old = old, new = new.abbreviations.roles[role] }
        end
    end
    for _, code in ipairs(PROF_ORDER) do
        local p = PROF_CODES[code]
        local old = trim(abbr.professions and abbr.professions[p])
        if old ~= trim(new.abbreviations.professions[p]) then
            out[#out + 1] = { what = "abbrProf", prof = p, old = old, new = new.abbreviations.professions[p] }
        end
    end
    return out
end

-- Settings code (#TGRS1) -------------------------------------------------------------------------

-- Top-level settings: those members see as well, and those only the officer pages hold. The member
-- code carries the first group, the officer code both (officers agree on all settings before they
-- hand the member part to the guild). Everything else is personal and never shared.
GS.MEMBER_KEYS = {
    twinkByRank = true, twinkByNote = true, groupMinLevel = true, twinkRankNames = true,
    twinkPatterns = true, stopwords = true, dungeonRoleSources = true, dungeonRoleKeywords = true,
    abbreviations = true,
}
GS.OFFICER_ONLY_KEYS = {
    useNote = true, useOfficerNote = true, nameRule = true, thresholds = true, guestRoleNames = true,
    roleMapping = true, rankCheckMinStatus = true, acceptTwinkRanks = true, noteTemplates = true,
    noteCheckPublic = true, noteCheckOfficer = true, notesMinStatus = true,
}
GS.CODE_KEYS = { member = {}, officer = {} }
for k in pairs(GS.MEMBER_KEYS) do
    GS.CODE_KEYS.member[k] = true
    GS.CODE_KEYS.officer[k] = true
end
for k in pairs(GS.OFFICER_ONLY_KEYS) do
    GS.CODE_KEYS.officer[k] = true
end
local VERSION_OF = { member = GS.CODE_VERSION, officer = GS.OFFICER_CODE_VERSION }
local KIND_OF = { [GS.CODE_VERSION] = "member", [GS.OFFICER_CODE_VERSION] = "officer" }

local function kindOf(kind)
    return (kind == "officer") and "officer" or "member"
end

-- Is a setting path part of a code of this kind?
local function inCode(kind, path)
    return GS.CODE_KEYS[kind][path:match("^[^%.]+") or path] == true
end

-- Highest guild rank number a mapping may name.
local MAX_RANK = 10

-- Allowed values of text settings.
local ENUMS = {
    groupMinLevel = { sure = true, likely = true, unlikely = true },
    rankCheckMinStatus = { sure = true, likely = true, unlikely = true },
    notesMinStatus = { confirmed = true, sure = true, likely = true, unlikely = true },
    ["nameRule.order"] = { nick_main = true, main_nick = true, any = true },
}

local function esc(s)
    return (tostring(s or ""):gsub("[\\;,]", "\\%0"))
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do
        keys[#keys + 1] = k
    end
    table.sort(keys)
    return keys
end

local function isWordList(t)
    return type(t) == "table" and ns.Util.isList(t) and type(t[1]) == "string"
end

local function numberText(n)
    return (string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", ""))
end

-- True if the text looks like a member settings code / an officer settings code.
function GS.IsCode(text)
    return (text or ""):match("^%s*#%s*TGRS") ~= nil
end
function GS.IsOfficerCode(text)
    return (text or ""):match("^%s*#%s*TGRO") ~= nil
end

-- Create a settings code ("member" or "officer"). Returns text, number of settings lines.
function GS.Export(s, guildName, created, kind)
    kind = kindOf(kind)
    local lines = { "#" .. VERSION_OF[kind] .. ";" .. esc(created) .. ";" .. esc(guildName) }
    local function walk(path, def, cur)
        if path == "roleMapping" then
            local line = "RM"
            local map = type(cur) == "table" and cur or {}
            for _, role in ipairs(sortedKeys(map)) do
                line = line .. ";" .. esc(role) .. ";" .. tostring(map[role])
            end
            lines[#lines + 1] = line
        elseif path == "dungeonRoleSources" then
            local line = "RS"
            for _, src in ipairs(cur or def) do
                line = line .. ";" .. esc(src.key) .. ";" .. (src.on and "1" or "0")
            end
            lines[#lines + 1] = line
        elseif type(def) == "boolean" then
            local v = cur
            if type(v) ~= "boolean" then
                v = def
            end
            lines[#lines + 1] = "B;" .. path .. ";" .. (v and "1" or "0")
        elseif type(def) == "number" then
            lines[#lines + 1] = "N;" .. path .. ";" .. numberText(tonumber(cur) or def)
        elseif type(def) == "string" then
            lines[#lines + 1] = "S;" .. path .. ";" .. esc(type(cur) == "string" and cur or def)
        elseif isWordList(def) then
            local line = "L;" .. path
            for _, w in ipairs(type(cur) == "table" and cur or def) do
                line = line .. ";" .. esc(w)
            end
            lines[#lines + 1] = line
        elseif type(def) == "table" then
            for _, k in ipairs(sortedKeys(def)) do
                walk(path .. "." .. k, def[k], type(cur) == "table" and cur[k] or nil)
            end
        end
    end
    local def = defaults()
    for _, k in ipairs(sortedKeys(def)) do
        if GS.CODE_KEYS[kind][k] then
            walk(k, def[k], s[k])
        end
    end
    return table.concat(lines, "\n"), #lines - 1
end

-- Default value at a path (or nil) - also tells the type a line must have.
local function defaultAt(path)
    local v = defaults()
    for seg in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then
            return nil
        end
        v = v[seg]
    end
    return v
end

-- Parse a settings code of a kind ("member" or "officer"). Returns { ok, created, guild, values =
-- { [path] = value }, count, errors, warnings } with localization keys as messages (like
-- Import.parse).
function GS.Parse(text, kind)
    kind = kindOf(kind)
    local r = { ok = false, kind = kind, values = {}, count = 0, errors = {}, warnings = {} }
    local split = ns.Import.splitEscaped
    local headerSeen = false
    local function warn(lineNo, msg, detail)
        r.warnings[#r.warnings + 1] = { line = lineNo, msg = msg, detail = detail }
    end
    for lineNo, raw in ipairs(ns.Util.splitLines(text or "")) do
        local line = trim(raw)
        if line == "" or line:sub(1, 2) == "--" then
            -- skip
        elseif line:sub(1, 1) == "#" then
            local f = split(line:sub(2), ";")
            local version = trim(f[1] or "")
            if version ~= VERSION_OF[kind] then
                local other = KIND_OF[version]
                r.errors[#r.errors + 1] = { line = lineNo,
                    msg = other and ("GS_ERR_KIND_" .. other:upper()) or "IMPORT_ERR_VERSION", detail = version }
                return r
            end
            headerSeen = true
            r.created = trim(f[2] or "")
            r.guild = trim(f[3] or "")
        else
            local f = split(line, ";")
            local kind = trim(f[1] or ""):upper()
            local path = trim(f[2] or "")
            local def = defaultAt(path)
            local value, bad
            if kind == "RS" and not inCode(r.kind, "dungeonRoleSources") then
                bad = "GS_WARN_EXCLUDED"
            elseif kind == "RM" and not inCode(r.kind, "roleMapping") then
                bad = "GS_WARN_EXCLUDED"
            elseif kind == "RM" then
                local map = {}
                for i = 2, #f - 1, 2 do
                    local role, rank = trim(f[i]), tonumber(trim(f[i + 1]))
                    if role ~= "" and rank and rank >= 1 and rank <= MAX_RANK and rank == math.floor(rank) then
                        map[role] = rank
                    elseif role ~= "" then
                        warn(lineNo, "GS_WARN_VALUE", role)
                    end
                end
                path, value = "roleMapping", map
            elseif kind == "RS" then
                local list, seen = {}, {}
                local valid = {}
                for _, src in ipairs(defaults().dungeonRoleSources) do
                    valid[src.key] = true
                end
                for i = 2, #f - 1, 2 do
                    local key = trim(f[i])
                    if valid[key] and not seen[key] then
                        list[#list + 1] = { key = key, on = trim(f[i + 1]) == "1" }
                        seen[key] = true
                    end
                end
                -- sources missing in the code keep their default place at the end
                for _, src in ipairs(defaults().dungeonRoleSources) do
                    if not seen[src.key] then
                        list[#list + 1] = { key = src.key, on = src.on }
                    end
                end
                path, value = "dungeonRoleSources", list
            elseif def ~= nil and not inCode(r.kind, path) then
                bad = "GS_WARN_EXCLUDED"
            elseif def == nil then
                bad = "GS_WARN_UNKNOWN"
            elseif kind == "B" and type(def) == "boolean" then
                local v = trim(f[3] or "")
                if v == "1" or v == "0" then
                    value = (v == "1")
                else
                    bad = "GS_WARN_VALUE"
                end
            elseif kind == "N" and type(def) == "number" then
                value = tonumber(trim(f[3] or ""))
                if not value or value < 0 or value > 1 then
                    bad, value = "GS_WARN_VALUE", nil
                end
            elseif kind == "S" and type(def) == "string" then
                value = trim(f[3] or "")
                if ENUMS[path] and not ENUMS[path][value] then
                    bad, value = "GS_WARN_VALUE", nil
                end
            elseif kind == "L" and isWordList(def) then
                value = {}
                for i = 3, #f do
                    local w = trim(f[i])
                    if w ~= "" then
                        value[#value + 1] = w
                    end
                end
            else
                bad = "GS_WARN_UNKNOWN"
            end
            if bad then
                warn(lineNo, bad, path ~= "" and path or kind)
            elseif value ~= nil then
                if r.values[path] == nil then
                    r.count = r.count + 1
                end
                r.values[path] = value
            end
        end
    end
    if not headerSeen then
        r.errors[#r.errors + 1] = { line = 1, msg = "GS_ERR_NO_HEADER" }
        return r
    end
    if r.count == 0 then
        r.errors[#r.errors + 1] = { line = 0, msg = "GS_ERR_EMPTY" }
        return r
    end
    r.ok = true
    return r
end

local function getPath(s, path)
    local v = s
    for seg in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then
            return nil
        end
        v = v[seg]
    end
    return v
end

local function setPath(s, path, value)
    local t = s
    local segs = {}
    for seg in path:gmatch("[^%.]+") do
        segs[#segs + 1] = seg
    end
    for i = 1, #segs - 1 do
        if type(t[segs[i]]) ~= "table" then
            t[segs[i]] = {}
        end
        t = t[segs[i]]
    end
    t[segs[#segs]] = ns.Util.copy(value)
end

local function equal(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for k, v in pairs(a) do
        if not equal(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

-- Paths of a parsed code whose value differs from the settings (sorted).
function GS.CodeChanges(s, parsed)
    local out = {}
    for path, value in pairs(parsed.values or {}) do
        if not equal(getPath(s, path), value) then
            out[#out + 1] = path
        end
    end
    table.sort(out)
    return out
end

-- Apply a parsed code. Returns the number of changed settings.
function GS.ApplyCode(s, parsed)
    local changed = GS.CodeChanges(s, parsed)
    for _, path in ipairs(changed) do
        setPath(s, path, parsed.values[path])
    end
    return #changed
end
