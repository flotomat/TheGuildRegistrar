-- Addon tests outside the game. Call from the repository root: lua5.1 tools/tests/run.lua
-- Loads all files of the TOC in order into a stubbed WoW API and checks behaviour.

local stub = dofile("tools/tests/wow_stub.lua")
local ns = {}
for line in io.lines("TheGuildRegistrar.toc") do
    line = line:gsub("\r", "")
    if line:match("^%a.*%.lua$") then
        assert(loadfile((line:gsub("\\", "/"))))("TheGuildRegistrar", ns)
    end
end
ns.DB.Init()
stub.busy = function() return ns.state.running end

local failed, count = 0, 0
local function check(name, ok, detail)
    count = count + 1
    if not ok then
        failed = failed + 1
    end
    print((ok and "  ok    " or "  FAIL  ") .. name .. ((not ok and detail) and ("  -> " .. tostring(detail)) or ""))
end
local function eq(name, got, want)
    check(name, got == want, string.format("got %q, want %q", tostring(got), tostring(want)))
end
local function plain(s)
    return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Roster: names, whisper target, zone ----------------------------------------------------------
print("Roster")
local function member(name, zone, online)
    return { name, "Mitglied", 3, 20, "Magier", zone, "", "", online, 0, "MAGE", 0, 0, false, false, 0, "guid-" .. name }
end
local function readOne(name, realm)
    stub.realm, stub.roster = realm, { member(name, "Westfall", true) }
    return ns.Roster.Read()[1]
end
local c = readOne("Flotomat Test", "")
eq("no realm (Forever): whisper without '-'", ns.Roster.WhisperTarget(c), "Flotomat Test")
eq("no realm: key of the saved data unchanged", c.fullName, "Flotomat Test-")
eq("API name with trailing '-'", ns.Roster.WhisperTarget(readOne("Flotomat-", "")), "Flotomat")
eq("own realm", ns.Roster.WhisperTarget(readOne("Jens-Blackmoore", "Blackmoore")), "Jens")
eq("other realm", ns.Roster.WhisperTarget(readOne("Jens-Antonidas", "Blackmoore")), "Jens-Antonidas")
eq("zone is read", c.zone, "Westfall")
stub.realm, stub.roster = "", { member("Ohne Ort", "", false), member("Nil Ort", nil, false) }
local r = ns.Roster.Read()
check("empty / missing zone is nil", r[1].zone == nil and r[2].zone == nil)

-- Texts exist in both languages ------------------------------------------------------------------
print("Locales")
for _, key in ipairs({ "COL_ZONE", "ZONE_LAST", "ZONE_HEADER_TOOLTIP" }) do
    check(key, ns.Locales.enUS[key] and ns.Locales.deDE[key])
end
local missing = {}
for k in pairs(ns.Locales.deDE) do
    if ns.Locales.enUS[k] == nil then
        missing[#missing + 1] = k
    end
end
eq("deDE keys all exist in enUS", table.concat(missing, ","), "")

-- Member list ------------------------------------------------------------------------------------
print("Settings of older versions")
TheGuildRegistrarDB.ui.hiddenColumns = { member = { rank = true }, officer = { lastOnline = false } }
ns.DB.Init()
local h = ns.db.ui.hiddenColumns
check("location hidden by default in both views", h.member.zone == true and h.officer.zone == true)
check("own column choice is kept", h.member.rank == true and h.officer.lastOnline == false)
TheGuildRegistrarDB.ui.hiddenColumns = nil
ns.DB.Init()
h = ns.db.ui.hiddenColumns

local COL = { char = 4, notes = 8, rank = 9, zone = 10, hints = 11, lastOnline = 12 }
local function width(key)
    return ns.UI._resultLayout().w[COL[key]]
end
local function rowOf(f, name)
    for _, fr in ipairs(stub.frames) do
        if fr.cols and fr.data and fr:IsShown() and plain(fr.cols[COL.char]:GetText()):find(name, 1, true) then
            return fr
        end
    end
end

ns.Engine.SetDemo(true)
ns.UI.Show("results")
stub.pump()
local f = ns.UI.tabFrames.results
f.list:SetSize(1100, 800)

for _, compact in ipairs({ false, true }) do
    local view = compact and "member view" or "officer view"
    print("Member list, " .. view)
    local hidden = compact and h.member or h.officer
    f:SetSize(compact and 900 or 1100, 800)
    f.SetCompact(compact)
    f.Update()
    check("list is filled", #f.rows > 10, #f.rows)
    eq("location hidden at first", width("zone"), 0)
    local before = width("char") + width("notes") + width("rank")
    hidden.zone = false
    f.modeKey = nil
    f.Update()
    check("location shown after switching on", width("zone") >= 80, width("zone"))
    check("other columns make room", width("char") + width("notes") + width("rank") < before)
    local layout, total = ns.UI._resultLayout(), 0
    for _, w in ipairs(layout.w) do
        total = total + w
    end
    check("columns fit into the list", total <= (compact and 900 or 1100), total)
    local row = rowOf(f, "Wurstinator")
    check("row found", row)
    if row then
        eq("online: location in normal colour", row.cols[COL.zone]:GetText(), "Sturmwind")
        row._scripts.OnEnter(row)
        check("tooltip has the location", table.concat(stub.tooltip, "\n"):find("Ort: Sturmwind", 1, true),
            table.concat(stub.tooltip, "\n"))
        local menu
        local open = ns.Menu.Open
        ns.Menu.Open = function(items) menu = items end
        ns.UI.OpenResultMenu(row.data, row.data.player.main, false, "rank")
        ns.Menu.Open = open
        stub.tells = {}
        for _, it in ipairs(menu) do
            if it.text:find(ns.L.MENU_WHISPER, 1, true) then
                row.data.player.main.realm = "" -- as in WoW: Forever
                it.func()
            end
        end
        eq("menu whispers to the plain name", stub.tells[1], "Wurstinator")
    end
    local off = rowOf(f, "Rüdiger")
    check("offline: location in grey", off and off.cols[COL.zone]:GetText():find("^|cff888888"))
    local fl = compact and ns.db.ui.memberFilters or ns.db.ui.filters
    for _, asc in ipairs({ true, false }) do
        fl.sortKey, fl.sortAsc = "zone", asc
        f.Update()
        local ok, last = true, nil
        for _, pr in ipairs(f.parentRows) do
            local z = pr.player and ns.Text.key(pr.player.main.zone) or "~"
            if last and ((asc and z < last) or (not asc and z > last)) then
                ok = false
            end
            last = z
        end
        check("sort by location " .. (asc and "up" or "down"), ok)
    end
    fl.search = "tanaris"
    f.Update()
    local hits, okAll = 0, true
    for _, it in ipairs(f.rows) do
        local ch = it.kind == "child" and it.char or (it.player and it.player.main)
        if ch and ch.zone == "Tanaris" then
            hits = hits + 1
        end
    end
    check("search finds the location", hits > 0, hits)
    fl.search = ""
    fl.sortKey, fl.sortAsc = compact and "char" or "status", true
    -- every width: nothing overlaps, no error
    if compact then
        for w = 300, 1200, 50 do
            f:SetSize(w, 800)
            f.modeKey = nil
            f.Update()
            local sum = 0
            for _, cw in ipairs(ns.UI._resultLayout().w) do
                sum = sum + cw
            end
            okAll = okAll and sum <= math.max(w, 320)
        end
        check("columns fit at every window width", okAll)
    end
end

-- Tags and references ("#Silver" / "@Silver") --------------------------------------------------
print("Tags and references")
do
    local settings = ns.DB.Guild().settings
    local function group(list)
        local roster = {}
        for i, e in ipairs(list) do
            roster[i] = { name = e[1], fullName = e[1] .. "-", rank = 5, rankName = e[2], note = e[3],
                officerNote = "", index = i }
        end
        local view = ns.Players.memberView(roster, settings)
        ns.Players.build(roster, settings, {})
        local byName = {}
        for _, x in ipairs(roster) do
            byName[x.name] = x
        end
        return view, byName
    end
    -- the main's tag is also the first name of all her characters
    local silver = {
        { "Silver Dawnweaver", "Abendschüler", "#Silver - H - Schneider/VZ" },
        { "Silver Lightshield", "Twink", "Julia - BB" },
        { "Silver Shadowclaw", "Twink", "Julia - Heiler / DD" },
        { "Silver Spellweaver", "Antragsteller", "@Silver - KK/Alchi" },
    }
    local view, by = group(silver)
    for _, n in ipairs({ "Silver Lightshield", "Silver Shadowclaw", "Silver Spellweaver" }) do
        eq("member view: " .. n, view[n .. "-"], "Silver Dawnweaver-")
    end
    check("tag wins: no contradiction at the twink", by["Silver Spellweaver"].noteConflict == nil)
    check("own twinks do not clash with the tag", by["Silver Dawnweaver"].tagConflict == nil)
    -- another main with that name: the tag still decides, the officer is told about the clash
    silver[5] = { "Silver Stranger", "Abendschüler", "Petra" }
    view, by = group(silver)
    eq("tag beats the name of another main", view["Silver Spellweaver-"], "Silver Dawnweaver-")
    eq("the other main stays on its own", view["Silver Stranger-"], "Silver Stranger-")
    local clash = by["Silver Dawnweaver"].tagConflict
    eq("clash with another main is reported", clash and (clash.code .. " " .. clash.b), "TAG_CLASH Silver Stranger")
    -- a tag used twice, or no tag at all, stays ambiguous
    silver[5][3] = "#Silver"
    view, by = group(silver)
    eq("duplicate tag: no grouping", view["Silver Spellweaver-"], "Silver Spellweaver-")
    eq("duplicate tag: contradiction", (by["Silver Spellweaver"].noteConflict or {}).code, "REF_AMBIGUOUS")
    silver[1][3], silver[5][3] = "H", "Petra"
    view = group(silver)
    eq("name of several characters without tag: no grouping", view["Silver Spellweaver-"], "Silver Spellweaver-")
end

-- Default role of the class ----------------------------------------------------------------------
print("Default role of the class")
local settings = ns.Util.fillDefaults({}, ns.DEFAULT_SETTINGS)
local function evalRole(class, note, manual, officerNote)
    local c = { name = "X", fullName = "X-", classFile = class, note = note, officerNote = officerNote }
    local r = { player = { main = c, chars = { c } }, extras = {} }
    ns.DungeonRoles.Evaluate({ r }, { settings = settings, manual = { ["X-"] = manual } })
    return table.concat(c.dungeonRoles, "+") .. " " .. tostring(c.dungeonRoleSource), c, r
end
for class, want in pairs({ ROGUE = "melee class", MAGE = "ranged class", WARLOCK = "ranged class", HUNTER = "ranged class",
    WARRIOR = " nil", PALADIN = " nil", PRIEST = " nil", DRUID = " nil", SHAMAN = " nil" }) do
    eq(class .. " without a role", (evalRole(class, "")), want)
end
eq("hunter: note wins", (evalRole("HUNTER", "Melee")), "melee public")
eq("hunter: both roles from the note", (evalRole("HUNTER", "Melee/Ranged")), "melee+ranged public")
eq("hunter: officer note wins", (evalRole("HUNTER", "", nil, "Melee")), "melee officer")
eq("hunter: set manually", (evalRole("HUNTER", "", { "melee" })), "melee manual")
eq("manually no role stays none", (evalRole("MAGE", "", {})), " manual")
local text, hc = evalRole("HUNTER", "DD")
check("hunter with 'DD': ranged, no hint", text == "ranged public" and #hc.dungeonAdvice == 0, text)
text, hc = evalRole("DRUID", "DD")
check("druid with 'DD': still a hint", text == " nil" and #hc.dungeonAdvice == 1, text)
text, hc = evalRole("ROGUE", "Tank")
check("role the class cannot take: default and hint", text == "melee class" and #hc.dungeonAdvice == 1, text)
local _, mc, mr = evalRole("MAGE", "")
local values, needed = ns.Advice.templateValues(mr, mc, settings)
check("default is not written into notes", values.roles == "" and #needed.roles == 0)
_, mc, mr = evalRole("MAGE", "Ranged")
check("named role is", ns.Advice.templateValues(mr, mc, settings).roles ~= "")

-- Role view: selection ---------------------------------------------------------------------------
print("Role view, selection")
local RV = ns.RoleView
local function ch(name, level, online, roles)
    return { name = name, fullName = name .. "-", level = level, online = online, dungeonRoles = roles, guid = name }
end
local function row(chars, orphan)
    return { player = { main = chars[1], chars = chars, orphan = orphan }, extras = {} }
end
local rows = {
    row({ ch("Main1", 40, true, { "tank" }), ch("Alt1", 21, false, { "heal" }), ch("Alt1b", 18, true, { "tank", "melee" }) }),
    row({ ch("Main2", 23, true, { "heal" }) }),
    row({ ch("Main3", 24, true, {}) }),
    row({ ch("Lost", 20, true, { "ranged" }) }, true),
    { member = {}, extras = {} }, -- Discord member without a character
}
local function names(filter, own, hide)
    local fl = RV.defaults(own)
    for k, v in pairs(filter) do fl[k] = v end
    local out = {}
    local items, info = RV.build(rows, { filter = fl, ownLevel = own, ownGuid = "Main2", hideOrphans = hide })
    for _, it in ipairs(items) do
        out[#out + 1] = it.kind == "section" and ("[" .. it.role .. it.count .. "]") or it.char.name
    end
    return table.concat(out, " "), info, items
end
eq("default: own level +-3, online", (names({}, 20)), "[tank1] Alt1b [heal1] Main2 [melee1] Alt1b [ranged1] Lost [none0]")
eq("also offline", (names({ online = false }, 20)), "[tank1] Alt1b [heal2] Main2 Alt1 [melee1] Alt1b [ranged1] Lost [none0]")
eq("own distance", (names({ near = 4 }, 20)), "[tank1] Alt1b [heal1] Main2 [melee1] Alt1b [ranged1] Lost [none1] Main3")
eq("moves along with the own level", (names({}, 40)), "[tank1] Main1 [heal0] [melee0] [ranged0] [none0]")
eq("fixed range, swapped numbers", (names({ mode = "range", from = 24, to = 23 }, 40)), "[tank0] [heal1] Main2 [melee0] [ranged0] [none1] Main3")
eq("minimum level", (names({ mode = "min", min = 24 }, 1)), "[tank1] Main1 [heal0] [melee0] [ranged0] [none1] Main3")
eq("folded role keeps its count", (names({ folded = { tank = true } }, 20)), "[tank1] [heal1] Main2 [melee1] Alt1b [ranged1] Lost [none0]")
eq("alts without main hidden (setting)", (names({}, 20, true)), "[tank1] Alt1b [heal1] Main2 [melee1] Alt1b [ranged0] [none0]")
local _, info, items = names({}, 20)
check("two roles count as one character", info.chars == 3 and info.players == 3, info.chars .. "/" .. info.players)
check("alt names its main", items[2].main and items[2].main.name == "Main1")
check("own character marked", items[4].own and not items[2].own)
check("unknown main stays unknown", items[8].char.name == "Lost" and items[8].main == nil)

-- Group suggestions: dungeons and groups ----------------------------------------------------------
print("Group suggestions, dungeons")
local function dungeonById(id)
    for _, d in ipairs(ns.Dungeons.Available()) do
        if d.id == id then
            return d
        end
    end
end
eq("nothing reported by the game: all dungeons", #ns.Dungeons.Available(), 35)
eq("fallback name", dungeonById(799).name, "Deadmines")
stub.activities = { 799, 800, 99999 }
stub.activityInfo = {
    [799] = { fullName = "Die Todesminen", minLevelSuggestion = 0, maxLevelSuggestion = 0 },
    [800] = { fullName = "Burg Shadowfang", minLevelSuggestion = 21, maxLevelSuggestion = 29 },
}
eq("only dungeons the game offers", #ns.Dungeons.Available(), 2)
local dm, sfk = dungeonById(799), dungeonById(800)
check("levels of the table if the game has none", dm.min == 17 and dm.max == 26)
check("name of the game, English name next to it", sfk.name == "Burg Shadowfang" and sfk.english == "Shadowfang Keep")
check("levels of the game win", sfk.min == 21 and sfk.max == 29)
stub.activities, stub.activityInfo = {}, {}
local sane = true
for _, d in ipairs(ns.Dungeons.Available()) do
    sane = sane and d.min <= d.max and d.max <= 60 and ns.GroupFinder.SLOTS[d.size] ~= nil
end
check("levels and sizes are usable", sane)

print("Group suggestions, groups")
local FIVE = { id = 1, name = "Five", min = 17, max = 26, size = 5 }
local TEN = { id = 2, name = "Ten", min = 17, max = 26, size = 10 }
local HIGH = { id = 3, name = "High", min = 40, max = 50, size = 5 }
local function suggest(list, filter, dungeons, extra)
    local gf = RV.defaults(20)
    gf.near = 6
    for k, v in pairs(filter or {}) do gf[k] = v end
    local opts = { dungeons = dungeons or { FIVE }, filter = gf, ownLevel = 20, ownGuid = "Me" }
    for k, v in pairs(extra or {}) do opts[k] = v end
    local result = ns.GroupFinder.suggest(list, opts)
    for _, s in ipairs(result) do -- short access to the first group
        s.members, s.missing, s.filled = s.groups[1].members, s.groups[1].missing, s.groups[1].filled
    end
    return result
end
local function seats(s)
    local out = {}
    for _, m in ipairs(s and s.members or {}) do
        out[#out + 1] = m.slot .. ":" .. (m.entry and m.entry.char.name or "-")
    end
    return table.concat(out, " ")
end
local function listed(l)
    local out = {}
    for _, e in ipairs(l) do out[#out + 1] = e.char.name end
    return table.concat(out, " ")
end
local me = row({ ch("Me", 20, true, { "heal" }), ch("MyTank", 20, true, { "tank" }) })
local T, D1, D2, D3, D4 = row({ ch("T", 20, true, { "tank" }) }), row({ ch("D1", 20, true, { "melee" }) }),
    row({ ch("D2", 21, true, { "ranged" }) }), row({ ch("D3", 22, true, { "melee" }) }), row({ ch("D4", 24, true, { "ranged" }) })
local s = suggest({ me, T, D1, D2, D3, D4 })[1]
eq("full group, nearest level first", seats(s), "tank:T heal:Me dd:D1 dd:D2 dd:D3")
eq("nothing missing", #s.missing, 0)
eq("others for the slot", listed(s.members[3].alternatives), "D4")
s = suggest({ me, D1, D2, D3 })[1]
eq("own alt never joins the own character", seats(s), "tank:- heal:Me dd:D1 dd:D2 dd:D3")
eq("the missing role is named", table.concat(s.missing, " "), "tank")
s = suggest({ me, row({ ch("A", 20, true, { "tank" }), ch("B", 20, true, { "melee" }) }), D1 })[1]
eq("one character per player", seats(s), "tank:A heal:Me dd:D1 dd:- dd:-")
local flex, onlyTank = row({ ch("Flex", 20, true, { "tank", "melee" }) }), row({ ch("Tanky", 23, true, { "tank" }) })
s = suggest({ me, flex, onlyTank, D1, D2 })[1]
eq("two roles: moves so that all fit", seats(s), "tank:Tanky heal:Me dd:Flex dd:D2 dd:D1")
s = suggest({ me, flex, row({ ch("OffTank", 20, false, { "tank" }) }), D1, D2, D3 }, { online = false })[1]
eq("nobody online is replaced by somebody offline", seats(s), "tank:Flex heal:Me dd:D1 dd:D2 dd:D3")
local off = row({ ch("OffT", 20, false, { "tank" }) })
s = suggest({ me, off, D1, D2, D3 })[1]
check("offline: not in the group, but named", s.members[1].entry == nil and listed(s.members[1].offline) == "OffT")
s = suggest({ me, off, D1, D2, D3 }, { online = false })[1]
eq("online switched off: part of the group", seats(s), "tank:OffT heal:Me dd:D1 dd:D2 dd:D3")
s = suggest({ me, T, row({ ch("Old", 40, true, { "melee" }) }) })[1]
eq("levels outside are left out", seats(s), "tank:T heal:Me dd:- dd:- dd:-")
-- own role
local dual = row({ ch("Me", 20, true, { "tank", "heal" }) })
s = suggest({ dual, T, D1 })[1]
eq("own two roles: the fuller group", seats(s), "tank:T heal:Me dd:D1 dd:- dd:-")
s = suggest({ me, T }, { myRole = "dd" })[1]
eq("own role chosen", seats(s), "tank:T heal:- dd:Me dd:- dd:-")
s = suggest({ row({ ch("Me", 20, true, {}) }), T })[1]
eq("no role in the own note: damage", seats(s), "tank:T heal:- dd:Me dd:- dd:-")
s = suggest({ T }, nil, nil, { ownChar = ch("Guest", 20, true, {}) })[1]
eq("own character not in the roster", seats(s), "tank:T heal:- dd:Guest dd:- dd:-")
-- class without a role in the note
local mage, priest = ch("Mage", 20, true, {}), ch("Priest", 20, true, {})
mage.classFile, priest.classFile = "MAGE", "PRIEST"
mage.dungeonRoles, priest.dungeonRoles = nil, nil
ns.DungeonRoles.ApplyDefault(mage)
ns.DungeonRoles.ApplyDefault(priest)
s = suggest({ me, row({ mage }), row({ priest }) })[1]
eq("without a role: only classes with a default", seats(s), "tank:- heal:Me dd:Mage dd:- dd:-")
check("marked as derived", s.members[3].entry.derived and s.members[3].entry.ddKind == "ranged")
-- dungeons
eq("with me: only dungeons for the own level", #suggest({ me, T }, nil, { FIVE, HIGH }), 1)
s = suggest({ me, T, D1, D2, D3, D4 }, nil, { TEN, FIVE })
eq("fewest open slots first", s[1].dungeon.name .. " " .. s[2].dungeon.name, "Five Ten")
eq("ten players: 2 tanks, 2 healers, 6 damage", seats(s[2]), "tank:T tank:- heal:Me heal:- dd:D1 dd:D2 dd:D3 dd:D4 dd:- dd:-")
-- without me
local high = { row({ ch("H1", 45, true, { "tank" }) }), row({ ch("H2", 44, true, { "heal" }) }) }
s = suggest(high, { withMe = false, mode = "all" }, { FIVE, HIGH })
check("without me: other levels", #s == 1 and s[1].dungeon.name == "High" and s[1].filled == 2)
eq("one character alone is no group", #suggest({ high[1] }, { withMe = false, mode = "all" }, { HIGH }), 0)
s = suggest({ me, T }, { withMe = false })[1]
check("without me: own characters may take part once", s.filled == 2 and seats(s):find("Me", 1, true))
s = suggest({ me, row({ ch("Lost", 20, true, { "tank" }) }, true) }, nil, nil, { hideOrphans = true })[1]
eq("alts without main hidden (setting)", s.filled, 1)
eq("no roster yet", #suggest(nil), 0)
-- several groups
local function crowd(tanks, heals, dds, flex)
    local list = {}
    for _, k in ipairs({ { "T", tanks, { "tank" } }, { "H", heals, { "heal" } }, { "D", dds, { "melee" } }, { "F", flex or 0, { "melee", "tank" } } }) do
        for i = 1, k[2] do
            list[#list + 1] = row({ ch(k[1] .. i, 20, true, k[3]), ch(k[1] .. i .. "alt", 21, true, k[3]) })
        end
    end
    return list
end
local GUILD = { withMe = false }
local function shape(x)
    local out = {}
    for _, g in ipairs(x.groups) do out[#out + 1] = g.filled .. (#g.missing > 0 and ("-" .. table.concat(g.missing, "-")) or "") end
    return table.concat(out, " ")
end
s = suggest(crowd(2, 2, 6), GUILD)[1]
eq("players for two groups: two full groups", shape(s) .. " / " .. s.complete, "5 5 / 2")
local seen, twice = {}, false
for _, g in ipairs(s.groups) do
    for _, m in ipairs(g.members) do
        twice = twice or seen[m.entry.row]
        seen[m.entry.row] = true
    end
end
check("nobody in two groups", not twice)
eq("for me: still one group", #suggest({ me, unpack(crowd(2, 2, 6)) })[1].groups, 1)
eq("second group with a gap", shape(suggest(crowd(1, 2, 6), GUILD)[1]), "5 4-tank")
eq("two roles make the second group complete", shape(suggest(crowd(1, 2, 6, 1), GUILD)[1]), "5 5")
eq("too few for a second group", shape(suggest(crowd(2, 1, 4), GUILD)[1]), "5")
eq("damage alone makes no further group", shape(suggest(crowd(1, 1, 12), GUILD)[1]), "5")
eq("others are those in no group", listed(suggest(crowd(1, 1, 5), GUILD)[1].members[3].alternatives), "D4alt D5alt")
eq("limit of groups", #suggest(crowd(12, 12, 36), GUILD)[1].groups, ns.GroupFinder.MAX_GROUPS)
s = suggest(crowd(2, 2, 6), GUILD, { TEN, FIVE })
eq("more full groups first", s[1].dungeon.name .. s[1].complete .. s[2].dungeon.name .. s[2].complete, "Five2Ten1")
local t0 = os.clock()
local all = suggest(crowd(100, 100, 300, 100), { withMe = false, mode = "all" }, ns.Dungeons.Available())
check("600 players: fast enough", os.clock() - t0 < 1, os.clock() - t0)
print(string.format("        (%.0f ms for %d dungeons)", (os.clock() - t0) * 1000, #all))

-- Role view: guild window ------------------------------------------------------------------------
print("Role view, guild window")
local cf = stub.new("Frame", "CommunitiesFrame", UIParent)
cf:SetSize(900, 600)
for _, k in ipairs({ "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab" }) do
    cf[k] = stub.new("Button", nil, cf)
    cf[k]:SetSize(36, 36)
end
_G.TheGuildRegistrarFrame:Hide()
ns.Engine.Run()
stub.pump()
ns.GuildTab.Hook()
local tab, _, rolesTab = ns.GuildTab._frames()
check("no error while hooking", ns.GuildTab.lastError == nil, ns.GuildTab.lastError)
check("both tabs shown", tab and rolesTab and tab:IsShown() and rolesTab:IsShown())
tab._scripts.OnClick(tab)
local _, panel = ns.GuildTab._frames()
check("first tab: member list", ns.GuildTab._lent() and panel.columnsButton:IsShown() and not panel.roles)
rolesTab._scripts.OnClick(rolesTab)
local rf = panel.roles
check("second tab: role view, list returned", rf and rf:IsShown() and not ns.GuildTab._lent() and not panel.busy:IsShown())
check("tabs show the active view", rolesTab:GetChecked() and not tab:GetChecked() and not panel.columnsButton:IsShown())
ns.GuildTab.Update()
check("polling keeps the role view", rf:IsShown() and not ns.GuildTab._lent())
rf:SetSize(640, 500)
rf.list:SetSize(640, 440)
local fl = ns.RolesView.Filter()
eq("default filter", fl.mode .. fl.near .. tostring(fl.online), "near3true")
fl.mode = "all"
rf.Update()
check("list is filled", #rf.items > 8, #rf.items)
local alt
for _, r in ipairs(rf.list.rows) do
    if r:IsShown() and r.item.kind == "char" and r.item.main and r.item.main ~= r.item.char then
        alt = alt or r
    end
end
check("alt row found", alt)
if alt then
    eq("player column names the main", plain(alt.cols.player:GetText()), alt.item.main.name)
    alt._scripts.OnEnter(alt)
    check("tooltip lists the player", table.concat(stub.tooltip, "\n"):find("Spieler: " .. alt.item.main.name, 1, true))
    local menu
    local open = ns.Menu.Open
    ns.Menu.Open = function(it) menu = it end
    alt._scripts.OnClick(alt, "RightButton")
    ns.Menu.Open = open
    stub.tells = {}
    local realm = alt.item.char.realm
    alt.item.char.realm = ""
    menu[2].func()
    alt.item.char.realm = realm
    eq("whisper from the role view", stub.tells[1], alt.item.char.name)
end
-- number fields
fl.mode = "range"
rf.Update()
check("two fields for a range", rf.boxes[1]:IsShown() and rf.boxes[2]:IsShown())
local function typeIn(i, text)
    rf.boxes[i]._text = text
    rf.boxes[i]._scripts.OnTextChanged(rf.boxes[i], true)
end
typeIn(1, "30")
typeIn(2, "60")
check("typed range is used", fl.from == 30 and fl.to == 60)
typeIn(1, "")
check("empty field changes nothing", fl.from == 30)
local fits = true
for _, it in ipairs(rf.items) do
    fits = fits and (it.kind ~= "char" or (it.char.level >= 30 and it.char.level <= 60))
end
check("only levels of the range listed", fits and #rf.items > 5)
local head = rf.list.rows[1]
head._scripts.OnClick(head, "LeftButton")
check("click folds a role", fl.folded.tank == true and rf.items[2].kind == "section")
-- saved per character of the player
stub.guid, stub.level = "Player-2", 50
rf.Update()
local fl2 = ns.RolesView.Filter()
check("other character: own filters", fl2 ~= fl and fl2.mode == "near" and fl2.min == 50 and not fl2.folded.tank)
stub.guid, stub.level = "Player-1", 20
ns.DB.Init() -- like /reload: only the saved variables remain
local fl3 = ns.RolesView.Filter()
check("first character: filters still known", fl3.mode == "range" and fl3.from == 30 and fl3.folded.tank)
eq("view remembered", ns.db.ui.guildTabView, "roles")
rf.resetButton._scripts.OnClick(rf.resetButton)
check("reset", ns.RolesView.Filter().mode == "near")
local okWidth = true
for w = 300, 1200, 50 do
    okWidth = okWidth and ns.RolesView._layout(w).total <= math.max(w, 360)
end
check("columns fit at every window width", okWidth)
-- Group suggestions: guild window ----------------------------------------------------------------
print("Group suggestions, guild window")
local function shownRow(kind, test)
    for _, r in ipairs(rf.list.rows) do
        if r:IsShown() and r.item and r.item.kind == kind and (not test or test(r.item)) then
            return r
        end
    end
end
local function countKind(kind)
    local n = 0
    for _, it in ipairs(rf.items) do
        n = n + (it.kind == kind and 1 or 0)
    end
    return n
end
rf:SetSize(640, 500)
rf.Update()
check("role list at first", not rf.forCycle:IsShown() and not rf.roleCycle:IsShown() and countKind("section") == 5)
eq("button offers the suggestions", rf.viewButton:GetText(), ns.L.GROUPS_TITLE)
rf.viewButton._scripts.OnClick(rf.viewButton)
local gfl = ns.RolesView.Filter()
eq("button switches", gfl.view, "groups")
check("controls and list", rf.forCycle:IsShown() and rf.roleCycle:IsShown() and countKind("section") == 0 and countKind("dungeon") > 1)
eq("only the first dungeon is open", countKind("char") + countKind("open"), rf.items[1].suggestion.size)
local mine = shownRow("char", function(it) return it.own end)
check("own character is in the group", mine and plain(mine.cols.char:GetText()):find("Ich", 1, true))
mine._scripts.OnEnter(mine)
local gap = shownRow("open")
if gap then
    gap._scripts.OnEnter(gap)
    gap._scripts.OnClick(gap, "RightButton")
end
local dungeonRow = shownRow("dungeon")
dungeonRow._scripts.OnEnter(dungeonRow)
check("tooltip of a dungeon", table.concat(stub.tooltip, "\n"):find("Empfohlen für Stufe", 1, true))
check("same name: no English line", not table.concat(stub.tooltip, "\n"):find("Englisch:", 1, true))
local shown = dungeonRow.item.suggestion.dungeon
stub.activityInfo = { [shown.id] = { fullName = "Name im Spiel" } }
rf.Update()
dungeonRow = shownRow("dungeon")
dungeonRow._scripts.OnEnter(dungeonRow)
check("list: name of the game", dungeonRow.section:GetText():find("Name im Spiel", 1, true))
check("tooltip: English name", table.concat(stub.tooltip, "\n"):find("Englisch: " .. shown.english, 1, true))
stub.activityInfo = {}
rf.Update()
dungeonRow = shownRow("dungeon")
dungeonRow._scripts.OnClick(dungeonRow, "LeftButton")
eq("click folds the group", countKind("char") + countKind("open"), 0)
dungeonRow._scripts.OnClick(shownRow("dungeon"), "LeftButton")
check("click unfolds it", countKind("char") > 0)
eq("for me at first", rf.forCycle:GetText(), ns.L.GROUPS_FOR_ME)
eq("for me: no group headings", countKind("group"), 0)
rf.forCycle._scripts.OnClick(rf.forCycle)
eq("button switches to several groups", rf.forCycle:GetText(), ns.L.GROUPS_FOR_GUILD)
gfl.mode, gfl.online = "all", false
rf.Update()
-- the demo guild has few players of one level: use a crowd
local demo = ns.state.memberResults.rows
ns.state.memberResults.rows = crowd(2, 2, 6)
rf.Update()
eq("two group headings", countKind("group"), 2)
local g1, g2 = shownRow("group", function(it) return it.group == 1 end), shownRow("group", function(it) return it.group == 2 end)
check("headings are numbered", g1.section:GetText():find("Gruppe 1", 1, true) and g2.section:GetText():find("Gruppe 2", 1, true))
check("groups differ in colour", g1.bg._color ~= g2.bg._color)
local same = true
for _, r in ipairs(rf.list.rows) do
    if r:IsShown() and r.item.kind == "char" then
        same = same and r.bg._color == (r.item.group == 1 and g1 or g2).bg._color
    end
end
check("members have the colour of their group", same)
g2._scripts.OnEnter(g2)
check("tooltip of a group", table.concat(stub.tooltip, "\n"):find("5/5", 1, true))
shownRow("dungeon")._scripts.OnEnter(shownRow("dungeon"))
check("dungeon counts its groups", shownRow("dungeon").section:GetText():find("2 Gruppen, 2 vollständig", 1, true))
ns.state.memberResults.rows = crowd(1, 1, 3)
rf.Update()
check("one group: no heading, no colour", countKind("group") == 0 and shownRow("char").bg._color == "1 1 1")
ns.state.memberResults.rows = demo
rf.Update()
check("without me: role button hidden", gfl.withMe == false and not rf.roleCycle:IsShown() and countKind("dungeon") > 3)
local one = shownRow("char", function(it) return not it.own end)
check("group row names the player", one and one.cols.player:GetText() ~= "")
local menu
local open = ns.Menu.Open
ns.Menu.Open = function(it) menu = it end
one._scripts.OnClick(one, "RightButton")
ns.Menu.Open = open
one.item.char.realm, stub.tells = "", {}
menu[2].func()
eq("whisper from a group", stub.tells[1], one.item.char.name)
gfl.myRole = "tank"
ns.DB.Init()
local again = ns.RolesView.Filter()
check("saved per character", again.view == "groups" and again.withMe == false and again.myRole == "tank")
stub.guid = "Player-2"
check("other character: own choice", ns.RolesView.Filter().view == "roles" and ns.RolesView.Filter().withMe)
stub.guid = "Player-1"
rf.resetButton._scripts.OnClick(rf.resetButton)
local reset = ns.RolesView.Filter()
check("reset keeps the view", reset.view == "groups" and reset.withMe and reset.myRole == "auto" and reset.online)
stub.level = 5
rf.Update()
check("no dungeon for the own level", #rf.items == 0 and rf.empty:GetText() == ns.L.GROUPS_EMPTY_ME)
stub.level = 20
for _, t in ipairs({ { 640, 1 }, { 520, 1 }, { 500, 2 } }) do
    rf:SetSize(t[1], 500)
    rf.Update()
    eq("lines of controls, groups, width " .. t[1], rf.lines, t[2])
end
rf.viewButton._scripts.OnClick(rf.viewButton)
eq("lines of controls, roles, narrow", rf.lines, 1)
rf:SetSize(640, 500)
rf.Update()
check("back to the role list", rf.lines == 0 and countKind("section") == 5 and countKind("dungeon") == 0)

-- back, and Blizzard's tab
tab._scripts.OnClick(tab)
check("back to the member list", ns.GuildTab._lent() and not rf:IsShown() and panel.columnsButton:IsShown())
rolesTab._scripts.OnClick(rolesTab)
cf.RosterTab._scripts.OnClick(cf.RosterTab)
check("Blizzard's tab hides the panel", not panel:IsShown() and not rolesTab:GetChecked())
ns.GuildTab.Activate()
check("reopens with the last view", rf:IsShown() and rolesTab:GetChecked())
ns.UI.Show("results")
stub.pump()
check("officer view next to the role view", ns.UI.IsShown() and rf:IsShown() and not panel.busy:IsShown())
check("no error in the guild window", ns.GuildTab.lastError == nil, ns.GuildTab.lastError)

print(string.format("%d checks, %d failed", count, failed))
os.exit(failed == 0 and 0 or 1)
