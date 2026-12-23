-- The Guild Registrar - suggests dungeons and groups from the guild roster (pure Lua 5.1)
--
-- For every dungeon that fits, the slots (tank, healer, damage) are filled from the characters that
-- pass the filters of the role view and are within the dungeon's levels. Every player (row) takes
-- part with one character only. As many slots as possible are filled: a character with two roles
-- moves to the other one if that makes room for somebody else. Without the player's own character
-- there can be several groups per dungeon at the same time; nobody is in two of them.

local _, ns = ...

local GF = {}
ns.GroupFinder = GF

GF.SLOT_ORDER = { "tank", "heal", "dd" }
GF.SLOTS = {
    [5] = { tank = 1, heal = 1, dd = 3 },
    [10] = { tank = 2, heal = 2, dd = 6 },
}
GF.MAX_NAMES = 5 -- names per list of alternatives
GF.MAX_GROUPS = 8 -- groups per dungeon (each has its own colour in UI/RolesView.lua)

-- What a character offers: { tank = rank, heal = rank, dd = rank }, dd kind ("melee"/"ranged"), and
-- whether the role is only the default of the class. rank 1 = first role of the note, 2 = second.
function GF.offers(c)
    local offers, ddKind = {}, nil
    for i, role in ipairs(c.dungeonRoles or {}) do
        if role == "melee" or role == "ranged" then
            offers.dd = offers.dd or i
            ddKind = ddKind or role
        else
            offers[role] = offers[role] or i
        end
    end
    return offers, ddKind, c.dungeonRoleSource == "class"
end

local function entryOf(c, row, main)
    local offers, ddKind, derived = GF.offers(c)
    return { char = c, row = row, main = main, offers = offers, ddKind = ddKind, derived = derived }
end

-- Lower is better: online, near the reference level, role from the note, first role of the note.
local function score(e, slot, ref)
    return (e.char.online and 0 or 1000) + math.abs((e.char.level or 0) - ref) + (e.derived and 0.5 or 0)
        + (e.offers[slot] - 1) * 0.25
end

-- Candidates of a slot: the best character of every player, best first. `skip`: rows left out.
local function candidates(pool, slot, ref, skip)
    local best = {}
    local function better(a, b)
        local x, y = score(a, slot, ref), score(b, slot, ref)
        if x ~= y then
            return x < y
        end
        return (a.char.fullName or a.char.name) < (b.char.fullName or b.char.name)
    end
    for _, e in ipairs(pool) do
        if e.offers[slot] and not (skip and skip[e.row]) and (not best[e.row] or better(e, best[e.row])) then
            best[e.row] = e
        end
    end
    local list = {}
    for _, e in pairs(best) do
        list[#list + 1] = e
    end
    table.sort(list, better)
    return list
end

-- A further group is worth showing if it is at least half full and has a tank or a healer.
local function worthShowing(group, size)
    local lead = false
    for _, m in ipairs(group.members) do
        lead = lead or (m.entry ~= nil and m.slot ~= "dd")
    end
    return lead and group.filled * 2 >= size
end

-- Fill up to maxGroups groups. `own` = { entry, slot } sits in its slot first (optional).
-- Returns { { members = { { slot, entry or nil } } in slot order, filled } }. Earlier groups come
-- first: a filled slot stays filled when further groups are added.
local function fill(size, pool, ref, own, maxGroups)
    local lists = {}
    for _, slot in ipairs(GF.SLOT_ORDER) do
        lists[slot] = candidates(pool, slot, ref, own and { [own.entry.row] = true })
    end
    -- bipartite matching (augmenting paths): slots on one side, players on the other
    local seat = {} -- [row] = member
    local function place(m, visited)
        -- somebody who is free first: nobody changes the role without need
        for _, e in ipairs(lists[m.slot]) do
            if not seat[e.row] and not visited[e.row] then
                seat[e.row], m.entry = m, e
                return true
            end
        end
        for _, e in ipairs(lists[m.slot]) do
            if not visited[e.row] then
                visited[e.row] = true
                if place(seat[e.row], visited) then
                    seat[e.row] = m
                    m.entry = e
                    return true
                end
            end
        end
        return false
    end
    local groups = {}
    for n = 1, maxGroups do
        local before = {} -- [member] = entry, to undo a group that is not worth showing
        for _, g in ipairs(groups) do
            for _, m in ipairs(g.members) do
                before[m] = m.entry
            end
        end
        local group = { members = {}, filled = 0 }
        for _, slot in ipairs(GF.SLOT_ORDER) do
            for _ = 1, GF.SLOTS[size][slot] do
                local m = { slot = slot }
                group.members[#group.members + 1] = m
                if n == 1 and own and own.slot == slot and not own.seated then
                    own.seated, m.entry = true, own.entry
                    group.filled = group.filled + 1
                elseif place(m, {}) then
                    group.filled = group.filled + 1
                end
            end
        end
        if n > 1 and not worthShowing(group, size) then
            for m, e in pairs(before) do
                m.entry = e
            end
            break
        end
        groups[n] = group
    end
    return groups
end

local function firstNames(list)
    local out = {}
    for i = 1, math.min(#list, GF.MAX_NAMES) do
        out[i] = list[i]
    end
    return out
end

-- Suggestions, best first.
-- opts = { dungeons, filter, ownLevel, ownGuid, ownChar, hideOrphans }
--   filter.withMe: every group contains the player's own character (ownChar if it is not in the
--   roster) and only dungeons for its level are listed; filter.myRole: "auto" | "tank" | "heal" | "dd"
--   withMe off: as many groups per dungeon as there are players for (GF.MAX_GROUPS)
-- Result: { { dungeon, size, complete = number of full groups,
--   groups = { { members = { { slot, entry, alternatives, offline } }, filled, missing = { slots } } } } }
function GF.suggest(rows, opts)
    local filter = opts.filter
    local lo, hi = ns.RoleView.range(filter, opts.ownLevel)
    local pool, offline, ownEntry = {}, {}, nil
    for _, row in ipairs(rows or {}) do
        local p = row.player
        if p then
            local chars, ownRow = ns.Advice.rowChars(row), false
            for _, c in ipairs(chars) do
                if opts.ownGuid ~= nil and c.guid == opts.ownGuid then
                    ownRow = true
                    ownEntry = entryOf(c, row, (not p.orphan) and p.main or nil)
                end
            end
            -- the player's other characters cannot join the own one
            if not (ownRow and filter.withMe) and not (p.orphan and opts.hideOrphans) then
                for _, c in ipairs(chars) do
                    if c.level and (not lo or c.level >= lo) and (not hi or c.level <= hi) then
                        local e = entryOf(c, row, (not p.orphan) and p.main or nil)
                        e.own = ownRow
                        local list = (c.online or not filter.online) and pool or offline
                        list[#list + 1] = e
                    end
                end
            end
        end
    end
    local ownSlots
    if filter.withMe then
        if not ownEntry and opts.ownChar then
            ownEntry = entryOf(opts.ownChar, {}, opts.ownChar)
        end
        if not ownEntry or not opts.ownLevel then
            return {}
        end
        ownEntry.own = true
        if filter.myRole and filter.myRole ~= "auto" then
            ownSlots = { filter.myRole }
        else
            ownSlots = {}
            for rank = 1, 2 do
                for _, slot in ipairs(GF.SLOT_ORDER) do
                    if ownEntry.offers[slot] == rank then
                        ownSlots[#ownSlots + 1] = slot
                    end
                end
            end
            if #ownSlots == 0 then
                ownSlots[1] = "dd" -- no role in the note: every class can do damage
            end
        end
    end

    local out = {}
    for _, d in ipairs(opts.dungeons) do
        local ref = filter.withMe and opts.ownLevel or (d.min + d.max) / 2
        if not filter.withMe or (opts.ownLevel >= d.min and opts.ownLevel <= d.max) then
            local function inRange(list)
                local r = {}
                for _, e in ipairs(list) do
                    if e.char.level >= d.min and e.char.level <= d.max then
                        r[#r + 1] = e
                    end
                end
                return r
            end
            local here, away = inRange(pool), inRange(offline)
            local groups
            if ownSlots then
                -- with two own roles: the one that gives the fuller group
                for _, slot in ipairs(ownSlots) do
                    local g = fill(d.size, here, ref, { entry = ownEntry, slot = slot }, 1)
                    if not groups or g[1].filled > groups[1].filled then
                        groups = g
                    end
                end
            else
                groups = fill(d.size, here, ref, nil, GF.MAX_GROUPS)
            end
            if filter.withMe or groups[1].filled >= 2 then
                local used, level, count, complete = {}, 0, 0, 0
                for _, g in ipairs(groups) do
                    g.missing = {}
                    for _, m in ipairs(g.members) do
                        if m.entry then
                            used[m.entry.row] = true
                            level = level + (m.entry.char.level or 0)
                            count = count + 1
                        else
                            g.missing[#g.missing + 1] = m.slot
                        end
                    end
                    complete = complete + (#g.missing == 0 and 1 or 0)
                end
                local others, gone = {}, {}
                for _, slot in ipairs(GF.SLOT_ORDER) do
                    others[slot] = firstNames(candidates(here, slot, ref, used))
                    gone[slot] = firstNames(candidates(away, slot, ref, used))
                end
                for _, g in ipairs(groups) do
                    for _, m in ipairs(g.members) do
                        m.alternatives, m.offline = others[m.slot], gone[m.slot]
                    end
                end
                local center = filter.withMe and opts.ownLevel or level / count
                out[#out + 1] = { dungeon = d, groups = groups, size = d.size, complete = complete,
                    distance = math.abs((d.min + d.max) / 2 - center) }
            end
        end
    end
    -- the most full groups first, then the fewest open slots, then the dungeon whose levels fit best
    table.sort(out, function(a, b)
        local x, y = #a.groups[1].missing, #b.groups[1].missing
        if a.complete ~= b.complete then
            return a.complete > b.complete
        elseif x ~= y then
            return x < y
        elseif #a.groups ~= #b.groups then
            return #a.groups > #b.groups
        elseif a.distance ~= b.distance then
            return a.distance < b.distance
        end
        return a.dungeon.id < b.dungeon.id
    end)
    return out
end

return GF
