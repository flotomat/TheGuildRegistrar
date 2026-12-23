-- The Guild Registrar - group guild characters into players (main + twinks) (pure Lua 5.1)
--
-- Input character (from Data/Roster.lua or demo data):
--   { name, fullName, realm, rank (1 = guild master), rankName, level, classFile, className,
--     note, officerNote, online, guid }
-- A character is a twink if
--   - its rank name is one of the configured twink ranks (settings.twinkByRank), or
--   - one of its notes matches a twink pattern (settings.twinkByNote).
-- Patterns are simple templates such as "twink von {main}" or plain keywords such as "twink".
-- Officer decisions override the detection:
--   decisions.twinkOf[charFullName] = mainFullName  -> twink of that main (c.manualTwink)
--   decisions.markedMain[charFullName] = true        -> never a twink (c.manualMain)
--   decisions.links[charFullName] = memberKey        -> fixed Discord account; a twink fixed to
--                                                       another account than its main is split off
-- c.detectedTwink / c.noteMainChar keep what the guild data says, so differences can be reported.
-- Characters are processed sorted by full name, so the result does not depend on the order in
-- which the game returns the roster (it changes e.g. when someone logs in).
--
-- Note references (members only see the public note, so everything they need is written there):
--   "#Tag"  on a main: a short name other characters can refer to ("#Wursti")
--   "@Ref"  on a twink: names its main by tag, first name, last name or full name ("@Wursti")
--           A tag wins over names: "@Silver" is the main with "#Silver", even if its twinks (or
--           others) are called "Silver ..." as well.
-- Character names may have a first and a last name ("Wurstinator Schlongdong"); every part counts.
-- Every link twink -> main gets a certainty level (c.linkLevel):
--   3 "sure"     @Ref or pattern ("twink von X") that hits exactly one character (tag or name
--                part), or a twink by rank without reference that leads to exactly one main:
--                  - a note word that is a name part of a main or its beginning (3+ letters:
--                    note "Flo" -> "Flotomat Derfläger"), or
--                  - a note word that only one main has in its note as well (the player's
--                    name: "Norman" on twink and main), or
--                  - a name part shared with exactly one main ("Hotte Bärnhard" -> "Hotte
--                    Wutbert").
--                Note words decide between several mains with the same name part ("Jenkins").
--                Words for dungeon roles and professions do not count.
--   2 "likely"   the same for a twink found by a note keyword only, or a reference that hits by
--                a unique prefix (4+ letters)
--   1 "unlikely" (no note grouping of its own; the setting then groups like "likely")
-- Links below settings.groupMinLevel are not applied (the character stays on its own: no
-- assignment is better than a wrong one). References that contradict each other (several hits,
-- different mains, a duplicate tag, tag and reference on one character) give no link at all;
-- c.noteConflict describes the problem for the officer hints.

local _, ns = ...

local Players = {}
ns.Players = Players

local Text = ns.Text

local MAGIC = "([%^%$%(%)%%%.%[%]%*%+%-%?])"
local CAPTURE = "([^%s,;/|%(%)%[%]:]+)"

-- Compile the configured templates once.
function Players.compilePatterns(templates)
    local compiled = { withMain = {}, keywords = {} }
    for _, tpl in ipairs(templates or {}) do
        local t = Text.lower(ns.Util.trim(tpl))
        if t ~= "" then
            if t:find("{main}", 1, true) then
                local pat = t:gsub(MAGIC, "%%%1")
                pat = pat:gsub("{main}", "\001")
                pat = pat:gsub("%s+", "%%s*")
                -- a function as replacement: the "%" of CAPTURE must stay as they are
                pat = pat:gsub("\001", function()
                    return CAPTURE
                end)
                if t:sub(1, 1):match("[%w]") then
                    pat = "%f[%w]" .. pat
                end
                compiled.withMain[#compiled.withMain + 1] = pat
            else
                local f = Text.forms(t)
                compiled.keywords[#compiled.keywords + 1] = f
            end
        end
    end
    return compiled
end

local function noteTexts(c, settings)
    local list = {}
    if settings.useNote and c.note and c.note ~= "" then
        list[#list + 1] = { text = c.note, source = "note" }
    end
    if settings.useOfficerNote and c.officerNote and c.officerNote ~= "" then
        list[#list + 1] = { text = c.officerNote, source = "officer" }
    end
    return list
end

-- Detect twink status and main references for a character.
local function inspectTwink(c, settings, patterns, twinkRankSet, stopset)
    local isTwink, refs = false, {}
    if settings.twinkByRank and c.rankName and twinkRankSet[Text.key(c.rankName)] then
        isTwink = true
        c.twinkReason = "rank"
    end
    if settings.twinkByNote then
        for _, nt in ipairs(noteTexts(c, settings)) do
            local low = Text.lower(nt.text)
            for _, pat in ipairs(patterns.withMain) do
                for cap in low:gmatch(pat) do
                    local f = Text.forms(cap)
                    if #f.a >= 2 and not (stopset[f.a] or stopset[f.g]) then
                        refs[#refs + 1] = cap
                        isTwink = true
                        c.twinkReason = c.twinkReason or "note"
                    end
                end
            end
            if #patterns.keywords > 0 then
                for _, tok in ipairs(Text.tokenize(nt.text, nil)) do
                    for _, kw in ipairs(patterns.keywords) do
                        if tok.forms.a == kw.a or tok.forms.g == kw.g then
                            isTwink = true
                            c.twinkReason = c.twinkReason or "note"
                        end
                    end
                end
            end
        end
    end
    return isTwink, refs
end

Players.LEVEL = { sure = 3, likely = 2, unlikely = 1 }
Players.LEVEL_NAME = { [1] = "unlikely", [2] = "likely", [3] = "sure" }

local MARK_CAPTURE = "[%s,;/|%(%)%[%]:]([#@])([^%s,;/|%(%)%[%]:#@]+)"

-- Tags ("#Wursti") and references ("@Wursti") in a note text: two lists of raw words.
function Players.parseMarkers(text)
    local tags, refs = {}, {}
    for mark, word in (" " .. tostring(text or "")):gmatch(MARK_CAPTURE) do
        if #Text.forms(word).a >= 2 then
            local list = (mark == "#") and tags or refs
            list[#list + 1] = word
        end
    end
    return tags, refs
end

-- Parts of a character name ("Wurstinator Schlongdong" -> { "Wurstinator", "Schlongdong" }).
function Players.nameParts(name)
    local parts = {}
    for w in tostring(name or ""):gmatch("%S+") do
        parts[#parts + 1] = w
    end
    return parts
end

local function addIndex(map, key, c)
    if not key or key == "" then
        return
    end
    local list = map[key]
    if not list then
        list = {}
        map[key] = list
    end
    for _, x in ipairs(list) do
        if x == c then
            return
        end
    end
    list[#list + 1] = c
end

-- Lookup tables over tags and name parts of all characters.
-- idx = { chars, names = { [key] = { chars } }, tags = { [key] = { chars } } }
function Players.buildIndex(chars)
    local idx = { chars = chars, names = {}, tags = {} }
    for _, c in ipairs(chars) do
        c.refKeys = {}
        local function both(map, raw)
            local f = Text.forms(raw)
            addIndex(map, f.a, c)
            addIndex(map, f.g, c)
            c.refKeys[#c.refKeys + 1] = f.a
            c.refKeys[#c.refKeys + 1] = f.g
        end
        both(idx.names, c.name)
        for _, part in ipairs(Players.nameParts(c.name)) do
            both(idx.names, part)
        end
        for _, tag in ipairs(c.tags or {}) do
            both(idx.tags, tag)
        end
    end
    return idx
end

-- Characters a reference word names (tag, else name part; without `exclude`). A tag is given on
-- purpose to be referred to, so name parts only count if nobody carries the word as tag.
-- Returns hits (list), exact (bool: false = found by a unique-prefix search, 4+ letters).
function Players.resolve(idx, word, exclude)
    local f = Text.forms(word)
    local hits, seen = {}, {}
    if #f.a < 2 then
        return hits, true
    end
    local function take(list)
        for _, c in ipairs(list or {}) do
            if c ~= exclude and not seen[c] then
                seen[c] = true
                hits[#hits + 1] = c
            end
        end
    end
    take(idx.tags[f.a])
    take(idx.tags[f.g])
    if #hits > 0 then
        return hits, true
    end
    take(idx.names[f.a])
    take(idx.names[f.g])
    if #hits > 0 or #f.a < 4 then
        return hits, true
    end
    for _, c in ipairs(idx.chars) do
        if c ~= exclude and not seen[c] then
            for _, k in ipairs(c.refKeys or {}) do
                if k:sub(1, #f.a) == f.a or k:sub(1, #f.g) == f.g then
                    seen[c] = true
                    hits[#hits + 1] = c
                    break
                end
            end
        end
    end
    return hits, false
end

local function contains(list, x)
    for _, y in ipairs(list or {}) do
        if y == x then
            return true
        end
    end
    return false
end

-- Resolve the references of a twink. Sets c.noteMainChar, c.noteLevel, c.noteConflict.
local function resolveRefs(c, idx)
    local targets, ambiguous = {}, {}
    for _, r in ipairs(c.twinkRefs or {}) do
        local hits, exact = Players.resolve(idx, r.word, c)
        if #hits == 1 then
            local level = exact and 3 or 2
            local t = hits[1]
            local known
            for _, e in ipairs(targets) do
                if e.char == t then
                    known = e
                end
            end
            if known then
                known.level = math.max(known.level, level)
            else
                targets[#targets + 1] = { char = t, level = level, word = r.word }
            end
        elseif #hits > 1 then
            ambiguous[#ambiguous + 1] = { word = r.word, hits = hits }
        end
    end
    local conflict
    if #targets > 1 then
        conflict = { code = "REF_CONFLICT", a = targets[1].char.name, b = targets[2].char.name }
    end
    for _, amb in ipairs(ambiguous) do
        if not conflict and not (#targets == 1 and contains(amb.hits, targets[1].char)) then
            local names = {}
            for i, h in ipairs(amb.hits) do
                if i <= 3 then
                    names[#names + 1] = h.name
                end
            end
            conflict = { code = "REF_AMBIGUOUS", a = amb.word, b = table.concat(names, ", ") }
        end
    end
    if not conflict and #c.tags > 0 and c.hasRefMarker then
        conflict = { code = "TAG_ON_ALT", a = c.tags[1] }
    end
    c.noteConflict = conflict
    if #targets == 1 then
        c.noteMainChar, c.noteLevel = targets[1].char, targets[1].level
    end
end

-- Mains whose name shares a part (first or last name) with the twink's name.
local function mainsByName(c, idx)
    local out, seen = {}, {}
    for _, part in ipairs(Players.nameParts(c.name)) do
        local f = Text.forms(part)
        if #f.a >= 2 then
            for _, key in ipairs({ f.a, f.g }) do
                for _, m in ipairs(idx.names[key] or {}) do
                    if m ~= c and not m.isTwink and not seen[m] then
                        seen[m] = true
                        out[#out + 1] = m
                    end
                end
            end
        end
    end
    return out
end

-- Mains a note word names: a name part (or tag) of a main, or the beginning of one (3+ letters).
-- Exact hits win over beginnings.
local function mainsByWord(c, idx, tok)
    local fa, fg = tok.forms.a, tok.forms.g
    local out, seen = {}, {}
    for _, key in ipairs({ fa, fg }) do
        for _, list in ipairs({ idx.names[key], idx.tags[key] }) do
            for _, m in ipairs(list or {}) do
                if m ~= c and not m.isTwink and not seen[m] then
                    seen[m] = true
                    out[#out + 1] = m
                end
            end
        end
    end
    if #out == 0 and #fa >= 3 then
        for _, m in ipairs(idx.chars) do
            if m ~= c and not m.isTwink then
                for _, k in ipairs(m.refKeys or {}) do
                    if k:sub(1, #fa) == fa or k:sub(1, #fg) == fg then
                        out[#out + 1] = m
                        break
                    end
                end
            end
        end
    end
    return out
end

-- Main of a twink without (usable) reference, from its notes and its name. Returns main or nil,
-- and a conflict { code, a, b } when the hints point to different mains.
--   1. note words that name a main (name part / beginning) or that only one main has in its note
--      as well (the player's name, "Norman"); a word that names several mains by name is a
--      conflict, a word several mains have in their notes says nothing
--   2. otherwise a name part shared with exactly one main
-- Note words decide when several mains share the name part ("Jenkins"); a name part that leads
-- to exactly one other main than the note words is a conflict.
local function guessMain(c, idx, skip, noteWords)
    local byNote, seen = {}, {}
    local conflict
    for _, tok in ipairs(c.noteTokens or {}) do
        if #tok.forms.a >= 2 and not skip(tok) then
            local named = mainsByWord(c, idx, tok)
            if #named > 1 then
                conflict = conflict or { code = "REF_CONFLICT", a = named[1].name, b = named[2].name }
            elseif #named == 1 then
                if not seen[named[1]] then
                    seen[named[1]] = true
                    byNote[#byNote + 1] = named[1]
                end
            elseif #tok.forms.a >= 3 then
                local shared = {}
                for _, key in ipairs({ tok.forms.a, tok.forms.g }) do
                    for _, m in ipairs(noteWords[key] or {}) do
                        if m ~= c and not shared[m] then
                            shared[m] = true
                            shared[#shared + 1] = m
                        end
                    end
                end
                if #shared == 1 and not seen[shared[1]] then
                    seen[shared[1]] = true
                    byNote[#byNote + 1] = shared[1]
                end
            end
        end
    end
    if #byNote > 1 then
        return nil, { code = "REF_CONFLICT", a = byNote[1].name, b = byNote[2].name }
    end
    if conflict then
        return nil, conflict
    end
    local byName = mainsByName(c, idx)
    if #byNote == 1 then
        if #byName == 1 and byName[1] ~= byNote[1] then
            return nil, { code = "REF_CONFLICT", a = byName[1].name, b = byNote[1].name }
        end
        return byNote[1]
    end
    if #byName == 1 then
        return byName[1]
    end
    return nil
end

-- Note words that never name a main: dungeon roles, professions, twink keywords.
local function wordSkipper(settings, patterns)
    local roles = ns.DungeonRoles and ns.DungeonRoles.BuildKeywords(ns.DungeonRoles.KeywordLists(settings)) or {}
    local profs = ns.Professions
        and ns.Professions.BuildKeywords(settings.abbreviations and settings.abbreviations.professions) or {}
    return function(tok)
        local f = Text.searchForms(tok.raw)
        for _, form in ipairs({ f.a, f.g }) do
            if roles[form] or profs[form] then
                return true
            end
        end
        for _, kw in ipairs(patterns.keywords) do
            if tok.forms.a == kw.a or tok.forms.g == kw.g then
                return true
            end
        end
        return false
    end
end

-- Build players from roster characters.
-- Returns list of players: { id, main = char, chars = {...}, twinks = {...}, orphan = bool }
-- and the lookup index (Players.buildIndex) of the characters.
function Players.build(roster, settings, decisions)
    local twinkOf = decisions and decisions.twinkOf or {}
    local markedMain = decisions and decisions.markedMain or {}
    local links = decisions and decisions.links or {}
    local minLevel = Players.LEVEL[settings.groupMinLevel or "sure"] or 3
    local chars = {}
    for i, c in ipairs(roster) do
        chars[i] = c
    end
    table.sort(chars, function(a, b)
        local ka, kb = a.fullName or a.name or "", b.fullName or b.name or ""
        if ka ~= kb then
            return ka < kb
        end
        return (a.index or 0) < (b.index or 0)
    end)
    local stopset = Text.wordSet(settings.stopwords)
    local twinkRankSet = Text.wordSet(settings.twinkRankNames)
    local patterns = Players.compilePatterns(settings.twinkPatterns)
    local skip = wordSkipper(settings, patterns)

    local byFull = {}
    for _, c in ipairs(chars) do
        c.forms = Text.forms(c.name)
        c.isTwink, c.twinkRefs, c.mainChar, c.twinkReason = false, nil, nil, nil
        c.detectedTwink, c.noteMainChar, c.manualTwink, c.manualMain, c.player = false, nil, nil, nil, nil
        c.splitByLink, c.linkLevel, c.noteLevel, c.noteConflict, c.tagConflict = nil, nil, nil, nil, nil
        c.tags, c.hasRefMarker = {}, false
        if c.fullName then
            byFull[c.fullName] = c
        end
        -- note tokens for matching; tags of the notes
        c.noteTokens = {}
        for _, nt in ipairs(noteTexts(c, settings)) do
            for _, tok in ipairs(Text.tokenize(nt.text, stopset)) do
                tok.source = nt.source
                c.noteTokens[#c.noteTokens + 1] = tok
            end
            for _, t in ipairs((Players.parseMarkers(nt.text))) do
                c.tags[#c.tags + 1] = t
            end
        end
    end
    local idx = Players.buildIndex(chars)

    for _, c in ipairs(chars) do
        local isTwink, refs = inspectTwink(c, settings, patterns, twinkRankSet, stopset)
        local list = {}
        for _, nt in ipairs(noteTexts(c, settings)) do
            local _, markers = Players.parseMarkers(nt.text)
            for _, w in ipairs(markers) do
                list[#list + 1] = { word = w, kind = "ref" }
                c.hasRefMarker = true
            end
        end
        for _, w in ipairs(refs) do
            list[#list + 1] = { word = w, kind = "pattern" }
        end
        if c.hasRefMarker then
            isTwink = true
            c.twinkReason = c.twinkReason or "note"
        end
        c.isTwink = isTwink
        c.twinkRefs = list
        c.detectedTwink = isTwink
        c.detectedReason = c.twinkReason
    end

    -- note words of the mains (for twinks that carry the same word, e.g. the player's name)
    local noteWords = {}
    for _, c in ipairs(chars) do
        if not c.isTwink then
            for _, tok in ipairs(c.noteTokens) do
                if #tok.forms.a >= 3 and not skip(tok) then
                    for _, key in ipairs({ tok.forms.a, tok.forms.g }) do
                        addIndex(noteWords, key, c)
                    end
                end
            end
        end
    end

    -- tags used twice or equal to the name of another character (not of a twink: nobody refers to
    -- a twink as main, and the own twinks often share the first name with their main)
    for _, c in ipairs(chars) do
        for _, tag in ipairs(c.tags) do
            local f = Text.forms(tag)
            for _, key in ipairs({ f.a, f.g }) do
                for _, other in ipairs(idx.tags[key] or {}) do
                    if other ~= c and not c.tagConflict then
                        c.tagConflict = { code = "TAG_DUPLICATE", a = tag, b = other.name }
                    end
                end
                for _, other in ipairs(idx.names[key] or {}) do
                    if other ~= c and not other.isTwink and not c.tagConflict then
                        c.tagConflict = { code = "TAG_CLASH", a = tag, b = other.name }
                    end
                end
            end
        end
    end

    -- resolve main characters (as the guild data says)
    for _, c in ipairs(chars) do
        if c.isTwink then
            if #c.twinkRefs > 0 then
                resolveRefs(c, idx)
            end
            -- no (usable) reference: own name and note words, only if they lead to exactly one
            -- main. An "@" that names nobody stays as it is (the twink says who its main is).
            if not c.noteMainChar and not c.noteConflict and not c.hasRefMarker then
                local m, conflict = guessMain(c, idx, skip, noteWords)
                if conflict then
                    c.noteConflict = conflict
                elseif m then
                    -- the twink rank backs it up ("die Rollen passen"); a note keyword alone is weaker
                    c.noteMainChar = m
                    c.noteLevel = (c.twinkReason == "rank") and 3 or 2
                end
            end
            if c.noteMainChar and not c.noteConflict and (c.noteLevel or 0) >= minLevel then
                c.mainChar = c.noteMainChar
                c.linkLevel = c.noteLevel
            end
        end
    end

    -- officer decisions
    for _, c in ipairs(chars) do
        local target = c.fullName and twinkOf[c.fullName] and byFull[twinkOf[c.fullName]]
        if markedMain[c.fullName or ""] then
            c.isTwink, c.mainChar, c.twinkReason, c.linkLevel = false, nil, nil, nil
            c.manualMain = true
        elseif target and target ~= c then
            c.isTwink = true
            c.mainChar = target
            c.twinkReason = c.twinkReason or "manual"
            c.manualTwink = true
            c.linkLevel = 4
        end
    end

    -- follow twink -> main links; on a cycle (A twink of B, B twink of A) the character stays on its own
    local function root(c)
        local cur, seen = c, { [c] = true }
        while cur.isTwink and cur.mainChar do
            if seen[cur.mainChar] then
                return c
            end
            cur = cur.mainChar
            seen[cur] = true
        end
        return cur
    end

    local players, byRoot = {}, {}
    local function playerFor(rootChar)
        local p = byRoot[rootChar]
        if not p then
            p = { id = rootChar.fullName or rootChar.name, main = rootChar, chars = { rootChar }, twinks = {}, orphan = rootChar.isTwink }
            byRoot[rootChar] = p
            players[#players + 1] = p
            rootChar.player = p
        end
        return p
    end

    for _, c in ipairs(chars) do
        if not c.isTwink then
            playerFor(c)
        end
    end
    for _, c in ipairs(chars) do
        if c.isTwink then
            local r = root(c)
            local link = c.fullName and links[c.fullName]
            if link and r ~= c and links[r.fullName or ""] ~= link then
                -- fixed to another Discord account than its main: a group of its own
                c.splitByLink = true
                playerFor(c)
            elseif r == c then
                playerFor(c)
            else
                local p = playerFor(r)
                p.chars[#p.chars + 1] = c
                p.twinks[#p.twinks + 1] = c
                c.player = p
            end
        end
    end
    return players, idx
end

-- What a guild member sees: the grouping from the public notes and ranks alone (no officer note,
-- no officer decisions, only sure links). Works on copies, the roster stays untouched.
-- Returns { [charFullName] = mainFullName }.
function Players.memberView(roster, settings)
    local copies = {}
    for i, c in ipairs(roster) do
        copies[i] = { name = c.name, fullName = c.fullName, realm = c.realm, rank = c.rank,
            rankName = c.rankName, note = c.note, officerNote = "", index = c.index }
    end
    local s = {}
    for k, v in pairs(settings) do
        s[k] = v
    end
    s.useNote, s.useOfficerNote, s.groupMinLevel = true, false, "sure"
    local players = Players.build(copies, s, nil)
    local out = {}
    for _, p in ipairs(players) do
        for _, c in ipairs(p.chars) do
            out[c.fullName or c.name] = p.main.fullName or p.main.name
        end
    end
    return out
end
