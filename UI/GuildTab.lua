-- The Guild Registrar - own tab in Blizzard's guild window (Communities frame)
--
-- A side tab below Blizzard's tabs shows the addon's member list on top of the guild window.
-- Blizzard's frames are never changed: the addon only creates its own frames (children of the
-- Communities frame, anchored to it) and listens with post hooks (HookScript / hooksecurefunc).
-- It does not switch Blizzard's display mode; its panel simply covers the content area, so the
-- roster below stays untouched and notes and ranks keep working there (no taint).
--
-- The member list is the one of the main window: the tab borrows it while the main window is
-- closed (UI.TabFrame / UI.ReturnTabFrame) and shows it in a narrower layout.
-- A second side tab shows the role view (UI/RolesView.lua) in the same panel.
-- The last choice (Registrar tab or Blizzard's) is remembered in ns.db.ui.guildTabActive, the view
-- of the panel in ns.db.ui.guildTabView.

local _, ns = ...

local L = ns.L
local W = ns.W

local GuildTab = {}
ns.GuildTab = GuildTab

local BLIZZARD_TABS = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab" }
local ICON = "Interface\\Icons\\INV_Misc_Note_05"

local hooked = false
local tab, rolesTab, panel, driver
local view = "list" -- what the panel shows: "list" (member list) or "roles" (role view)
local lent = false -- the member list currently sits in the panel

local function settings()
    local g = ns.DB and ns.DB.Guild()
    return g and g.settings
end

local function remembered()
    return ns.db and ns.db.ui and ns.db.ui.guildTabActive == true
end

local function remember(on)
    if ns.db and ns.db.ui then
        ns.db.ui.guildTabActive = on and true or nil
    end
end

-- Blizzard's side tabs that exist (read only).
local function blizzardTabs()
    local cf = _G.CommunitiesFrame
    local list = {}
    for _, key in ipairs(BLIZZARD_TABS) do
        local t = cf and cf[key]
        if t and t.IsShown then
            list[#list + 1] = t
        end
    end
    return list
end
GuildTab._blizzardTabs = blizzardTabs

-- True if `f` is a visible, tab-sized button in the side tab column: right of the window's right
-- edge and vertically within the window (other buttons near the window, e.g. bars of other
-- addons below it, do not count).
local function inTabColumn(f, cf)
    if f == tab or f == rolesTab or f == cf or not (f.IsObjectType and f:IsObjectType("Button")) or not f:IsVisible() then
        return false
    end
    local right, cfTop, cfBottom = cf:GetRight(), cf:GetTop(), cf:GetBottom()
    local l, t, b = f:GetLeft(), f:GetTop(), f:GetBottom()
    local w, h = f:GetWidth() or 0, f:GetHeight() or 0
    if not (right and cfTop and cfBottom and l and t and b) then
        return false
    end
    return l >= right - 8 and l <= right + 24 and w >= 16 and w <= 64 and h >= 16 and h <= 64
        and t <= cfTop + 4 and b >= cfBottom - 4
end

-- Side tabs of other addons (or of the client) in the same column; our tab goes below them.
-- Children of the window are checked on every placement; other frames are found when the window
-- opens (GuildTab.ScanForeign), since walking all frames is not free, and checked again on use.
local foreign = {}

function GuildTab.ScanForeign()
    local cf = _G.CommunitiesFrame
    foreign = {}
    if not (cf and cf.GetRight and EnumerateFrames) then
        return
    end
    local f = EnumerateFrames()
    while f do
        if f.GetParent and f:GetParent() ~= cf and inTabColumn(f, cf) then
            foreign[#foreign + 1] = f
        end
        f = EnumerateFrames(f)
    end
end

-- All side tabs in the column (Blizzard's, children of the window, other frames found earlier).
local function columnTabs()
    local cf = _G.CommunitiesFrame
    local list, seen = {}, {}
    for _, t in ipairs(blizzardTabs()) do
        list[#list + 1] = t
        seen[t] = true
    end
    if not (cf and cf.GetRight) then
        return list
    end
    local others = cf.GetChildren and { cf:GetChildren() } or {}
    for _, f in ipairs(foreign) do
        others[#others + 1] = f
    end
    for _, f in ipairs(others) do
        if not seen[f] and inTabColumn(f, cf) then
            list[#list + 1] = f
            seen[f] = true
        end
    end
    return list
end
GuildTab._columnTabs = columnTabs

-- A click on another side tab (Blizzard's or another addon's) hides our panel, so that tab's view
-- shows. OnClick covers the normal case; OnMouseUp (with the mouse still over the tab) also covers
-- a tab that is already selected and may be disabled by its owner (no OnClick then) - e.g. a click
-- on Blizzard's "Roster" tab while the roster sits below our panel.
local clickHooked = {}
local function leave()
    if panel and panel:IsShown() then
        GuildTab.Deactivate()
    end
end
local function hookClicks(list)
    for _, t in ipairs(list) do
        if not clickHooked[t] and t.HookScript then
            clickHooked[t] = true
            t:HookScript("OnClick", leave)
            t:HookScript("OnMouseUp", function(self, button)
                if button == "LeftButton" and (not self.IsMouseOver or self:IsMouseOver()) then
                    leave()
                end
            end)
        end
    end
end

-- True if the guild (not another community) is selected in the Communities frame.
local function guildSelected()
    if not (IsInGuild and IsInGuild()) and not ns.demoActive then
        return false
    end
    local cf = _G.CommunitiesFrame
    local ok, id = pcall(function()
        return cf:GetSelectedClubId()
    end)
    if not ok or not id then
        return true
    end
    local ok2, isGuild = pcall(function()
        local info = C_Club.GetClubInfo(id)
        return info == nil or info.clubType == Enum.ClubType.Guild
    end)
    if not ok2 then
        return true
    end
    return isGuild and true or false
end

-- The tab sits below the lowest side tab in the column (or at the right edge of the window).
local function placeTab()
    local lowest
    local list = columnTabs()
    hookClicks(list)
    GuildTab.columnCount = #list
    for _, t in ipairs(list) do
        if t:IsShown() then
            local top = t:GetTop()
            if top and (not lowest or top < (lowest:GetTop() or top)) then
                lowest = t
            end
        end
    end
    -- same rhythm and size as Blizzard's tabs: step = distance from top to top
    local tops, size, left = {}, nil, nil
    for _, t in ipairs(blizzardTabs()) do
        if t:IsShown() then
            local top = t:GetTop()
            if top then
                tops[#tops + 1] = top
            end
            left = left or t:GetLeft()
            local w, h = t:GetWidth(), t:GetHeight()
            if not size and w and h and w > 0 and h > 0 then
                size = { w, h }
            end
        end
    end
    table.sort(tops, function(a, b) return a > b end)
    local step
    for i = 2, #tops do
        local d = tops[i - 1] - tops[i]
        if d > 0 and (not step or d < step) then
            step = d
        end
    end
    step = step or 52
    GuildTab.step = step
    if size then
        tab:SetSize(size[1], size[2])
    end
    tab:ClearAllPoints()
    if lowest then
        -- aligned with Blizzard's column, even if another addon's tab sits a bit off
        local dx = (left and lowest:GetLeft()) and (left - lowest:GetLeft()) or 0
        tab:SetPoint("TOPLEFT", lowest, "TOPLEFT", dx, -step)
        GuildTab.anchor = "below tab"
    else
        -- no tab found: right edge of the window, below the area of Blizzard's tabs
        tab:SetPoint("TOPLEFT", _G.CommunitiesFrame, "TOPRIGHT", 2, -300)
        GuildTab.anchor = "window edge"
    end
    -- the role view's tab right below, in the same rhythm
    rolesTab:SetSize(tab:GetWidth(), tab:GetHeight())
    rolesTab:ClearAllPoints()
    rolesTab:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, -step)
    -- above Blizzard's tabs, so nothing covers it
    local cf = _G.CommunitiesFrame
    for _, t in ipairs({ tab, rolesTab }) do
        if cf.GetFrameStrata then
            t:SetFrameStrata(cf:GetFrameStrata())
        end
        t:SetFrameLevel((cf:GetFrameLevel() or 1) + 10)
    end
end

-- Member list ------------------------------------------------------------------------------

-- The officer view (addon window on its member list tab) has the list.
local function listInMain()
    return ns.UI.IsShown() and ns.UI.currentTab == "results"
end

local function lendList()
    if lent or not panel or view ~= "list" then
        return
    end
    if listInMain() then
        -- the list is open in the main window
        panel.busy:Show()
        return
    end
    local f = ns.UI.TabFrame("results")
    if not f then
        return
    end
    panel.busy:Hide()
    lent = true
    f:SetParent(panel.host)
    f:ClearAllPoints()
    f:SetAllPoints(panel.host)
    if f.SetCompact then
        f.SetCompact(true)
    end
    f:Show()
    if not ns.state.memberResults and not ns.state.running then
        ns.Engine.Refresh()
    else
        f.Update()
    end
end

local function returnList()
    if lent then
        lent = false
        ns.UI.ReturnTabFrame("results")
    end
end

-- Called by UI.ReturnTabFrame (the main window took the list back).
function GuildTab.OnListReturned()
    lent = false
    if panel and panel:IsShown() and view == "list" then
        panel.busy:Show()
    end
end

-- Fill the panel with the current view.
local function showView()
    local roles = view == "roles"
    panel.viewLabel:SetText(roles and L.VIEW_ROLES or L.VIEW_MEMBER)
    if roles then
        returnList()
        panel.busy:Hide()
        if not panel.roles then
            panel.roles = ns.RolesView.Create(panel.host)
            panel.roles:SetAllPoints(panel.host)
        end
        panel.roles:Show()
        panel.roles.Update()
        if not ns.state.memberResults and not ns.state.running then
            ns.Engine.Refresh()
        end
    else
        if panel.roles then
            panel.roles:Hide()
        end
        lendList()
    end
    -- the columns can only be chosen in the member list
    panel.columnsButton:SetShown(not roles and not panel.busy:IsShown())
end

-- Panel --------------------------------------------------------------------------------------

-- The panel covers Blizzard's content area: right of the community list (which stays usable),
-- below the window title, above Blizzard's bottom bar (invite button etc.). Anchored to Blizzard's
-- frames, so it follows the window when Blizzard resizes it (chat / roster layout).
local panelAnchor
local function placePanel()
    local cf = _G.CommunitiesFrame
    local cl = cf and cf.CommunitiesList
    local useList = type(cl) == "table" and type(cl.IsShown) == "function" and cl:IsShown()
        and cl:GetRight() ~= nil
    local key = useList and "list" or "window"
    if panelAnchor == key then
        return
    end
    panelAnchor = key
    panel:ClearAllPoints()
    if useList then
        panel:SetPoint("TOPLEFT", cl, "TOPRIGHT", 4, 0)
    else
        panel:SetPoint("TOPLEFT", cf, "TOPLEFT", 8, -24)
    end
    panel:SetPoint("BOTTOMRIGHT", cf, "BOTTOMRIGHT", -6, 28)
end

-- Blizzard's views keep some elements above the content area (e.g. the chat's scroll bar and
-- message box use own strata / high frame levels). The panel goes above the highest shown frame
-- of the window that overlaps it - read only, Blizzard's frames are not changed.
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG" }
local STRATA_INDEX = {}
for i, n in ipairs(STRATA) do
    STRATA_INDEX[n] = i
end

local function overlaps(f, l, r, t, b)
    local fl, fr, ft, fb = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (fl and fr and ft and fb) then
        return false
    end
    return fl < r and fr > l and fb < t and ft > b
end

-- `full`: also look at frames outside the window's own frames (some views of the guild window,
-- e.g. its member list, may use frames of their own) - only those that lie inside the window, so
-- other windows the player put on top keep their place. Walking all frames is not free: only when
-- the panel is shown.
local function raisePanel(full)
    local cf = _G.CommunitiesFrame
    if not (panel and cf and cf.GetChildren) then
        return
    end
    local l, r, t, b = panel:GetLeft(), panel:GetRight(), panel:GetTop(), panel:GetBottom()
    local bestS = STRATA_INDEX[cf:GetFrameStrata() or "MEDIUM"] or 3
    local bestL = cf:GetFrameLevel() or 1
    local top
    local function consider(ch)
        local si = STRATA_INDEX[ch:GetFrameStrata() or ""]
        if si and overlaps(ch, l, r, t, b) then
            local lv = ch:GetFrameLevel() or 0
            if si > bestS or (si == bestS and lv > bestL) then
                bestS, bestL, top = si, lv, ch
            end
        end
    end
    local function isOurs(f)
        local cur = f
        for _ = 1, 30 do
            if not cur then
                return false
            end
            if cur == panel or cur == tab or cur == rolesTab then
                return true
            end
            cur = cur.GetParent and cur:GetParent()
        end
        return false
    end
    if l and r and t and b then
        local count = 0
        local function walk(f, depth)
            if depth > 12 or count > 4000 then
                return
            end
            for _, ch in ipairs({ f:GetChildren() }) do
                count = count + 1
                if ch ~= panel and ch ~= tab and ch ~= rolesTab then
                    local ok, shown = pcall(ch.IsShown, ch)
                    if ok and shown then
                        pcall(consider, ch)
                        walk(ch, depth + 1)
                    end
                end
            end
        end
        walk(cf, 0)
        if full and EnumerateFrames then
            local cl, cr, ct, cb = cf:GetLeft(), cf:GetRight(), cf:GetTop(), cf:GetBottom()
            local f = EnumerateFrames()
            local n = 0
            while f and n < 20000 do
                n = n + 1
                local ok, inside = pcall(function()
                    if not f:IsVisible() or isOurs(f) then
                        return false
                    end
                    local fl, fr, ft, fb = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
                    return fl and fr and ft and fb and cl and fl >= cl - 4 and fr <= cr + 4 and ft <= ct + 4
                        and fb >= cb - 4
                end)
                if ok and inside then
                    pcall(consider, f)
                end
                f = EnumerateFrames(f)
            end
        end
    end
    local strata = STRATA[bestS]
    -- never below the start level (cf + 500): frames without a known position are not compared
    local level = math.min(9000, math.max(bestL + 10, (cf:GetFrameLevel() or 1) + 500))
    GuildTab.top = top and ((top.GetName and top:GetName() or "?") .. " " .. strata .. ":" .. bestL) or "-"
    -- a full check sets the place, the light checks in between only raise it (they do not see
    -- frames outside the window's own ones)
    local cur = STRATA_INDEX[panel:GetFrameStrata() or ""] or 0
    if full or bestS > cur then
        if cur ~= bestS then
            panel:SetFrameStrata(strata)
        end
        if full or (panel:GetFrameLevel() or 0) < level then
            panel:SetFrameLevel(level)
        end
    elseif bestS == cur and (panel:GetFrameLevel() or 0) < level then
        panel:SetFrameLevel(level)
    end
end
GuildTab._raise = raisePanel

local function isOfficer()
    return ns.Engine.IsOfficer and ns.Engine.IsOfficer() or false
end

local function createPanel()
    local cf = _G.CommunitiesFrame
    panel = CreateFrame("Frame", "TheGuildRegistrarGuildTabPanel", cf)
    placePanel()
    -- above everything in Blizzard's content area (raisePanel checks it again while shown)
    panel:SetFrameLevel(math.min(9000, (cf:GetFrameLevel() or 1) + 500))
    panel:EnableMouse(true)
    -- opaque: nothing of Blizzard's view below shines through
    local border = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.35, 0.3, 0.2, 1)
    local bg = panel:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.07, 1)
    panel:Hide()

    local title = W.Label(panel, "The Guild Registrar", "GameFontNormal")
    title:SetPoint("TOPLEFT", 8, -8)
    panel.viewLabel = W.Label(panel, L.VIEW_MEMBER, "GameFontHighlightSmall")
    panel.viewLabel:SetPoint("LEFT", title, "RIGHT", 8, 0)

    -- settings (members and officers)
    local gear = W.Button(panel, L.GUILDTAB_SETTINGS, 110, 22, function()
        ns.UI.Show("options")
    end)
    gear:SetPoint("TOPRIGHT", -6, -4)
    W.Tooltip(gear, L.GUILDTAB_SETTINGS, L.GUILDTAB_SETTINGS_TOOLTIP)

    -- columns of the list (hidden while the list is open in the officer view)
    local columns = W.Button(panel, L.BTN_COLUMNS, 84, 22, function()
        local list = ns.UI.tabFrames.results
        if list and list.compact then
            list.OpenColumnMenu()
        end
    end)
    columns:SetPoint("RIGHT", gear, "LEFT", -6, 0)
    W.Tooltip(columns, L.COLUMNS_TITLE, L.COLUMNS_TOOLTIP)
    panel.columnsButton = columns

    -- officer view (addon window), officers only
    local open = W.Button(panel, L.GUILDTAB_OPEN_MAIN, 140, 22, function()
        returnList()
        ns.UI.Show("results")
    end)
    open:SetPoint("RIGHT", columns, "LEFT", -6, 0)
    W.Tooltip(open, L.GUILDTAB_OPEN_MAIN, L.GUILDTAB_OPEN_MAIN_TOOLTIP)
    panel.officerButton = open

    panel.host = CreateFrame("Frame", nil, panel)
    panel.host:SetPoint("TOPLEFT", 4, -30)
    panel.host:SetPoint("BOTTOMRIGHT", -4, 4)

    -- shown while the list is open in the officer view
    panel.busy = CreateFrame("Frame", nil, panel)
    panel.busy:SetAllPoints(panel.host)
    local busyText = W.Label(panel.busy, L.GUILDTAB_IN_MAIN, "GameFontDisableLarge")
    busyText:SetPoint("CENTER", 0, 20)
    busyText:SetPoint("LEFT", 16, 0)
    busyText:SetPoint("RIGHT", -16, 0)
    busyText:SetJustifyH("CENTER")
    local back = W.Button(panel.busy, L.GUILDTAB_SHOW_HERE, 200, 24, function()
        local main = _G.TheGuildRegistrarFrame
        if main then
            main:Hide()
        end
    end)
    back:SetPoint("TOP", busyText, "BOTTOM", 0, -16)
    panel.busy:Hide()
    panel.busy:SetScript("OnShow", function()
        columns:Hide()
    end)
    panel.busy:SetScript("OnHide", function()
        columns:SetShown(view == "list")
    end)

    panel:SetScript("OnShow", function()
        pcall(raisePanel, true)
        panel.officerButton:SetShown(isOfficer())
        showView()
        ns.GuildInfo.CheckOnOpen()
    end)
    panel:SetScript("OnHide", function()
        returnList()
    end)
end

local function makeTab(name, target, title, text)
    local tab = CreateFrame("CheckButton", name, _G.CommunitiesFrame)
    tab:SetSize(36, 36)
    -- plain colours always render (a missing texture file would leave the tab invisible)
    local border = tab:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -2, 2)
    border:SetPoint("BOTTOMRIGHT", 2, -2)
    border:SetColorTexture(0.75, 0.6, 0.2, 1)
    local bg = tab:CreateTexture(nil, "BORDER")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 1)
    tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
    for _, t in ipairs({ tab:GetHighlightTexture(), tab:GetCheckedTexture() }) do
        if t and t.SetBlendMode then
            t:SetBlendMode("ADD")
        end
    end
    -- only switches on (like Blizzard's tabs): another tab switches back to its view
    tab:SetScript("OnClick", function()
        GuildTab.Activate(target)
        tab:SetChecked(true) -- a click on the active tab would uncheck it
    end)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(L[text], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    tab:Hide()
    return tab
end

local function createTab()
    tab = makeTab("TheGuildRegistrarGuildTab", "list", "The Guild Registrar", "GUILDTAB_TOOLTIP")
    local icon = tab:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    tab.icon = icon
    -- role view: the addon's own role icons (tank, healer, damage)
    rolesTab = makeTab("TheGuildRegistrarRolesTab", "roles", "The Guild Registrar - " .. L.VIEW_ROLES, "ROLESTAB_TOOLTIP")
    for role, pos in pairs({ tank = { -7, 6 }, heal = { 7, 6 }, melee = { 0, -7 } }) do
        local t = rolesTab:CreateTexture(nil, "ARTWORK")
        t:SetTexture(W.ROLE_TEXTURES[role])
        t:SetSize(14, 14)
        t:SetPoint("CENTER", pos[1], pos[2])
    end
end

-- Public -------------------------------------------------------------------------------------

function GuildTab.IsActive()
    return panel ~= nil and panel:IsVisible() or false
end

-- `target`: "list" or "roles" (default: the view shown last).
function GuildTab.Activate(target)
    if not tab then
        return
    end
    remember(true)
    view = target or ns.db.ui.guildTabView or "list"
    ns.db.ui.guildTabView = (view ~= "list") and view or nil
    if not panel then
        createPanel()
    end
    if panel:IsShown() then
        showView()
    else
        panel:Show() -- OnShow fills it
    end
    tab:SetChecked(view == "list")
    rolesTab:SetChecked(view == "roles")
    if ns.Companion and ns.Companion.Update then
        ns.Companion.Update()
    end
end

-- Hide the panel; `keep`: do not change the remembered choice (e.g. another community selected).
function GuildTab.Deactivate(keep)
    if not keep then
        remember(false)
    end
    if panel then
        panel:Hide()
    end
    if tab then
        tab:SetChecked(false)
        rolesTab:SetChecked(false)
    end
end

-- Show or hide tab and panel for the current state (setting, selected community).
local update
local raiseIn, fullIn
function GuildTab.Update()
    local ok, err = pcall(update)
    if not ok then
        GuildTab.lastError = tostring(err)
    end
end
function update()
    if not tab then
        return
    end
    local cf = _G.CommunitiesFrame
    local s = settings()
    local want = cf and cf:IsShown() and (s == nil or s.guildTab ~= false) and guildSelected()
    if want then
        placeTab()
        tab:Show()
        rolesTab:Show()
        if remembered() and not (panel and panel:IsShown()) then
            GuildTab.Activate()
        end
    else
        tab:Hide()
        rolesTab:Hide()
        if panel and panel:IsShown() then
            GuildTab.Deactivate(true)
        end
    end
    if panel and panel:IsShown() then
        placePanel()
        raiseIn = (raiseIn or 0) - 1
        if raiseIn <= 0 then
            -- about once a second: Blizzard's view below may change; every 5 s also the frames
            -- outside the window's own ones
            raiseIn = 3
            fullIn = (fullIn or 0) - 1
            local full = fullIn <= 0
            if full then
                fullIn = 5
            end
            pcall(raisePanel, full)
        end
        panel.officerButton:SetShown(isOfficer())
        -- the main window was closed: the list comes back into the panel
        if view == "list" and not lent and not listInMain() then
            lendList()
        end
    end
end

-- "/tgr" of a guild member: the member list is the tab in the guild window. Opening Blizzard's
-- window from addon code could taint it, so the player opens it (key J); if it is open, the tab
-- is switched on.
function GuildTab.Open()
    local cf = _G.CommunitiesFrame
    if cf and cf:IsShown() and tab then
        GuildTab.Activate("list")
        GuildTab.Update()
        return true
    end
    remember(true)
    ns.db.ui.guildTabView = nil
    return false
end

-- Results changed (the list itself is refreshed by UI.OnStateChanged).
function GuildTab.Refresh()
    if panel and panel:IsShown() and view == "roles" then
        panel.roles.Update()
        return
    end
    if panel and panel:IsShown() and not lent and not listInMain() then
        lendList()
    end
end

-- Create the tab (called when Blizzard_Communities is loaded, or at login if it already is).
local hook
function GuildTab.Hook()
    GuildTab.hookCalls = (GuildTab.hookCalls or 0) + 1
    local ok, err = pcall(hook)
    if not ok then
        GuildTab.lastError = tostring(err)
    end
end
function hook()
    if hooked then
        return
    end
    local cf = _G.CommunitiesFrame
    if not cf then
        return
    end
    hooked = true
    createTab()
    -- a click on one of Blizzard's tabs: the user wants Blizzard's view
    hookClicks(blizzardTabs())
    -- other addons may add their tabs when the window opens: look again shortly after
    local scanIn = 1
    cf:HookScript("OnShow", function()
        pcall(GuildTab.ScanForeign)
        scanIn = 1
        GuildTab.Update()
    end)
    -- light polling while the window is open: selected community, tab position, main window
    driver = CreateFrame("Frame", nil, cf)
    local sum = 0
    driver:SetScript("OnUpdate", function(_, elapsed)
        sum = sum + (elapsed or 0)
        if sum >= 0.3 then
            if scanIn then
                scanIn = scanIn - sum
                if scanIn <= 0 then
                    scanIn = nil
                    pcall(GuildTab.ScanForeign)
                end
            end
            sum = 0
            GuildTab.Update()
        end
    end)
    pcall(GuildTab.ScanForeign)
    GuildTab.Update()
end

-- "/tgr debug": what the tab sees (for bug reports).
function GuildTab.Debug()
    local out = {}
    local function add(k, v)
        out[#out + 1] = k .. "=" .. tostring(v)
    end
    local cf = _G.CommunitiesFrame
    add("communities", cf ~= nil)
    add("hookCalls", GuildTab.hookCalls or 0)
    add("hooked", hooked)
    add("tab", tab ~= nil)
    if tab then
        add("shown", tab:IsShown())
        add("visible", tab:IsVisible())
        add("anchor", GuildTab.anchor)
        local l, t = tab:GetLeft(), tab:GetTop()
        add("pos", (l and math.floor(l) or "?") .. "/" .. (t and math.floor(t) or "?"))
        add("size", math.floor(tab:GetWidth() or 0) .. "x" .. math.floor(tab:GetHeight() or 0))
        add("alpha", tab.GetEffectiveAlpha and string.format("%.2f", tab:GetEffectiveAlpha() or 0) or "?")
        add("strata", tostring((tab:GetFrameStrata())) .. ":" .. tostring((tab:GetFrameLevel())))
        add("icon", tab.icon and tostring((tab.icon:GetTexture())) or "?")
    end
    if cf then
        add("cf", string.format("%s:%s %d/%d-%d/%d", tostring((cf:GetFrameStrata())), tostring((cf:GetFrameLevel())),
            math.floor(cf:GetLeft() or 0), math.floor(cf:GetTop() or 0), math.floor(cf:GetRight() or 0),
            math.floor(cf:GetBottom() or 0)))
        for _, key in ipairs(BLIZZARD_TABS) do
            local b = cf[key]
            if b then
                add(key, string.format("%s%s %d/%d-%d", b:IsShown() and "s" or "-", b:IsVisible() and "v" or "-",
                    math.floor(b:GetLeft() or 0), math.floor(b:GetTop() or 0), math.floor(b:GetBottom() or 0)))
            end
        end
    end
    local s = settings()
    add("setting", s and s.guildTab)
    add("inGuild", IsInGuild and IsInGuild())
    local ok, id = pcall(function()
        return cf and cf:GetSelectedClubId()
    end)
    add("club", ok and id or "error")
    local ok2, ct = pcall(function()
        return C_Club.GetClubInfo(id).clubType
    end)
    add("clubType", ok2 and ct or "?")
    add("guildType", (Enum and Enum.ClubType and Enum.ClubType.Guild) or "?")
    add("guildSelected", (pcall(guildSelected)) and guildSelected())
    local names = {}
    for _, key in ipairs(BLIZZARD_TABS) do
        if cf and cf[key] then
            names[#names + 1] = key
        end
    end
    add("blizzTabs", #names > 0 and table.concat(names, ",") or "none")
    local col = {}
    for _, t in ipairs(columnTabs()) do
        local n = t.GetName and t:GetName() or "?"
        local l, top = t:GetLeft(), t:GetTop()
        col[#col + 1] = tostring(n) .. "@" .. (l and math.floor(l) or "?") .. "/" .. (top and math.floor(top) or "?")
    end
    add("column", table.concat(col, ","))
    add("step", GuildTab.step)
    add("top", GuildTab.top)
    if panel then
        add("panel", tostring((panel:GetFrameStrata())) .. ":" .. tostring((panel:GetFrameLevel())))
    end
    add("view", view)
    add("error", GuildTab.lastError)
    return table.concat(out, "  ")
end

-- (tests)
function GuildTab._frames()
    return tab, panel, rolesTab
end
function GuildTab._lent()
    return lent
end
