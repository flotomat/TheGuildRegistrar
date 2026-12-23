-- The Guild Registrar - role view in the guild window: characters grouped by dungeon role, and
-- suggested groups for the dungeons that fit (Matching/GroupFinder.lua)
--
-- Shown by its own side tab (UI/GuildTab.lua). Built from the member view, so every guild member
-- sees the same. The filters are saved per character of the player (ns.db.ui.roleView).

local _, ns = ...

local L = ns.L
local W = ns.W
local RoleView = ns.RoleView

local RolesView = {}
ns.RolesView = RolesView

local ROW_HEIGHT = 20
local ICON = 15
local SCROLLBAR = 22
local COLUMNS = { "char", "level", "roles", "player", "zone", "last" }
local TITLES = { char = "COL_CHARACTER", level = "COL_LEVEL", roles = "COL_ROLES_SHORT", player = "ROLES_COL_PLAYER",
    zone = "COL_ZONE", last = "COL_LASTON" }

-- Background of the groups if a dungeon has several (GroupFinder.MAX_GROUPS colours).
local GROUP_COLORS = {
    { 0.25, 0.50, 1.00 }, { 1.00, 0.50, 0.10 }, { 0.20, 0.80, 0.30 }, { 0.70, 0.30, 1.00 },
    { 0.00, 0.80, 0.85 }, { 1.00, 0.25, 0.25 }, { 1.00, 0.45, 0.75 }, { 0.65, 0.85, 0.10 },
}

local function ownLevel()
    local level = UnitLevel and UnitLevel("player")
    return level and level > 0 and level or nil
end

-- Filters of the character that is logged in.
local function filter()
    local ui = ns.db.ui
    ui.roleView = ui.roleView or {}
    local key = (UnitGUID and UnitGUID("player")) or (UnitName and UnitName("player")) or "?"
    ui.roleView[key] = ns.Util.fillDefaults(ui.roleView[key] or {}, RoleView.defaults(ownLevel()))
    return ui.roleView[key], key
end
RolesView.Filter = filter

-- The own character for the group suggestions if the roster does not list it (e.g. in the demo).
local function ownChar()
    local name = UnitName and UnitName("player")
    if not name then
        return nil
    end
    local class, classFile
    if UnitClass then
        class, classFile = UnitClass("player")
    end
    local c = { name = name, fullName = name .. "-", realm = "", level = ownLevel(), online = true,
        className = class, classFile = classFile, guid = UnitGUID and UnitGUID("player") }
    ns.DungeonRoles.ApplyDefault(c)
    return c
end

-- Column positions: icons and numbers are fixed, names share the rest; narrow windows drop the
-- location (it is in the tooltip).
local function computeLayout(width)
    local w = { level = 48, roles = ICON * 2 + 24, last = 50, zone = 0 }
    local rest = math.max(160, width - 4 - SCROLLBAR - w.level - w.roles - w.last)
    if rest >= 340 then
        w.zone = math.floor(rest * 0.28)
        rest = rest - w.zone
    end
    w.char = math.floor(rest * 0.54)
    w.player = rest - w.char
    local x, pos = 4, {}
    for _, key in ipairs(COLUMNS) do
        pos[key] = x
        x = x + w[key]
    end
    return { x = pos, w = w, total = x }
end
RolesView._layout = computeLayout -- (tests)

local function className(c, text)
    return W.Colorize(text or c.name, W.ClassColor(c.classFile))
end

local function charText(item)
    local c = item.char
    return className(c) .. (c.online and (" " .. W.ICON_ONLINE) or "")
        .. (item.own and (" |cff66bbff(" .. L.ROLES_YOU .. ")|r") or "")
end

-- The player a character belongs to, named by the main; grey if the character is the main itself.
local function playerText(item)
    if not item.main then
        return "|cff777777" .. L.ROLES_MAIN_UNKNOWN .. "|r"
    elseif item.main == item.char then
        return "|cff999999" .. item.main.name .. "|r"
    end
    return className(item.main)
end

local function slotName(slot)
    return slot == "dd" and L.GROUPS_DD or L["DROLE_" .. slot:upper()]
end

-- Icon of the role a character has in a suggested group.
local function slotIcon(entry, slot)
    if slot ~= "dd" then
        return W.RoleIcon(slot, ICON)
    elseif entry and entry.ddKind then
        return W.RoleIcon(entry.ddKind, ICON)
    end
    return W.RoleIcon("melee", ICON) .. W.RoleIcon("ranged", ICON)
end

-- "Healer, 2x damage"
local function missingText(slots)
    local count, parts = {}, {}
    for _, s in ipairs(slots) do
        count[s] = (count[s] or 0) + 1
    end
    for _, s in ipairs(ns.GroupFinder.SLOT_ORDER) do
        if count[s] then
            parts[#parts + 1] = (count[s] > 1 and (count[s] .. "x ") or "") .. slotName(s)
        end
    end
    return table.concat(parts, ", ")
end

-- "Name (22), Name (24)"
local function entryNames(list)
    local parts = {}
    for _, e in ipairs(list or {}) do
        parts[#parts + 1] = className(e.char) .. string.format(" (%s)", e.char.level or "?")
    end
    return table.concat(parts, ", ")
end

-- "4/5   missing: healer"
local function groupState(g, size)
    return string.format("|cffffffff%d/%d|r   %s", g.filled, size, (#g.missing == 0)
        and ("|cff33dd33" .. L.GROUPS_COMPLETE .. "|r")
        or ("|cffffaa44" .. string.format(L.GROUPS_MISSING, missingText(g.missing)) .. "|r"))
end

local function dungeonText(item)
    local s, d = item.suggestion, item.suggestion.dungeon
    return string.format("%s  %s |cffaaaaaa(%d-%d)|r   %s", item.open and "-" or "+", d.name, d.min, d.max,
        #s.groups > 1 and ("|cffffffff" .. string.format(L.GROUPS_COUNT, #s.groups, s.complete) .. "|r")
        or groupState(s.groups[1], s.size))
end

local function groupText(item)
    return "   " .. string.format(L.GROUPS_GROUP, item.group) .. "   " .. groupState(item.data, item.size)
end

local function openSlotText(item)
    local text = "      " .. slotIcon(nil, item.slot) .. " |cff999999" .. string.format(L.GROUPS_OPEN_SLOT, slotName(item.slot)) .. "|r"
    if #item.offline > 0 then
        text = text .. "   |cff777777" .. L.GROUPS_OFFLINE .. "|r " .. entryNames(item.offline)
    end
    return text
end

local function sectionText(item)
    local name = item.role == "none" and L.DROLE_NONE or (W.RoleIcon(item.role, ICON) .. " " .. L["DROLE_" .. item.role:upper()])
    return string.format("%s  %s  |cffffffff(%d)|r", item.folded and "+" or "-", name, item.count)
end

local function showTooltip(owner, item)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", 24, 0)
    if item.kind == "section" then
        GameTooltip:SetText(item.role == "none" and L.DROLE_NONE or L["DROLE_" .. item.role:upper()], 1, 1, 1)
        if item.role == "none" then
            GameTooltip:AddLine(L.ROLES_NONE_TOOLTIP, nil, nil, nil, true)
        end
        GameTooltip:AddLine(L.ROLES_FOLD_TOOLTIP, 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
        return
    elseif item.kind == "dungeon" then
        local s, d = item.suggestion, item.suggestion.dungeon
        GameTooltip:SetText(d.name, 1, 1, 1)
        if d.english ~= d.name then
            GameTooltip:AddLine(string.format(L.GROUPS_ENGLISH, d.english), 0.8, 0.8, 0.8, true)
        end
        GameTooltip:AddLine(string.format(L.GROUPS_DUNGEON_TOOLTIP, d.min, d.max, d.size), nil, nil, nil, true)
        if #s.groups > 1 then
            for i, g in ipairs(s.groups) do
                GameTooltip:AddLine(string.format(L.GROUPS_GROUP, i) .. ": " .. groupState(g, s.size), 1, 1, 1, true)
            end
        elseif #s.groups[1].missing > 0 then
            GameTooltip:AddLine(string.format(L.GROUPS_MISSING, missingText(s.groups[1].missing)), 1, 0.67, 0.27, true)
        end
        GameTooltip:AddLine(L.GROUPS_FOLD_TOOLTIP, 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
        return
    elseif item.kind == "group" then
        GameTooltip:SetText(string.format(L.GROUPS_GROUP, item.group), 1, 1, 1)
        GameTooltip:AddLine(groupState(item.data, item.size), 1, 1, 1, true)
        GameTooltip:AddLine(L.GROUPS_GROUP_TOOLTIP, 0.5, 0.5, 0.5, true)
        GameTooltip:Show()
        return
    elseif item.kind == "open" then
        GameTooltip:SetText(string.format(L.GROUPS_OPEN_SLOT, slotName(item.slot)), 1, 1, 1)
        if #item.offline > 0 then
            GameTooltip:AddLine(L.GROUPS_OFFLINE .. " " .. entryNames(item.offline), 0.9, 0.9, 0.9, true)
        else
            GameTooltip:AddLine(L.GROUPS_NOBODY, 0.9, 0.9, 0.9, true)
        end
        GameTooltip:Show()
        return
    end
    local c = item.char
    GameTooltip:AddDoubleLine(charText(item) .. string.format(" |cffaaaaaa(%s)|r", c.level or "?"),
        c.className or "", 1, 1, 1, 0.8, 0.8, 0.8)
    if #(c.dungeonRoles or {}) > 0 then
        GameTooltip:AddLine("   " .. L.COL_DUNGEON_ROLES_LONG .. ": " .. W.RoleNames(c.dungeonRoles, true)
            .. (c.dungeonRoleSource == "class" and (" |cff999999(" .. L.DROLE_SOURCE_CLASS .. ")|r") or ""), 0.9, 0.9, 0.9, true)
    end
    if #(c.professions or {}) > 0 then
        GameTooltip:AddLine("   " .. L.TOOLTIP_PROFESSIONS .. ": " .. W.ProfessionNames(c.professions), 0.9, 0.9, 0.9, true)
    end
    if c.note and c.note ~= "" then
        GameTooltip:AddLine("   " .. L.NOTE_PUBLIC .. ": " .. c.note, 0.9, 0.9, 0.9, true)
    end
    if c.zone then
        GameTooltip:AddLine(string.format("   %s: %s", c.online and L.COL_ZONE or L.ZONE_LAST, c.zone), 0.9, 0.9, 0.9)
    end
    if not c.online and W.LastOnlineUnit(c) then
        GameTooltip:AddLine(string.format("   %s: %s", L.COL_LASTON, W.LastOnlineLong(c)), 0.9, 0.9, 0.9)
    end
    if #(item.alternatives or {}) > 0 then
        GameTooltip:AddLine("   " .. string.format(L.GROUPS_ALTERNATIVES, slotName(item.slot)) .. " "
            .. entryNames(item.alternatives), 0.4, 1, 0.4, true)
    end
    -- the player and all their characters
    if item.main then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.ROLES_COL_PLAYER .. ": " .. item.main.name, 1, 0.82, 0)
        for _, o in ipairs(ns.Advice.rowChars(item.row)) do
            if o ~= c then
                GameTooltip:AddDoubleLine("   " .. className(o) .. (o.online and (" " .. W.ICON_ONLINE) or "")
                    .. string.format(" |cffaaaaaa(%s)|r", o.level or "?"),
                    W.RoleIcons(o.dungeonRoles, 14) .. " " .. (o == item.main and L.TOOLTIP_MAIN or L.TOOLTIP_TWINK),
                    1, 1, 1, 0.8, 0.8, 0.8)
            end
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.TOOLTIP_RIGHTCLICK, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function openMenu(item)
    local c = item.char
    ns.Menu.Open({
        { text = c.name, isTitle = true },
        { text = L.MENU_WHISPER .. (c.online and (" " .. W.ICON_ONLINE) or ""), func = function()
            ns.UI.Whisper(c)
        end },
        { text = L.MENU_COPY_NAMES, func = function()
            ns.Dialogs.ShowCopy(L.MENU_COPY_NAMES, c.name)
        end },
        { text = CLOSE or "Close" },
    })
end

function RolesView.Create(parent)
    local f = CreateFrame("Frame", nil, parent)
    local layout = computeLayout(600)

    -- level filter: kind, one or two numbers, the resulting range
    local options = {}
    for i, mode in ipairs(RoleView.MODES) do
        options[i] = { value = mode, text = L["ROLES_MODE_" .. mode:upper()] }
    end
    local modeCycle = W.Cycle(f, 170, options, function()
        return filter().mode
    end, function(v)
        filter().mode = v
        f.Update()
    end)
    modeCycle:SetPoint("TOPLEFT", 4, -2)
    W.Tooltip(modeCycle, L.ROLES_MODE_TITLE, L.ROLES_MODE_TOOLTIP)

    -- which filter value a field edits depends on the kind of the filter
    local FIELDS = { near = { "near" }, range = { "from", "to" }, min = { "min" }, all = {} }
    f.boxes = {}
    local dash = W.Label(f, "-", "GameFontHighlight")
    local function numberBox(i)
        local eb = W.EditBox(f, 30, 20)
        eb:SetNumeric(true)
        eb:SetMaxLetters(2)
        eb:SetScript("OnTextChanged", function(self, userInput)
            local key = FIELDS[filter().mode][i]
            local n = tonumber(self:GetText())
            if not userInput or not key or not n or (n < 1 and key ~= "near") then
                return
            end
            filter()[key] = math.min(RoleView.LEVEL_MAX, n)
            f.Update()
        end)
        -- an empty or invalid field shows the saved value again
        eb:SetScript("OnEditFocusLost", function()
            f.Update()
        end)
        W.Tooltip(eb, L.ROLES_MODE_TITLE, L.ROLES_MODE_TOOLTIP)
        f.boxes[i] = eb
        return eb
    end
    numberBox(1):SetPoint("LEFT", modeCycle, "RIGHT", 12, 0)
    dash:SetPoint("LEFT", f.boxes[1], "RIGHT", 5, 0)
    numberBox(2):SetPoint("LEFT", dash, "RIGHT", 10, 0)
    f.rangeText = W.Label(f, "", "GameFontHighlightSmall")
    f.rangeText:SetPoint("LEFT", f.boxes[1], "RIGHT", 8, 0)

    local onlineCb = W.Check(f, L.FILTER_ONLINE, function(_, checked)
        filter().online = checked
        f.Update()
    end, L.ROLES_ONLINE_TOOLTIP)
    onlineCb:SetPoint("LEFT", modeCycle, "RIGHT", 130, 0)
    f.onlineCb = onlineCb

    -- switch between the role list and the suggested groups
    local viewButton = W.Button(f, "", 150, 22, function()
        local fl = filter()
        fl.view = (fl.view == "groups") and "roles" or "groups"
        f.list.scrollBar:SetValue(0)
        f.Update()
    end)
    W.Tooltip(viewButton, L.GROUPS_TITLE, L.GROUPS_TOOLTIP)
    f.viewButton = viewButton

    -- second row, group suggestions only
    local forCycle = W.Cycle(f, 140, {
        { value = true, text = L.GROUPS_FOR_ME },
        { value = false, text = L.GROUPS_FOR_GUILD },
    }, function()
        return filter().withMe
    end, function(v)
        filter().withMe = v
        f.list.scrollBar:SetValue(0)
        f.Update()
    end)
    forCycle:SetPoint("TOPLEFT", 4, -28)
    W.Tooltip(forCycle, L.GROUPS_TITLE, L.GROUPS_FOR_TOOLTIP)
    f.forCycle = forCycle
    -- only roles the own class can take
    local classFile
    if UnitClass then
        classFile = select(2, UnitClass("player"))
    end
    local can = classFile and ns.DungeonRoles.CLASS_ROLES[classFile]
    local roleOptions = { { value = "auto", text = L.GROUPS_ROLE_AUTO } }
    for _, slot in ipairs(ns.GroupFinder.SLOT_ORDER) do
        if slot == "dd" or not can or can[slot] then
            roleOptions[#roleOptions + 1] = { value = slot, text = string.format(L.GROUPS_ROLE, slotName(slot)) }
        end
    end
    local roleCycle = W.Cycle(f, 190, roleOptions, function()
        return filter().myRole
    end, function(v)
        filter().myRole = v
        f.Update()
    end)
    roleCycle:SetPoint("LEFT", forCycle, "RIGHT", 8, 0)
    W.Tooltip(roleCycle, L.GROUPS_ROLE_TITLE, L.GROUPS_ROLE_TOOLTIP)
    f.roleCycle = roleCycle
    -- dungeons folded or unfolded by the player (this session); by default only the first is open
    local openState = {}

    -- header
    local header = CreateFrame("Frame", nil, f)
    header:SetHeight(22)
    local hbg = header:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(1, 1, 1, 0.08)
    f.titles = {}
    for _, key in ipairs(COLUMNS) do
        local fs = W.Label(header, L[TITLES[key]], "GameFontNormal")
        fs:SetWordWrap(false)
        if key == "last" then
            fs:SetText("|TInterface\\Icons\\INV_Misc_PocketWatch_01:16:16|t")
        end
        f.titles[key] = fs
    end

    local function place(fs, key)
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", layout.x[key], 0)
        fs:SetWidth(math.max(1, layout.w[key] - 8))
        fs:SetShown(layout.w[key] > 0)
    end

    local function createRow(list, i)
        local row = CreateFrame("Button", nil, list)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.stripe = (i % 2 == 0) and 0.04 or 0
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.3, 0.5, 0.9, 0.25)
        row.section = W.Label(row, "", "GameFontNormal")
        row.section:SetPoint("LEFT", 6, 0)
        row.section:SetPoint("RIGHT", -4, 0)
        row.section:SetWordWrap(false)
        row.cols = {}
        for _, key in ipairs(COLUMNS) do
            local fs = W.Label(row, "", "GameFontHighlight")
            fs:SetWordWrap(false)
            row.cols[key] = fs
        end
        row:SetScript("OnEnter", function(self)
            if self.item then
                showTooltip(self, self.item)
            end
        end)
        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        row:SetScript("OnClick", function(self, button)
            local item = self.item
            if not item then
                return
            end
            GameTooltip:Hide()
            if item.kind == "section" then
                local folded = filter().folded
                folded[item.role] = not folded[item.role] or nil
                f.Update()
            elseif item.kind == "dungeon" then
                openState[item.suggestion.dungeon.id] = not item.open
                f.Update()
            elseif item.kind == "char" and button == "RightButton" then
                openMenu(item)
            end
        end)
        return row
    end

    local function updateRow(row, item)
        row.item = item
        local isSection = item.kind == "section" or item.kind == "dungeon"
        local isText = isSection or item.kind == "open" or item.kind == "group" -- one text over the whole row
        row.section:SetShown(isText)
        local color = item.group and GROUP_COLORS[item.group]
        if color then
            row.bg:SetColorTexture(color[1], color[2], color[3], item.kind == "group" and 0.42 or 0.16 + row.stripe)
        else
            row.bg:SetColorTexture(1, isSection and 0.82 or 1, isSection and 0.3 or 1, isSection and 0.12 or row.stripe)
        end
        if isText then
            row.section:SetText((item.kind == "section" and sectionText or item.kind == "dungeon" and dungeonText
                or item.kind == "group" and groupText or openSlotText)(item))
            for _, key in ipairs(COLUMNS) do
                row.cols[key]:Hide()
            end
            return
        end
        local c = item.char
        for _, key in ipairs(COLUMNS) do
            place(row.cols[key], key)
        end
        row.cols.char:SetText(charText(item))
        row.cols.level:SetText(c.level or "")
        -- suggested groups: the role in this group
        row.cols.roles:SetText(item.entry and slotIcon(item.entry, item.slot) or W.RoleIcons(c.dungeonRoles, ICON))
        row.cols.player:SetText(playerText(item))
        row.cols.zone:SetText(c.zone and (c.online and c.zone or ("|cff888888" .. c.zone .. "|r")) or "")
        row.cols.last:SetText(W.LastOnlineShort(c))
    end

    local list = W.List(f, { rowHeight = ROW_HEIGHT, createRow = createRow, updateRow = updateRow })
    list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
    list:SetPoint("BOTTOMRIGHT", 0, 32)
    f.list = list

    f.empty = W.Label(f, "", "GameFontDisableLarge")
    f.empty:SetPoint("CENTER", list, "CENTER", 0, 0)
    f.empty:SetPoint("LEFT", 16, 0)
    f.empty:SetPoint("RIGHT", -16, 0)
    f.empty:SetJustifyH("CENTER")

    local refresh = W.Button(f, L.BTN_REFRESH, 120, 24, function()
        ns.Engine.Refresh()
    end)
    refresh:SetPoint("BOTTOMLEFT", 2, 4)
    local reset = W.Button(f, L.BTN_RESET_FILTERS, 140, 24, function()
        local old, key = filter()
        ns.db.ui.roleView[key] = { view = old.view } -- stays in the current view
        for _, eb in ipairs(f.boxes) do
            eb:ClearFocus()
        end
        f.Update()
    end)
    reset:SetPoint("BOTTOMRIGHT", -2, 4)
    f.resetButton = reset
    f.summary = W.Label(f, "", "GameFontHighlight")
    f.summary:SetPoint("LEFT", refresh, "RIGHT", 10, 0)
    f.summary:SetPoint("RIGHT", reset, "LEFT", -10, 0)
    f.summary:SetWordWrap(false)

    -- Rows of the group suggestions: a dungeon, then the slots of its group. Several groups have a
    -- heading and a colour each (item.group = number).
    local function groupItems(fl, res, g)
        local list = ns.GroupFinder.suggest(res and res.rows, {
            dungeons = ns.Dungeons.Available(), filter = fl, ownLevel = ownLevel(),
            ownGuid = UnitGUID and UnitGUID("player"), ownChar = ownChar(),
            hideOrphans = g and g.settings.orphanDisplay == "hide",
        })
        local items, complete = {}, 0
        for i, s in ipairs(list) do
            complete = complete + (s.complete > 0 and 1 or 0)
            local open = openState[s.dungeon.id]
            if open == nil then
                open = i == 1
            end
            items[#items + 1] = { kind = "dungeon", suggestion = s, open = open }
            for n, data in ipairs(open and s.groups or {}) do
                local group = #s.groups > 1 and n or nil
                if group then
                    items[#items + 1] = { kind = "group", group = group, data = data, size = s.size }
                end
                for _, m in ipairs(data.members) do
                    local e = m.entry
                    items[#items + 1] = e and { kind = "char", char = e.char, row = e.row, main = e.main, own = e.own,
                        entry = e, slot = m.slot, alternatives = m.alternatives, group = group }
                        or { kind = "open", slot = m.slot, offline = m.offline, group = group }
                end
            end
        end
        return items, #list, complete
    end

    function f.Update()
        local fl = filter()
        local groups = fl.view == "groups"
        -- the button moves down a line where it would cover the filters
        local width = f:GetWidth() or 600
        local line = (width >= 560 and 0) or ((groups and width < 510) and 2) or 1
        viewButton:ClearAllPoints()
        viewButton:SetPoint("TOPRIGHT", -4, -2 - 26 * line)
        f.lines = math.max(line, groups and 1 or 0) -- lines below the first
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", 0, -32 - 26 * f.lines)
        header:SetPoint("RIGHT", 0, 0)
        viewButton:SetText(groups and L.GROUPS_BACK or L.GROUPS_TITLE)
        forCycle:SetShown(groups)
        forCycle.Refresh()
        roleCycle:SetShown(groups and fl.withMe)
        roleCycle.Refresh()
        layout = computeLayout(math.floor(f:GetWidth() or 600))
        for _, key in ipairs(COLUMNS) do
            place(f.titles[key], key)
        end
        -- controls
        modeCycle.Refresh()
        onlineCb:SetChecked(fl.online)
        local keys = FIELDS[fl.mode]
        for i, eb in ipairs(f.boxes) do
            eb:SetShown(keys[i] ~= nil)
            if keys[i] and not eb:HasFocus() and eb:GetText() ~= tostring(fl[keys[i]]) then
                eb:SetText(tostring(fl[keys[i]]))
            end
        end
        dash:SetShown(fl.mode == "range")
        -- list
        local state = ns.state
        local res = state.memberResults
        local g = ns.DB.Guild()
        local _, ownGuid = nil, UnitGUID and UnitGUID("player")
        local items, info = RoleView.build(res and res.rows, {
            filter = fl, ownLevel = ownLevel(), ownGuid = ownGuid,
            hideOrphans = g and g.settings.orphanDisplay == "hide",
        })
        f.rangeText:SetText(fl.mode == "near" and info.min
            and string.format("|cff999999= %d-%d|r", info.min, info.max) or "")
        local dungeons, complete = 0, 0
        if groups then
            items, dungeons, complete = groupItems(fl, res, g)
        end
        f.items = items
        list:SetItems((res and (groups or info.chars > 0)) and items or {})
        if not res then
            f.empty:SetText(state.error and L[state.error] or L.STATUS_RUNNING)
        elseif groups then
            f.empty:SetText(#items > 0 and "" or (fl.withMe and L.GROUPS_EMPTY_ME or L.GROUPS_EMPTY))
        elseif info.chars == 0 then
            f.empty:SetText(fl.online and L.ROLES_EMPTY_ONLINE or L.ROLES_EMPTY)
        else
            f.empty:SetText("")
        end
        if groups then
            f.summary:SetText(res and string.format(L.GROUPS_SUMMARY, dungeons, complete) or "")
        else
            f.summary:SetText(res and string.format(L.ROLES_SUMMARY, info.chars, info.players) or "")
        end
    end

    f:SetScript("OnSizeChanged", function()
        if f:IsShown() then
            f.Update()
        end
    end)
    return f
end
