-- The Guild Registrar - what the officer should (probably) change (pure Lua 5.1)
--
-- Runs after Matcher.run and Ranks.evaluate. Adds
--   row.advice = { entries about the assignment / the Discord side }
--   c.advice   = { entries about a character in the guild (rank, notes, alt status) }
-- An entry is { code = "...", a = ..., b = ..., method = ... }. Texts are built by the UI
-- (locale keys ADV_<code> and ADV_SHORT_<code>), so this module stays free of game and UI code.

local _, ns = ...

local Advice = {}
ns.Advice = Advice

local Text, Util = ns.Text, ns.Util

Advice.NOTE_MAX_BYTES = 31

-- All characters shown with a row: the player's characters plus attached alt groups.
function Advice.rowChars(row)
    local list = {}
    if row.player then
        for _, c in ipairs(row.player.chars) do
            list[#list + 1] = c
        end
    end
    for _, ex in ipairs(row.extras or {}) do
        for _, c in ipairs(ex.player.chars) do
            list[#list + 1] = c
        end
    end
    return list
end

-- The main character a character belongs to in this row (for attached groups: the row's main).
local function mainOf(row, c)
    if row.player then
        return row.player.main
    end
    return c
end

-- Abbreviations of a list of keys ("M/R", "BB/Schmied"); empty abbreviations are left out.
local function abbreviate(keys, abbr)
    local parts = {}
    for _, k in ipairs(keys or {}) do
        local a = abbr and abbr[k]
        if a and Util.trim(a) ~= "" then
            parts[#parts + 1] = Util.trim(a)
        end
    end
    return parts
end

-- Tags and references in the public note -----------------------------------------------------
-- Advice.index is the lookup index (Players.buildIndex) of the last run.

local function utf8chars(s)
    local list = {}
    for ch in tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        list[#list + 1] = ch
    end
    return list
end

-- True if `word` names exactly `target` when read from the note of `from` (tag or name part).
local function namesOnly(word, target, from)
    local idx = Advice.index
    if not idx or not word or word == "" then
        return false
    end
    local hits, exact = ns.Players.resolve(idx, word, from)
    return exact and #hits == 1 and hits[1] == target
end
Advice.namesOnly = namesOnly

-- True if no character carries `word` as tag or name part (except `own`).
local function freeWord(word, own)
    local idx = Advice.index
    if not idx then
        return false
    end
    local f = Text.forms(word)
    for _, key in ipairs({ f.a, f.g }) do
        for _, map in ipairs({ idx.tags, idx.names }) do
            for _, c in ipairs(map[key] or {}) do
                if c ~= own then
                    return false
                end
            end
        end
    end
    return true
end

-- The Discord name written in the officer notes of a row (main first): the text after the part of
-- the main's officer template before {discord} ("DC: "), else after "DC:". Nil if none.
local function discordFromNotes(row, main, settings)
    local t = settings and settings.noteTemplates and settings.noteTemplates.mainOfficer or ""
    local lead = Util.trim(t:match("^(.-){discord}") or "")
    local leads = { Text.lower(lead ~= "" and lead or "DC:"), "dc:" }
    local chars = { main }
    for _, c in ipairs(Advice.rowChars(row)) do
        if c ~= main then
            chars[#chars + 1] = c
        end
    end
    for _, c in ipairs(chars) do
        local note = c.officerNote or ""
        local low = Text.lower(note)
        for _, l in ipairs(leads) do
            local i, j = low:find(l, 1, true)
            if i then
                local word = note:sub(j + 1):match("^%s*([%w\128-\255]+)")
                if word and #Text.forms(word).a >= 2 then
                    return word
                end
            end
        end
    end
    return nil
end

-- A new tag for a main. Order: the Discord name (officer note "DC: ...", else the imported Discord
-- name), then the parts of the character name - each time the shortest free beginning (at least 5
-- letters, or the whole word). If nothing is free: a beginning with a number added ("Wursti2", "Wursti3", ...).
function Advice.newTag(main, row, settings)
    local words = {}
    local dc = row and discordFromNotes(row, main, settings)
    if dc then
        words[#words + 1] = dc
    elseif row and row.member and row.member.analysis then
        for w in tostring(Text.nickname(row.member.analysis) or ""):gmatch("[%w\128-\255]+") do
            words[#words + 1] = w
        end
    end
    for _, part in ipairs(ns.Players.nameParts(main.name)) do
        words[#words + 1] = part
    end
    for _, w in ipairs(words) do
        local chars = utf8chars(w)
        for n = math.min(5, #chars), #chars do
            local prefix = table.concat(chars, "", 1, n)
            if #Text.forms(prefix).a >= 2 and freeWord(prefix, main) then
                return prefix
            end
        end
    end
    local first = words[1] and utf8chars(words[1]) or {}
    local base = table.concat(first, "", 1, math.min(6, #first))
    if #Text.forms(base).a < 2 then
        return nil
    end
    for i = 2, 99 do
        if freeWord(base .. i, main) then
            return base .. i
        end
    end
    return nil
end

-- The word a twink uses to name its main: the main's own tag, else a unique name part.
-- Nil if neither works (the main then needs a new tag).
local function plainRef(main, twink)
    for _, tag in ipairs(main.tags or {}) do
        if namesOnly(tag, main, twink) then
            return tag
        end
    end
    for _, part in ipairs(ns.Players.nameParts(main.name)) do
        if namesOnly(part, main, twink) then
            return part
        end
    end
    return nil
end

-- Tag of the row's main for its public note ("#Wursti"): its own tag, or a new one if one of its
-- twinks in this row cannot name it otherwise. "" if none is needed.
function Advice.tagFor(row, main)
    if main.tags and main.tags[1] then
        return "#" .. main.tags[1]
    end
    for _, c in ipairs(Advice.rowChars(row)) do
        if c ~= main and not plainRef(main, c) then
            local tag = Advice.newTag(main, row, Advice.settings)
            return tag and ("#" .. tag) or ""
        end
    end
    return ""
end

-- Reference of a twink to the row's main ("@Wursti").
function Advice.refFor(row, c, main)
    local word = plainRef(main, c)
    if not word then
        local tag = Advice.tagFor(row, main)
        word = tag ~= "" and tag:sub(2) or nil
    end
    return word and ("@" .. word) or ""
end

-- Values for the note templates. `settings` gives the abbreviations for {roles} and {professions}.
-- values._variants: shorter versions (fewer professions) used when the note gets too long.
function Advice.templateValues(row, c, settings)
    local m = row.member
    local main = mainOf(row, c)
    local abbr = settings and settings.abbreviations or {}
    local roles = abbreviate(ns.DungeonRoles.Named(c), abbr.roles)
    local profs = abbreviate(c.professions, abbr.professions)
    local isMain = (main == c)
    local values = {
        discord = m and m.display or "",
        nick = m and Text.nickname(m.analysis) or "",
        main = main and main.name or c.name,
        char = c.name,
        roles = table.concat(roles, "/"),
        professions = table.concat(profs, "/"),
        tag = isMain and Advice.tagFor(row, c) or "",
        ref = (not isMain and main) and Advice.refFor(row, c, main) or "",
        _main = main,
    }
    -- shorter variants: without secondary professions, then at most two professions, then none
    local primary, firstTwo = {}, {}
    for _, p in ipairs(c.professions or {}) do
        if not (ns.Professions and ns.Professions.SECONDARY[p]) then
            primary[#primary + 1] = p
        end
    end
    for i = 1, math.min(2, #primary) do
        firstTwo[i] = primary[i]
    end
    local variants = {}
    for _, list in ipairs({ primary, firstTwo, {} }) do
        local v = {}
        for k, x in pairs(values) do
            v[k] = x
        end
        v.professions = table.concat(abbreviate(list, abbr.professions), "/")
        variants[#variants + 1] = v
    end
    values._variants = variants
    return values, { roles = ns.DungeonRoles.Named(c), professions = c.professions or {} }
end

local function isAlt(row, c)
    return c ~= mainOf(row, c)
end
Advice.isAlt = isAlt

-- Template of a character for a note ("public" | "officer"), nil if empty or that note is switched off.
function Advice.template(row, c, settings, kind)
    local on = (kind == "officer") and settings.noteCheckOfficer or (kind == "public" and settings.noteCheckPublic)
    if not on then
        return nil
    end
    local key = (isAlt(row, c) and "twink" or "main") .. ((kind == "officer") and "Officer" or "Public")
    local template = settings.noteTemplates and settings.noteTemplates[key]
    if not template or Util.trim(template) == "" then
        return nil
    end
    return template
end

local function renderOne(template, values)
    local text = Util.trim((Util.format(template, values):gsub("%s+", " ")))
    -- separators next to an empty placeholder: at the start, at the end, or doubled
    local before
    repeat
        before = text
        text = text:gsub("^[|/,;%-]%s*", ""):gsub("%s*[|/,;%-]$", ""):gsub("([|/,;])%s*[|/,;]", "%1")
        text = Util.trim(text)
    until text == before
    return text
end

-- Fill a template: placeholders replaced, double spaces removed. Too long texts first drop
-- secondary professions, then professions beyond two, then all professions; only then they are
-- cut to the note limit (tag and reference come first, so they are kept).
function Advice.render(template, values)
    local text = renderOne(template, values)
    if #text <= Advice.NOTE_MAX_BYTES then
        return text
    end
    for _, v in ipairs(values._variants or {}) do
        text = renderOne(template, v)
        if #text <= Advice.NOTE_MAX_BYTES then
            return text
        end
    end
    return Util.utf8truncate(text, Advice.NOTE_MAX_BYTES)
end

-- Suggested note text for a character, shortened to the note limit. Without `kind` the officer note
-- is used if its template is on, otherwise the public note. Returns text, kind (nil if no template
-- or the text would be empty).
function Advice.suggestedNote(row, c, settings, kind)
    for _, k in ipairs(kind and { kind } or { "officer", "public" }) do
        local template = Advice.template(row, c, settings, k)
        if template then
            local text = Advice.render(template, (Advice.templateValues(row, c, settings)))
            if text ~= "" then
                return text, k
            end
        end
    end
    return nil
end

local function contains(hay, needle)
    local h, n = Text.key(hay or ""), Text.key(needle or "")
    return n ~= "" and h:find(n, 1, true) ~= nil
end

-- True if a note (`kind` of character `c`) fits its template: every filled placeholder value must
-- appear in the note. The Discord name may also appear as its nickname part; dungeon roles and
-- professions count if the note names them in any known spelling (not only the abbreviation).
-- Templates without placeholders must appear as a whole.
function Advice.noteFits(c, kind, template, values, lists, member)
    local note = (kind == "officer") and c.officerNote or c.note
    local anyPlaceholder = false
    for key in template:gmatch("{(%w+)}") do
        anyPlaceholder = true
        if key == "roles" or key == "professions" then
            local found = (key == "roles" and c.noteRoles or c.noteProfessions) or {}
            found = found[kind] or {}
            for _, item in ipairs(lists[key] or {}) do
                if not found[item] then
                    return false
                end
            end
        elseif key == "tag" then
            local v = values.tag
            if v and v ~= "" then
                local tags = ns.Players.parseMarkers(note)
                local ok = false
                for _, t in ipairs(tags) do
                    if Text.key(t) == Text.key(v) then
                        ok = true
                    end
                end
                if not ok then
                    return false
                end
            end
        elseif key == "ref" then
            local v = values.ref
            if v and v ~= "" then
                local _, refs = ns.Players.parseMarkers(note)
                local ok = false
                for _, r in ipairs(refs) do
                    if (values._main and namesOnly(r, values._main, c)) or Text.key(r) == Text.key(v) then
                        ok = true
                    end
                end
                if not ok then
                    return false
                end
            end
        elseif key == "discord" or key == "nick" then
            local v = values[key]
            if v and v ~= "" and not (contains(note, v) or contains(note, values.discord)
                or (member and contains(note, Text.nickname(member.analysis)))) then
                return false
            end
        else
            local v = values[key]
            if v and v ~= "" and not contains(note, v) then
                return false
            end
        end
    end
    if not anyPlaceholder then
        return contains(note, Advice.render(template, values))
    end
    return true
end

-- Players this (unassigned) player might be an alt of: the Discord member that matches it best
-- already has another player. Returns { { player, member, score } }, best first.
function Advice.altSuggestions(p, minScore)
    local list, seen = {}, {}
    for _, pc in ipairs(p.candidates or {}) do
        local other = pc.member.assigned
        if pc.score >= (minScore or 0) and other and other ~= p and not seen[other] and not pc.member.ignored then
            seen[other] = true
            list[#list + 1] = { player = other, member = pc.member, score = pc.score }
        end
    end
    return list
end

local function add(list, entry)
    list[#list + 1] = entry
end

-- Notes that name another Discord member than the one assigned.
local function checkNotesNameOthers(members)
    for _, m2 in ipairs(members or {}) do
        if not m2.ignored then
            for _, cand in ipairs(m2.candidates or {}) do
                local r = cand.noteReason
                local p = cand.player
                local owner = p.assigned or p.attachedTo
                if r and r.kind == "exact" and (r.value or 0) >= 0.8 and owner and owner ~= m2 then
                    -- skip if the note also names the assigned member
                    local ownerNamed = false
                    for _, oc in ipairs(owner.candidates or {}) do
                        if oc.player == p and oc.noteReason and oc.noteReason.kind == "exact" then
                            ownerNamed = true
                        end
                    end
                    if not ownerNamed then
                        for _, c in ipairs(p.chars) do
                            if c.name == r.char and c.advice then
                                add(c.advice, { code = "NOTE_OTHER", a = m2.display })
                            end
                        end
                    end
                end
            end
        end
    end
end

--[[
ctx = {
  settings  = guild settings,
  rankNames = { [rankNumber] = name },
  members   = res.members (from Matcher.run),
}
Returns the number of top-level rows that have at least one entry.
]]
function Advice.evaluate(rows, ctx)
    local s = ctx.settings
    Advice.index = ctx.index or Advice.index
    Advice.settings = s
    local memberView = ctx.memberView
    local th = s.thresholds
    local rankNames = ctx.rankNames or {}
    local twinkRankSet = Text.wordSet(s.twinkRankNames)
    local hasTwinkRank = false
    for _, name in pairs(rankNames) do
        if twinkRankSet[Text.key(name)] then
            hasTwinkRank = true
        end
    end
    local level = ns.Matcher.STATUS_LEVEL

    -- start with the hints of the dungeon roles (DungeonRoles.Evaluate runs before)
    for _, row in ipairs(rows) do
        row.advice = {}
        for _, e in ipairs(row.dungeonAdvice or {}) do
            add(row.advice, e)
        end
        for _, c in ipairs(Advice.rowChars(row)) do
            c.advice = {}
            for _, e in ipairs(c.dungeonAdvice or {}) do
                add(c.advice, e)
            end
        end
    end

    for _, row in ipairs(rows) do
        local m, p, fl = row.member, row.player, row.flags
        local ra = row.advice

        -- Discord side and assignment
        if fl.ruleFormat then
            add(ra, { code = "RULE_FORMAT" })
        end
        if fl.ruleReversed then
            add(ra, { code = "RULE_REVERSED" })
        end
        if fl.guestInGuild then
            add(ra, { code = "GUEST_IN_GUILD" })
        end
        if fl.confirmedMissing then
            add(ra, { code = "CONFIRMED_MISSING", a = fl.confirmedMissing })
        end
        if fl.linkMissing then
            add(ra, { code = "LINK_MISSING", a = fl.linkMissing })
        end
        if m and p and (row.status == "likely" or row.status == "unlikely") then
            add(ra, { code = "CONFIRM", a = p.main.name })
        end
        if row.side == "discordOnly" and row.status == "unassigned" then
            add(ra, { code = "NOT_IN_GUILD" })
        end
        if row.side == "wowOnly" and row.status == "unassigned" then
            local alts = Advice.altSuggestions(p, th.unlikely)
            local best
            for _, pc in ipairs(p.candidates or {}) do
                if not pc.member.assigned and not pc.member.ignored then
                    best = pc
                    break
                end
            end
            if alts[1] then
                add(ra, { code = "ALT_SUGGEST", a = alts[1].player.main.name, b = alts[1].member.display })
            elseif best then
                add(ra, { code = "ASSIGN_SUGGEST", a = best.member.display })
            elseif not p.orphan then
                add(ra, { code = "NOT_IN_DISCORD" })
            end
        end

        -- characters in the guild
        if p and row.status ~= "ignored" then
            -- rank
            if row.rank and row.rank.state == "mismatch" then
                for _, issue in ipairs(row.rank.issues) do
                    add(issue.char.advice, { code = "RANK", a = issue.actualName or "?",
                        b = rankNames[row.rank.expected] or ("#" .. tostring(row.rank.expected)) })
                end
            end
            -- what guild members see (public notes only) differs from this grouping: suggest notes
            local reliable = not m or (level[row.status] or 0) >= (level[s.notesMinStatus or "sure"] or 3)
            local memberHint = {}
            if memberView and reliable then
                for _, c in ipairs(Advice.rowChars(row)) do
                    local main = mainOf(row, c)
                    local seen = memberView[c.fullName or c.name]
                    local want = main.fullName or main.name
                    if seen and seen ~= want and not (c.noteConflict or c.tagConflict) then
                        memberHint[c] = true
                        local note = Advice.suggestedNote(row, c, s, "public")
                        add(c.advice, { code = (c == main) and "MEMBER_VIEW_MAIN" or "MEMBER_VIEW",
                            a = main.name, note = note })
                    end
                end
            end
            for _, c in ipairs(Advice.rowChars(row)) do
                local main = mainOf(row, c)
                -- references in the notes that contradict each other, tags used twice
                if c.noteConflict and not c.manualMain then
                    add(c.advice, { code = c.noteConflict.code, a = c.noteConflict.a, b = c.noteConflict.b })
                end
                if c.tagConflict then
                    add(c.advice, { code = c.tagConflict.code, a = c.tagConflict.a, b = c.tagConflict.b })
                end
                -- a reference that is too uncertain for the grouping setting
                if c.noteMainChar and not c.noteConflict and not c.linkLevel and not c.manualMain
                    and not memberHint[c] then
                    add(c.advice, { code = "LINK_BELOW", a = c.noteMainChar.name,
                        method = ns.Players.LEVEL_NAME[c.noteLevel or 1] })
                end
                -- character of an attached group: only the Discord name connects it to the main
                local attachedMain = c.player ~= p and c.player and c == c.player.main
                -- alt (or its main) only known to the addon: mark it in the game
                if (c.manualTwink or attachedMain) and main ~= c and (not c.detectedTwink or not c.noteMainChar)
                    and not memberHint[c] then
                    -- the note that names the main (officer note first)
                    local note
                    for _, kind in ipairs({ "officer", "public" }) do
                        local t = Advice.template(row, c, s, kind)
                        if not note and t and t:find("{main}", 1, true) then
                            note = Advice.suggestedNote(row, c, s, kind)
                        end
                    end
                    local byNote = s.twinkByNote and note ~= nil
                    local byRank = not c.detectedTwink and s.twinkByRank and hasTwinkRank
                    if byNote or byRank then
                        add(c.advice, { code = "ALT_MARK", a = main.name,
                            method = (byNote and byRank) and "both" or (byNote and "note" or "rank"),
                            note = note })
                    end
                end
                -- note names another main
                if c.manualTwink and c.noteMainChar and c.noteMainChar ~= c.mainChar then
                    add(c.advice, { code = "ALT_NOTE_WRONG", a = c.noteMainChar.name, b = c.mainChar and c.mainChar.name or "?" })
                end
                -- marked as main, but rank/note say alt
                if c.manualMain and c.detectedTwink then
                    add(c.advice, { code = "MAIN_MARK", method = c.detectedReason or "note" })
                end
                -- alt without a known main (attached alts get the ALT_MARK hint instead)
                if c.isTwink and not c.mainChar and c.player and c.player.orphan and c == c.player.main and c == main
                    and not c.noteMainChar and not c.noteConflict then
                    local ref = c.twinkRefs and c.twinkRefs[1]
                    add(c.advice, { code = "ORPHAN", a = ref and ref.word })
                end
                -- expected note texts (the officer note only if this rank may read it)
                if m and (level[row.status] or 0) >= 2 then
                    for _, kind in ipairs({ "officer", "public" }) do
                        local template = Advice.template(row, c, s, kind)
                        if template and (kind == "public" or ctx.canViewOfficer ~= false) then
                            local values, lists = Advice.templateValues(row, c, s)
                            local expected = Advice.render(template, values)
                            if expected ~= "" and not Advice.noteFits(c, kind, template, values, lists, m) then
                                add(c.advice, { code = "NOTE_EXPECTED", a = expected, method = kind })
                            end
                        end
                    end
                end
            end
        end
    end

    checkNotesNameOthers(ctx.members)

    local count = 0
    for _, row in ipairs(rows) do
        local any = #row.advice > 0
        for _, c in ipairs(Advice.rowChars(row)) do
            if #c.advice > 0 then
                any = true
            end
        end
        row.hasAdvice = any
        if any then
            count = count + 1
        end
    end
    return count
end
