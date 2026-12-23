-- The Guild Registrar - role view in the guild window: characters grouped by dungeon role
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
    end
    local c = item.char
    GameTooltip:AddDoubleLine(charText(item) .. string.format(" |cffaaaaaa(%s)|r", c.level or "?"),
        c.className or "", 1, 1, 1, 0.8, 0.8, 0.8)
    if #(c.dungeonRoles or {}) > 0 then
        GameTooltip:AddLine("   " .. L.COL_DUNGEON_ROLES_LONG .. ": " .. W.RoleNames(c.dungeonRoles, true), 0.9, 0.9, 0.9, true)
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

    -- header
    local header = CreateFrame("Frame", nil, f)
    header:SetHeight(22)
    header:SetPoint("TOPLEFT", 0, -32)
    header:SetPoint("RIGHT", 0, 0)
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
            elseif button == "RightButton" then
                openMenu(item)
            end
        end)
        return row
    end

    local function updateRow(row, item)
        row.item = item
        local isSection = item.kind == "section"
        row.section:SetShown(isSection)
        row.bg:SetColorTexture(1, isSection and 0.82 or 1, isSection and 0.3 or 1, isSection and 0.12 or row.stripe)
        if isSection then
            row.section:SetText(sectionText(item))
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
        row.cols.roles:SetText(W.RoleIcons(c.dungeonRoles, ICON))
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
        local _, key = filter()
        ns.db.ui.roleView[key] = nil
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

    function f.Update()
        local fl = filter()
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
        f.items = items
        list:SetItems((res and info.chars > 0) and items or {})
        if not res then
            f.empty:SetText(state.error and L[state.error] or L.STATUS_RUNNING)
        elseif info.chars == 0 then
            f.empty:SetText(fl.online and L.ROLES_EMPTY_ONLINE or L.ROLES_EMPTY)
        else
            f.empty:SetText("")
        end
        f.summary:SetText(res and string.format(L.ROLES_SUMMARY, info.chars, info.players) or "")
    end

    f:SetScript("OnSizeChanged", function()
        if f:IsShown() then
            f.Update()
        end
    end)
    return f
end
