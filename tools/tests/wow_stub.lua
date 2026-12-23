-- Minimal WoW API for tests outside the game (Lua 5.1): frames remember texts, scripts, sizes and
-- visibility; unknown widget methods do nothing. Used by run.lua, not part of the addon.

local stub = { timers = {}, frames = {}, tells = {}, tooltip = {} }

local methods = {}
local NOOP = function() end
local VERBS = {}
for v in ("Set Get Is Has Enable Disable Register Unregister Clear Start Stop Add Lock Unlock Highlight Insert Update Scroll Can"):gmatch("%a+") do
    VERBS[v] = true
end
local Frame = { __index = function(_, k)
    if methods[k] then
        return methods[k]
    end
    -- unknown widget methods do nothing; other fields are plain data (nil)
    local verb = type(k) == "string" and k:match("^(%u%l+)%u")
    if verb and VERBS[verb] or k == "Raise" or k == "Lower" then
        return NOOP
    end
end }

local function new(kind, name, parent)
    local f = setmetatable({ _kind = kind, _name = name, _parent = parent, _shown = true, _w = 0, _h = 0,
        _scripts = {}, _children = {} }, Frame)
    if parent and parent._children then
        table.insert(parent._children, f)
    end
    if name then
        _G[name] = f
    end
    stub.frames[#stub.frames + 1] = f
    return f
end
stub.new = new

function methods:GetName() return self._name end
function methods:GetParent() return self._parent end
function methods:SetParent(p) self._parent = p end
function methods:GetChildren() return unpack(self._children) end
function methods:IsObjectType(t) return self._kind == t end
function methods:SetScript(n, fn) self._scripts[n] = fn end
function methods:GetScript(n) return self._scripts[n] end
function methods:HookScript(n, fn)
    local old = self._scripts[n]
    self._scripts[n] = old and function(...) old(...) fn(...) end or fn
end
function methods:IsShown() return self._shown end
function methods:IsVisible() return self._shown and (not self._parent or self._parent:IsVisible()) end
function methods:Show()
    local was = self._shown
    self._shown = true
    if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
end
function methods:Hide()
    local was = self._shown
    self._shown = false
    if was and self._scripts.OnHide then self._scripts.OnHide(self) end
end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:SetSize(w, h) self._w, self._h = w, h end
function methods:SetWidth(w) self._w = w end
function methods:SetHeight(h) self._h = h end
function methods:GetWidth() return self._w > 0 and self._w or 600 end
function methods:GetHeight() return self._h > 0 and self._h or 400 end
function methods:GetSize() return self:GetWidth(), self:GetHeight() end
function methods:GetLeft() return 0 end
function methods:GetBottom() return 0 end
function methods:GetRight() return self:GetWidth() end
function methods:GetTop() return self:GetHeight() end
function methods:GetCenter() return 0, 0 end
function methods:GetEffectiveScale() return 1 end
function methods:GetScale() return 1 end
function methods:GetAlpha() return self._alpha or 1 end
function methods:SetColorTexture(...) self._color = table.concat({ ... }, " ", 1, 3) end
function methods:SetAlpha(a) self._alpha = a end
function methods:GetFrameLevel() return 1 end
function methods:GetFrameStrata() return "MEDIUM" end
function methods:SetText(t)
    self._text = t ~= nil and tostring(t) or ""
    if self._kind == "EditBox" and self._scripts.OnTextChanged then self._scripts.OnTextChanged(self, false) end
end
function methods:GetText() return self._text or "" end
function methods:GetNumber() return tonumber(self._text) or 0 end
function methods:GetStringWidth() return #(self._text or "") * 6 end
function methods:GetStringHeight() return 12 end
function methods:SetChecked(v) self._checked = v and true or false end
function methods:GetChecked() return self._checked or false end
function methods:SetEnabled(v) self._enabled = v end
function methods:IsEnabled() return self._enabled ~= false end
function methods:SetValue(v) self._value = v end
function methods:GetValue() return self._value or 0 end
function methods:GetMinMaxValues() return 0, 0 end
function methods:GetVerticalScroll() return 0 end
function methods:GetVerticalScrollRange() return 0 end
function methods:CreateFontString() return new("FontString", nil, self) end
function methods:CreateTexture() return new("Texture", nil, self) end
function methods:GetFontString() self._fs = self._fs or new("FontString", nil, self) return self._fs end
for _, k in ipairs({ "Normal", "Highlight", "Pushed", "Checked", "Disabled" }) do
    methods["Get" .. k .. "Texture"] = function(self) return new("Texture", nil, self) end
end
function methods:GetFont() return "font", 12, "" end

function CreateFrame(kind, name, parent) return new(kind, name, parent) end
UIParent = new("Frame", "UIParent")
UIParent:SetSize(1920, 1080)
GameTooltip = new("GameTooltip", "GameTooltip", UIParent)
function GameTooltip:SetOwner() stub.tooltip = {} end
function GameTooltip:SetText(t) stub.tooltip = { t } end
function GameTooltip:AddLine(t) table.insert(stub.tooltip, tostring(t)) end
function GameTooltip:AddDoubleLine(a, b) table.insert(stub.tooltip, tostring(a) .. " / " .. tostring(b)) end

for _, n in ipairs({ "GameFontHighlight", "GameFontHighlightSmall", "GameFontNormal", "GameFontNormalSmall",
    "GameFontDisable", "GameFontDisableLarge", "ChatFontNormal", "GameFontNormalLarge" }) do
    _G[n] = new("Font", n)
end

UISpecialFrames, SlashCmdList, StaticPopupDialogs, RAID_CLASS_COLORS = {}, {}, {}, {}
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert, tremove, floor, format = table.insert, table.remove, math.floor, string.format
time, date = os.time, os.date
GetTime = function() return os.clock() end
debugprofilestop = function() return os.clock() * 1000 end
GetCursorPosition = function() return 0, 0 end
hooksecurefunc = NOOP
PlaySound = NOOP
InCombatLockdown = function() return false end
C_Timer = { After = function(_, fn) table.insert(stub.timers, fn) end,
    NewTicker = function() return { Cancel = NOOP } end }
ChatFrameUtil = { SendTell = function(name) table.insert(stub.tells, name) end }

-- roster: stub.roster = { { GetGuildRosterInfo values } }, stub.realm = realm name ("" in Forever)
stub.locale, stub.realm, stub.roster = "deDE", "", {}
GetLocale = function() return stub.locale end
GetNormalizedRealmName = function() return stub.realm end
GetRealmName = function() return stub.realm end
IsInGuild = function() return true end
GetGuildInfo = function() return "Testgilde", "Rang", 0 end
GetNumGuildMembers = function() return #stub.roster end
GetGuildRosterInfo = function(i) return unpack(stub.roster[i], 1, 17) end
GetGuildRosterLastOnline = function() return 0, 0, 2, 0 end
GuildControlGetNumRanks = function() return 0 end
C_GuildInfo = { GuildRoster = NOOP, CanViewOfficerNote = function() return true end }

stub.level, stub.guid = 20, "Player-1"
UnitLevel = function() return stub.level end
UnitGUID = function() return stub.guid end
stub.name, stub.class = "Ich", "PRIEST"
UnitName = function() return stub.name end
UnitClass = function() return stub.class, stub.class end
-- group finder: stub.activities = { ids }, stub.activityInfo = { [id] = info }
stub.activities, stub.activityInfo = {}, {}
C_LFGList = { GetAvailableActivities = function() return stub.activities end,
    GetActivityInfoTable = function(id) return stub.activityInfo[id] end }

-- Run all pending timers (and OnUpdate scripts) until nothing is left to do.
function stub.pump()
    for _ = 1, 400 do
        local list = stub.timers
        stub.timers = {}
        for _, fn in ipairs(list) do fn() end
        for i = 1, #stub.frames do
            local f = stub.frames[i]
            local fn = f._scripts.OnUpdate
            if fn and f:IsVisible() then fn(f, 0.05) end
        end
        if #stub.timers == 0 and not (stub.busy and stub.busy()) then return end
    end
    error("timers never finished")
end

return stub
