-- The Guild Registrar - dungeons of WoW: Forever with recommended levels
--
-- Key: activity id of the game's group finder. Levels, group size and ids are those of the client
-- table GroupFinderActivity (build 1.60.2.71567). The name comes from the running game (as in its
-- group finder, in its language), as do the levels if the client reports them; the values here are
-- the fallback. The English name is always passed along (tooltip).

local _, ns = ...

local Dungeons = {}
ns.Dungeons = Dungeons

-- [activity id] = { lowest level, highest level, group size, English name }
Dungeons.LIST = {
    [798] = { 13, 18, 5, "Ragefire Chasm" },
    [1984] = { 13, 20, 5, "Hall of Thanes" },
    [796] = { 15, 24, 5, "Wailing Caverns" },
    [1982] = { 15, 22, 5, "Ruins of Lordaeron" },
    [799] = { 17, 26, 5, "Deadmines" },
    [800] = { 20, 30, 5, "Shadowfang Keep" },
    [801] = { 24, 32, 5, "Blackfathom Deeps" },
    [802] = { 24, 32, 5, "Stormwind Stockades" },
    [1981] = { 26, 33, 5, "Excavation Site: Wetlands" },
    [1983] = { 28, 35, 5, "City of Dalaran" },
    [803] = { 29, 38, 5, "Gnomeregan" },
    [804] = { 29, 38, 5, "Razorfen Kraul" },
    [805] = { 30, 38, 5, "Scarlet Monastery - Graveyard" },
    [829] = { 33, 41, 5, "Scarlet Monastery - Library" },
    [1985] = { 35, 42, 5, "The Drowned City" },
    [827] = { 36, 44, 5, "Scarlet Monastery - Armory" },
    [806] = { 37, 46, 5, "Razorfen Downs" },
    [828] = { 38, 46, 5, "Scarlet Monastery - Cathedral" },
    [1986] = { 40, 47, 5, "Krol'dok Stronghold" },
    [807] = { 41, 51, 5, "Uldaman" },
    [808] = { 44, 54, 5, "Zul'Farrak" },
    [809] = { 46, 55, 5, "Maraudon" },
    [1980] = { 48, 55, 5, "Alcaz Prison" },
    [810] = { 50, 60, 5, "Sunken Temple" },
    [811] = { 52, 60, 5, "Blackrock Depths" },
    [813] = { 54, 60, 5, "Dire Maul (East)" },
    [812] = { 55, 60, 5, "Lower Blackrock Spire" },
    [1979] = { 55, 60, 5, "Blackmaw Hold" },
    [814] = { 56, 60, 5, "Dire Maul (West)" },
    [815] = { 56, 60, 5, "Dire Maul (North)" },
    [797] = { 58, 60, 5, "Scholomance" },
    [816] = { 58, 60, 5, "Stratholme (Main Gate)" },
    [1603] = { 58, 60, 5, "Stratholme (Service Gate)" },
    [1978] = { 58, 60, 5, "The Shaper's Terrace" },
    [837] = { 59, 60, 10, "Upper Blackrock Spire" },
}

local function positive(n)
    return type(n) == "number" and n > 0 and n or nil
end

-- Dungeons this player can use: { { id, name, english, min, max, size } }, by level. The game leaves out
-- dungeons of the other faction; if it reports nothing usable, all are listed.
function Dungeons.Available()
    local api = C_LFGList
    local known, anyKnown = {}, false
    if api and api.GetAvailableActivities then
        local ok, ids = pcall(api.GetAvailableActivities)
        for _, id in ipairs(ok and type(ids) == "table" and ids or {}) do
            if Dungeons.LIST[id] then
                known[id], anyKnown = true, true
            end
        end
    end
    local list = {}
    for id, d in pairs(Dungeons.LIST) do
        if known[id] or not anyKnown then
            local info
            if api and api.GetActivityInfoTable then
                local ok, t = pcall(api.GetActivityInfoTable, id)
                info = ok and type(t) == "table" and t or nil
            end
            local lo, hi = positive(info and info.minLevelSuggestion), positive(info and info.maxLevelSuggestion)
            if not (lo and hi and lo <= hi) then
                lo, hi = d[1], d[2]
            end
            local name = info and info.fullName
            list[#list + 1] = {
                id = id,
                name = (name and name ~= "") and name or d[4],
                english = d[4],
                min = lo,
                max = hi,
                size = d[3],
            }
        end
    end
    table.sort(list, function(a, b)
        if a.min ~= b.min then
            return a.min < b.min
        elseif a.max ~= b.max then
            return a.max < b.max
        end
        return a.id < b.id
    end)
    return list
end

return Dungeons
