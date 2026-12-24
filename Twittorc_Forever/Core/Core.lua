-- Twittorc (Forever): namespace, saved data, events, names, helpers.
--
-- WoW Forever runs the Retail engine (API 12.x, interface 16001):
--   * RegisterEvent on an unknown event throws: ns.RegisterEvents goes through pcall.
--   * some values are "secret" in combat / instances (chat text, names, GUIDs): never compare or
--     index them (ns.Secret / ns.Safe).
--   * saved variables may come back broken: self-repairing accessors (ns.G / ns.C).
local ADDON, ns = ...
local L = ns.L

ns.ADDON = ADDON
ns.TITLE = "Twittorc Forever"
local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
ns.VERSION = getMeta and getMeta(ADDON, "Version") or "0.1.0"
ns.ADDON_ICON = "Interface\\AddOns\\" .. ADDON .. "\\adds\\icon"
ns.EMBLEM = "Interface\\AddOns\\" .. ADDON .. "\\adds\\emblem" -- the gold orc alone (photo watermark, toasts)
ns.PREFIX = "|cffffd100Twittorc|r: "
ns.MUTED, ns.HANDLE = "|cff888888", "|cff9a8f7a" -- quiet texts, @handles (colors of the theme)
ns.DISCORD = "https://discord.com/invite/2WXxyC84NJ"
ns.CURSEFORGE = "Twittorc Forever (CurseForge)"

ns.now = GetServerTime or time

function ns.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage(ns.PREFIX .. tostring(msg))
end

-- Saved data -----------------------------------------------------------------------------------------
-- account-wide: settings, everything received from the network, bookmarks, blocks, notifications
local G_DEFAULTS = {
  lang = "auto",
  minimap = true,
  minimapAngle = 200,
  publicChannel = true,   -- realm-wide feed through the hidden channel
  chatNotify = true,      -- one line in the chat for mentions, comments and follows
  sound = true,
  autoShare = "ask",      -- automatic posts: "ask" (toast), "auto", "off"
  shareAch = true, shareLevel = true, shareLoot = true,
  wordFilter = false,
  feedTab = "foryou",
  theme = "default",      -- "default" (phone) or "forever" (windows of the game)
  phoneScale = 1,
}
local G_TABLES = { "records", "seen", "bookmarks", "blocked", "muted", "notifs", "peers", "hidden", "mapOverlays" }

-- per character: own profile edits
local C_DEFAULTS = {
  bio = "",
  banner = 0,        -- uiMapID of the profile banner (0 = current zone)
  privateProfile = false,
}

local function repair(name, defaults, tables)
  local t = _G[name]
  if type(t) ~= "table" then t = {}; _G[name] = t end
  for k, v in pairs(defaults) do if t[k] == nil then t[k] = v end end
  for _, k in ipairs(tables or {}) do if type(t[k]) ~= "table" then t[k] = {} end end
  return t
end

function ns.G() ns.global = repair("TwittorcForeverGlobal", G_DEFAULTS, G_TABLES); return ns.global end
function ns.C()
  ns.db = repair("TwittorcForeverDB", C_DEFAULTS, { "pins", "highlights" })
  return ns.db
end

-- Secret values -------------------------------------------------------------------------------------
local issecret = issecretvalue or function() return false end
function ns.Secret(...)
  for i = 1, select("#", ...) do
    if issecret((select(i, ...))) then return true end
  end
  return false
end
function ns.Safe(v)
  if v == nil or issecret(v) then return nil end
  return v
end

-- Events --------------------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
eventFrame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event] or {}) do
    local ok, err = pcall(fn, event, ...)
    if not ok then geterrorhandler()(err) end
  end
end)

-- registers game events (one unknown on this client is skipped instead of breaking the load)
function ns.RegisterEvents(map)
  for event, fn in pairs(map) do
    if handlers[event] or pcall(eventFrame.RegisterEvent, eventFrame, event) then
      handlers[event] = handlers[event] or {}
      table.insert(handlers[event], fn)
    end
  end
end

-- internal messages between modules
local listeners = {}
function ns.On(msg, fn)
  listeners[msg] = listeners[msg] or {}
  table.insert(listeners[msg], fn)
end
function ns.Fire(msg, ...)
  for _, fn in ipairs(listeners[msg] or {}) do
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
  end
end

-- code run at login, in the order it was added (delay in seconds, optional)
local loginQueue = {}
function ns.OnLogin(fn, delay) table.insert(loginQueue, { fn = fn, delay = delay }) end

-- Names ---------------------------------------------------------------------------------------------
-- every player is known by "Name-Realm" (realm without spaces), the way the chat sends names
-- WoW Forever may give an empty realm name through some functions: each source is tried in turn, and
-- "Forever" stands in when none answers (the same for every player, so names still match)
local realm
local function cleanRealm(s)
  if type(s) ~= "string" or issecret(s) then return "" end
  return (s:gsub("[%s%-]", ""))
end
function ns.Realm()
  if realm then return realm end
  local r = cleanRealm(GetNormalizedRealmName and GetNormalizedRealmName())
  if r == "" and UnitFullName then r = cleanRealm(select(2, UnitFullName("player"))) end
  if r == "" and GetRealmName then r = cleanRealm(GetRealmName()) end
  if r == "" then return "Forever" end
  realm = r
  return realm
end

function ns.Full(name)
  if type(name) ~= "string" or name == "" or issecret(name) then return nil end
  name = name:gsub("%-$", "") -- "Name-": realm missing
  -- "Name Realm" (some lists): character names have no space, the first one stands for the dash
  if name:find(" ", 1, true) and not name:find("-", 1, true) then
    name = name:gsub("^(%S+)%s+", "%1-")
    name = name:gsub("%s", "")
  end
  if name == "" then return nil end
  if name:find("-", 1, true) then return name end
  return name .. "-" .. ns.Realm()
end

function ns.Me()
  ns.me = ns.me or ns.Full(UnitName("player"))
  return ns.me
end
function ns.IsMe(name) return name ~= nil and name == ns.Me() end

-- a player as shown in texts: the handle ("@daeler.backbi"), never "Name-Realm" with its dash
function ns.Short(full)
  if type(full) ~= "string" then return "?" end
  return ns.Handle(full)
end

-- handle of a player: "@daeler.backbi"
function ns.Handle(full)
  if type(full) ~= "string" then return "@?" end
  local n, r = full:match("^([^%-]+)%-(.+)$")
  if not n then return "@" .. full:lower() end
  return "@" .. n:lower() .. "." .. r:lower()
end

-- a mention as written ("daeler", "daeler.backbi", "Daeler-Backbi") -> lower key "daeler-backbi" / "daeler"
function ns.MentionKey(who)
  local n, r = tostring(who or ""):match("^([^%.%-]+)[%.%-](.+)$")
  if n then return (n .. "-" .. r):lower() end
  return tostring(who or ""):lower()
end
function ns.NameOnly(full)
  return type(full) == "string" and (full:match("^([^%-]+)") or full) or "?"
end

-- class color of a class file name ("WARRIOR"...), as an escape string
function ns.ClassHex(class)
  local c = class and (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)
    or RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
  if not c then return "ffd8c8a8" end
  return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end
-- the creator of the addon: a crown next to the name everywhere, and the title on the profile
ns.CREATOR = "Daeler-Backbi"
ns.CROWN = "|TInterface\\GroupFrame\\UI-Group-LeaderIcon:0:0:0:-1|t"
function ns.IsCreator(full) return type(full) == "string" and full:lower() == ns.CREATOR:lower() end

-- "Daeler @daeler.backbi": the name in its class color, the handle in grey; nameOnly = without handle
-- the name a player chose for their profile (the handle stays "@name.realm"), else the character name
ns.MAX_DISPLAY_NAME = 24
function ns.DisplayName(full)
  if type(full) ~= "string" then return "?" end
  local dn
  if full == ns.Me() then
    dn = ns.db and ns.db.displayName
  elseif ns.Store and ns.Store.Profile then
    local p = ns.Store.Profile(full)
    dn = p and p.dn
  end
  if type(dn) == "string" and dn ~= "" then return dn end
  return ns.NameOnly(full)
end

function ns.ColoredName(full, class, nameOnly)
  local name = "|c" .. ns.ClassHex(class) .. ns.DisplayName(full) .. "|r"
  if ns.IsCreator(full) then name = name .. " " .. ns.CROWN end
  if nameOnly then return name end
  return name .. " " .. ns.HANDLE .. ns.Handle(full) .. "|r"
end

-- "2 min", "3 h", "5 d" (Twitter style), then the date
function ns.Ago(t)
  local d = math.max(0, ns.now() - (t or 0))
  if d < 60 then return L["now"] end
  if d < 3600 then return string.format(L["%d min"], d / 60) end
  if d < 86400 then return string.format(L["%d h"], d / 3600) end
  if d < 7 * 86400 then return string.format(L["%d d"], d / 86400) end
  return date("%d/%m/%y", t)
end

-- 1234 -> "1.2k"
function ns.Count(n)
  n = n or 0
  if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
  if n >= 10000 then return string.format("%dk", n / 1000) end
  if n >= 1000 then return string.format("%.1fk", n / 1000) end
  return tostring(n)
end

-- user text: no control or escape characters (no fake links, colors or textures in posts)
function ns.CleanText(s, max)
  s = tostring(s or "")
  s = s:gsub("[%z\1-\9\11-\31]", ""):gsub("|", "/")
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  if max and #s > max then
    -- cut on a character boundary
    local j = max
    while j > 0 do
      local b = s:byte(j + 1)
      if not b or b < 0x80 or b >= 0xC0 then break end
      j = j - 1
    end
    s = s:sub(1, j)
  end
  return s
end

-- length in characters (UTF-8)
function ns.Len(s)
  local _, n = tostring(s or ""):gsub("[^\128-\191]", "")
  return n
end

function ns.Sound(kit)
  if ns.global and ns.global.sound and kit then PlaySound(kit) end
end

-- opens the chat on "/w Name Realm " (a space between the name and the realm, no dash)
function ns.Whisper(full)
  if type(full) ~= "string" or full == "" then return end
  local target = full:gsub("%-", " ")
  local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
  if open then pcall(open, "/w " .. target .. " ") end
end

-- the unit token of a player near us (group, target, mouseover), for 3D models
function ns.UnitOf(full)
  if not full then return nil end
  local function check(u)
    if UnitExists(u) and UnitIsPlayer(u) then
      local n, r = UnitName(u)
      if ns.Secret(n) or not n then return false end
      local f = ns.Full(r and r ~= "" and (n .. "-" .. r:gsub("[%s%-]", "")) or n)
      return f == full
    end
  end
  if check("player") then return "player" end
  for _, u in ipairs({ "target", "focus", "mouseover" }) do if check(u) then return u end end
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do if check("raid" .. i) then return "raid" .. i end end
  elseif IsInGroup() then
    for i = 1, 4 do if check("party" .. i) then return "party" .. i end end
  end
end

-- Load / login ----------------------------------------------------------------------------------------
ns.RegisterEvents({
  ADDON_LOADED = function(_, name)
    if name ~= ADDON then return end
    ns.G(); ns.C()
    ns.ApplyLanguage(ns.global.lang)
    ns.Skin.ApplyTheme(ns.global.theme)
  end,
  PLAYER_LOGIN = function()
    ns.G(); ns.C()
    ns.me = nil
    for _, item in ipairs(loginQueue) do
      local run = function()
        local ok, err = pcall(item.fn)
        if not ok then geterrorhandler()(err) end
      end
      if item.delay then C_Timer.After(item.delay, run) else run() end
    end
  end,
})
