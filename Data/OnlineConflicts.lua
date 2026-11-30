-- The Guild Registrar - online conflicts
--
-- A player can only play one character at a time. If two characters that the addon counts as the
-- same player (main and alts, including groups attached via the Discord account) are online at the
-- same time, the assignment is probably wrong. Such pairs are remembered per guild
-- (g.onlineConflicts) until they are resolved:
--   - automatically, as soon as the assignment no longer puts both characters into the same row
--     (or one of them left the guild), or
--   - by hand: an officer marks the pair as clarified (e.g. a second game account); it then stays
--     quiet until the characters are separated and grouped together again.

local _, ns = ...

local OC = {}
ns.OnlineConflicts = OC

local function pairKey(a, b)
    if a > b then
        a, b = b, a
    end
    return a .. "\n" .. b, a, b
end

-- Remember every pair of online characters that share a row. `online(c)` tells whether a
-- character is online. Returns true if a new conflict was found.
local function record(g, rows, online, now)
    local found = false
    for _, row in ipairs(rows) do
        if row.player and row.status ~= "ignored" then
            local list = {}
            for _, c in ipairs(ns.Advice.rowChars(row)) do
                if online(c) then
                    list[#list + 1] = c
                end
            end
            for i = 1, #list - 1 do
                for j = i + 1, #list do
                    local key, a, b = pairKey(list[i].fullName, list[j].fullName)
                    g.onlineConflicts = g.onlineConflicts or {}
                    local e = g.onlineConflicts[key]
                    if not e then
                        e = { a = a, b = b, first = now }
                        g.onlineConflicts[key] = e
                        found = true
                    end
                    e.last = now
                end
            end
        end
    end
    return found
end

--[[ After a comparison run (officer view, after Advice.evaluate): records the characters that are
online together, drops resolved conflicts and adds a row hint
{ code = "ONLINE_CONFLICT", a = name, b = name, first = time, last = time, key = key }
for every open one. Returns the number of rows that got their first hint this way. ]]
function OC.Evaluate(rows, g, now)
    now = now or time()
    record(g, rows, function(c)
        return c.online
    end, now)
    local list = g.onlineConflicts
    if not list then
        return 0
    end
    local rowOf, charOf = {}, {}
    for _, row in ipairs(rows) do
        for _, c in ipairs(ns.Advice.rowChars(row)) do
            rowOf[c.fullName], charOf[c.fullName] = row, c
        end
    end
    local added = 0
    for key, e in pairs(list) do
        local row = rowOf[e.a]
        if not row or rowOf[e.b] ~= row then
            list[key] = nil -- no longer the same player (or not in the guild any more)
        elseif not e.dismissed and row.status ~= "ignored" then
            row.advice = row.advice or {}
            row.advice[#row.advice + 1] = { code = "ONLINE_CONFLICT", a = charOf[e.a].name,
                b = charOf[e.b].name, first = e.first, last = e.last, key = key }
            if not row.hasAdvice then
                row.hasAdvice = true
                added = added + 1
            end
        end
    end
    if not next(list) then
        g.onlineConflicts = nil
    end
    return added
end

-- Between comparison runs: check the current online states against the last results (cheap, no
-- new comparison). Only characters that are online are needed, so the roster's "show offline"
-- setting does not matter. Returns true if a new conflict was found.
function OC.Scan(g, rows)
    if not g or not rows or not GetNumGuildMembers then
        return false
    end
    local online = {}
    for i = 1, GetNumGuildMembers() or 0 do
        local name, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(i)
        if name and isOnline then
            online[name] = true -- "Name-Realm", or "Name" on the own realm
        end
    end
    return record(g, rows, function(c)
        return online[c.fullName] or online[c.name] or false
    end, time())
end

-- Open conflicts of a row (for the context menu).
function OC.ForRow(row)
    local out = {}
    for _, e in ipairs(row.advice or {}) do
        if e.code == "ONLINE_CONFLICT" then
            out[#out + 1] = e
        end
    end
    return out
end

-- Mark a conflict as clarified (both characters really belong to the same player).
function OC.Dismiss(key)
    local g = ns.DB.Guild()
    local e = g and g.onlineConflicts and g.onlineConflicts[key]
    if e then
        e.dismissed = true
    end
end
