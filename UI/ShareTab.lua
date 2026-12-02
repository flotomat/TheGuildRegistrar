-- The Guild Registrar - settings page "Share settings" (officers and guild members)
--
-- Left: guild settings through the guild info (Data/GuildInfo.lua). Officers prepare the new guild
-- info text; everyone can compare with the guild info now.
-- Right: member settings code (#TGRS1, Data/GuildSettings.lua). Officers export it; everyone imports it.
-- Below, set apart and for officers only: officer settings code (#TGRO1) - note templates, Discord
-- comparison and everything else only the officer pages hold. The page scrolls for officers.
-- Not here: the Discord list and the shared matching work - they are in the "Matching data" tab.

local _, ns = ...

local L = ns.L
local W = ns.W
local GS = ns.GuildSettings
local GI = ns.GuildInfo

local function settings()
    local g = ns.DB.Guild()
    return g and g.settings
end

local function isOfficer()
    return not ns.UI.IsMemberMode()
end

local function section(f, key, x, y)
    local fs = W.Localized(W.Label(f, "", "GameFontNormalLarge"), key)
    fs:SetPoint("TOPLEFT", x, y)
    return fs
end

local function describeParse(parsed)
    local lines = {}
    for _, e in ipairs(parsed.errors) do
        lines[#lines + 1] = string.format("|cffff4444%s|r %s %s", L.IMPORT_LINE:format(e.line), L[e.msg], e.detail or "")
    end
    for i, w in ipairs(parsed.warnings) do
        if i > 8 then
            lines[#lines + 1] = string.format(L.IMPORT_MORE_WARNINGS, #parsed.warnings - 8)
            break
        end
        lines[#lines + 1] = string.format("|cffffaa00%s|r %s %s", L.IMPORT_LINE:format(w.line), L[w.msg], w.detail or "")
    end
    return table.concat(lines, "\n")
end

local function stateText(st)
    if st.state == "none" then
        return L.GS_STATE_NONE
    elseif st.state == "newer" then
        return string.format(L.GI_CHECK_NEWER, st.version or 0)
    end
    local key = ({ same = "GS_STATE_SAME", accepted = "GS_STATE_ACCEPTED", declined = "GS_STATE_DECLINED",
        differs = "GS_STATE_DIFFERS" })[st.state]
    local text = string.format(L.GS_STATE_BLOCK, st.canon or "") .. "\n" .. (L[key] or "")
    if (st.count or 0) > 1 then
        text = text .. "\n|cffffaa00" .. L.GS_STATE_SEVERAL .. "|r"
    end
    if st.warnings and #st.warnings > 0 then
        text = text .. "\n|cffffaa00" .. string.format(L.GS_STATE_BAD_ENTRIES, table.concat(st.warnings, "; ")) .. "|r"
    end
    return text
end

-- Import a pasted code of a kind ("member" / "officer"): parse, show the result, confirm, apply.
-- `relayout` is called whenever the result text changes (its height moves the officer section).
local function importCode(kind, eb, resultLabel, relayout)
    local result = {
        SetText = function(_, t)
            resultLabel:SetText(t)
            if relayout then
                relayout()
            end
        end,
    }
    local text = eb:GetText()
    if ns.Share.IsCode(text) then
        result:SetText("|cffffaa00" .. L.GS_IS_MATCHING_CODE .. "|r")
        return
    end
    local s = settings()
    if not s then
        result:SetText("|cffff6666" .. L.STATE_NO_GUILD .. "|r")
        return
    end
    local parsed = GS.Parse(text, kind)
    result:SetText(describeParse(parsed))
    if not parsed.ok then
        return
    end
    local changes = GS.CodeChanges(s, parsed)
    if #changes == 0 then
        result:SetText("|cff44ff44" .. L.GS_IMPORT_NOTHING .. "|r")
        return
    end
    local title = (kind == "officer") and L.GS_OFFICER_IMPORT or L.GS_IMPORT
    local msg = string.format(L.GS_IMPORT_CONFIRM, parsed.created ~= "" and parsed.created or "-", #changes)
    local guild = ns.DB.GuildName() or ""
    if parsed.guild and parsed.guild ~= "" and parsed.guild ~= guild then
        msg = msg .. "\n\n" .. string.format(L.SHARE_GUILD_OTHER, parsed.guild, guild)
    end
    ns.Dialogs.ShowDeleteWarning(title, msg, { settings = #changes }, function()
        local n = GS.ApplyCode(settings(), parsed)
        local done = string.format(L.GS_IMPORTED, n)
        result:SetText("|cff44ff44" .. done .. "|r")
        ns.Engine.Print(done)
        eb:SetText("")
        eb:ClearFocus()
        ns.Engine.Run()
    end, L.PROTECT_OVERWRITE)
end

local function exportCode(kind)
    local s = settings()
    if not s then
        return
    end
    local text = GS.Export(s, ns.DB.GuildName() or "", date("!%Y-%m-%dT%H:%M:%SZ"), kind)
    if kind == "officer" then
        ns.Dialogs.ShowCopy(L.GS_OFFICER_EXPORT, text, L.GS_OFFICER_EXPORT_HINT)
    else
        ns.Dialogs.ShowCopy(L.GS_EXPORT, text, L.GS_EXPORT_HINT)
    end
end

-- height of the page content: members see only the upper part, officers scroll to the officer
-- section, which starts a little below the lowest element above it (OFFICER_Y until the page is
-- laid out)
local OFFICER_Y = -420
local OFFICER_GAP = 20
local OFFICER_HEIGHT = 290
local HEIGHT_MEMBER, HEIGHT_OFFICER = 480, 420 + 290

local function create(parent)
    local outer = CreateFrame("Frame", nil, parent)
    -- the content scrolls (officers); without the template it is placed directly on the page
    local ok, sf = pcall(CreateFrame, "ScrollFrame", nil, outer, "UIPanelScrollFrameTemplate")
    local f
    if ok and sf then
        sf:SetPoint("TOPLEFT", 0, 0)
        sf:SetPoint("BOTTOMRIGHT", -26, 0)
        f = CreateFrame("Frame", nil, sf)
        f:SetSize(990, HEIGHT_OFFICER)
        sf:SetScrollChild(f)
        sf:SetScript("OnSizeChanged", function(self, w)
            if w and w > 0 then
                f:SetWidth(w)
            end
        end)
    else
        sf = nil
        f = CreateFrame("Frame", nil, outer)
        f:SetAllPoints(outer)
    end
    local x1, x2, colW = 8, 520, 465
    local y = -6

    -- left: guild info ------------------------------------------------------------------------
    section(f, "GS_SECTION_INFO", x1, y)
    local infoIntro = W.Label(f, "", "GameFontDisableSmall")
    infoIntro:SetPoint("TOPLEFT", x1 + 4, y - 26)
    infoIntro:SetWidth(colW)
    infoIntro:SetJustifyV("TOP")

    local status = W.Label(f, "", "GameFontHighlight")
    status:SetPoint("TOPLEFT", infoIntro, "BOTTOMLEFT", 0, -10)
    status:SetWidth(colW)
    status:SetJustifyV("TOP")

    local checkBtn = W.Button(f, L.GS_CHECK, 200, 24, function()
        GI.Check(true)
    end)
    checkBtn:SetPoint("TOPLEFT", status, "BOTTOMLEFT", -4, -8)
    W.Tooltip(checkBtn, L.GS_CHECK, L.GS_CHECK_TOOLTIP)

    -- officers: prepare the guild info
    local officer = CreateFrame("Frame", nil, f)
    officer:SetPoint("TOPLEFT", checkBtn, "BOTTOMLEFT", 4, -14)
    officer:SetSize(colW, 260)
    local blockTitle = W.Label(officer, L.GS_OWN_BLOCK, "GameFontNormal")
    blockTitle:SetPoint("TOPLEFT", 0, 0)
    local block = W.Label(officer, "", "GameFontHighlight")
    block:SetPoint("TOPLEFT", blockTitle, "BOTTOMLEFT", 0, -4)
    block:SetWidth(colW)
    block:SetJustifyV("TOP")
    local blockInfo = W.Label(officer, "", "GameFontDisableSmall")
    blockInfo:SetPoint("TOPLEFT", block, "BOTTOMLEFT", 0, -4)
    blockInfo:SetWidth(colW)
    blockInfo:SetJustifyV("TOP")

    local prepareBtn = W.Button(officer, L.GS_PREPARE, 200, 24, function()
        local p, err = GI.Prepare()
        if not p then
            ns.Engine.Print(L[err] or err)
            return
        end
        ns.Engine.Print(L.GS_PREPARED_CHAT)
        f.Load()
    end)
    prepareBtn:SetPoint("TOPLEFT", blockInfo, "BOTTOMLEFT", -4, -8)
    W.Tooltip(prepareBtn, L.GS_PREPARE, W.LocText("GS_PREPARE_TOOLTIP"))
    local showBtn = W.Button(officer, L.GS_PENDING_SHOW, 130, 24, function()
        local p = GI.Pending()
        if p then
            ns.Dialogs.ShowCopy(L.GS_PENDING_SHOW, p.text, L.GI_COPYBOX_HINT)
        end
    end)
    showBtn:SetPoint("LEFT", prepareBtn, "RIGHT", 6, 0)
    local discardBtn = W.Button(officer, L.GS_PENDING_DISCARD, 130, 24, function()
        GI.ClearPending()
        f.Load()
    end)
    discardBtn:SetPoint("LEFT", showBtn, "RIGHT", 6, 0)
    local pending = W.Label(officer, "", "GameFontHighlightSmall")
    pending:SetPoint("TOPLEFT", prepareBtn, "BOTTOMLEFT", 4, -8)
    pending:SetWidth(colW)
    pending:SetJustifyV("TOP")

    -- right: settings code --------------------------------------------------------------------
    section(f, "GS_SECTION_CODE", x2, y)
    local codeIntro = W.Label(f, "", "GameFontDisableSmall")
    codeIntro:SetPoint("TOPLEFT", x2 + 4, y - 26)
    codeIntro:SetWidth(colW)
    codeIntro:SetJustifyV("TOP")

    local exportBtn = W.Button(f, L.GS_EXPORT, 220, 24, function()
        exportCode("member")
    end)
    exportBtn:SetPoint("TOPLEFT", codeIntro, "BOTTOMLEFT", -4, -8)
    W.Tooltip(exportBtn, L.GS_EXPORT, L.GS_EXPORT_HINT)

    local pasteLabel = W.Label(f, L.GS_PASTE, "GameFontNormal")
    local box, eb = W.MultiLine(f, colW, 170)
    box:SetPoint("TOPLEFT", pasteLabel, "BOTTOMLEFT", 0, -4)

    local result = W.Label(f, "", "GameFontHighlightSmall")
    local importBtn = W.Button(f, L.GS_IMPORT, 200, 24, function()
        importCode("member", eb, result, f.PlaceOfficer)
    end)
    importBtn:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8)
    local clearBtn = W.Button(f, L.IMPORT_CLEAR, 120, 24, function()
        eb:SetText("")
        result:SetText("")
    end)
    clearBtn:SetPoint("LEFT", importBtn, "RIGHT", 8, 0)
    result:SetPoint("TOPLEFT", importBtn, "BOTTOMLEFT", 4, -8)
    result:SetWidth(colW)
    result:SetJustifyV("TOP")

    -- below, officers only: officer settings code ------------------------------------------------
    local off = CreateFrame("Frame", nil, f)
    off:SetPoint("TOPLEFT", 0, OFFICER_Y)
    off:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    off:SetHeight(OFFICER_HEIGHT)
    local divider = off:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 0.82, 0, 0.5)
    divider:SetHeight(2)
    divider:SetPoint("TOPLEFT", x1, 0)
    divider:SetPoint("RIGHT", off, "RIGHT", -8, 0)
    local offTitle = W.Localized(W.Label(off, "", "GameFontNormalLarge"), "GS_SECTION_OFFICER")
    offTitle:SetPoint("TOPLEFT", x1, -12)
    local offIntro = W.Localized(W.Label(off, "", "GameFontDisableSmall"), "GS_OFFICER_INTRO")
    offIntro:SetPoint("TOPLEFT", x1 + 4, -38)
    offIntro:SetWidth(colW)
    offIntro:SetJustifyV("TOP")
    local offExport = W.Button(off, L.GS_OFFICER_EXPORT, 260, 24, function()
        exportCode("officer")
    end)
    offExport:SetPoint("TOPLEFT", offIntro, "BOTTOMLEFT", -4, -10)
    W.Tooltip(offExport, L.GS_OFFICER_EXPORT, L.GS_OFFICER_EXPORT_HINT)

    local offPaste = W.Label(off, L.GS_OFFICER_PASTE, "GameFontNormal")
    offPaste:SetPoint("TOPLEFT", x2, -38)
    local offBox, offEb = W.MultiLine(off, colW, 110)
    offBox:SetPoint("TOPLEFT", offPaste, "BOTTOMLEFT", 0, -4)
    local offResult = W.Label(off, "", "GameFontHighlightSmall")
    local offImport = W.Button(off, L.GS_OFFICER_IMPORT, 240, 24, function()
        importCode("officer", offEb, offResult, f.PlaceOfficer)
    end)
    offImport:SetPoint("TOPLEFT", offBox, "BOTTOMLEFT", 0, -8)
    local offClear = W.Button(off, L.IMPORT_CLEAR, 120, 24, function()
        offEb:SetText("")
        offResult:SetText("")
    end)
    offClear:SetPoint("LEFT", offImport, "RIGHT", 8, 0)
    offResult:SetPoint("TOPLEFT", offImport, "BOTTOMLEFT", 4, -8)
    offResult:SetWidth(colW)
    offResult:SetJustifyV("TOP")

    -- put the officer section just below the lowest element of both columns above it
    function f.PlaceOfficer()
        if not isOfficer() then
            return
        end
        local top = f:GetTop()
        local lowest
        for _, r in ipairs({ pending, prepareBtn, result, importBtn }) do
            local b = r:IsShown() and r:GetBottom()
            if b and (not lowest or b < lowest) then
                lowest = b
            end
        end
        local y = OFFICER_Y
        if top and lowest and top > lowest then
            y = -math.floor(top - lowest + OFFICER_GAP)
        end
        off:ClearAllPoints()
        off:SetPoint("TOPLEFT", 0, y)
        off:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        if sf then
            f:SetHeight(-y + OFFICER_HEIGHT)
        end
    end

    function f.Load()
        local officerMode = isOfficer()
        infoIntro:SetText(officerMode and L.GS_INFO_INTRO_OFFICER or L.GS_INFO_INTRO_MEMBER)
        codeIntro:SetText(officerMode and L.GS_CODE_INTRO_OFFICER or L.GS_CODE_INTRO_MEMBER)
        status:SetText(stateText(GI.Status()))
        officer:SetShown(officerMode)
        exportBtn:SetShown(officerMode)
        off:SetShown(officerMode)
        if sf then
            f:SetHeight(officerMode and HEIGHT_OFFICER or HEIGHT_MEMBER)
            if not officerMode then
                sf:SetVerticalScroll(0)
            end
            -- members have nothing to scroll to
            local bar = sf.ScrollBar
            if type(bar) == "table" and bar.SetShown then
                bar:SetShown(officerMode)
            end
        end
        pasteLabel:ClearAllPoints()
        if officerMode then
            pasteLabel:SetPoint("TOPLEFT", exportBtn, "BOTTOMLEFT", 4, -14)
        else
            pasteLabel:SetPoint("TOPLEFT", codeIntro, "BOTTOMLEFT", 0, -12)
        end
        if not officerMode then
            return
        end
        local text, skipped = GI.OwnBlock()
        block:SetText(text or "-")
        local current = GI.ReadText() or ""
        local info = string.format(L.GS_BLOCK_LENGTH, #(text or ""),
            #GS.ComposeInfo(current, text or ""), GS.INFO_MAX)
        if #GS.ComposeInfo(current, text or "") > GS.INFO_MAX then
            info = info .. "\n|cffff6666" .. L.GS_BLOCK_TOO_LONG .. "|r"
        end
        if skipped and #skipped > 0 then
            local values = {}
            for _, sk in ipairs(skipped) do
                values[#values + 1] = sk.value ~= "" and sk.value or "-"
            end
            info = info .. "\n|cffffaa00" .. string.format(L.GS_BLOCK_SKIPPED, table.concat(values, " | ")) .. "|r"
        end
        blockInfo:SetText(info)
        local canEdit = GI.CanEdit()
        prepareBtn:SetEnabled(canEdit)
        local p = GI.Pending()
        showBtn:SetShown(p ~= nil)
        discardBtn:SetShown(p ~= nil)
        if p then
            local stale = p.block ~= text
            pending:SetText(string.format(L.GS_PENDING, date("%Y-%m-%d %H:%M", p.created or 0))
                .. (stale and ("\n|cffffaa00" .. L.GS_PENDING_STALE .. "|r") or ""))
        elseif not canEdit then
            pending:SetText("|cffffaa00" .. L.GS_CANNOT_EDIT .. "|r")
        else
            pending:SetText("")
        end
        f.PlaceOfficer()
        -- the first time the page is shown it is laid out only in the next frame
        if C_Timer and C_Timer.After then
            C_Timer.After(0, f.PlaceOfficer)
        end
    end
    outer.Load = f.Load
    outer.officerSection = off
    return outer
end

local function refresh(f)
    f.Load()
end

ns.UI.RegisterSettingsPage({ key = "share", order = 6, both = true, title = L.SETTINGS_PAGE_SHARE, create = create,
    refresh = refresh })
