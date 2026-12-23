-- The Guild Registrar - read the guild roster from the game

local _, ns = ...

local Roster = {}
ns.Roster = Roster

local restoreShowOffline = false

-- Ask the server for fresh roster data (answer arrives as GUILD_ROSTER_UPDATE).
function Roster.Request()
    if ns.demoActive then
        return
    end
    -- Older client APIs only list offline members when "show offline" is enabled.
    if GetGuildRosterShowOffline and SetGuildRosterShowOffline and not GetGuildRosterShowOffline() then
        SetGuildRosterShowOffline(true)
        restoreShowOffline = true
    end
    if C_GuildInfo and C_GuildInfo.GuildRoster then
        C_GuildInfo.GuildRoster()
    elseif GuildRoster then
        GuildRoster()
    end
end

local function currentRealm()
    return (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName():gsub("%s", "")) or ""
end

function Roster.CanViewOfficerNote()
    if ns.demoActive then
        return not ns.demoMember
    end
    if C_GuildInfo and C_GuildInfo.CanViewOfficerNote then
        return C_GuildInfo.CanViewOfficerNote() and true or false
    end
    if CanViewOfficerNote then
        return CanViewOfficerNote() and true or false
    end
    return false
end

-- Officer rights: the rank may read or edit officer notes.
function Roster.HasOfficerRights()
    if Roster.CanViewOfficerNote() then
        return true
    end
    if ns.demoActive then
        return false
    end
    if C_GuildInfo and C_GuildInfo.CanEditOfficerNote then
        return C_GuildInfo.CanEditOfficerNote() and true or false
    end
    if CanEditOfficerNote then
        return CanEditOfficerNote() and true or false
    end
    return false
end

-- Guild rank names, index 1 = guild master.
function Roster.RankNames()
    if ns.demoActive then
        return ns.Util.copy(ns.Demo.RANKS)
    end
    local ranks = {}
    local n = GuildControlGetNumRanks and GuildControlGetNumRanks() or 0
    for i = 1, n do
        ranks[i] = GuildControlGetRankName(i)
    end
    return ranks
end

-- Hours since a character was last online, from the parts the game reports (years, months, days,
-- hours; months and years averaged). nil if unknown.
function Roster.OfflineHours(lastOnline)
    if not lastOnline then
        return nil
    end
    local days = (lastOnline.y or 0) * 365 + (lastOnline.m or 0) * 30.44 + (lastOnline.d or 0)
    return math.floor(days * 24 + (lastOnline.h or 0))
end

-- Time since the last login of roster entry `i`: lastOnline = { y, m, d, h } (nil while online or if
-- the game does not tell), offlineHours (0 while online, nil if unknown).
local function lastOnlineOf(i, online)
    if online then
        return nil, 0
    end
    if not GetGuildRosterLastOnline then
        return nil, nil
    end
    local ok, y, m, d, h = pcall(GetGuildRosterLastOnline, i)
    if not ok or (y == nil and m == nil and d == nil and h == nil) then
        return nil, nil
    end
    local lo = { y = y or 0, m = m or 0, d = d or 0, h = h or 0 }
    return lo, Roster.OfflineHours(lo)
end

-- Returns the list of characters (see Matching/Players.lua for the shape) or nil if not available.
function Roster.Read()
    if ns.demoActive then
        return ns.Demo.buildRoster()
    end
    if not IsInGuild or not IsInGuild() then
        return nil
    end
    local realmNow = currentRealm()
    local list = {}
    local n = GetNumGuildMembers() or 0
    for i = 1, n do
        local name, rankName, rankIndex, level, className, zone, note, officerNote, online, _, classFile,
            _, _, _, _, _, guid = GetGuildRosterInfo(i)
        if name then
            local short, realm = name:match("^([^%-]+)%-(.+)$")
            short = short or name
            realm = realm or realmNow
            local lastOnline, offlineHours = lastOnlineOf(i, online)
            list[#list + 1] = {
                lastOnline = lastOnline,
                offlineHours = offlineHours,
                index = i,
                name = short,
                fullName = short .. "-" .. realm,
                realm = realm,
                rank = (rankIndex or 0) + 1,
                rankName = rankName,
                level = level,
                className = className,
                zone = (zone and zone ~= "") and zone or nil, -- offline: where the character logged out
                classFile = classFile,
                note = note or "",
                officerNote = officerNote or "",
                online = online and true or false,
                guid = guid,
            }
        end
    end
    if restoreShowOffline and SetGuildRosterShowOffline then
        restoreShowOffline = false
        SetGuildRosterShowOffline(false)
    end
    return list
end

-- Name for a whisper. fullName always contains a "-" (it is the key of the saved data), but WoW:
-- Forever has no realm names: "First Last-" would not be found. Characters of the own realm are
-- addressed by their name alone, others by "Name-Realm".
function Roster.WhisperTarget(c)
    local name = ns.Util.trim(c.name):gsub("%-+$", "")
    local realm = ns.Util.trim(c.realm)
    if realm == "" or realm == currentRealm() then
        return name
    end
    return name .. "-" .. realm
end

-- Find the current roster index of a character (indexes change when the roster updates).
function Roster.FindIndex(fullName)
    local n = GetNumGuildMembers and GetNumGuildMembers() or 0
    local realmNow = currentRealm()
    for i = 1, n do
        local name = GetGuildRosterInfo(i)
        if name then
            local full = name:find("-", 1, true) and name or (name .. "-" .. realmNow)
            if full == fullName then
                return i
            end
        end
    end
    return nil
end
