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
