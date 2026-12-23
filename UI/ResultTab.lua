-- The Guild Registrar - "Results" tab: filterable list of all assignments
--
-- Each Discord member / guild player is one row. Players with alts get a [+] button at the left;
-- it unfolds the alts as indented child rows below the main.

local _, ns = ...

local L = ns.L
local W = ns.W
local Matcher = ns.Matcher

-- `member`: width in member mode (0 = column hidden). In the guild window tab (`compact`) the widths
-- are computed from the available width (computeLayout), so that a row always fits in one line.
-- `short`: column title where the column is narrow (guild window tab); `icon`: the title is this
-- icon (with the full title in the header tooltip); `tight`: narrow column,
-- the sort arrow is shown without brackets.
local LASTON_ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"
local COLUMNS = {
    { key = "expand", title = "", width = 22, member = 22 },
    { key = "status", title = "COL_STATUS", width = 100, member = 0 },
    { key = "discord", title = "COL_DISCORD", width = 150, member = 0 },
    { key = "char", title = "COL_CHARACTER", width = 146, member = 204 },
    { key = "level", title = "COL_LEVEL", tight = true, width = 46, member = 46 },
    { key = "roles", title = "COL_DUNGEON_ROLES", short = "COL_ROLES_SHORT", width = 46, member = 60 },
    { key = "profs", title = "COL_PROFESSIONS", width = 76, member = 110 },
    { key = "notes", title = "COL_NOTES", width = 150, member = 370 },
    { key = "rank", title = "COL_RANK", width = 124, member = 170 },
    -- where the character is (offline: where it logged out); hidden by default, always in the tooltip
    { key = "zone", title = "COL_ZONE", tooltip = "ZONE_HEADER_TOOLTIP", width = 110, member = 0, extra = true },
    { key = "hints", title = "COL_HINTS", width = 130, member = 0 },
    -- last login, at the very end, as narrow as "11M" / "jetzt"; `extra`: hidden by default in the
    -- officer view, the flexible columns make room for it
    { key = "lastOnline", title = "COL_LASTON", icon = LASTON_ICON, tooltip = "LASTON_HEADER_TOOLTIP", width = 46,
        member = 0, extra = true },
}

local ROW_HEIGHT = 20
local NOTE_BUTTONS = { "public", "officer", "auto" } -- icon buttons at the right end of the notes column
local NOTE_BUTTON_SIZE = 14
local COL_INDEX = {}
for i, col in ipairs(COLUMNS) do
    COL_INDEX[col.key] = i
end
local INDENT = 18

-- Member view: the guild roster with dungeon roles and professions, without statuses, Discord
-- names, hints and officer functions. The list in the guild window tab is always the member view;
-- the addon window is the officer view (set by applyMode for the host the list is shown in).
local presentMember
local function memberMode()
    if presentMember ~= nil then
        return presentMember
    end
    return ns.state.memberMode == true
end

-- Results of the host: the guild window tab shows the member view, built only from names, ranks
-- and public notes (Engine: state.memberResults); the addon window the officer view.
local useMemberResults = false
local function results()
    if useMemberResults then
        return ns.state.memberResults
    end
    return ns.state.results
end

-- Font of the row texts and size of the role / profession icons (larger in the guild window tab,
-- where the list replaces Blizzard's roster and has to be easy to read).
local rowFont = "GameFontHighlightSmall"
local iconSize = 14

-- Officer notes are only shown to players whose rank may read them (the addon may still use them).
local function officerVisible()
    return ns.state.canViewOfficer ~= false
end

-- Column positions of the current mode: x (left edge of the text in a row) and width per column.
local layout = { x = {}, w = {} }
local SCROLLBAR = 22 -- room for the list's scroll bar

-- Width of the last-login column: room for "11M", "<1h" or "jetzt" in the font of the guild window tab.
local LASTON_WIDTH = 46
-- Level column: room for its title with the sort arrow.
local LEVEL_WIDTH = 48

-- Columns the player has hidden in the current view ({ [key] = true }). Their values are in the tooltip.
local function hiddenColumns()
    local h = ns.db and ns.db.ui.hiddenColumns
    return h and h[useMemberResults and "member" or "officer"] or {}
end

-- Columns the player can hide in the current view (not the [+] and the character).
local function isOptionalColumn(col)
    if col.key == "expand" or col.key == "char" then
        return false
    elseif useMemberResults then
        return col.member > 0 or col.extra == true
    end
    return col.width > 0
end

-- Is a column visible (neither hidden by the player nor dropped in a narrow frame)?
local function columnShown(key)
    return layout.w[COL_INDEX[key]] > 0
end

-- Guild window tab: fixed columns for the [+], level, role and profession icons and the last login;
-- character, notes, rank and (if switched on) the zone share the rest. Narrow frames drop the notes column (they stay in the
-- tooltip), very narrow ones the level as well.
local function compactWidths(width, hidden)
    local w = {}
    for _, col in ipairs(COLUMNS) do
        w[col.key] = 0
    end
    w.expand = 20
    w.roles = hidden.roles and 0 or iconSize * 3 + 12
    w.profs = hidden.profs and 0 or iconSize * 5 + 8 -- two professions and up to three secondary skills
    w.lastOnline = hidden.lastOnline and 0 or LASTON_WIDTH
    local rest = math.max(0, math.floor((width or 600) - 4 - SCROLLBAR - w.expand - w.roles - w.profs
        - w.lastOnline))
    if not hidden.level and rest >= LEVEL_WIDTH + 80 then
        w.level = LEVEL_WIDTH
        rest = rest - LEVEL_WIDTH
    end
    local function clamp(v, lo, hi)
        return math.max(lo, math.min(hi, math.floor(v)))
    end
    if not hidden.zone and rest >= 240 then
        w.zone = clamp(rest * 0.22, 80, 150)
        rest = rest - w.zone
    end
    if not hidden.notes and rest >= (hidden.rank and 220 or 310) then
        w.char = clamp(rest * 0.36, 130, 230)
        w.rank = hidden.rank and 0 or clamp(rest * 0.24, 90, 160)
        w.notes = rest - w.char - w.rank
    elseif not hidden.rank then
        w.char = clamp(rest * 0.6, 80, 320)
        w.rank = math.max(0, rest - w.char)
    else
        w.char = math.max(80, rest)
    end
    return w
end

-- Columns that share the room of hidden columns and make room for extra ones (addon window).
local FLEXIBLE = { discord = true, char = true, notes = true, rank = true, hints = true }

local function computeLayout(member, compact, width)
    layout.member = member
    local widths = {}
    local hidden = hiddenColumns()
    local cw = compact and compactWidths(width, hidden)
    local free, flexible = 0, 0
    for i, col in ipairs(COLUMNS) do
        if cw then
            widths[i] = cw[col.key]
        else
            widths[i] = member and col.member or col.width
            if hidden[col.key] then
                free, widths[i] = free + (col.extra and 0 or widths[i]), 0
            elseif col.extra then
                free = free - widths[i]
            elseif FLEXIBLE[col.key] then
                flexible = flexible + widths[i]
            end
        end
    end
    if free ~= 0 then
        local factor = 1 + free / flexible -- the character column is always there
        for i, col in ipairs(COLUMNS) do
            if FLEXIBLE[col.key] then
                widths[i] = math.floor(widths[i] * factor)
            end
        end
    end
    local x = 4
    for i = 1, #COLUMNS do
        layout.x[i], layout.w[i] = x, widths[i]
        x = x + widths[i]
    end
end
computeLayout(false)

-- folded players (by player id). Everything is unfolded whenever the window opens; the officer
-- folds the players already checked.
local collapsed = {}

-- Filters of the host: the member view (guild window tab) and the officer view (addon window)
-- remember their filters, search and sorting separately.
local function filters()
    if useMemberResults and ns.db.ui.memberFilters then
        return ns.db.ui.memberFilters
    end
    return ns.db.ui.filters
end

local function settings()
    local g = ns.DB.Guild()
    return g and g.settings or ns.DEFAULT_SETTINGS
end

-- Characters ------------------------------------------------------------------------

-- Alts shown below a row: all characters of the row except the main.
local function altChars(row)
    local list = {}
    if not row.player then
        return list
    end
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        if c ~= row.player.main then
            list[#list + 1] = c
        end
    end
    return list
end

local function onlineFilter()
    return filters().onlineOnly == true
end

-- Which lines are listed: "all" characters, only "twinks" (with their main as a greyed heading)
-- or only "mains".
local function charType()
    local v = filters().charType
    return (v == "twinks" or v == "mains") and v or "all"
end

-- Alts shown as child rows: with the online filter only the online ones (they are always unfolded).
local function shownAlts(row)
    local list = altChars(row)
    if not onlineFilter() then
        return list
    end
    local out = {}
    for _, c in ipairs(list) do
        if c.online then
            out[#out + 1] = c
        end
    end
    return out
end

-- How a character is shown with the online filter: nil (normal) or "grey" (an offline main that is
-- only listed because one of its alts is online; full information, no colours).
local SOFT_ALPHA = 0.6
local function dimOf(c)
    if not c or c.online or not onlineFilter() then
        return nil
    end
    return "grey"
end

-- Strips the colour codes of a text and shows it in grey (textures stay).
local function greyText(text)
    if not text or text == "" then
        return text
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return "|cff808080" .. text .. "|r"
end

local function rowKey(row)
    return row.player and row.player.id or nil
end

local function isOpen(row)
    local key = rowKey(row)
    return not (key and collapsed[key])
end

-- Advice texts ------------------------------------------------------------------------

local function adviceText(e)
    local code = e.code
    local key = "ADV_" .. code
    if code == "ALT_MARK" then
        key = "ADV_ALT_MARK_" .. (e.method or "note"):upper()
        return string.format(L[key], e.a or "?", e.note or "")
    elseif code == "MAIN_MARK" then
        key = (e.method == "rank") and "ADV_MAIN_MARK_RANK" or "ADV_MAIN_MARK_NOTE"
    elseif code == "ORPHAN" and e.a then
        key = "ADV_ORPHAN_REF"
    elseif code == "NOTE_EXPECTED" then
        key = (e.method == "officer") and "ADV_NOTE_EXPECTED_OFFICER" or "ADV_NOTE_EXPECTED_PUBLIC"
    elseif code == "DROLE_CLASS" then
        return string.format(L.ADV_DROLE_CLASS, W.RoleNames({ e.a }),
            L["DROLE_SOURCE_" .. (e.method or "public"):upper()], tostring(e.b or "?"))
    elseif code == "DROLE_GENERIC" or code == "DROLE_TOO_MANY" then
        return string.format(L["ADV_" .. code], L["DROLE_SOURCE_" .. (e.method or "public"):upper()])
    elseif code == "MEMBER_VIEW" or code == "MEMBER_VIEW_MAIN" then
        local note = (e.note and e.note ~= "") and string.format(L.ADV_MEMBER_VIEW_NOTE, e.note) or ""
        return string.format(L["ADV_" .. code], e.a or "?") .. note
    elseif code == "LINK_BELOW" then
        return string.format(L.ADV_LINK_BELOW, e.a or "?", L["STATUS_" .. (e.method or "unlikely"):upper()] or "?")
    elseif code == "ONLINE_CONFLICT" then
        return string.format(L.ADV_ONLINE_CONFLICT, e.a or "?", e.b or "?",
            e.last and date(L.CONFLICT_DATE_FORMAT, e.last) or "?")
    elseif code == "DROLE_CONFLICT" then
        return string.format(L.ADV_DROLE_CONFLICT,
            L["DROLE_SOURCE_" .. (e.method or "manual"):upper()], W.RoleNames(e.roles),
            L["DROLE_SOURCE_" .. (e.other or "public"):upper()], W.RoleNames(e.otherRoles))
    end
    return string.format(L[key], tostring(e.a or "?"), tostring(e.b or "?"))
end

local function adviceShort(e)
    return L["ADV_SHORT_" .. e.code]
end

-- All advice entries of a row: { { entry, char or nil } }
local function rowAdvice(row)
    local list = {}
    for _, e in ipairs(row.advice or {}) do
        list[#list + 1] = { e = e }
    end
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        for _, e in ipairs(c.advice or {}) do
            list[#list + 1] = { e = e, char = c }
        end
    end
    return list
end

local function shortList(entries)
    local seen, out = {}, {}
    for _, item in ipairs(entries) do
        local s = adviceShort(item.e or item)
        if not seen[s] then
            seen[s] = true
            out[#out + 1] = s
        end
    end
    return table.concat(out, ", ")
end

-- Full hint texts of a row (used by export); alts are prefixed with their name.
local function hintList(row)
    local list = {}
    for _, item in ipairs(rowAdvice(row)) do
        local t = adviceText(item.e)
        if item.char and row.player and item.char ~= row.player.main then
            t = item.char.name .. ": " .. t
        end
        list[#list + 1] = t
    end
    return list
end

-- Text helpers -------------------------------------------------------------------

local function statusText(status)
    return W.Colorize(L["STATUS_" .. status:upper()], W.STATUS_COLORS[status] or { 1, 1, 1 })
end

local function charText(c)
    local name = W.Colorize(c.name, W.ClassColor(c.classFile))
    if c.online then
        name = name .. " " .. W.ICON_ONLINE
    end
    return name
end

-- Zone of a character; grey while offline (the place where it logged out).
local function zoneText(c)
    if not c or not c.zone then
        return ""
    end
    return c.online and c.zone or ("|cff888888" .. c.zone .. "|r")
end

local function playerText(row)
    local p = row.player
    if not p then
        return "|cff777777-|r"
    end
    local s = charText(p.main)
    local n = #altChars(row) -- always all alts, also with the online filter
    if n > 0 then
        s = s .. string.format(" |cff33dd33(+%d)|r", n)
    end
    return s
end

-- Which notes take part in the assignment (the officer note only if the rank may read it).
local function notesUsed()
    local s = settings()
    return s.useNote and true or false, (s.useOfficerNote and ns.state.canViewOfficer ~= false) and true or false
end

-- Notes of a character; notes that are not used for the assignment are shown in grey. A prepared
-- (pending) note is shown in gold instead of the current one.
local function notesText(c)
    if not c then
        return ""
    end
    local usePublic, useOfficer = notesUsed()
    local parts = {}
    local showOfficer = officerVisible()
    if memberMode() then
        if c.note and c.note ~= "" then
            parts[#parts + 1] = usePublic and c.note or ("|cff666666" .. c.note .. "|r")
        end
        if showOfficer and c.officerNote and c.officerNote ~= "" then
            parts[#parts + 1] = "|cff88aaff" .. c.officerNote .. "|r"
        end
        return table.concat(parts, " · ")
    end
    local pubPending, offPending = ns.PendingNotes.Get(c.fullName, "public"), ns.PendingNotes.Get(c.fullName, "officer")
    if pubPending or offPending then
        if pubPending then
            parts[#parts + 1] = "|cffffd100" .. pubPending .. "|r"
        elseif c.note and c.note ~= "" then
            parts[#parts + 1] = usePublic and c.note or ("|cff666666" .. c.note .. "|r")
        end
        if offPending then
            parts[#parts + 1] = "|cffffd100" .. offPending .. "|r"
        elseif showOfficer and c.officerNote and c.officerNote ~= "" then
            parts[#parts + 1] = (useOfficer and "|cff88aaff" or "|cff556070") .. c.officerNote .. "|r"
        end
        return table.concat(parts, " · ")
    end
    if c.note and c.note ~= "" then
        parts[#parts + 1] = usePublic and c.note or ("|cff666666" .. c.note .. "|r")
    end
    if showOfficer and c.officerNote and c.officerNote ~= "" then
        parts[#parts + 1] = (useOfficer and "|cff88aaff" or "|cff556070") .. c.officerNote .. "|r"
    end
    return table.concat(parts, " · ")
end

-- The attached group a character belongs to (nil for the main group of the row).
local function extraOf(row, c)
    for _, ex in ipairs(row.extras or {}) do
        if ex.player == c.player then
            return ex
        end
    end
    return nil
end

local function rankIssue(row, c)
    if row.rank and row.rank.state == "mismatch" then
        for _, issue in ipairs(row.rank.issues) do
            if issue.char == c then
                return issue
            end
        end
    end
    return nil
end

-- Rank column for one character of a row.
local function charRankText(row, c)
    local r = row.rank
    local name = c.rankName or ""
    if memberMode() then
        return name
    end
    if not r or r.state == "skipped" then
        return "|cff999999" .. name .. "|r"
    end
    if rankIssue(row, c) then
        local expectedName = ns.state.rankNames[r.expected] or ("#" .. r.expected)
        return W.ICON_BAD .. " " .. name .. " -> " .. expectedName
    elseif r.state == "unmapped" then
        return W.ICON_UNKNOWN .. " " .. name
    end
    return W.ICON_OK .. " " .. name
end

local function rankText(row)
    if not row.player then
        return ""
    end
    local s = charRankText(row, row.player.main)
    -- the main is fine, but alts are not
    if row.rank and row.rank.state == "mismatch" and not rankIssue(row, row.player.main) then
        s = s .. string.format(" |cffff6666(%d %s)|r", #row.rank.issues, L.TOOLTIP_TWINK)
    end
    return s
end

local function sideText(row)
    if row.side == "discordOnly" then
        return L.SIDE_DISCORD_ONLY
    elseif row.side == "wowOnly" then
        return L.SIDE_WOW_ONLY
    end
    return nil
end

local function altReasonText(c, row)
    if row and row.player and c.player ~= row.player then
        return L.TOOLTIP_ALT_REASON_DISCORD
    elseif c.manualTwink then
        return L.TOOLTIP_ALT_REASON_MANUAL
    elseif c.twinkReason == "rank" then
        return L.TOOLTIP_ALT_REASON_RANK
    elseif c.twinkReason == "note" then
        return L.TOOLTIP_ALT_REASON_NOTE
    end
    return nil
end

-- Filtering and sorting --------------------------------------------------------------

-- Search (fuzzy, over all columns; see Matching/Search.lua) ----------------------------

-- Searchable fields per row, built on first use. Rows are new tables after every comparison
-- run, so the cache never holds outdated texts.
local searchIndex = setmetatable({}, { __mode = "k" })
-- current query: words, time conditions on the last login ("1T", "> 1 Monat"), level ranges ("20-30"),
-- typo tolerance and a generation counter for the per-row result cache
local search = { query = nil, words = {}, conds = {}, levels = {}, typos = true, gen = 0 }
-- show search hits even if other filters hide them (switched by the hint next to the notes row)
local showAllHits = false

local FIELD_LABELS = {
    status = "COL_STATUS", discord = "SEARCH_FIELD_DISCORD", roles = "SEARCH_FIELD_ROLES",
    char = "COL_CHARACTER", realm = "SEARCH_FIELD_REALM", note = "SEARCH_FIELD_NOTE",
    officerNote = "SEARCH_FIELD_OFFICER_NOTE", rank = "COL_RANK", class = "SEARCH_FIELD_CLASS",
    level = "COL_LEVEL", hints = "COL_HINTS", dungeonRoles = "COL_DUNGEON_ROLES",
    professions = "TOOLTIP_PROFESSIONS", zone = "COL_ZONE",
}

local function rowFields(row)
    local idx = searchIndex[row]
    if idx and idx.member == memberMode() then
        return idx
    end
    local fields = {}
    local function add(key, text, owner)
        local fld = ns.Search.field(key, text, owner)
        if fld then
            fields[#fields + 1] = fld
        end
    end
    local member = memberMode()
    if not member then
        add("status", L["STATUS_" .. row.status:upper()])
        add("status", sideText(row))
    end
    if row.member and not member then
        add("discord", row.member.display)
        add("roles", table.concat(row.member.roles, " "))
    end
    local main = row.player and row.player.main
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        local owner = (c ~= main) and c or nil
        add("char", c.name, owner)
        add("realm", c.realm, owner)
        add("note", c.note, owner)
        if officerVisible() then
            add("officerNote", c.officerNote, owner)
        end
        add("rank", c.rankName, owner)
        add("class", c.className, owner)
        add("zone", c.zone, owner)
        add("level", c.level and tostring(c.level), owner)
        add("dungeonRoles", W.RoleNames(c.dungeonRoles), owner)
        add("professions", W.ProfessionNames(c.professions), owner)
    end
    if not member then
        for _, item in ipairs(rowAdvice(row)) do
            local owner = (item.char and item.char ~= main) and item.char or nil
            add("hints", tostring(adviceShort(item.e) or "") .. " " .. adviceText(item.e), owner)
        end
    end
    idx = { fields = fields, member = member }
    searchIndex[row] = idx
    return idx
end

local function setQuery(text)
    local q = ns.Util.trim(text or "")
    local typos = settings().searchTypos ~= false
    if q ~= search.query or typos ~= search.typos then
        search.query, search.typos = q, typos
        local conds, rest = ns.Search.parseTime(q)
        search.conds = conds
        search.levels, rest = ns.Search.parseLevel(rest)
        rest = ns.Util.trim(rest)
        search.words = (rest ~= "") and ns.Search.parse(rest) or {}
        search.gen = search.gen + 1
    end
    return #search.words > 0 or #search.conds > 0 or #search.levels > 0
end

local function isSearching()
    return #search.words > 0 or #search.conds > 0 or #search.levels > 0
end

-- Search hits per line: a line (the main with the fields of the whole row, or one alt with its own
-- fields) is a hit if it contains every word and its last login and level meet the conditions.
-- Returns { main = bool, alts = { [char] = true }, any = bool } (cached per query).
local function lineHits(row)
    local idx = rowFields(row)
    if idx.gen == search.gen and idx.lines then
        return idx.lines
    end
    local main = row.player and row.player.main
    local byOwner = { [false] = {} }
    for _, fld in ipairs(idx.fields) do
        local k = fld.owner or false
        byOwner[k] = byOwner[k] or {}
        table.insert(byOwner[k], fld)
    end
    local function hit(owner, c)
        if #search.words > 0 and not ns.Search.match(byOwner[owner] or {}, search.words, search.typos) then
            return false
        end
        if #search.conds > 0 and not ns.Search.matchTime(c, search.conds) then
            return false
        end
        if not ns.Search.matchLevel(c, search.levels) then
            return false
        end
        return true
    end
    local lines = { alts = {} }
    lines.main = hit(false, main)
    lines.any = lines.main
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        if c ~= main and hit(c, c) then
            lines.alts[c] = true
            lines.any = true
        end
    end
    idx.gen, idx.lines = search.gen, lines
    return lines
end

local function matchesSearch(row)
    if not isSearching() then
        return true
    end
    return lineHits(row).any
end


-- Fields of a row that contain one of the search words.
local function searchHits(row)
    if not isSearching() then
        return {}
    end
    local _, hits = ns.Search.match(rowFields(row).fields, search.words, search.typos, true)
    return hits or {}
end

-- "Found in" text for the tooltip; `char` limits it to the fields of one alt.
local function foundInText(row, char)
    local seen, parts = {}, {}
    if #search.conds > 0 then
        seen[L.COL_LASTON] = true
        parts[#parts + 1] = L.COL_LASTON
    end
    if #search.levels > 0 then
        seen[L.COL_LEVEL] = true
        parts[#parts + 1] = L.COL_LEVEL
    end
    for _, fld in ipairs(searchHits(row)) do
        if char == nil or fld.owner == char then
            local label = L[FIELD_LABELS[fld.key] or "COL_STATUS"]
            if fld.owner and char == nil then
                label = label .. " (" .. fld.owner.name .. ")"
            end
            if not seen[label] then
                seen[label] = true
                parts[#parts + 1] = label
            end
        end
    end
    return table.concat(parts, ", ")
end

local ROLE_ORDER = { tank = 1, heal = 2, melee = 3, ranged = 4 }

-- The character of a row that was online last (online: 0 hours); nil if the game told nothing.
-- A player is as "long gone" as their most recently played character.
local function lastOnlineChar(row)
    local best
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        if c.offlineHours and (not best or c.offlineHours < best.offlineHours) then
            best = c
        end
    end
    return best
end

local function sortValue(row, key)
    if key == "status" then
        return Matcher.STATUS_ORDER[row.status] or 9
    elseif key == "discord" then
        return row.member and ns.Text.key(row.member.display) or "~"
    elseif key == "char" then
        return row.player and ns.Text.key(row.player.main.name) or "~"
    elseif key == "level" then
        -- the main's level; rows without a character come last in both directions
        local level = row.player and row.player.main.level
        return level or (filters().sortAsc ~= false and 1e9 or -1)
    elseif key == "notes" then
        return row.player and ns.Text.key(row.player.main.note or "") or "~"
    elseif key == "rank" then
        local r = row.rank
        local order = { mismatch = 1, unmapped = 2, ok = 3, skipped = 4 }
        return r and order[r.state] or 5
    elseif key == "zone" then
        local zone = row.player and row.player.main.zone
        return zone and ns.Text.key(zone) or "~"
    elseif key == "hints" then
        return -#rowAdvice(row)
    elseif key == "profs" then
        local list = row.player and row.player.main.professions
        return (list and list[1]) and ns.Text.key(table.concat(list, " ")) or "~"
    elseif key == "roles" then
        local r = row.player and row.player.main.dungeonRoles
        return (r and r[1]) and (ROLE_ORDER[r[1]] * 10 + (r[2] and ROLE_ORDER[r[2]] or 0)) or 99
    elseif key == "lastOnline" then
        -- ascending: online first, then the most recent logins; unknown at the end
        local c = lastOnlineChar(row)
        return c and c.offlineHours or 1e9
    end
    return 0
end

-- Profession filter: a row matches if one of its characters has the profession ("none": the main has none).
local function matchesProfession(row, prof)
    if prof == "all" or not prof then
        return true
    end
    if not row.player then
        return false
    end
    if prof == "none" then
        return #(row.player.main.professions or {}) == 0
    end
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        for _, p in ipairs(c.professions or {}) do
            if p == prof then
                return true
            end
        end
    end
    return false
end

-- Dungeon role filter: a row matches if one of its characters has the role ("none": the main has none).
local function matchesRole(row, role)
    if role == "all" or not role then
        return true
    end
    if not row.player then
        return false
    end
    if role == "none" then
        return #(row.player.main.dungeonRoles or {}) == 0
    end
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        for _, r in ipairs(c.dungeonRoles or {}) do
            if r == role then
                return true
            end
        end
    end
    return false
end

-- Sort value of one character for the character columns (nil: no value).
local function charSortValue(c, key)
    if key == "char" then
        return ns.Text.key(c.name)
    elseif key == "level" then
        return c.level
    elseif key == "notes" then
        return ns.Text.key(c.note or "")
    elseif key == "profs" then
        local list = c.professions
        return (list and list[1]) and ns.Text.key(table.concat(list, " ")) or nil
    elseif key == "roles" then
        local r = c.dungeonRoles
        return (r and r[1]) and (ROLE_ORDER[r[1]] * 10 + (r[2] and ROLE_ORDER[r[2]] or 0)) or nil
    elseif key == "zone" then
        return c.zone and ns.Text.key(c.zone) or nil
    elseif key == "lastOnline" then
        return c.offlineHours
    end
end

local CHAR_SORT_FALLBACK = { char = "~", notes = "~", profs = "~", zone = "~", roles = 99, lastOnline = 1e9 }

-- Sort value of a row whose main line is filtered out (greyed context): only its listed alts count,
-- the best of them in sort direction. Row columns (status, Discord, rank, hints) stay as they are.
local function contextSortValue(row, key, alts, asc)
    if CHAR_SORT_FALLBACK[key] == nil and key ~= "level" then
        return sortValue(row, key)
    end
    local best
    for _, c in ipairs(alts) do
        local v = charSortValue(c, key)
        if v ~= nil and (best == nil or (asc and v < best) or (not asc and v > best)) then
            best = v
        end
    end
    if best ~= nil then
        return best
    end
    if key == "level" then
        return asc and 1e9 or -1
    end
    return CHAR_SORT_FALLBACK[key]
end

-- Sort rows by the column the user chose (ties: Discord name, then character). `lines` (optional):
-- the passing lines per row; a row whose main line does not pass is sorted by its listed alts only,
-- otherwise by its main alone.
local function sortRows(out, member, lines)
    local fl = filters()
    local key, asc = fl.sortKey or "status", fl.sortAsc ~= false
    if key == "expand" then
        key = "status"
    end
    if member and (key == "status" or key == "discord" or key == "hints") then
        key = "char"
    end
    local cache = {}
    local function value(row, k)
        local c = cache[row]
        if not c then
            c = {}
            cache[row] = c
        end
        if c[k] == nil then
            local l = lines and lines[row]
            if l and l.alts and not l.mainPass and #l.alts > 0 then
                c[k] = contextSortValue(row, k, l.alts, k ~= key or asc)
            elseif k == "lastOnline" and l and row.player
                and (l.alts ~= nil or (#shownAlts(row) > 0 and isOpen(row))) then
                -- alts listed below: the main line shows (and sorts by) the main's own value
                c[k] = contextSortValue(row, k, { row.player.main }, asc)
            else
                c[k] = sortValue(row, k)
            end
        end
        return c[k]
    end
    ns.Util.stableSort(out, function(a, b)
        local va, vb = value(a, key), value(b, key)
        if va == vb then
            local sa, sb = value(a, "discord"), value(b, "discord")
            if sa == sb then
                return value(a, "char") < value(b, "char")
            end
            return sa < sb
        end
        if asc then
            return va < vb
        end
        return va > vb
    end)
end

-- Line filters: the search, the online filter and the character type decide line by line (main or
-- alt) what is listed. A row is listed if one of its lines passes; its main line then heads the
-- passing alts and is greyed out if it does not pass itself ("context").
local function lineFilterActive()
    return isSearching() or onlineFilter() or charType() ~= "all"
end

-- Lines of a row that pass the line filters: mainPass, list of passing alts. `searchOnly`: only the
-- search counts (search hits hidden by other filters, shown on request).
local function passingLines(row, searchOnly)
    local searching = isSearching()
    local hits = searching and lineHits(row) or nil
    if not row.player then
        -- Discord member without a character (officer view): only the search applies
        local ok = (searchOnly or (charType() == "all" and not onlineFilter())) and (not hits or hits.main)
        return ok, {}
    end
    local ct = (not searchOnly) and charType() or "all"
    local online = (not searchOnly) and onlineFilter()
    local function pass(c, isMainLine, isHit)
        if ct == "mains" and not isMainLine then
            return false
        elseif ct == "twinks" and isMainLine then
            return false
        elseif online and not c.online then
            return false
        elseif hits and not isHit then
            return false
        end
        return true
    end
    local main = row.player.main
    -- a twink whose main is not known heads its own row, but it is a twink
    local mainPass = pass(main, not row.player.orphan, hits and hits.main)
    local alts = {}
    for _, c in ipairs(altChars(row)) do
        if pass(c, false, hits and hits.alts[c]) then
            alts[#alts + 1] = c
        end
    end
    return mainPass, alts
end

-- How each listed row is shown: { context = main line greyed, expanded = alts listed below }.
local lineState = setmetatable({}, { __mode = "k" })

local function filteredRows()
    local res = results()
    if not res then
        return {}
    end
    local f = filters()
    local searching = setQuery(f.search)
    if not searching then
        showAllHits = false
    end
    local lineFilter = lineFilterActive()
    local out, lines = {}, {}
    local hidden = 0 -- search hits hidden by the other filters
    local member = memberMode()
    for _, row in ipairs(res.rows) do
        local hit = matchesSearch(row)
        local mainPass, alts = true, nil
        if lineFilter then
            mainPass, alts = passingLines(row)
        end
        -- member mode: no status, side, rank or hint filters (their controls are hidden), and no
        -- Discord members without a character
        local ok = (member or f.status[row.status]) and (not lineFilter or mainPass or #alts > 0)
        if member and not row.player then
            ok, hit = false, false
        end
        -- member mode: twinks whose main is not known can be hidden (Settings)
        if member and row.player and row.player.orphan and not row.member and settings().orphanDisplay == "hide" then
            ok, hit = false, false
        end
        if ok and not member and f.side ~= "all" and row.side ~= f.side then
            ok = false
        end
        if ok and not member and f.rankMismatch and not (row.rank and row.rank.state == "mismatch") then
            ok = false
        end
        if ok and not member and f.ruleIssues and not row.hasAdvice then
            ok = false
        end
        if ok and not matchesRole(row, f.dungeonRole) then
            ok = false
        end
        if ok and not matchesProfession(row, f.profession) then
            ok = false
        end
        if searching and hit and not ok then
            if showAllHits then
                ok = true
                mainPass, alts = passingLines(row, true)
            else
                hidden = hidden + 1
            end
        end
        if ok then
            out[#out + 1] = row
            lines[row] = { mainPass = mainPass, alts = alts }
        end
    end
    sortRows(out, member, lines)

    -- alts below their main: with a line filter the passing alts (the main heads them, greyed out
    -- unless it passes itself), otherwise all alts of unfolded players
    local items = {}
    lineState = setmetatable({}, { __mode = "k" })
    for _, row in ipairs(out) do
        items[#items + 1] = row
        local l = lines[row]
        local list = {}
        if l.alts then
            list = l.alts
        else
            local alts = shownAlts(row)
            if #alts > 0 and isOpen(row) then
                list = alts
            end
        end
        for _, c in ipairs(list) do
            items[#items + 1] = { kind = "child", row = row, char = c }
        end
        lineState[row] = { context = l.alts ~= nil and not l.mainPass, expanded = #list > 0,
            filtered = l.alts ~= nil }
    end
    return items, out, hidden
end

-- The export always contains every row, whatever the filters show (sorted like the list).
local function exportRows()
    local res = results()
    local out = {}
    local member = memberMode()
    for _, row in ipairs(res and res.rows or {}) do
        if not member or row.player then
            out[#out + 1] = row
        end
    end
    sortRows(out, member)
    return out
end

-- Tooltip ----------------------------------------------------------------------------

local function reasonText(r)
    if not r then
        return nil
    end
    local src = L["SOURCE_" .. (r.source or "name"):upper()]
    local kind = L["KIND_" .. (r.kind or "exact"):upper()]
    return string.format(L.REASON_FORMAT, r.word or "?", src, r.target or "?", kind, r.value * 100)
end

local function addCharLines(c, label)
    -- the level only if its column is hidden
    local level = columnShown("level") and "" or string.format(" |cffaaaaaa(%s)|r", c.level or "?")
    GameTooltip:AddDoubleLine((label and (label .. ": ") or "") .. charText(c) .. level,
        c.rankName or "", 1, 1, 1, 0.8, 0.8, 0.8)
    local usePublic, useOfficer = notesUsed()
    local unused = " |cff888888(" .. L.TOOLTIP_NOTE_UNUSED .. ")|r"
    if c.note and c.note ~= "" then
        GameTooltip:AddLine("   " .. L.NOTE_PUBLIC .. ": " .. c.note .. (usePublic and "" or unused), 0.9, 0.9, 0.9, true)
    end
    if officerVisible() and c.officerNote and c.officerNote ~= "" then
        GameTooltip:AddLine("   " .. L.NOTE_OFFICER .. ": " .. c.officerNote .. (useOfficer and "" or unused), 0.55, 0.7, 1, true)
    end
    -- where a value comes from; an officer note the player may not read is not named
    local function source(prefix, src)
        if src == "officer" and not officerVisible() then
            return ""
        end
        return " |cff888888(" .. L[prefix .. src:upper()] .. ")|r"
    end
    if c.professionSource then
        local names = #(c.professions or {}) > 0 and W.ProfessionNames(c.professions) or L.PROF_NONE
        GameTooltip:AddLine(string.format("   %s: %s%s", L.TOOLTIP_PROFESSIONS, names,
            source("PROF_SOURCE_", c.professionSource)), 0.9, 0.9, 0.9, true)
    end
    for _, kind in ipairs({ "public", "officer" }) do
        local pending = not memberMode() and ns.PendingNotes.Get(c.fullName, kind)
        if pending then
            GameTooltip:AddLine(string.format("   %s %s: %s", W.NoteIcon(kind, 12),
                (kind == "officer") and L.PENDING_TOOLTIP_OFFICER or L.PENDING_TOOLTIP_PUBLIC, pending), 1, 0.82, 0, true)
        end
    end
    if c.dungeonRoleSource then
        local names = #(c.dungeonRoles or {}) > 0 and W.RoleNames(c.dungeonRoles, true) or L.DROLE_NONE
        GameTooltip:AddLine(string.format("   %s: %s%s", L.COL_DUNGEON_ROLES_LONG, names,
            source("DROLE_SOURCE_", c.dungeonRoleSource)), 0.9, 0.9, 0.9, true)
    end
    if c.zone then
        GameTooltip:AddLine(string.format("   %s: %s", c.online and L.COL_ZONE or L.ZONE_LAST, c.zone), 0.9, 0.9, 0.9)
    end
    -- how long ago the character was online
    if c.online then
        GameTooltip:AddLine("   " .. L.LASTON_TOOLTIP_ONLINE, 0.3, 1, 0.3)
    elseif W.LastOnlineUnit(c) then
        GameTooltip:AddLine(string.format("   %s: %s", L.COL_LASTON, W.LastOnlineLong(c)), 0.9, 0.9, 0.9)
    end
end

local function addAdviceLines(entries, row)
    if #entries == 0 then
        return
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.TOOLTIP_ADVICE, 1, 0.82, 0)
    for _, item in ipairs(entries) do
        local t = adviceText(item.e)
        if item.char and row and row.player and item.char ~= row.player.main then
            t = item.char.name .. ": " .. t
        end
        GameTooltip:AddLine("- " .. t, 1, 0.7, 0.3, true)
    end
end

-- The tooltip sits a little to the right of the cursor so the hand pointer does not cover it.
local TOOLTIP_OFFSET_X, TOOLTIP_OFFSET_Y = 24, 0

-- Member mode: the characters of the row, without statuses, Discord, ranks and hints.
local function showMemberTooltip(owner, row)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", TOOLTIP_OFFSET_X, TOOLTIP_OFFSET_Y)
    for i, c in ipairs(ns.Advice.rowChars(row)) do
        if i > 1 then
            GameTooltip:AddLine(" ")
        end
        -- a twink whose main is not known is just a character for members (no "main" label)
        local label
        if row.player and c == row.player.main then
            label = (not row.player.orphan) and L.TOOLTIP_MAIN or nil
        else
            label = L.TOOLTIP_TWINK
        end
        addCharLines(c, label)
    end
    local found = isSearching() and foundInText(row) or ""
    if found ~= "" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.TOOLTIP_FOUND_IN .. " " .. found, 0.4, 1, 0.4, true)
    end
    GameTooltip:AddLine(" ")
    if #shownAlts(row) > 0 and not onlineFilter() then
        GameTooltip:AddLine(L.TOOLTIP_EXPAND, 0.5, 0.5, 0.5, true)
    end
    GameTooltip:AddLine(L.TOOLTIP_RIGHTCLICK, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function showRowTooltip(owner, row)
    if memberMode() then
        showMemberTooltip(owner, row)
        return
    end
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", TOOLTIP_OFFSET_X, TOOLTIP_OFFSET_Y)
    GameTooltip:AddLine(statusText(row.status) .. (row.score and row.status ~= "confirmed"
        and string.format("  |cffaaaaaa%d%%|r", row.score * 100) or ""))
    if row.status == "confirmed" then
        GameTooltip:AddLine(L.TOOLTIP_FIXED, 0.3, 0.85, 1)
    end
    local side = sideText(row)
    if side then
        GameTooltip:AddLine(side, 1, 0.6, 0.6)
    end
    local found = isSearching() and foundInText(row) or ""
    if found ~= "" then
        GameTooltip:AddLine(L.TOOLTIP_FOUND_IN .. " " .. found, 0.4, 1, 0.4, true)
    end
    if row.member then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(L.COL_DISCORD, row.member.display, 0.6, 0.8, 1, 1, 1, 1)
        if #row.member.roles > 0 then
            GameTooltip:AddLine(L.TOOLTIP_ROLES .. ": " .. table.concat(row.member.roles, ", "), 0.8, 0.8, 0.8, true)
        end
    end
    if row.player then
        GameTooltip:AddLine(" ")
        for _, c in ipairs(ns.Advice.rowChars(row)) do
            addCharLines(c, (c == row.player.main) and L.TOOLTIP_MAIN or L.TOOLTIP_TWINK)
        end
    end
    if row.reasons then
        local any = false
        for _, r in pairs(row.reasons) do
            local t = reasonText(r)
            if t then
                if not any then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(L.TOOLTIP_REASONS, 1, 0.82, 0)
                    any = true
                end
                GameTooltip:AddLine("  " .. t, 0.9, 0.9, 0.9, true)
            end
        end
    end
    if row.rank and row.rank.state == "mismatch" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format(L.TOOLTIP_RANK_EXPECTED, row.rank.role,
            ns.state.rankNames[row.rank.expected] or row.rank.expected), 1, 0.4, 0.4, true)
        for _, issue in ipairs(row.rank.issues) do
            GameTooltip:AddLine(string.format("  %s: %s (%s)", issue.char.name, issue.actualName or "?",
                issue.dir == "high" and L.RANK_TOO_HIGH or L.RANK_TOO_LOW), 1, 0.6, 0.6)
        end
    elseif row.rank and row.rank.state == "unmapped" then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.TOOLTIP_RANK_UNMAPPED, 0.7, 0.7, 0.7, true)
    end
    -- only the hints of this line: the main character (or the Discord member); alts have their own lines
    local own, altCount = {}, 0
    for _, e in ipairs(row.advice or {}) do
        own[#own + 1] = { e = e }
    end
    local main = row.player and row.player.main
    for _, c in ipairs(ns.Advice.rowChars(row)) do
        if c == main then
            for _, e in ipairs(c.advice or {}) do
                own[#own + 1] = { e = e }
            end
        elseif #(c.advice or {}) > 0 then
            altCount = altCount + 1
        end
    end
    addAdviceLines(own, row)
    if altCount > 0 then
        if #own == 0 then
            GameTooltip:AddLine(" ")
        end
        GameTooltip:AddLine(string.format(L.TOOLTIP_ADVICE_ALTS, altCount), 1, 0.6, 0.3, true)
    end
    if #row.alternatives > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.TOOLTIP_ALTERNATIVES, 1, 0.82, 0)
        for _, alt in ipairs(row.alternatives) do
            local name = alt.player and alt.player.main.name or (alt.member and alt.member.display) or "?"
            GameTooltip:AddDoubleLine("  " .. name, string.format("%d%%", alt.score * 100), 0.9, 0.9, 0.9, 0.7, 0.7, 0.7)
        end
    end
    GameTooltip:AddLine(" ")
    if #shownAlts(row) > 0 and not onlineFilter() then
        GameTooltip:AddLine(L.TOOLTIP_EXPAND, 0.5, 0.5, 0.5, true)
    end
    GameTooltip:AddLine(L.TOOLTIP_RIGHTCLICK, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function showChildTooltip(owner, item)
    local row, c = item.row, item.char
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", TOOLTIP_OFFSET_X, TOOLTIP_OFFSET_Y)
    addCharLines(c, L.TOOLTIP_TWINK)
    local found = isSearching() and foundInText(row, c) or ""
    if found ~= "" then
        GameTooltip:AddLine(L.TOOLTIP_FOUND_IN .. " " .. found, 0.4, 1, 0.4, true)
    end
    local member = memberMode()
    local ex = not member and extraOf(row, c)
    if ex then
        GameTooltip:AddLine(statusText(ex.status) .. (ex.status ~= "confirmed" and ex.score
            and string.format("  |cffaaaaaa%d%%|r", ex.score * 100) or ""))
    end
    local main = row.player and row.player.main
    if main then
        -- members only see that it is an alt, not how the addon found out
        local reason = not member and altReasonText(c, row) or nil
        GameTooltip:AddLine(string.format(L.TOOLTIP_ALT_OF, main.name) .. (reason and (" (" .. reason .. ")") or ""),
            0.8, 0.8, 0.8, true)
    end
    if row.member and not member then
        GameTooltip:AddDoubleLine(L.COL_DISCORD, row.member.display, 0.6, 0.8, 1, 1, 1, 1)
    end
    local entries = {}
    for _, e in ipairs(not member and c.advice or {}) do
        entries[#entries + 1] = { e = e }
    end
    addAdviceLines(entries)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.TOOLTIP_RIGHTCLICK, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

-- Context menu ------------------------------------------------------------------------

local function whisper(c)
    local fn = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
    if fn then
        fn(ns.Roster.WhisperTarget(c))
    else
        ns.Engine.Print(L.WHISPER_UNAVAILABLE)
    end
end

ns.UI.Whisper = whisper

local function assignAlt(c, mainFullName)
    local ok, err = ns.Engine.SetAltOf(c.fullName, mainFullName)
    if ok then
        local target = ns.Engine.FindChar(mainFullName)
        ns.Engine.Print(string.format(L.ALT_ASSIGNED, c.name, target and target.name or mainFullName))
    elseif err then
        ns.Engine.Print(L[err])
    end
end

-- Find a character of the current results by (short or full) name.
local function findCharByName(name)
    local res = results()
    local key = ns.Text.key(name)
    for _, r in ipairs(res and res.rows or {}) do
        for _, c in ipairs(ns.Advice.rowChars(r)) do
            if ns.Text.key(c.name) == key or ns.Text.key(c.fullName) == key then
                return c
            end
        end
    end
    return nil
end

-- The context menu always lists every action. Actions that are not possible for an entry are greyed
-- out; their tooltip says why.

-- Menu entry: enabled with `func`, or greyed out with the reason `na`.
local function entry(text, func, na)
    if na then
        return { text = text, disabled = true, tooltip = na, tooltipTitle = text }
    end
    return { text = text, func = func }
end

local function section(text)
    return { text = "|cffffd100" .. text .. "|r", isTitle = true }
end

-- Mains of all groups shown with a row (the main group and attached groups).
local function rowMains(row)
    local list = {}
    if row.player then
        list[#list + 1] = row.player.main.fullName
    end
    for _, ex in ipairs(row.extras or {}) do
        list[#list + 1] = ex.player.main.fullName
    end
    return list
end

-- True if character `c` is held in this row by a fixed assignment (its own or that of its group main).
local function currentDecisions()
    local g = ns.DB.Guild()
    return g and g.decisions
end

local function isFixed(row, c)
    local m = row.member
    if not m or not c then
        return false
    end
    if ns.Engine.IsConfirmed(m.key, c.fullName) then
        return true
    end
    if c.player == row.player then
        return row.status == "confirmed"
    end
    local ex = extraOf(row, c)
    return ex and ex.linked and true or false
end

-- Separate character `c` (with its group, if it is a group main) from the row's Discord member.
-- Fixed assignments need a confirmation first.
local function unlink(row, c)
    local m = row.member
    local function doIt()
        ns.Engine.Unlink(m.key, c.fullName)
        ns.Engine.Print(string.format(L.UNLINKED, c.name, m.display))
    end
    if isFixed(row, c) then
        -- the fixed assignment may also come from the group main: it is lost either way
        local counts = ns.Protect.Links(currentDecisions(), m.key, c.fullName)
        if not counts.links then
            counts.links = 1
        end
        ns.Dialogs.ShowDeleteWarning(L.UNLINK_TITLE, string.format(L.UNLINK_CONFIRM, c.name, m.display, m.display),
            counts, doIt, L.PROTECT_UNLINK)
    else
        doIt()
    end
end

-- Display name of a Discord member of the last run.
local function memberDisplay(memberKey)
    for _, m in ipairs(results() and results().members or {}) do
        if m.key == memberKey then
            return m.display
        end
    end
    return memberKey
end

-- Fix characters to a Discord member; asks first if one of them is fixed to another member.
local function confirmTo(memberKey, chars)
    local list = type(chars) == "table" and chars or { chars }
    local d = currentDecisions()
    local counts = ns.Protect.OtherLinks(d, memberKey, list)
    if not counts.links then
        ns.Engine.Confirm(memberKey, list)
        return
    end
    local names = {}
    for _, name in ipairs(list) do
        if d.links[name] and d.links[name] ~= memberKey then
            local ch = ns.Engine.FindChar(name)
            names[#names + 1] = string.format("%s (%s)", ch and ch.name or name, memberDisplay(d.links[name]))
        end
    end
    ns.Dialogs.ShowDeleteWarning(L.OVERWRITE_LINK_TITLE,
        string.format(L.OVERWRITE_LINK_CONFIRM, table.concat(names, ", "), memberDisplay(memberKey)), counts,
        function()
            ns.Engine.Confirm(memberKey, list)
        end, L.PROTECT_OVERWRITE)
end

-- Assignment section. `c` is the character the menu was opened for (main of the row or an alt).
local function addAssignActions(items, row, c, isChild)
    local E = ns.Engine
    local m, p = row.member, row.player
    local ignored = row.status == "ignored"
    items[#items + 1] = section(L.MENU_SECTION_ASSIGN)

    -- the characters this menu works on: the whole row, or the one alt
    local targets = isChild and { c.fullName } or rowMains(row)
    local naPair = (not m and L.NA_NO_DISCORD) or (not c and L.NA_NO_CHAR) or (ignored and L.NA_IGNORED) or nil
    local allFixed, anyFixed = true, false
    if m then
        for _, name in ipairs(targets) do
            if E.IsConfirmed(m.key, name) then
                anyFixed = true
            else
                allFixed = false
            end
        end
    end
    if isChild then
        allFixed = isFixed(row, c)
    end

    items[#items + 1] = entry(L.MENU_CONFIRM, function()
        confirmTo(m.key, targets)
    end, naPair or (allFixed and L.NA_CONFIRMED) or nil)

    items[#items + 1] = entry(L.MENU_UNCONFIRM, function()
        local names = {}
        for _, name in ipairs(targets) do
            if E.IsConfirmed(m.key, name) then
                local ch = E.FindChar(name)
                names[#names + 1] = ch and ch.name or name
            end
        end
        ns.Dialogs.ShowDeleteWarning(L.UNCONFIRM_TITLE, string.format(L.UNCONFIRM_CONFIRM, table.concat(names, ", "), m.display),
            ns.Protect.Links(currentDecisions(), m.key, targets), function()
                E.Unconfirm(m.key, targets)
            end, L.PROTECT_UNCONFIRM)
    end, naPair or ((not anyFixed) and L.NA_NOT_CONFIRMED) or nil)

    items[#items + 1] = entry(L.MENU_UNLINK, function()
        unlink(row, c)
    end, naPair)

    -- other candidates: for the row, or for an alt that heads its own (attached) group
    local sub = { { text = L.MENU_ASSIGN_OTHER, isTitle = true } }
    if not ignored and c then
        if not isChild then
            for _, alt in ipairs(row.alternatives) do
                if m and alt.player then
                    sub[#sub + 1] = { text = string.format("%s (%d%%)", alt.player.main.name, alt.score * 100), func = function()
                        confirmTo(m.key, alt.player.main.fullName)
                    end }
                elseif p and alt.member then
                    sub[#sub + 1] = { text = string.format("%s (%d%%)", alt.member.display, alt.score * 100), func = function()
                        confirmTo(alt.member.key, p.main.fullName)
                    end }
                end
            end
        elseif c.player and c == c.player.main then
            for _, pc in ipairs(c.player.candidates or {}) do
                if pc.member ~= m and #sub < 7 then
                    sub[#sub + 1] = { text = string.format("%s (%d%%)", pc.member.display, pc.score * 100), func = function()
                        confirmTo(pc.member.key, c.fullName)
                    end }
                end
            end
        end
    end
    items[#items + 1] = { text = L.MENU_ASSIGN_OTHER, submenu = sub, disabled = #sub == 1,
        tooltip = #sub == 1 and ((ignored and L.NA_IGNORED) or (not c and L.NA_NO_CHAR) or L.NA_NO_CANDIDATES) or nil }

    items[#items + 1] = entry(L.MENU_ASSIGN_BY_NAME, function()
        ns.Dialogs.ShowInput(L.MENU_ASSIGN_BY_NAME, string.format(L.ASSIGN_BY_NAME_LABEL, m.display), "", function(name)
            local ch = findCharByName(name)
            if ch then
                confirmTo(m.key, ch.fullName)
            else
                E.Print(string.format(L.ASSIGN_NOT_FOUND, name))
            end
        end)
    end, (not m and L.NA_NO_DISCORD) or (ignored and L.NA_IGNORED) or nil)

    items[#items + 1] = entry(L.MENU_ASSIGN_MEMBER, function()
        ns.Dialogs.ShowInput(L.MENU_ASSIGN_MEMBER, string.format(L.ASSIGN_MEMBER_LABEL, c.name), "", function(name)
            local member = E.FindMember(name)
            if member then
                confirmTo(member.key, c.fullName)
            else
                E.Print(string.format(L.MEMBER_NOT_FOUND, name))
            end
        end)
    end, (not c and L.NA_NO_CHAR) or (ignored and L.NA_IGNORED) or nil)

    items[#items + 1] = entry(L.MENU_RESET, function()
        ns.Dialogs.ShowDeleteWarning(L.RESET_MEMBER_TITLE, string.format(L.RESET_MEMBER_CONFIRM, m.display),
            ns.Protect.Member(currentDecisions(), m.key), function()
                E.ResetMember(m.key)
            end, L.PROTECT_RESET)
    end, (not m and L.NA_NO_DISCORD) or ((not E.HasDecision(m.key)) and L.NA_NO_DECISIONS) or nil)
end

-- Character section: alt / main ------------------------------------------------------------
local function addAltActions(items, row, c)
    local E = ns.Engine
    local naChar = (not c and L.NA_NO_CHAR) or nil
    local na = naChar or (row.status == "ignored" and L.NA_IGNORED) or nil

    -- assign as alt of another player
    local sub = { { text = L.MENU_SET_ALT, isTitle = true } }
    if not na then
        if c.player then
            for _, sug in ipairs(ns.Advice.altSuggestions(c.player, 0)) do
                if #sub < 7 then
                    sub[#sub + 1] = { text = string.format(L.MENU_ALT_SUGGESTION, sug.player.main.name, sug.member.display),
                        func = function()
                            assignAlt(c, sug.player.main.fullName)
                        end }
                end
            end
        end
        sub[#sub + 1] = { text = L.MENU_SET_ALT_BY_NAME, func = function()
            ns.Dialogs.ShowInput(L.MENU_SET_ALT_BY_NAME, string.format(L.ALT_BY_NAME_LABEL, c.name), "", function(name)
                local target = findCharByName(name)
                if target then
                    assignAlt(c, target.fullName)
                else
                    E.Print(string.format(L.ASSIGN_NOT_FOUND, name))
                end
            end)
        end }
    end
    items[#items + 1] = { text = L.MENU_SET_ALT, submenu = sub, disabled = na ~= nil, tooltip = na }

    -- main: the character is shown as alt in this row or detected as alt
    local isRowMain = c and row.player and c == row.player.main
    items[#items + 1] = entry(L.MENU_MARK_MAIN, function()
        E.MarkMain(c.fullName)
    end, na or ((isRowMain and not c.isTwink) and L.NA_ALREADY_MAIN) or nil)

    items[#items + 1] = entry(L.MENU_RESET_ALT, function()
        ns.Dialogs.ShowDeleteWarning(L.RESET_ALT_TITLE, string.format(L.RESET_ALT_CONFIRM, c.name),
            ns.Protect.AltDecision(currentDecisions(), c.fullName), function()
                E.ResetAltDecision(c.fullName)
            end, L.PROTECT_RESET)
    end, na or ((not E.HasAltDecision(c.fullName)) and L.NA_NO_ALT_DECISION) or nil)
end

-- Dungeon roles of a character (manual; only the roles the class can take). Returns menu entries.
local function roleEntries(c)
    local E = ns.Engine
    local list = {}
    if not c then
        list[1] = entry(L.MENU_DUNGEON_ROLES, nil, L.NA_NO_CHAR)
        return list
    end
    local manual = E.GetManualDungeonRoles(c.fullName)
    -- choosing a role replaces the default of the class
    local current = manual or ns.DungeonRoles.Named(c)
    local has = {}
    for _, r in ipairs(current) do
        has[r] = true
    end
    for _, r in ipairs(ns.DungeonRoles.ClassRoles(c.classFile)) do
        local text = (has[r] and W.ICON_CHECK or W.ICON_NOCHECK) .. " " .. W.RoleIcon(r, 14) .. " " .. L["DROLE_" .. r:upper()]
        local full = not has[r] and #current >= ns.DungeonRoles.MAX
        list[#list + 1] = { text = text, disabled = full, tooltip = full and L.NA_DROLE_MAX or nil, tooltipTitle = text,
            func = function()
                local roles = {}
                for _, x in ipairs(current) do
                    if x ~= r then
                        roles[#roles + 1] = x
                    end
                end
                if not has[r] then
                    roles[#roles + 1] = r
                end
                E.SetDungeonRoles(c.fullName, roles)
            end }
    end
    local noneSet = manual and #manual == 0
    list[#list + 1] = { text = (noneSet and W.ICON_CHECK or W.ICON_NOCHECK) .. " " .. L.DROLE_NONE,
        disabled = noneSet or nil, func = function()
            E.SetDungeonRoles(c.fullName, {})
        end }
    list[#list + 1] = { text = L.MENU_DUNGEON_ROLES_AUTO, disabled = not manual or nil,
        tooltip = (not manual) and L.NA_NO_MANUAL_DROLE or nil, tooltipTitle = L.MENU_DUNGEON_ROLES_AUTO,
        func = function()
            ns.Dialogs.ShowDeleteWarning(L.MENU_DUNGEON_ROLES_AUTO, string.format(L.DROLE_AUTO_CONFIRM, c.name),
                { dungeonRoles = 1 }, function()
                    E.SetDungeonRoles(c.fullName, nil)
                end, L.PROTECT_RESET)
        end }
    return list
end

-- Professions of a character (manual; at most two main professions). Returns menu entries.
local function professionEntries(c)
    local E = ns.Engine
    local P = ns.Professions
    local list = {}
    if not c then
        list[1] = entry(L.MENU_PROFESSIONS, nil, L.NA_NO_CHAR)
        return list
    end
    local manual = E.GetManualProfessions(c.fullName)
    local current = manual or c.professions or {}
    local has, primaries = {}, 0
    for _, p in ipairs(current) do
        has[p] = true
        if P.IsPrimary(p) then
            primaries = primaries + 1
        end
    end
    for _, p in ipairs(P.LIST) do
        local text = (has[p] and W.ICON_CHECK or W.ICON_NOCHECK) .. " " .. W.ProfIcon(p, 14) .. " " .. L["PROF_" .. p:upper()]
        local full = not has[p] and P.IsPrimary(p) and primaries >= P.MAX_PRIMARY
        list[#list + 1] = { text = text, disabled = full, tooltip = full and L.NA_PROF_MAX or nil, tooltipTitle = text,
            func = function()
                local out = {}
                for _, x in ipairs(current) do
                    if x ~= p then
                        out[#out + 1] = x
                    end
                end
                if not has[p] then
                    out[#out + 1] = p
                end
                E.SetProfessions(c.fullName, out)
            end }
    end
    local noneSet = manual and #manual == 0
    list[#list + 1] = { text = (noneSet and W.ICON_CHECK or W.ICON_NOCHECK) .. " " .. L.PROF_NONE,
        disabled = noneSet or nil, func = function()
            E.SetProfessions(c.fullName, {})
        end }
    list[#list + 1] = { text = L.MENU_PROFESSIONS_AUTO, disabled = not manual or nil,
        tooltip = (not manual) and L.NA_NO_MANUAL_PROF or nil, tooltipTitle = L.MENU_PROFESSIONS_AUTO,
        func = function()
            ns.Dialogs.ShowDeleteWarning(L.MENU_PROFESSIONS_AUTO, string.format(L.PROF_AUTO_CONFIRM, c.name),
                { professions = 1 }, function()
                    E.SetProfessions(c.fullName, nil)
                end, L.PROTECT_RESET)
        end }
    return list
end

-- Prepare notes automatically for one character (asks first if prepared texts would be replaced).
local function autoPrepare(row, c)
    local s = settings()
    local replaced = ns.PendingNotes.AutoWouldReplace(row, c, s)
    local function doIt()
        local n = ns.PendingNotes.Auto(row, c, s)
        ns.Engine.Print(n > 0 and string.format(L.PENDING_AUTO_DONE, n, c.name) or string.format(L.PENDING_AUTO_NONE, c.name))
    end
    if replaced > 0 then
        ns.Dialogs.ShowDeleteWarning(L.PENDING_AUTO, string.format(L.PENDING_AUTO_REPLACE, c.name),
            { pendingNotes = replaced }, doIt, L.PROTECT_OVERWRITE)
    else
        doIt()
    end
end

-- Note actions of a character: prepare (by hand / from the templates), remove, copy a suggestion.
local function noteEntries(row, c)
    local list = {}
    if not c then
        list[1] = entry(L.MENU_PREPARE_NOTE, nil, L.NA_NO_CHAR)
        return list
    end
    local s = settings()
    for _, kind in ipairs({ "public", "officer" }) do
        local label = (kind == "officer") and L.MENU_PREPARE_OFFICER or L.MENU_PREPARE_PUBLIC
        local pending = ns.PendingNotes.Get(c.fullName, kind)
        local na = (kind == "officer" and ns.state.canViewOfficer == false) and L.NA_OFFICER_UNREADABLE or nil
        list[#list + 1] = entry(W.NoteIcon(kind, 14) .. " " .. label
            .. (pending and ("  |cffffd100" .. pending .. "|r") or ""), function()
            ns.Dialogs.ShowPrepareNote(row, c, kind)
        end, na)
    end
    local kinds = ns.PendingNotes.AutoKinds(s)
    list[#list + 1] = entry(W.NoteIcon("auto", 14) .. " " .. L.PENDING_AUTO, function()
        autoPrepare(row, c)
    end, (#kinds == 0) and L.NA_NO_TEMPLATE or nil)
    local count = (ns.PendingNotes.Get(c.fullName, "public") and 1 or 0) + (ns.PendingNotes.Get(c.fullName, "officer") and 1 or 0)
    list[#list + 1] = entry(L.PENDING_REMOVE_ALL, function()
        ns.Dialogs.ShowDeleteWarning(L.PENDING_REMOVE_ALL, string.format(L.PENDING_REMOVE_CONFIRM, c.name),
            { pendingNotes = count }, function()
                ns.PendingNotes.Clear(c.fullName)
            end)
    end, (count == 0) and L.NA_NO_PENDING or nil)
    -- suggestions from the templates, to copy into the guild window by hand
    for _, kind in ipairs({ "public", "officer" }) do
        local label = (kind == "officer") and L.NOTE_OFFICER or L.NOTE_PUBLIC
        local text = ns.Advice.suggestedNote(row, c, s, kind)
        list[#list + 1] = entry(L.MENU_COPY_NOTE .. " (" .. label .. ")" .. (text and (": |cffffffff" .. text .. "|r") or ""),
            function()
                ns.Dialogs.ShowCopy(L.MENU_COPY_NOTE .. " - " .. label, text, L.COPY_NOTE_HINT)
            end, (not text) and L.NA_NO_TEMPLATE or nil)
    end
    return list
end

local function submenu(title, list)
    local sub = { { text = title, isTitle = true } }
    for _, it in ipairs(list) do
        sub[#sub + 1] = it
    end
    return { text = title, submenu = sub }
end

-- Character section of the full menu: alt / main, dungeon roles, professions, rank, notes, whisper.
local function addCharActions(items, row, c)
    local E = ns.Engine
    items[#items + 1] = section(string.format(L.MENU_SECTION_CHAR, c and c.name or "-"))
    local naChar = (not c and L.NA_NO_CHAR) or nil
    addAltActions(items, row, c)

    local roles = submenu(L.MENU_DUNGEON_ROLES, roleEntries(c))
    local profs = submenu(L.MENU_PROFESSIONS, professionEntries(c))
    local notes = submenu(L.MENU_PREPARE_NOTE, noteEntries(row, c))
    for _, it in ipairs({ roles, profs, notes }) do
        if naChar then
            it.disabled, it.tooltip = true, naChar
        end
        items[#items + 1] = it
    end

    -- guild rank (blocked by Blizzard in WoW: Forever -> greyed out)
    if ns.RankChange.IsAvailable() and not naChar then
        local rsub = { { text = L.MENU_SET_RANK, isTitle = true } }
        for rank, rankName in ipairs(ns.state.rankNames or {}) do
            local allowed = ns.RankChange.CanSet(c, rank)
            rsub[#rsub + 1] = { text = string.format("%d. %s", rank, rankName), disabled = not allowed, func = function()
                ns.Dialogs.ShowConfirm(L.MENU_SET_RANK, string.format(L.RANK_CONFIRM, c.name, c.rankName or "?", rankName), function()
                    local ok, err = ns.RankChange.Set(c, rank)
                    E.Print(ok and string.format(L.RANK_CHANGED, c.name) or L[err])
                    if ok then
                        E.Refresh()
                    end
                end)
            end }
        end
        items[#items + 1] = { text = L.MENU_SET_RANK, submenu = rsub }
    else
        items[#items + 1] = entry(L.MENU_SET_RANK, nil, naChar or L.BLOCKED_BY_BLIZZARD)
    end

    items[#items + 1] = entry(L.MENU_WHISPER .. ((c and c.online) and (" " .. W.ICON_ONLINE) or ""), function()
        whisper(c)
    end, naChar)
end

-- Characters of one player that were online at the same time: mark as clarified.
local function addConflictActions(items, row)
    local list = ns.OnlineConflicts.ForRow(row)
    if #list == 0 then
        return
    end
    items[#items + 1] = section(L.MENU_SECTION_CONFLICT)
    for _, e in ipairs(list) do
        local key = e.key
        items[#items + 1] = entry(string.format(L.MENU_CONFLICT_DISMISS, e.a, e.b), function()
            ns.OnlineConflicts.Dismiss(key)
            ns.Engine.Run()
        end)
    end
end

-- List section: ignore, copy names.
local function addListActions(items, row, c, isChild)
    local E = ns.Engine
    local m, p = row.member, row.player
    items[#items + 1] = section(L.MENU_SECTION_LIST)
    local memberIgnored = m and m.ignored
    items[#items + 1] = entry(memberIgnored and L.MENU_UNIGNORE_DISCORD or L.MENU_IGNORE_DISCORD, function()
        E.SetIgnoredMember(m.key, not memberIgnored)
    end, (not m and L.NA_NO_DISCORD) or nil)

    -- ignoring works on the main of a character group
    local groupMain = c and c.player and c.player.main
    local charIgnored = groupMain and p and p.ignored and groupMain == p.main
    items[#items + 1] = entry(charIgnored and L.MENU_UNIGNORE_CHAR or L.MENU_IGNORE_CHAR, function()
        E.SetIgnoredChar(groupMain.fullName, not charIgnored)
    end, (not c and L.NA_NO_CHAR) or ((isChild and c ~= groupMain) and L.NA_ONLY_GROUP_MAIN) or nil)

    items[#items + 1] = { text = L.MENU_COPY_NAMES, func = function()
        local lines = {}
        if m then
            lines[#lines + 1] = m.display
        end
        if isChild then
            lines[#lines + 1] = c.name
        else
            for _, ch in ipairs(ns.Advice.rowChars(row)) do
                lines[#lines + 1] = ch.name
            end
        end
        ns.Dialogs.ShowCopy(L.MENU_COPY_NAMES, table.concat(lines, "\n"))
    end }
end

-- The context menu depends on the column that was right-clicked:
--   status / Discord / character: assignments (Discord member and alt / main)
--   dungeon roles, professions, notes: only those
--   rank / hints ("To change"): everything
local ASSIGN_COLUMNS = { expand = true, status = true, discord = true, char = true, level = true }

-- Member mode: only what a guild member needs (whisper, copy names); no officer functions.
local function openMemberMenu(row, c, isChild)
    local items = { { text = c and c.name or "?", isTitle = true } }
    items[#items + 1] = entry(L.MENU_WHISPER .. ((c and c.online) and (" " .. W.ICON_ONLINE) or ""), function()
        whisper(c)
    end, (not c and L.NA_NO_CHAR) or nil)
    items[#items + 1] = { text = L.MENU_COPY_NAMES, func = function()
        local lines = {}
        if isChild then
            lines[1] = c.name
        else
            for _, ch in ipairs(ns.Advice.rowChars(row)) do
                lines[#lines + 1] = ch.name
            end
        end
        ns.Dialogs.ShowCopy(L.MENU_COPY_NAMES, table.concat(lines, "\n"))
    end }
    items[#items + 1] = { text = CLOSE or "Close" }
    ns.Menu.Open(items)
end

local function openMenu(row, c, isChild, colKey)
    if memberMode() then
        openMemberMenu(row, c, isChild)
        return
    end
    local m = row.member
    local title = isChild and c.name or (m and m.display) or (c and c.name) or "?"
    if isChild and m then
        title = title .. "  |cff888888(" .. m.display .. ")|r"
    end
    local items = { { text = title, isTitle = true } }
    local function addAll(list)
        for _, it in ipairs(list) do
            items[#items + 1] = it
        end
    end
    -- with "rank" and "hints" hidden, the full menu opens on the assignment columns
    if ASSIGN_COLUMNS[colKey] and (columnShown("rank") or columnShown("hints")) then
        addAssignActions(items, row, c, isChild)
        items[#items + 1] = section(string.format(L.MENU_SECTION_CHAR, c and c.name or "-"))
        addAltActions(items, row, c)
        addConflictActions(items, row)
    elseif colKey == "roles" then
        items[#items + 1] = section(L.MENU_DUNGEON_ROLES)
        addAll(roleEntries(c))
    elseif colKey == "profs" then
        items[#items + 1] = section(L.MENU_PROFESSIONS)
        addAll(professionEntries(c))
    elseif colKey == "notes" then
        items[#items + 1] = section(L.MENU_PREPARE_NOTE)
        addAll(noteEntries(row, c))
    else
        addAssignActions(items, row, c, isChild)
        addCharActions(items, row, c)
        addConflictActions(items, row)
        addListActions(items, row, c, isChild)
    end
    items[#items + 1] = { text = CLOSE or "Close" }
    ns.Menu.Open(items)
end
ns.UI.OpenResultMenu = openMenu -- (tests)
ns.UI._filteredRows = filteredRows -- (tests)
ns.UI._resultLayout = function() return layout end -- (tests)

local function rowMenu(row, colKey)
    openMenu(row, row.player and row.player.main, false, colKey)
end

local function childMenu(item, colKey)
    openMenu(item.row, item.char, true, colKey)
end

-- Column under the mouse pointer in a list row.
local function columnAt(rowFrame)
    if not GetCursorPosition then
        return nil
    end
    local x = GetCursorPosition()
    local scale = rowFrame:GetEffectiveScale() or 1
    if type(x) ~= "number" or type(scale) ~= "number" or scale == 0 then
        return nil
    end
    local rx = x / scale - (rowFrame:GetLeft() or 0)
    for i, col in ipairs(COLUMNS) do
        local left = layout.x[i] - 4
        if layout.w[i] > 0 and rx >= left and rx < left + layout.w[i] then
            return col.key
        end
    end
    return nil
end

-- Export ---------------------------------------------------------------------------

-- Member mode: character (alts) | dungeon roles | professions | rank
local function memberExportLine(row)
    local main = row.player and row.player.main
    if not main then
        return nil
    end
    local name = main.name
    local alts = altChars(row)
    if #alts > 0 then
        local tw = {}
        for _, c in ipairs(alts) do
            tw[#tw + 1] = c.name
        end
        name = name .. " (+" .. table.concat(tw, ", ") .. ")"
    end
    local parts = { name }
    if #(main.dungeonRoles or {}) > 0 then
        parts[#parts + 1] = L.COL_DUNGEON_ROLES_LONG .. ": " .. W.RoleNames(main.dungeonRoles)
    end
    if #(main.professions or {}) > 0 then
        parts[#parts + 1] = L.TOOLTIP_PROFESSIONS .. ": " .. W.ProfessionNames(main.professions)
    end
    if main.rankName and main.rankName ~= "" then
        parts[#parts + 1] = main.rankName
    end
    return table.concat(parts, " | ")
end

local function exportText(rows, namesOnly)
    local lines = {}
    local member = memberMode()
    for _, row in ipairs(rows) do
        if member then
            local line = namesOnly and (row.player and row.player.main.name) or memberExportLine(row)
            if line then
                lines[#lines + 1] = line
            end
        elseif namesOnly then
            lines[#lines + 1] = row.member and row.member.display or (row.player and row.player.main.name) or ""
        else
            local parts = {
                L["STATUS_" .. row.status:upper()],
                row.member and row.member.display or "-",
                row.player and row.player.main.name or "-",
            }
            local alts = altChars(row)
            if #alts > 0 then
                local tw = {}
                for _, c in ipairs(alts) do
                    tw[#tw + 1] = c.name
                end
                parts[3] = parts[3] .. " (+" .. table.concat(tw, ", ") .. ")"
            end
            if row.player and #(row.player.main.dungeonRoles or {}) > 0 then
                parts[#parts + 1] = L.COL_DUNGEON_ROLES_LONG .. ": " .. W.RoleNames(row.player.main.dungeonRoles)
            end
            if row.rank and row.rank.state == "mismatch" then
                parts[#parts + 1] = string.format("%s: %s -> %s", L.COL_RANK, row.player.main.rankName or "?",
                    ns.state.rankNames[row.rank.expected] or row.rank.expected)
            end
            local hints = hintList(row)
            if #hints > 0 then
                parts[#parts + 1] = table.concat(hints, "; ")
            end
            lines[#lines + 1] = table.concat(parts, " | ")
        end
    end
    return table.concat(lines, "\n")
end

-- Layout ---------------------------------------------------------------------------------

local onToggle -- set in create()

local function createRow(list, i)
    local row = CreateFrame("Button", nil, list)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.3, 0.5, 0.9, 0.25)

    -- [+] / [-] button to unfold the alts
    local toggle = CreateFrame("Button", nil, row)
    toggle:SetSize(18, 18)
    toggle:SetPoint("LEFT", 2, 0)
    toggle.text = toggle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    toggle.text:SetPoint("CENTER")
    local thl = toggle:CreateTexture(nil, "HIGHLIGHT")
    thl:SetAllPoints()
    thl:SetColorTexture(1, 1, 1, 0.15)
    toggle:SetScript("OnClick", function()
        local data = row.data
        if data and data.kind ~= "child" then
            local key = rowKey(data)
            collapsed[key] = not collapsed[key] or nil
            onToggle()
        end
    end)
    W.Tooltip(toggle, W.LocText("TOOLTIP_EXPAND"))
    row.toggle = toggle

    -- the columns are placed by setIndent (positions of the current mode: layout)
    row.cols = {}
    row.colX = layout.x
    for c in ipairs(COLUMNS) do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", layout.x[c], 0)
        fs:SetWidth(math.max(1, layout.w[c] - 8))
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        row.cols[c] = fs
    end
    row:SetScript("OnEnter", function(self)
        local data = self.data
        if data then
            if data.kind == "child" then
                showChildTooltip(self, data)
            else
                showRowTooltip(self, data)
            end
        end
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self, button)
        local data = self.data
        if data and button == "RightButton" then
            GameTooltip:Hide()
            local colKey = columnAt(self)
            if data.kind == "child" then
                childMenu(data, colKey)
            else
                rowMenu(data, colKey)
            end
        end
    end)

    -- note buttons: prepare public note, officer note, both from the templates
    row.noteButtons = {}
    for i, kind in ipairs(NOTE_BUTTONS) do
        local b = CreateFrame("Button", nil, row)
        b:SetSize(NOTE_BUTTON_SIZE, NOTE_BUTTON_SIZE)
        b.index = i
        local tex = b:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints()
        tex:SetTexture(W.NOTE_TEXTURES[kind])
        b.tex = tex
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.25)
        b.kind = kind
        b:SetScript("OnClick", function()
            local r, c = row.noteRow, row.noteChar
            if not r or not c then
                return
            end
            if kind == "auto" then
                autoPrepare(r, c)
            else
                ns.Dialogs.ShowPrepareNote(r, c, kind)
            end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L["PENDING_BUTTON_" .. kind:upper()], 1, 1, 1)
            local c = row.noteChar
            local pending = c and kind ~= "auto" and ns.PendingNotes.Get(c.fullName, kind)
            if pending then
                GameTooltip:AddLine(L.PENDING_TOOLTIP .. " " .. pending, 1, 0.82, 0, true)
            end
            GameTooltip:AddLine(L["PENDING_BUTTON_" .. kind:upper() .. "_TOOLTIP"], 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        row.noteButtons[i] = b
    end
    return row
end

-- Show the note buttons of a row for character `c` (prepared notes: full opacity).
local function updateNoteButtons(row, dataRow, c)
    row.noteRow, row.noteChar = dataRow, c
    local notesIdx = COL_INDEX.notes
    local member = memberMode()
    for _, b in ipairs(row.noteButtons) do
        b:ClearAllPoints()
        b:SetPoint("LEFT", layout.x[notesIdx] + layout.w[notesIdx] - 4 - (#NOTE_BUTTONS - b.index + 1) * (NOTE_BUTTON_SIZE + 1), 0)
        if c and not member and columnShown("notes") then
            local active = b.kind ~= "auto" and ns.PendingNotes.Get(c.fullName, b.kind) ~= nil
            b:SetAlpha(active and 1 or 0.55)
            b:Show()
        else
            b:Hide()
        end
    end
end

-- Alt rows are indented in the front columns (status, Discord, character); the other columns stay
-- aligned. The notes column leaves room for the note buttons.
local function setIndent(row, indent)
    local member = memberMode()
    for c, fs in ipairs(row.cols) do
        -- the indent goes to the first visible text column
        local shift = (c <= COL_INDEX.char and (c == COL_INDEX.char or not member)) and indent or 0
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", layout.x[c] + shift, 0)
        local w = layout.w[c] - 8 - shift
        if c == COL_INDEX.notes and not member then
            w = w - #NOTE_BUTTONS * (NOTE_BUTTON_SIZE + 1)
        end
        -- a hidden column (width 0) must not show its text: a font string of width 0 is not cut
        fs:SetWidth(math.max(1, w))
        fs:SetShown(layout.w[c] > 0)
    end
end

-- Font of the row texts for the current host (rows are shared by both hosts).
local function applyRowFont(row)
    if row.font ~= rowFont then
        row.font = rowFont
        local font = _G[rowFont]
        if font then
            for _, fs in ipairs(row.cols) do
                fs:SetFontObject(font)
            end
        end
    end
end

local function updateRow(row, data)
    row.data = data
    applyRowFont(row)
    if data.kind == "child" then
        local parent, c = data.row, data.char
        setIndent(row, INDENT)
        row.toggle:Hide()
        row.cols[1]:SetText("")
        -- alts of an attached group (assigned via the Discord name) show their own status
        local ex = extraOf(parent, c)
        local status = ""
        if ex and c == ex.player.main then
            status = " " .. statusText(ex.status)
        end
        row.cols[2]:SetText("|cff999999" .. L.TOOLTIP_TWINK .. "|r" .. status)
        row.cols[3]:SetText("")
        row.cols[4]:SetText(charText(c)
            .. ((memberMode() or not columnShown("status")) and ("  |cff999999" .. L.TOOLTIP_TWINK .. "|r") or ""))
        row.cols[COL_INDEX.level]:SetText(c.level or "")
        row.cols[COL_INDEX.roles]:SetText(W.RoleIcons(c.dungeonRoles, iconSize))
        row.cols[COL_INDEX.profs]:SetText(W.ProfIcons(c.professions, iconSize))
        row.cols[COL_INDEX.notes]:SetText(notesText(c))
        row.cols[COL_INDEX.rank]:SetText(charRankText(parent, c))
        row.cols[COL_INDEX.zone]:SetText(zoneText(c))
        row.cols[COL_INDEX.hints]:SetText(#(c.advice or {}) > 0 and ("|cffffaa44" .. shortList(c.advice) .. "|r") or "")
        row.cols[COL_INDEX.lastOnline]:SetText(W.LastOnlineShort(c))
        updateNoteButtons(row, parent, c)
        local alpha = dimOf(c) and SOFT_ALPHA or 1
        for _, fs in ipairs(row.cols) do
            fs:SetAlpha(alpha)
        end
        return
    end
    setIndent(row, 0)
    -- line filters (search, online, character type) list their lines themselves: no [+] / [-]
    if #shownAlts(data) > 0 and not lineFilterActive() then
        row.toggle.text:SetText(isOpen(data) and "-" or "+")
        row.toggle:Show()
    else
        row.toggle:Hide()
    end
    row.cols[1]:SetText("")
    row.cols[2]:SetText(statusText(data.status) .. (data.score and data.status ~= "confirmed"
        and string.format(" |cff888888%d%%|r", data.score * 100) or ""))
    row.cols[3]:SetText(data.member and data.member.display or ("|cff777777" .. L.SIDE_NO_DISCORD .. "|r"))
    row.cols[4]:SetText(data.player and playerText(data) or ("|cff777777" .. L.SIDE_NO_CHAR .. "|r"))
    row.cols[COL_INDEX.level]:SetText(data.player and data.player.main.level or "")
    row.cols[COL_INDEX.roles]:SetText(data.player and W.RoleIcons(data.player.main.dungeonRoles, iconSize) or "")
    row.cols[COL_INDEX.profs]:SetText(data.player and W.ProfIcons(data.player.main.professions, iconSize) or "")
    row.cols[COL_INDEX.notes]:SetText(notesText(data.player and data.player.main))
    row.cols[COL_INDEX.rank]:SetText(rankText(data))
    row.cols[COL_INDEX.zone]:SetText(zoneText(data.player and data.player.main))
    updateNoteButtons(row, data, data.player and data.player.main)
    local adv = memberMode() and {} or rowAdvice(data)
    row.cols[COL_INDEX.hints]:SetText(#adv > 0 and ("|cffffaa44" .. shortList(adv) .. "|r") or "")
    -- last login: the player's (the character played most recently) on a folded row without line
    -- filter, otherwise the main's own value - the line stands for the main character
    local main = data.player and data.player.main
    local st = lineState[data] or {}
    local own = st.expanded or st.filtered
    row.cols[COL_INDEX.lastOnline]:SetText(W.LastOnlineShort(own and main or lastOnlineChar(data)))
    -- main line that only heads its alts (search, online filter, twinks only): grey text and faded icons
    local dim = st.context and "grey" or nil
    for i, fs in ipairs(row.cols) do
        if dim == "grey" then
            fs:SetText(greyText(fs:GetText()))
            fs:SetAlpha((i == COL_INDEX.roles or i == COL_INDEX.profs) and 0.5 or 1)
        else
            fs:SetAlpha(dim and SOFT_ALPHA or 1)
        end
    end
end

local function create(parent)
    local f = CreateFrame("Frame", nil, parent)
    -- always the filters of the current host (see filters())
    local fl = setmetatable({}, {
        __index = function(_, k)
            return filters()[k]
        end,
        __newindex = function(_, k, v)
            filters()[k] = v
        end,
    })

    -- filter bar 1: status
    local x = 4
    f.statusChecks = {}
    for _, status in ipairs({ "confirmed", "sure", "likely", "unlikely", "unassigned", "guest", "ignored" }) do
        local cb = W.Check(f, W.Colorize(L["STATUS_" .. status:upper()], W.STATUS_COLORS[status]), function(_, checked)
            fl.status[status] = checked
            f.Update()
        end)
        cb:SetPoint("TOPLEFT", x, -2)
        cb:SetChecked(fl.status[status])
        f.statusChecks[status] = cb
        x = x + 30 + math.max(70, cb.label:GetStringWidth() + 12)
    end

    -- dungeon role and profession filter at the right end of bar 1 (one button, menu with both lists)
    local roleCycle = W.Button(f, "", 180, 22)
    local function roleProfText()
        local role, prof = fl.dungeonRole or "all", fl.profession or "all"
        local parts = {}
        if role == "none" then
            parts[#parts + 1] = L.FILTER_DROLE_NONE
        elseif role ~= "all" then
            parts[#parts + 1] = W.RoleIcon(role, 14) .. " " .. L["DROLE_" .. role:upper()]
        end
        if prof == "none" then
            parts[#parts + 1] = L.FILTER_PROF_NONE
        elseif prof ~= "all" then
            parts[#parts + 1] = W.ProfIcon(prof, 14) .. " "
                .. ((role ~= "all") and L["ABBR_PROF_" .. prof:upper()] or L["PROF_" .. prof:upper()])
        end

        return #parts > 0 and table.concat(parts, ", ") or L.FILTER_ROLEPROF_ALL
    end
    function roleCycle.Refresh()
        roleCycle:SetText(roleProfText())
    end
    local function filterItem(text, active, set)
        return { text = (active and W.ICON_CHECK or W.ICON_NOCHECK) .. " " .. text, func = function()
            set()
            roleCycle.Refresh()
            f.Update()
        end }
    end
    roleCycle:SetScript("OnClick", function()
        local role, prof = fl.dungeonRole or "all", fl.profession or "all"
        local items = { section(L.COL_DUNGEON_ROLES_LONG) }
        local function addRole(value, text)
            items[#items + 1] = filterItem(text, role == value, function() fl.dungeonRole = value end)
        end
        local function addProf(value, text)
            items[#items + 1] = filterItem(text, prof == value, function() fl.profession = value end)
        end
        addRole("all", L.FILTER_DROLE_ALL)
        for _, r in ipairs(ns.DungeonRoles.ROLES) do
            addRole(r, W.RoleIcon(r, 14) .. " " .. L["DROLE_" .. r:upper()])
        end
        addRole("none", L.FILTER_DROLE_NONE)
        items[#items + 1] = section(L.COL_PROFESSIONS)
        addProf("all", L.FILTER_PROF_ALL)
        for _, p in ipairs(ns.Professions.LIST) do
            addProf(p, W.ProfIcon(p, 14) .. " " .. L["PROF_" .. p:upper()])
        end
        addProf("none", L.FILTER_PROF_NONE)
        local scale = UIParent:GetEffectiveScale()
        local s = roleCycle:GetEffectiveScale() / scale
        ns.Menu.Open(items, { (roleCycle:GetLeft() or 0) * s, (roleCycle:GetBottom() or 0) * s })
    end)
    roleCycle.Refresh()
    roleCycle:SetPoint("TOPRIGHT", -4, -2)
    W.Tooltip(roleCycle, L.FILTER_ROLEPROF_TITLE, W.LocText("FILTER_ROLEPROF_TOOLTIP"))

    -- filter bar 2: side, rank, hints, online, search
    local sideCycle = W.Cycle(f, 190, {
        { value = "all", text = L.SIDE_ALL },
        { value = "both", text = L.SIDE_BOTH },
        { value = "discordOnly", text = L.SIDE_DISCORD_ONLY },
        { value = "wowOnly", text = L.SIDE_WOW_ONLY },
    }, function()
        return fl.side
    end, function(v)
        fl.side = v
        f.Update()
    end)
    sideCycle:SetPoint("TOPLEFT", 4, -30)

    local rankCb = W.Check(f, L.FILTER_RANK_MISMATCH, function(_, checked)
        fl.rankMismatch = checked
        f.Update()
    end)
    rankCb:SetPoint("LEFT", sideCycle, "RIGHT", 12, 0)
    rankCb:SetChecked(fl.rankMismatch)

    local hintCb = W.Check(f, L.FILTER_HINTS, function(_, checked)
        fl.ruleIssues = checked
        f.Update()
    end)
    hintCb:SetPoint("LEFT", rankCb.label, "RIGHT", 16, 0)
    hintCb:SetChecked(fl.ruleIssues)

    local onlineCb = W.Check(f, L.FILTER_ONLINE, function(_, checked)
        fl.onlineOnly = checked
        f.Update()
    end, W.LocText("FILTER_ONLINE_TOOLTIP"))
    onlineCb:SetPoint("LEFT", hintCb.label, "RIGHT", 16, 0)
    onlineCb:SetChecked(fl.onlineOnly)

    -- which characters are listed: all, only twinks (main greyed above), only mains (click switches)
    local charCycle = W.Cycle(f, 120, {
        { value = "all", text = L.FILTER_CHARS_ALL },
        { value = "twinks", text = L.FILTER_CHARS_TWINKS },
        { value = "mains", text = L.FILTER_CHARS_MAINS },
    }, function()
        return charType()
    end, function(v)
        fl.charType = v
        f.Update()
    end)
    charCycle:SetPoint("LEFT", onlineCb.label, "RIGHT", 10, 0)
    W.Tooltip(charCycle, L.FILTER_CHARS_TITLE, W.LocText("FILTER_CHARS_TOOLTIP"))

    local searchLabel = W.Label(f, L.FILTER_SEARCH, "GameFontNormal")
    searchLabel:SetPoint("LEFT", charCycle, "RIGHT", 16, 0)
    local searchBox = W.SearchBox(f, 200, 20, L.SEARCH_PLACEHOLDER)
    searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 10, 0)
    searchBox:SetText(fl.search or "")
    W.Tooltip(searchBox, L.FILTER_SEARCH, W.LocText("SEARCH_TOOLTIP"))
    -- update the list shortly after the last key press (the search runs over all columns)
    local searchToken = 0
    searchBox:HookScript("OnTextChanged", function(self)
        local text = self:GetText()
        if text == fl.search then
            return
        end
        fl.search = text
        searchToken = searchToken + 1
        local token = searchToken
        if C_Timer and C_Timer.After then
            C_Timer.After(0.25, function()
                if token == searchToken and f:IsShown() then
                    f.Update()
                end
            end)
        else
            f.Update()
        end
    end)

    -- which notes are used for the assignment (same setting as in the Options tab)
    local notesLabel = W.Label(f, L.NOTES_SOURCE_LABEL, "GameFontNormal")
    notesLabel:SetPoint("TOPLEFT", 8, -64)
    local noteSources = {
        { value = "both", text = L.NOTES_SOURCE_BOTH },
        { value = "public", text = L.NOTES_SOURCE_PUBLIC },
        { value = "officer", text = L.NOTES_SOURCE_OFFICER },
        { value = "none", text = L.NOTES_SOURCE_NONE },
    }
    local notesCycle = W.Cycle(f, 210, noteSources, function()
        local s = settings()
        if s.useNote and s.useOfficerNote then
            return "both"
        elseif s.useNote then
            return "public"
        elseif s.useOfficerNote then
            return "officer"
        end
        return "none"
    end, function(v)
        local s = settings()
        s.useNote = (v == "both" or v == "public")
        s.useOfficerNote = (v == "both" or v == "officer")
        ns.Engine.Run()
    end)
    notesCycle:SetPoint("LEFT", notesLabel, "RIGHT", 10, 0)
    W.Tooltip(notesCycle, L.NOTES_SOURCE_LABEL, W.LocText("NOTES_SOURCE_TOOLTIP"))
    -- search hits hidden by other filters: click shows them anyway (and back)
    local hiddenBtn = CreateFrame("Button", nil, f)
    hiddenBtn:SetHeight(18)
    hiddenBtn:SetPoint("TOPRIGHT", -8, -66)
    local hiddenText = hiddenBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hiddenText:SetPoint("RIGHT", 0, 0)
    hiddenText:SetJustifyH("RIGHT")
    local hiddenHl = hiddenBtn:CreateTexture(nil, "HIGHLIGHT")
    hiddenHl:SetAllPoints()
    hiddenHl:SetColorTexture(1, 1, 1, 0.08)
    hiddenBtn:SetScript("OnClick", function()
        showAllHits = not showAllHits
        f.Update()
    end)
    hiddenBtn:Hide()

    local notesWarn = W.Label(f, "", "GameFontHighlightSmall")
    notesWarn:SetPoint("LEFT", notesCycle, "RIGHT", 12, 0)
    notesWarn:SetPoint("RIGHT", hiddenBtn, "LEFT", -12, 0)

    -- menu to show / hide the columns of this view; it stays open for several changes
    local function openColumnMenu(anchor)
        if not anchor then
            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            anchor = { x / scale, y / scale }
        end
        local hidden = hiddenColumns()
        local function changed()
            f.modeKey = nil -- new layout
            f.Update()
            openColumnMenu(anchor)
        end
        local items = { section(L.COLUMNS_TITLE) }
        local anyHidden = false
        for _, col in ipairs(COLUMNS) do
            if isOptionalColumn(col) then
                anyHidden = anyHidden or hidden[col.key] == true
                items[#items + 1] = { text = (hidden[col.key] and W.ICON_NOCHECK or W.ICON_CHECK) .. " " .. L[col.title],
                    func = function()
                        hidden[col.key] = not hidden[col.key]
                        changed()
                    end }
            end
        end
        items[#items + 1] = { text = L.COLUMNS_SHOW_ALL, disabled = not anyHidden, func = function()
            for k in pairs(hidden) do
                hidden[k] = false
            end
            changed()
        end }
        items[#items + 1] = { text = CLOSE or "Close" }
        ns.Menu.Open(items, anchor)
    end
    f.OpenColumnMenu = openColumnMenu

    -- header
    local header = CreateFrame("Frame", nil, f)
    header:SetHeight(22)
    local hbg = header:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(1, 1, 1, 0.08)
    f.headerButtons = {}
    for _, col in ipairs(COLUMNS) do
        local b = CreateFrame("Button", nil, header)
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("LEFT", 4, 0)
        fs:SetJustifyH("LEFT")
        b.text = fs
        b.col = col
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp") -- right click: column menu
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        if col.key == "expand" then
            -- unfold / fold all
            b:SetScript("OnClick", function(_, button)
                if button == "RightButton" then
                    openColumnMenu()
                    return
                end
                local anyClosed = false
                for _, row in ipairs(f.parentRows or {}) do
                    if #altChars(row) > 0 and not isOpen(row) then
                        anyClosed = true
                    end
                end
                for _, row in ipairs(f.parentRows or {}) do
                    if #altChars(row) > 0 then
                        collapsed[rowKey(row)] = (not anyClosed) or nil
                    end
                end
                f.Update()
            end)
            W.Tooltip(b, W.LocText("TOOLTIP_EXPAND_ALL"))
        else
            b:SetScript("OnClick", function(_, button)
                if button == "RightButton" then
                    openColumnMenu()
                    return
                end
                if fl.sortKey == col.key then
                    fl.sortAsc = not fl.sortAsc
                else
                    fl.sortKey, fl.sortAsc = col.key, true
                end
                f.Update()
            end)
            if col.tooltip then
                W.Tooltip(b, L[col.title], W.LocText(col.tooltip))
            end
        end
        f.headerButtons[#f.headerButtons + 1] = b
    end

    -- list
    local list = W.List(f, { rowHeight = ROW_HEIGHT, createRow = createRow, updateRow = updateRow })
    list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
    list:SetPoint("BOTTOMRIGHT", 0, 64)
    f.list = list

    -- empty / state message
    f.empty = W.Label(f, "", "GameFontDisableLarge")
    f.empty:SetPoint("CENTER", list, "CENTER", 0, 0)
    f.empty:SetJustifyH("CENTER")

    -- summary + buttons
    f.summary = W.Label(f, "", "GameFontHighlight")
    f.summary:SetPoint("BOTTOMLEFT", 4, 38)
    f.summary:SetPoint("RIGHT", -4, 0)

    local refresh = W.Button(f, L.BTN_REFRESH, 120, 24, function()
        ns.Engine.Refresh()
    end)
    refresh:SetPoint("BOTTOMLEFT", 2, 4)

    local export = W.Button(f, L.BTN_EXPORT, 140, 24, function()
        ns.Dialogs.ShowCopy(L.BTN_EXPORT, exportText(exportRows(), false))
    end)
    export:SetPoint("LEFT", refresh, "RIGHT", 8, 0)

    local exportNames = W.Button(f, L.BTN_EXPORT_NAMES, 140, 24, function()
        ns.Dialogs.ShowCopy(L.BTN_EXPORT_NAMES, exportText(exportRows(), true))
    end)
    exportNames:SetPoint("LEFT", export, "RIGHT", 8, 0)

    -- matching work as a code for other officers (pasted in their "Matching data" tab)
    local share = W.Button(f, L.BTN_SHARE, 160, 24, function()
        ns.UI.ShowMatchingCode()
    end)
    share:SetPoint("LEFT", exportNames, "RIGHT", 8, 0)
    W.Tooltip(share, L.BTN_SHARE, L.SHARE_HINT)

    -- prepare notes for many characters at once (from the templates)
    local mass = W.Button(f, L.BTN_PREPARE_NOTES, 170, 24, function()
        local res = results()
        if res then
            ns.Dialogs.ShowMassPrepare(res.rows)
        end
    end)
    mass:SetPoint("LEFT", share, "RIGHT", 8, 0)
    W.Tooltip(mass, L.BTN_PREPARE_NOTES, W.LocText("BTN_PREPARE_NOTES_TOOLTIP"))

    local reset = W.Button(f, L.BTN_RESET_FILTERS, 140, 24, function()
        local defaults = ns.Util.copy(ns.DEFAULT_FILTERS)
        if useMemberResults then
            defaults.sortKey = "char"
        end
        for k, v in pairs(defaults) do
            fl[k] = v
        end
        for status, cb in pairs(f.statusChecks) do
            cb:SetChecked(fl.status[status])
        end
        sideCycle.Refresh()
        roleCycle.Refresh()
        rankCb:SetChecked(false)
        hintCb:SetChecked(false)
        onlineCb:SetChecked(false)
        charCycle.Refresh()
        showAllHits = false
        searchBox:SetText("")
        searchBox:ClearFocus()
        f.Update()
    end)
    reset:SetPoint("BOTTOMRIGHT", -2, 4)

    -- addon window only; the guild window tab has its own button above the list
    local columnsBtn = W.Button(f, L.BTN_COLUMNS, 94, 24, function()
        openColumnMenu()
    end)
    columnsBtn:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    W.Tooltip(columnsBtn, L.COLUMNS_TITLE, W.LocText("COLUMNS_TOOLTIP"))

    -- Show the controls and columns of the current mode (officer view or member mode).
    -- `compact`: shown in the guild window tab (narrower, fewer controls; see UI/GuildTab.lua)
    local function applyMode()
        local compact = f.compact == true
        -- guild window tab: always the member view; addon window: the officer view (a real member
        -- only sees the settings there)
        local member = compact or (ns.state.memberMode == true and ns.Engine.IsRealMember())
        local width = compact and math.floor(f:GetWidth() or 0) or 0
        local key = tostring(member) .. "/" .. tostring(compact) .. "/" .. width
        if f.modeKey == key then
            return
        end
        f.modeKey = key
        f.memberMode = member
        presentMember = member
        useMemberResults = compact
        -- the controls show the filters of this host
        for status, cb in pairs(f.statusChecks) do
            cb:SetChecked(fl.status[status])
        end
        sideCycle.Refresh()
        roleCycle.Refresh()
        rankCb:SetChecked(fl.rankMismatch)
        hintCb:SetChecked(fl.ruleIssues)
        onlineCb:SetChecked(fl.onlineOnly)
        charCycle.Refresh()
        if (searchBox:GetText() or "") ~= (fl.search or "") then
            searchBox:SetText(fl.search or "")
        end
        showAllHits = false
        computeLayout(member, compact, width)
        local small = member or compact
        -- guild window tab: larger texts (it replaces Blizzard's roster)
        rowFont = compact and "GameFontHighlight" or "GameFontHighlightSmall"
        iconSize = compact and 15 or 14
        if compact then
            computeLayout(member, compact, width) -- icon columns depend on iconSize
        end
        local headerFont = _G[compact and "GameFontNormal" or "GameFontNormalSmall"]
        for i, b in ipairs(f.headerButtons) do
            b:ClearAllPoints()
            b:SetPoint("LEFT", layout.x[i] - 4, 0)
            b:SetSize(math.max(1, layout.w[i]), 22)
            b:SetShown(layout.w[i] > 0)
            if headerFont then
                b.text:SetFontObject(headerFont)
            end
            b.text:SetWidth(math.max(1, layout.w[i] - 6))
        end
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", 0, small and -32 or -86)
        header:SetPoint("RIGHT", 0, 0)
        for _, cb in pairs(f.statusChecks) do
            cb:SetShown(not small)
        end
        for _, w in ipairs({ sideCycle, rankCb, hintCb, notesLabel, notesCycle, notesWarn }) do
            w:SetShown(not small)
        end
        share:SetShown(not member and not compact)
        mass:SetShown(not member and not compact)
        export:SetShown(not compact)
        exportNames:SetShown(not compact)
        columnsBtn:SetShown(not compact)
        onlineCb:ClearAllPoints()
        if small then
            onlineCb:SetPoint("TOPLEFT", 4, -2)
        else
            onlineCb:SetPoint("LEFT", hintCb.label, "RIGHT", 16, 0)
        end
        -- guild window tab: the search box takes the room up to the role / profession filter,
        -- summary and hidden search hits share one line with the buttons at the bottom
        roleCycle:SetWidth(compact and 150 or 180)
        searchBox:ClearAllPoints()
        searchBox:SetPoint("LEFT", searchLabel, "RIGHT", 10, 0)
        if compact then
            searchBox:SetPoint("RIGHT", roleCycle, "LEFT", -12, 0)
        else
            searchBox:SetWidth(200)
        end
        hiddenBtn:ClearAllPoints()
        f.summary:ClearAllPoints()
        list:ClearAllPoints()
        list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
        if compact then
            hiddenBtn:SetPoint("RIGHT", reset, "LEFT", -10, 0)
            f.summary:SetPoint("LEFT", refresh, "RIGHT", 10, 0)
            f.summary:SetPoint("RIGHT", reset, "LEFT", -10, 0)
            f.summary:SetWordWrap(false)
            list:SetPoint("BOTTOMRIGHT", 0, 32)
        else
            hiddenBtn:SetPoint(small and "RIGHT" or "TOPRIGHT", small and roleCycle or f, small and "LEFT" or "TOPRIGHT",
                small and -12 or -8, small and 0 or -66)
            f.summary:SetPoint("BOTTOMLEFT", 4, 34)
            f.summary:SetPoint("RIGHT", -4, 0)
            f.summary:SetWordWrap(true)
            -- room for a summary of two lines above the buttons
            list:SetPoint("BOTTOMRIGHT", 0, 66 + 14)
        end
    end

    function f.Update()
        local state = ns.state
        applyMode()
        for _, b in ipairs(f.headerButtons) do
            if b.col.key == "expand" then
                b.text:SetText("+")
            else
                local arrow = ""
                if fl.sortKey == b.col.key then
                    arrow = fl.sortAsc and " (+)" or " (-)"
                    if b.col.tight then
                        arrow = fl.sortAsc and "+" or "-"
                    end
                end
                local title = (f.compact and b.col.short) and L[b.col.short] or L[b.col.title]
                if b.col.icon then
                    title = string.format("|T%s:16:16|t", b.col.icon)
                    arrow = (fl.sortKey == b.col.key) and (fl.sortAsc and "+" or "-") or ""
                end
                b.text:SetText(title .. arrow)
            end
        end
        hintCb.label:SetText(L.FILTER_HINTS)
        notesCycle.Refresh()
        local s0 = settings()
        if s0.useOfficerNote and state.canViewOfficer == false then
            notesWarn:SetText("|cffffaa00" .. L.NOTES_OFFICER_UNREADABLE .. "|r")
        else
            notesWarn:SetText("")
        end
        local items, rows, hidden = filteredRows()
        -- officer view without Discord data: nothing to compare yet (the guild window tab still
        -- shows the roster)
        local needImport = not f.compact and state.memberMode == true and not ns.Engine.IsRealMember()
            and not state.running
        if needImport then
            items, rows, hidden = {}, {}, 0
        end
        f.rows = items
        f.parentRows = rows or {}
        list:SetItems(items)

        -- search: mark the field as an active filter, offer hits hidden by other filters
        if isSearching() then
            searchLabel:SetTextColor(0.3, 1, 0.3)
        else
            searchLabel:SetTextColor(1, 0.82, 0)
        end
        local hint
        if isSearching() and showAllHits then
            hint = "|cff66ccff" .. L.SEARCH_SHOW_FILTERED .. "|r"
        elseif isSearching() and (hidden or 0) > 0 then
            hint = "|cffffaa00" .. string.format(L.SEARCH_HIDDEN, hidden) .. "|r"
        end
        if hint then
            hiddenText:SetText(hint)
            hiddenBtn:SetWidth(hiddenText:GetStringWidth() + 4)
            hiddenBtn:Show()
        else
            hiddenBtn:Hide()
        end
        if state.running then
            f.empty:SetText(L.STATUS_RUNNING)
        elseif needImport then
            f.empty:SetText(L.STATE_NO_IMPORT)
        elseif state.error then
            f.empty:SetText(L[state.error])
        elseif results() and #items == 0 then
            f.empty:SetText(L.RESULTS_EMPTY_FILTER)
        else
            f.empty:SetText("")
        end
        local res = results()
        if needImport then
            f.summary:SetText("")
        elseif res and memberMode() then
            local chars, online, players = 0, 0, 0
            for _, row in ipairs(res.rows) do
                if row.player then
                    players = players + 1
                end
                for _, c in ipairs(ns.Advice.rowChars(row)) do
                    chars = chars + 1
                    if c.online then
                        online = online + 1
                    end
                end
            end
            f.summary:SetText(string.format(L.SUMMARY_MEMBER, players, chars, online)
                .. string.format("   |cff888888(%s: %d)|r", L.SUMMARY_SHOWN, #(rows or {})))
        elseif res then
            local s = res.summary
            local parts = {
                W.Colorize(s.confirmed .. " " .. L.STATUS_CONFIRMED, W.STATUS_COLORS.confirmed),
                W.Colorize(s.sure .. " " .. L.STATUS_SURE, W.STATUS_COLORS.sure),
                W.Colorize(s.likely .. " " .. L.STATUS_LIKELY, W.STATUS_COLORS.likely),
                W.Colorize(s.unlikely .. " " .. L.STATUS_UNLIKELY, W.STATUS_COLORS.unlikely),
                W.Colorize(s.unassigned .. " " .. L.STATUS_UNASSIGNED, W.STATUS_COLORS.unassigned)
                    .. string.format(" (%d %s, %d %s)", s.discordOnly, L.SUMMARY_DISCORD_ONLY, s.wowOnly, L.SUMMARY_WOW_ONLY),
                W.Colorize(s.guest .. " " .. L.STATUS_GUEST, W.STATUS_COLORS.guest),
                string.format("|cffff6666%d %s|r", res.rankStats and res.rankStats.mismatch or 0, L.SUMMARY_RANK_MISMATCH),
                string.format("|cffffaa44%d %s|r", s.withAdvice or 0, L.SUMMARY_RULE_ISSUES),
            }
            local pending = ns.PendingNotes.Count()
            if pending > 0 then
                parts[#parts + 1] = string.format("|cffffd100%d %s|r", pending, L.SUMMARY_PENDING)
            end
            f.summary:SetText(table.concat(parts, "   ") .. string.format("   |cff888888(%s: %d)|r", L.SUMMARY_SHOWN, #(rows or {})))
        else
            f.summary:SetText("")
        end
    end
    onToggle = f.Update

    -- the guild window tab shows this list in a narrower frame
    function f.SetCompact(on)
        f.compact = on and true or false
        useMemberResults = f.compact
        f.modeKey = nil
    end
    f:SetScript("OnSizeChanged", function()
        if f.compact and f:IsShown() then
            f.Update()
        end
    end)

    -- unfold everything whenever the main window is opened
    local main = _G.TheGuildRegistrarFrame
    if main then
        main:HookScript("OnShow", function()
            for k in pairs(collapsed) do
                collapsed[k] = nil
            end
            if f:IsShown() then
                f.Update()
            end
        end)
    end
    return f
end

local function refresh(f)
    f.Update()
end

ns.UI.RegisterTab({ key = "results", order = 3, title = L.TAB_RESULTS, create = create, refresh = refresh })
