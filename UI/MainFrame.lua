-- The Guild Registrar - main window with tabs

local _, ns = ...

local UI = {}
ns.UI = UI

local L = ns.L
local W = ns.W

UI.tabs = {}       -- registered by the tab files: { key, order, title, create(parent), refresh(frame) }
UI.tabFrames = {}

local main

function UI.RegisterTab(def)
    UI.tabs[#UI.tabs + 1] = def
    table.sort(UI.tabs, function(a, b)
        return a.order < b.order
    end)
end

-- Pages of the "Settings" tab (sub tabs): { key, order, title, create(parent), refresh(frame) }.
-- UI.SelectTab(pageKey) opens the Settings tab on that page.
UI.settingsPages = {}
function UI.RegisterSettingsPage(def)
    UI.settingsPages[#UI.settingsPages + 1] = def
    table.sort(UI.settingsPages, function(a, b)
        return a.order < b.order
    end)
end

local function savePosition()
    if not ns.db then
        return
    end
    local point, _, relPoint, x, y = main:GetPoint()
    ns.db.ui.position = { point, relPoint, x, y }
end

-- Member mode: a guild member without officer rights (Engine.IsRealMember). The member list is the
-- tab in the guild window; the addon window only offers the settings.
function UI.IsMemberMode()
    return ns.Engine.IsRealMember()
end

-- Tabs shown in member mode; another tab is only shown while it was opened on purpose (e.g. /tgr import).
local MEMBER_TABS = { options = true }

local function tabVisible(key)
    return not UI.IsMemberMode() or MEMBER_TABS[key] or key == UI.forcedTab
end

-- Show the tab buttons of the current mode, side by side.
local function layoutTabs()
    local prev
    for _, b in ipairs(main.tabButtons) do
        local visible = tabVisible(b.key)
        b:SetShown(visible)
        if visible then
            b:ClearAllPoints()
            if main.useTabs then
                if prev then
                    b:SetPoint("TOPLEFT", prev, "TOPRIGHT", main.tabTemplate == "PanelTabButtonTemplate" and 2 or -14, 0)
                else
                    b:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 10, 2)
                end
            elseif prev then
                b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
            else
                b:SetPoint("TOPLEFT", 14, -36)
            end
            prev = b
        end
    end
end

local function create()
    main = CreateFrame("Frame", "TheGuildRegistrarFrame", UIParent, "BackdropTemplate")
    main:SetSize(1040, 620)
    main:SetFrameStrata("HIGH")
    main:SetToplevel(true)
    main:SetClampedToScreen(true)
    main:EnableMouse(true)
    main:SetMovable(true)
    main:RegisterForDrag("LeftButton")
    main:SetScript("OnDragStart", main.StartMoving)
    main:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    W.Backdrop(main, 0.96)
    local pos = ns.db and ns.db.ui.position
    if pos then
        main:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        main:SetPoint("CENTER")
    end
    tinsert(UISpecialFrames, "TheGuildRegistrarFrame")

    main.title = W.Label(main, "The Guild Registrar", "GameFontNormalLarge")
    main.title:SetPoint("TOPLEFT", 16, -12)

    local close = CreateFrame("Button", nil, main, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)

    -- the window title names the view: the addon window is the officer view
    main.view = W.Label(main, "", "GameFontHighlight")
    main.view:SetPoint("LEFT", main.title, "RIGHT", 12, 0)

    -- tabs below the window like in the character or guild window; plain buttons above the content
    -- if this client does not know the tab templates
    main.tabButtons = {}
    local template
    for _, name in ipairs({ "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate" }) do
        local ok, tab = pcall(CreateFrame, "Button", nil, main, name)
        if ok and tab then
            tab:Hide()
            template = name
            break
        end
    end
    main.useTabs = template ~= nil and PanelTemplates_SetTab ~= nil
    main.tabTemplate = template
    local prev
    for i, def in ipairs(UI.tabs) do
        local b
        if main.useTabs then
            b = CreateFrame("Button", "TheGuildRegistrarFrameTab" .. i, main, template)
            b:SetID(i)
            b:SetText(def.title)
            if PanelTemplates_TabResize then
                PanelTemplates_TabResize(b, 0)
            end
            b:SetScript("OnClick", function()
                UI.SelectTab(def.key)
                if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then
                    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
                end
            end)
            if prev then
                b:SetPoint("TOPLEFT", prev, "TOPRIGHT", template == "PanelTabButtonTemplate" and 2 or -14, 0)
            else
                b:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 10, 2)
            end
        else
            b = W.Button(main, def.title, 130, 24, function()
                UI.SelectTab(def.key)
            end)
            if prev then
                b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
            else
                b:SetPoint("TOPLEFT", 14, -36)
            end
        end
        b.key = def.key
        b.index = i
        main.tabButtons[i] = b
        prev = b
    end
    if main.useTabs then
        main.Tabs = main.tabButtons
        main.numTabs = #main.tabButtons
        if PanelTemplates_SetNumTabs then
            PanelTemplates_SetNumTabs(main, #main.tabButtons)
        end
    end

    main.content = CreateFrame("Frame", nil, main)
    main.content:SetPoint("TOPLEFT", 12, main.useTabs and -36 or -66)
    main.content:SetPoint("BOTTOMRIGHT", -12, 30)

    -- status line
    main.status = W.Label(main, "", "GameFontHighlightSmall")
    main.status:SetPoint("BOTTOMLEFT", 16, 10)
    main.status:SetPoint("RIGHT", -16, 0)

    main:SetScript("OnShow", function()
        UI.FitToScreen(main)
        UI.UpdateStatus()
        if not ns.state.results and not ns.state.running then
            ns.Engine.Refresh()
        end
        ns.GuildInfo.CheckOnOpen()
    end)
    main:Hide()
end

-- Windows keep their size in UI units; on small screens or with a large UI scale they would not fit.
-- Shrink such a window (never enlarge it) so that it fits into the screen with a small margin.
function UI.FitToScreen(frame)
    if not frame or not UIParent then
        return
    end
    local w, h = frame:GetWidth() or 0, frame:GetHeight() or 0
    local sw, sh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    if w <= 0 or h <= 0 or sw <= 0 or sh <= 0 then
        return
    end
    local scale = math.min(1, (sw - 20) / w, (sh - 20) / h)
    if math.abs((frame:GetScale() or 1) - scale) > 0.001 then
        frame:SetScale(scale)
    end
end

-- Screen size or UI scale changed: fit the open windows again.
local fitEvents = CreateFrame("Frame")
for _, e in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
    pcall(fitEvents.RegisterEvent, fitEvents, e)
end
fitEvents:SetScript("OnEvent", function()
    if main then
        UI.FitToScreen(main)
    end
    if ns.Companion and ns.Companion.Fit then
        ns.Companion.Fit()
    end
end)

function UI.SelectTab(key)
    if not main then
        create()
    end
    -- a page of the Settings tab (also an old saved tab such as "ranks")
    for _, page in ipairs(UI.settingsPages) do
        if page.key == key then
            UI.settingsPageRequest = key
            key = "options"
            break
        end
    end
    -- member mode: a hidden tab stays visible only while it is open
    if UI.IsMemberMode() and not MEMBER_TABS[key] then
        UI.forcedTab = key
    else
        UI.forcedTab = nil
    end
    layoutTabs()
    for _, def in ipairs(UI.tabs) do
        local f = UI.tabFrames[def.key]
        if def.key == key then
            if not f then
                f = def.create(main.content)
                f:SetAllPoints(main.content)
                UI.tabFrames[def.key] = f
            elseif f:GetParent() ~= main.content then
                -- the member list was lent to the guild window tab: take it back
                UI.ReturnTabFrame(def.key)
            end
            f:Show()
            if def.refresh then
                def.refresh(f)
            end
        elseif f and f:GetParent() == main.content then
            -- (a frame lent to the guild window tab stays where it is)
            f:Hide()
        end
    end
    if main.useTabs then
        for _, b in ipairs(main.tabButtons) do
            if b.key == key then
                PanelTemplates_SetTab(main, b.index)
            end
        end
    else
        for _, b in ipairs(main.tabButtons) do
            if b.key == key then
                b:LockHighlight()
                b:GetFontString():SetTextColor(1, 1, 1)
            else
                b:UnlockHighlight()
                b:GetFontString():SetTextColor(1, 0.82, 0)
            end
        end
    end
    UI.currentTab = key
    if ns.db then
        ns.db.ui.lastTab = key
    end
end

-- The frame of a tab, created if needed (without opening the main window). Used by the guild
-- window tab, which borrows the member list while the main window is closed.
function UI.TabFrame(key)
    if not main then
        create()
    end
    local f = UI.tabFrames[key]
    if not f then
        for _, def in ipairs(UI.tabs) do
            if def.key == key then
                f = def.create(main.content)
                f:SetAllPoints(main.content)
                f:Hide()
                UI.tabFrames[key] = f
            end
        end
    end
    return f
end

-- Put a borrowed tab frame back into the main window.
function UI.ReturnTabFrame(key)
    local f = UI.tabFrames[key]
    if not f or not main or f:GetParent() == main.content then
        return
    end
    f:SetParent(main.content)
    f:ClearAllPoints()
    f:SetAllPoints(main.content)
    if f.SetCompact then
        f.SetCompact(false)
    end
    if ns.GuildTab and ns.GuildTab.OnListReturned then
        ns.GuildTab.OnListReturned()
    end
    if UI.currentTab ~= key or not main:IsShown() then
        f:Hide()
    end
end

function UI.IsShown()
    return main and main:IsShown() or false
end

function UI.Show(tab)
    if not main then
        create()
    end
    if ns.state.memberMode == nil then
        ns.state.memberMode = ns.Engine.IsMemberMode()
    end
    main:Show()
    if not tab and UI.IsMemberMode() then
        tab = "options"
    end
    local g = ns.DB.Guild()
    local default = (g and g.import) and "results" or "setup"
    UI.SelectTab(tab or UI.currentTab or (ns.db and ns.db.ui.lastTab) or default)
end

-- The mode changed (import, deletion, rank change): show the tabs of the new mode.
local function applyMode()
    if not main then
        return
    end
    local mode = UI.IsMemberMode()
    if mode == main.memberMode then
        return
    end
    main.memberMode = mode
    if mode and not MEMBER_TABS[UI.currentTab or ""] and UI.currentTab ~= UI.forcedTab then
        UI.SelectTab("options")
    else
        if not mode then
            UI.forcedTab = nil
        end
        layoutTabs()
    end
end

function UI.Toggle()
    if UI.IsShown() then
        main:Hide()
    else
        UI.Show()
    end
end

local function formatTime(t)
    if not t then
        return "-"
    end
    return date("%Y-%m-%d %H:%M", t)
end

function UI.UpdateStatus()
    if not main then
        return
    end
    local state = ns.state
    local g = ns.DB.Guild()
    local parts = {}
    local guildName = ns.DB.GuildName()
    parts[#parts + 1] = string.format("%s: |cffffffff%s|r", L.STATUS_GUILD, guildName or L.NONE)
    if ns.demoActive then
        parts[#parts + 1] = "|cffff8800" .. L.DEMO_ACTIVE .. "|r"
    end
    if UI.IsMemberMode() then
        parts[#parts + 1] = "|cff66bbff" .. L.STATUS_MEMBER_MODE .. "|r"
    end
    if g and g.import then
        parts[#parts + 1] = string.format("%s: |cffffffff%s|r (%d)", L.STATUS_LAST_IMPORT,
            formatTime(g.import.importedAt), #g.import.members)
    end
    if state.running then
        parts[#parts + 1] = "|cff66bbff" .. L.STATUS_RUNNING .. "|r"
    elseif state.error then
        parts[#parts + 1] = "|cffff6666" .. L[state.error] .. "|r"
    elseif state.lastRun then
        parts[#parts + 1] = string.format("%s: |cffffffff%s|r", L.STATUS_LAST_RUN, formatTime(state.lastRun))
    end
    -- dungeon roles of all characters in the guild
    local rc = state.results and state.results.dungeonRoleCounts
    if rc and not state.running then
        local roles = {}
        for _, r in ipairs(ns.DungeonRoles.ROLES) do
            roles[#roles + 1] = W.RoleIcon(r, 12) .. " |cffffffff" .. (rc[r] or 0) .. "|r"
        end
        parts[#parts + 1] = L.COL_DUNGEON_ROLES_LONG .. ": " .. table.concat(roles, "  ")
    end
    if state.canViewOfficer == false and not UI.IsMemberMode() then
        parts[#parts + 1] = "|cffffaa00" .. L.STATUS_NO_OFFICER_NOTES .. "|r"
    end
    main.status:SetText(table.concat(parts, "   |cff666666·|r   "))
    main.view:SetText(UI.IsMemberMode() and "" or ("|cff66bbff" .. L.VIEW_OFFICER .. "|r"))
    main.title:SetText("The Guild Registrar" .. (ns.demoActive and ("  |cffff8800[" .. L.DEMO .. "]|r") or ""))
end

-- Called by the engine whenever results or state change.
function UI.OnStateChanged()
    if ns.Companion and ns.Companion.Update then
        ns.Companion.Update()
    end
    if ns.GuildTab and ns.GuildTab.Refresh then
        ns.GuildTab.Refresh()
    end
    if not main then
        return
    end
    applyMode()
    UI.UpdateStatus()
    for _, def in ipairs(UI.tabs) do
        local f = UI.tabFrames[def.key]
        if f and f:IsShown() and def.refresh then
            def.refresh(f)
        end
    end
end

-- Addon compartment (minimap addon menu)
function TheGuildRegistrar_OnAddonCompartmentClick()
    UI.Toggle()
end

function TheGuildRegistrar_OnAddonCompartmentEnter(_, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("The Guild Registrar", 1, 1, 1)
    GameTooltip:AddLine(L.COMPARTMENT_HINT, nil, nil, nil, true)
    GameTooltip:Show()
end

function TheGuildRegistrar_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
