-- The Guild Registrar - characters grouped by dungeon role, filtered by level (pure Lua 5.1)
--
-- Used by the role view in the guild window (UI/RolesView.lua). It takes the rows of the member
-- view (names, ranks and public notes only). A character with two roles is listed under both.

local _, ns = ...

local RoleView = {}
ns.RoleView = RoleView

-- Sections in display order; "none": characters without a known role.
RoleView.SECTIONS = { "tank", "heal", "melee", "ranged", "none" }

-- Level filter: "near" = own level +- near, "range" = from - to, "min" = from `min` on, "all".
RoleView.MODES = { "near", "range", "min", "all" }
RoleView.NEAR = 3
RoleView.LEVEL_MAX = 99 -- limit of the input fields, not the level cap of the game

-- Filters of a character that opens the view for the first time.
function RoleView.defaults(ownLevel)
    local own = ownLevel or 1
    return {
        mode = "near",
        near = RoleView.NEAR,
        from = math.max(1, own - RoleView.NEAR),
        to = own + RoleView.NEAR,
        min = own,
        online = true,
        folded = {}, -- [section] = true
        -- group suggestions (Matching/GroupFinder.lua)
        view = "roles", -- "roles" | "groups"
        withMe = true, -- one group with the own character; false: several groups from everybody
        myRole = "auto", -- "auto" (from the note) | "tank" | "heal" | "dd"
    }
end

-- Lowest and highest level of a filter (nil: no limit).
function RoleView.range(filter, ownLevel)
    if filter.mode == "near" then
        if not ownLevel then
            return nil, nil
        end
        return math.max(1, ownLevel - filter.near), ownLevel + filter.near
    elseif filter.mode == "range" then
        return math.min(filter.from, filter.to), math.max(filter.from, filter.to)
    elseif filter.mode == "min" then
        return filter.min, nil
    end
    return nil, nil
end

local function levelFits(level, lo, hi)
    if not lo and not hi then
        return true
    end
    return level ~= nil and (not lo or level >= lo) and (not hi or level <= hi)
end

-- Build the list. opts = { filter, ownLevel, ownGuid, hideOrphans }
-- Returns items, info:
--   items = { { kind = "section", role, count, folded }, { kind = "char", char, role, main, row, own } }
--   (main: the player's main character, nil if it is not known; own: a character of this player)
--   info = { chars, players, min, max }
function RoleView.build(rows, opts)
    local filter = opts.filter
    local lo, hi = RoleView.range(filter, opts.ownLevel)
    local bySection = {}
    for _, s in ipairs(RoleView.SECTIONS) do
        bySection[s] = {}
    end
    local info = { chars = 0, players = 0, min = lo, max = hi }
    for _, row in ipairs(rows or {}) do
        local player = row.player
        if player and not (player.orphan and opts.hideOrphans) then
            local chars = ns.Advice.rowChars(row)
            local own, any = false, false
            for _, c in ipairs(chars) do
                own = own or (opts.ownGuid ~= nil and c.guid == opts.ownGuid)
            end
            for _, c in ipairs(chars) do
                if (c.online or not filter.online) and levelFits(c.level, lo, hi) then
                    any = true
                    info.chars = info.chars + 1
                    local roles = c.dungeonRoles or {}
                    for _, role in ipairs(#roles > 0 and roles or { "none" }) do
                        local list = bySection[role]
                        list[#list + 1] = { kind = "char", char = c, role = role, row = row, own = own,
                            main = (not player.orphan) and player.main or nil }
                    end
                end
            end
            if any then
                info.players = info.players + 1
            end
        end
    end
    local items = {}
    for _, role in ipairs(RoleView.SECTIONS) do
        local list = bySection[role]
        -- online first, then the highest level, then the name
        table.sort(list, function(a, b)
            local x, y = a.char, b.char
            if (x.online and true or false) ~= (y.online and true or false) then
                return x.online and true or false
            end
            if (x.level or 0) ~= (y.level or 0) then
                return (x.level or 0) > (y.level or 0)
            end
            return (x.fullName or x.name) < (y.fullName or y.name)
        end)
        local folded = filter.folded[role] == true
        items[#items + 1] = { kind = "section", role = role, count = #list, folded = folded }
        if not folded then
            for _, it in ipairs(list) do
                items[#items + 1] = it
            end
        end
    end
    return items, info
end

return RoleView
