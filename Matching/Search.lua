-- The Guild Registrar - fuzzy full text search for the Comparison tab (pure Lua 5.1)
--
-- A query is split into words; a line matches if EVERY word is found in one of its fields.
-- A word is found
--   1. anywhere inside a field, also in the middle of a word (umlauts, accents and apostrophes
--      do not matter, see Text.searchForms),
--   2. in the field without spaces ("wurstinator" finds "Wurst Inator"),
--   3. with one typo (one letter wrong, missing, added or two letters swapped), starting at the
--      beginning of a word with the right first letter - words of 4 or more letters only, and only
--      if typo tolerance is on.
-- Time expressions ("1T", "> 1 Monat", see parseTime) are taken out of the query first; they
-- compare the last login of a character. Level ranges ("20-30", "> 40", see parseLevel) likewise.

local _, ns = ...

local Search = {}
ns.Search = Search

local find, sub, byte = string.find, string.sub, string.byte

Search.MIN_TYPO_LENGTH = 4

-- Words of a query: { { a = "...", g = "..." }, ... } (duplicates removed).
function Search.parse(query)
    local forms = ns.Text.searchForms(query)
    local words, seen = {}, {}
    local ga = {}
    for w in forms.g:gmatch("%S+") do
        ga[#ga + 1] = w
    end
    local i = 0
    for w in forms.a:gmatch("%S+") do
        i = i + 1
        local key = w .. "\001" .. (ga[i] or w)
        if not seen[key] then
            seen[key] = true
            words[#words + 1] = { a = w, g = ga[i] or w }
        end
    end
    return words
end

-- One searchable field. `key` names the column (for "found in"), `owner` is an optional
-- character the field belongs to. Returns nil for empty texts.
function Search.field(key, text, owner)
    if text == nil then
        return nil
    end
    local f = ns.Text.searchForms(text)
    if f.ca == "" then
        return nil
    end
    f.key, f.owner = key, owner
    return f
end

local function exactIn(field, w)
    if #w.a < 3 then
        -- very short words: only inside the spaced text (no matches across word borders)
        return find(field.a, w.a, 1, true) or find(field.g, w.g, 1, true)
    end
    return find(field.ca, w.a, 1, true) or find(field.cg, w.g, 1, true)
end

-- True if `needle` occurs in `hay` with at most one edit: substitution, insertion, deletion or
-- the swap of two neighbouring letters (approximate substring search, Sellers). `hay` is the
-- spaced text; a typo hit must start at the beginning of a word, otherwise short words would
-- match almost anything ("jens" -> "ens" in "namens").
local BIG = 99
local function nearIn(hay, needle)
    local m, n = #needle, #hay
    if m == 0 or n < m - 1 then
        return false
    end
    -- quick filter: at most one letter of the word may be missing from the field
    local missing = 0
    for i = 1, m do
        if not find(hay, sub(needle, i, i), 1, true) then
            missing = missing + 1
            if missing > 1 then
                return false
            end
        end
    end
    local prev2, prev, cur = nil, {}, {}
    prev[0] = 0
    for j = 1, n do
        prev[j] = (byte(hay, j) == 32) and 0 or BIG -- a match may only start after a space
    end
    for i = 1, m do
        local ni = byte(needle, i)
        local nim1 = i > 1 and byte(needle, i - 1) or nil
        -- the first letter must be right (no typo there: "tage" must not find "Magier")
        cur[0] = BIG
        for j = 1, n do
            local hj = byte(hay, j)
            if i == 1 then
                cur[j] = (ni == hj) and prev[j - 1] or BIG
            else
                local v = prev[j - 1] + ((ni == hj) and 0 or 1)
                local d = prev[j] + 1
                if d < v then
                    v = d
                end
                d = cur[j - 1] + 1
                if d < v then
                    v = d
                end
                -- swapped letters (not the first one)
                if i > 2 and j > 1 and ni == byte(hay, j - 1) and nim1 == hj then
                    d = prev2[j - 2] + 1
                    if d < v then
                        v = d
                    end
                end
                cur[j] = v
            end
        end
        prev2, prev, cur = prev, cur, prev2 or {}
    end
    for j = 0, n do
        if prev[j] <= 1 then
            return true
        end
    end
    return false
end
Search.nearIn = nearIn

local function nearField(field, w)
    if #w.a < Search.MIN_TYPO_LENGTH then
        return false
    end
    return nearIn(field.a, w.a) or (field.g ~= field.a or w.g ~= w.a) and nearIn(field.g, w.g)
end

-- Does a list of fields match all words?
--   typos  = allow one typo per word
--   detail = also return the fields that contain a word (exact hits; typo hits for words
--            without an exact hit)
-- Returns ok, hits (list of fields, only with detail).
function Search.match(fields, words, typos, detail)
    local hits = detail and {} or nil
    for _, w in ipairs(words) do
        local found = false
        for _, f in ipairs(fields) do
            if exactIn(f, w) then
                found = true
                if not detail then
                    break
                end
                hits[#hits + 1] = f
            end
        end
        if not found and typos then
            for _, f in ipairs(fields) do
                if nearField(f, w) then
                    found = true
                    if not detail then
                        break
                    end
                    hits[#hits + 1] = f
                end
            end
        end
        if not found then
            return false, hits
        end
    end
    return true, hits
end

-- Last login ------------------------------------------------------------------------------------
-- A character's last login as the game reports it: c.online, or c.lastOnline = { y, m, d, h }.
-- Only the largest unit is shown ("2M" for 2 months and 10 days); searches compare that shown
-- value, so "> 1 Monat" finds "2M" but not "1M".

Search.UNIT_HOURS = { h = 1, d = 24, w = 24 * 7, m = 30.44 * 24, y = 365 * 24 }

-- Unit and number shown for a character: "now", "lt1h", "h", "d", "m", "y" (nil if unknown).
function Search.lastOnlineUnit(c)
    if not c then
        return nil
    end
    if c.online then
        return "now", 0
    end
    local lo = c.lastOnline
    if not lo then
        return nil
    end
    if (lo.y or 0) > 0 then
        return "y", lo.y
    elseif (lo.m or 0) > 0 then
        return "m", lo.m
    elseif (lo.d or 0) > 0 then
        return "d", lo.d
    elseif (lo.h or 0) > 0 then
        return "h", lo.h
    end
    return "lt1h", 0
end

-- The shown value in hours (online 0, less than an hour 0.5); nil if unknown.
function Search.shownOfflineHours(c)
    local unit, n = Search.lastOnlineUnit(c)
    if not unit then
        return nil
    elseif unit == "now" then
        return 0
    elseif unit == "lt1h" then
        return 0.5
    end
    return n * Search.UNIT_HOURS[unit]
end

-- Unit words of both languages (lower case).
local TIME_UNITS = {}
for unit, words in pairs({
    h = { "h", "std", "stunde", "stunden", "hr", "hrs", "hour", "hours" },
    d = { "t", "tag", "tage", "tagen", "d", "day", "days" },
    w = { "w", "wo", "woche", "wochen", "wk", "week", "weeks" },
    m = { "m", "mo", "mon", "monat", "monate", "monaten", "month", "months" },
    y = { "j", "jahr", "jahre", "jahren", "y", "yr", "yrs", "year", "years" },
}) do
    for _, w in ipairs(words) do
        TIME_UNITS[w] = unit
    end
end

-- Time expressions in a query ("1T", "1 Tag", "> 1 Monat", "<=3d"): returns the conditions
-- { { op = "=" | "<" | ">" | "<=" | ">=", hours } } and the query without them.
function Search.parseTime(query)
    query = query or ""
    local conds = {}
    local out, pos = {}, 1
    while true do
        local s, e, op, np, num, word = query:find("([<>]?=?)%s*()(%d+)%s*(%a+)", pos)
        if not s then
            break
        end
        local unit = TIME_UNITS[word:lower()]
        -- the expression must stand on its own: no letter or digit right before it (before the
        -- operator, or before the number if there is none)
        local at = (op ~= "") and s or np
        local before = at > 1 and query:sub(at - 1, at - 1) or ""
        if unit and not before:find("[%w]") then
            out[#out + 1] = query:sub(pos, s - 1)
            if op == "" then
                op = "="
            end
            conds[#conds + 1] = { op = op, hours = tonumber(num) * Search.UNIT_HOURS[unit] }
            pos = e + 1
        else
            out[#out + 1] = query:sub(pos, e)
            pos = e + 1
        end
    end
    out[#out + 1] = query:sub(pos)
    return conds, table.concat(out, " ")
end

-- Does a character's shown last login meet all time conditions?
function Search.matchTime(c, conds)
    if not conds or #conds == 0 then
        return true
    end
    local v = Search.shownOfflineHours(c)
    if not v then
        return false
    end
    for _, cond in ipairs(conds) do
        local h, op = cond.hours, cond.op
        local ok
        if op == "=" then
            ok = math.abs(v - h) < 0.01
        elseif op == "<" then
            ok = v < h - 0.01
        elseif op == ">" then
            ok = v > h + 0.01
        elseif op == "<=" then
            ok = v <= h + 0.01
        else
            ok = v >= h - 0.01
        end
        if not ok then
            return false
        end
    end
    return true
end

-- Level -----------------------------------------------------------------------------------------

-- Level expressions in a query ("20-30", ">= 40", "=60"): returns the ranges { { min, max } } and the
-- query without them. Call it after parseTime ("> 20 days" is a time). A number alone stays a word.
function Search.parseLevel(query)
    local ranges = {}
    -- the expression must stand on its own ("2025-12-04" and "T20-30" are ordinary words)
    local rest = " " .. (query or ""):gsub("%s+", " ") .. " "
    rest = rest:gsub("%f[^%s](%d+) ?%- ?(%d+)%f[%s]", function(a, b)
        a, b = tonumber(a), tonumber(b)
        ranges[#ranges + 1] = { min = math.min(a, b), max = math.max(a, b) }
        return ""
    end)
    rest = rest:gsub("%f[^%s]([<>]?=?) ?(%d+)%f[%s]", function(op, n)
        n = tonumber(n)
        if op == "" then
            return nil
        end
        local r = { min = 0, max = math.huge }
        if op == "=" then
            r.min, r.max = n, n
        elseif op == "<" then
            r.max = n - 1
        elseif op == "<=" then
            r.max = n
        elseif op == ">" then
            r.min = n + 1
        else
            r.min = n
        end
        ranges[#ranges + 1] = r
        return ""
    end)
    return ranges, rest
end

-- Is a character's level inside all ranges?
function Search.matchLevel(c, ranges)
    for _, r in ipairs(ranges or {}) do
        local level = c and c.level
        if not level or level < r.min or level > r.max then
            return false
        end
    end
    return true
end

-- For tests: one text against a query.
function Search.matchText(text, query, typos)
    local f = Search.field("text", text)
    return Search.match(f and { f } or {}, Search.parse(query), typos ~= false) and true or false
end

return Search
