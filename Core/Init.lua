-- The Guild Registrar - events and slash commands

local ADDON_NAME, ns = ...

local L = ns.L

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_GUILD_UPDATE")

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        ns.DB.Init()
    elseif event == "ADDON_LOADED" and arg1 == "Blizzard_Communities" then
        ns.Companion.Hook()
        ns.GuildTab.Hook()
    elseif event == "PLAYER_LOGIN" then
        -- keep login light: only the companion of the guild window (it polls a few times per second)
        ns.Companion.Init()
        ns.GuildTab.Hook()
        -- guild settings in the guild info: compared once per session, when the addon is first
        -- opened (UI/GuildTab.lua, UI/MainFrame.lua)
    elseif event == "GUILD_ROSTER_UPDATE" then
        ns.PendingNotes.OnRosterUpdate()
        ns.GuildInfo.OnRosterUpdate()
        ns.Engine.OnRosterUpdate()
    elseif event == "PLAYER_GUILD_UPDATE" then
        ns.state.results = nil
        ns.state.memberResults = nil
        if ns.UI.IsShown() then
            ns.Engine.Refresh()
        end
    end
end)

local function help()
    ns.Engine.Print(L.HELP_HEADER)
    print("  /tgr - " .. L.HELP_TOGGLE)
    print("  /tgr import - " .. L.HELP_IMPORT)
    print("  /tgr demo - " .. L.HELP_DEMO)
    print("  /tgr demo member - " .. L.HELP_DEMO_MEMBER)
    print("  /tgr demo off - " .. L.HELP_DEMO_OFF)
    print("  /tgr refresh - " .. L.HELP_REFRESH)
    print("  /tgr wipe - " .. L.HELP_WIPE)
end

-- Guild members: the member list is the tab in the guild window (opened by the player, key J).
local function openMemberList()
    if not ns.GuildTab.Open() then
        ns.Engine.Print(L.GUILDTAB_OPEN_HINT)
    end
end

SLASH_THEGUILDREGISTRAR1 = "/tgr"
SLASH_THEGUILDREGISTRAR2 = "/registrar"
SlashCmdList.THEGUILDREGISTRAR = function(msg)
    msg = ns.Util.trim(msg or ""):lower()
    if msg == "" then
        if ns.Engine.IsRealMember() and not ns.UI.IsShown() then
            openMemberList()
        else
            ns.UI.Toggle()
        end
    elseif msg == "import" then
        ns.UI.Show("import")
    elseif msg == "demo" or msg == "demo on" then
        ns.Engine.SetDemo(true)
        ns.UI.Show("results")
        ns.Engine.Print(L.DEMO_STARTED)
    elseif msg == "demo member" then
        ns.Engine.SetDemo(true, true)
        if ns.UI.IsShown() then
            ns.UI.Show("options")
        end
        ns.Engine.Print(L.DEMO_MEMBER_STARTED)
        openMemberList()
    elseif msg == "demo off" then
        ns.Engine.SetDemo(false)
        ns.Engine.Print(L.DEMO_STOPPED)
        if ns.UI.IsShown() then
            ns.UI.Show()
        end
    elseif msg == "refresh" then
        ns.Engine.Refresh()
    elseif msg == "debug" then
        -- the guild window must have been opened once (Blizzard loads it on demand)
        ns.GuildTab.Hook()
        ns.GuildTab.Update()
        ns.Engine.Print("GuildTab: " .. ns.GuildTab.Debug())
    elseif msg == "wipe" then
        ns.UI.ConfirmDeleteAllData()
    else
        help()
    end
end
