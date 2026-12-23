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

print(string.format("%d checks, %d failed", count, failed))
os.exit(failed == 0 and 0 or 1)
