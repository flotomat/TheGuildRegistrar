-- The Guild Registrar - guild settings through the guild info (game integration)
--
-- Officers: the addon prepares the new guild info text (current text without an old TGR block, the
-- block of the own settings appended as the last line). It cannot write the guild info itself; a
-- copy box next to Blizzard's edit window offers the prepared text (UI/GuildCompanion.lua). As soon
-- as the guild info shows the block, the preparation is ticked off.
--   g.pendingGuildInfo = { text, block, created }
--
-- Everyone: once per session, when the player first opens the addon (the tab in the guild window or
-- the addon window), or by button, the addon reads the guild info. If it holds a block that would change own settings, a window lists the changes; the player
-- takes them over or declines. A declined block is not offered again until it changes.
--   g.guildInfoSync = { block = canonical block text, state = "accepted" | "declined" }
-- Nothing is sent: the guild info is only read (it is visible to guild members only).

local _, ns = ...

local GI = {}
ns.GuildInfo = GI

local GS = ns.GuildSettings

-- short pause after opening, so the window is drawn before a question pops up
GI.OPEN_DELAY = 0.5

local checkedThisSession = false
local waiting -- "auto" | "manual" while the roster (and with it the guild info) is requested

local function guild()
    return ns.DB.Guild()
end

-- Current guild info text (nil if unknown).
function GI.ReadText()
    if ns.demoActive then
        return ns.Demo and ns.Demo.GUILD_INFO or ""
    end
    if not GetGuildInfoText then
        return nil
    end
    local ok, text = pcall(GetGuildInfoText)
    return ok and text or nil
end

function GI.CanEdit()
    if ns.demoActive then
        return not ns.demoMember
    end
    if CanEditGuildInfo then
        local ok, can = pcall(CanEditGuildInfo)
        return ok and can and true or false
    end
    return false
end

-- Block of the current settings: text, skipped values (see GuildSettings.SpecFromSettings).
function GI.OwnBlock()
    local g = guild()
    if not g then
        return nil, {}
    end
    local spec, skipped = GS.SpecFromSettings(g.settings)
    return GS.EncodeSpec(spec), skipped
end

-- Canonical text of the block of a guild info text: block, entry, number of blocks, warnings.
function GI.BlockOf(text)
    local b, n = GS.FindBlock(text)
    if not b then
        return nil, nil, 0, {}
    end
    if b.version ~= GS.BLOCK_VERSION then
        return nil, b, n, {}
    end
    local spec, warnings = GS.ParseBlock(b.content)
    return GS.EncodeSpec(spec), b, n, warnings, spec
end

-- Officer: prepared guild info ---------------------------------------------------------------

function GI.Pending()
    local g = guild()
    return g and g.pendingGuildInfo or nil
end

local function changed()
    if ns.UI and ns.UI.OnStateChanged then
        ns.UI.OnStateChanged()
    end
end

-- Prepare the guild info for the current settings. Returns the pending entry, or nil and a
-- localization key.
function GI.Prepare()
    local g = guild()
    if not g then
        return nil, "STATE_NO_GUILD"
    end
    local current = GI.ReadText()
    if current == nil then
        return nil, "GI_ERR_NO_TEXT"
    end
    local block = GI.OwnBlock()
    g.pendingGuildInfo = {
        text = GS.ComposeInfo(current, block),
        block = block,
        created = time and time() or 0,
    }
    changed()
    return g.pendingGuildInfo
end

function GI.ClearPending()
    local g = guild()
    if g then
        g.pendingGuildInfo = nil
        changed()
    end
end

-- Guild info read on a roster update: tick off the preparation, finish a waiting check.
function GI.OnRosterUpdate()
    local g = guild()
    local p = g and g.pendingGuildInfo
    if p then
        local canon = GI.BlockOf(GI.ReadText())
        if canon and canon == p.block then
            g.pendingGuildInfo = nil
            -- the officer published the own settings: nothing to offer to them
            g.guildInfoSync = { block = canon, state = "accepted" }
            local msg = ns.L.GI_DONE
            if UIErrorsFrame and UIErrorsFrame.AddMessage then
                UIErrorsFrame:AddMessage(msg, 0.3, 1, 0.3)
            end
            ns.Engine.Print(msg)
            if PlaySound then
                pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 872)
            end
            changed()
        end
    end
    if waiting then
        local manual = waiting == "manual"
        waiting = nil
        GI.Evaluate(manual)
    end
end

-- Everyone: compare with the guild info ------------------------------------------------------

-- State for the settings page: { found, canon, state = "none" | "same" | "accepted" | "declined" |
-- "differs" | "newer", changes, warnings, count }.
function GI.Status()
    local g = guild()
    if not g then
        return { state = "none" }
    end
    local text = GI.ReadText()
    local canon, entry, count, warnings, spec = GI.BlockOf(text)
    if not entry then
        return { state = "none", count = 0 }
    end
    if not canon then
        return { state = "newer", count = count, version = entry.version }
    end
    local changes = GS.Changes(g.settings, spec)
    local sync = g.guildInfoSync
    local state
    if #changes == 0 then
        state = "same"
    elseif sync and sync.block == canon then
        state = sync.state
    else
        state = "differs"
    end
    return { state = state, canon = canon, changes = changes, warnings = warnings, count = count, spec = spec }
end

-- Readable lines of GuildSettings.Changes.
function GI.DescribeChanges(changes)
    local L = ns.L
    local function level(v)
        return (v == "likely" and L.OPT_GROUP_MIN_LIKELY) or (v == "unlikely" and L.OPT_GROUP_MIN_UNLIKELY) or L.STATUS_SURE
    end
    local function onOff(v)
        return v and L.GI_ON or L.GI_OFF
    end
    local function words(add, remove)
        local parts = {}
        for _, w in ipairs(add or {}) do
            parts[#parts + 1] = "|cff44ff44+ " .. w .. "|r"
        end
        for _, w in ipairs(remove or {}) do
            parts[#parts + 1] = "|cffff6666- " .. w .. "|r"
        end
        return table.concat(parts, ", ")
    end
    local function value(v)
        return (v and v ~= "") and v or L.NONE
    end
    local listLabel = { r = L.GI_LIST_RANKS, p = L.OPT_TWINK_PATTERNS, w = L.OPT_STOPWORDS }
    local roleLabel = { tank = L.DROLE_TANK, heal = L.DROLE_HEAL, melee = L.DROLE_MELEE, ranged = L.DROLE_RANGED,
        dd = L.DROLE_KEYWORDS_DD }
    local lines = {}
    for _, c in ipairs(changes or {}) do
        local line
        if c.what == "group" then
            line = string.format(L.GI_CH_VALUE, L.OPT_GROUP_MIN:gsub(":%s*$", ""), level(c.new), level(c.old))
        elseif c.what == "byRank" then
            line = string.format(L.GI_CH_SWITCH, L.GI_BY_RANK, onOff(c.new))
        elseif c.what == "byNote" then
            line = string.format(L.GI_CH_SWITCH, L.GI_BY_NOTE, onOff(c.new))
        elseif c.what == "publicRoles" then
            line = string.format(L.GI_CH_SWITCH, L.GI_PUBLIC_ROLES, onOff(c.new))
        elseif c.what == "list" then
            line = string.format(L.GI_CH_LIST, listLabel[c.key] or c.key, words(c.add, c.remove))
        elseif c.what == "keywords" then
            line = string.format(L.GI_CH_LIST, string.format(L.GI_KEYWORDS, roleLabel[c.role] or c.role),
                words(c.add, c.remove))
        elseif c.what == "abbrRole" then
            line = string.format(L.GI_CH_VALUE, string.format(L.GI_ABBR, roleLabel[c.role] or c.role), value(c.new),
                value(c.old))
        elseif c.what == "abbrProf" then
            line = string.format(L.GI_CH_VALUE, string.format(L.GI_ABBR, L["PROF_" .. c.prof:upper()] or c.prof),
                value(c.new), value(c.old))
        end
        if line then
            lines[#lines + 1] = "- " .. line
        end
    end
    return lines
end

-- Take over the block of the guild info.
function GI.Accept(status)
    local g = guild()
    if not g or not status or not status.spec then
        return
    end
    GS.ApplySpec(g.settings, status.spec)
    g.guildInfoSync = { block = status.canon, state = "accepted" }
    ns.Engine.Print(ns.L.GI_ACCEPTED)
    ns.Engine.Run()
    changed()
end

function GI.Decline(status)
    local g = guild()
    if not g or not status or not status.canon then
        return
    end
    g.guildInfoSync = { block = status.canon, state = "declined" }
    ns.Engine.Print(ns.L.GI_DECLINED)
    changed()
end

-- Compare now. `manual`: also offer a declined block again and report every result in the chat.
function GI.Evaluate(manual)
    local L = ns.L
    local g = guild()
    if not g then
        if manual then
            ns.Engine.Print(L.STATE_NO_GUILD)
        end
        return
    end
    local st = GI.Status()
    if st.state == "none" then
        if manual then
            ns.Engine.Print(L.GI_CHECK_NONE)
        end
        return
    elseif st.state == "newer" then
        if manual then
            ns.Engine.Print(string.format(L.GI_CHECK_NEWER, st.version or 0))
        end
        return
    elseif st.state == "same" then
        g.guildInfoSync = { block = st.canon, state = "accepted" }
        if manual then
            ns.Engine.Print(L.GI_CHECK_SAME)
        end
        return
    end
    if not manual and (st.state == "accepted" or st.state == "declined") then
        return
    end
    ns.Dialogs.ShowGuildSettings(st)
end

-- Check the guild info (manual = by button). Requests the roster first when the text is not known
-- yet; the answer (GUILD_ROSTER_UPDATE) finishes the check.
function GI.Check(manual)
    if not manual then
        if checkedThisSession then
            return
        end
        checkedThisSession = true
    end
    if not ns.demoActive and (not IsInGuild or not IsInGuild()) then
        if manual then
            ns.Engine.Print(ns.L.STATE_NO_GUILD)
        end
        return
    end
    local text = GI.ReadText()
    if (text == nil or text == "") and not ns.demoActive then
        waiting = manual and "manual" or "auto"
        ns.Roster.Request()
        -- no answer (e.g. the server throttles): evaluate with what is known
        if C_Timer and C_Timer.After then
            C_Timer.After(5, function()
                if waiting then
                    local m = waiting == "manual"
                    waiting = nil
                    GI.Evaluate(m)
                end
            end)
        end
        return
    end
    GI.Evaluate(manual)
end

-- Once per session, when the player first opens the addon: nothing pops up right after login.
function GI.CheckOnOpen()
    if checkedThisSession then
        return
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(GI.OPEN_DELAY, function()
            GI.Check(false)
        end)
    else
        GI.Check(false)
    end
end
