-- Twittorc (Forever): transport between players who have the addon.
--
-- Addon messages (prefix "Twittorc") cut into pieces of ~230 bytes and put back together, sent through
-- a throttled queue (urgent first, bulk sync after). Ways out:
--   GUILD, PARTY / RAID / INSTANCE_CHAT, WHISPER (in-game friends), Battle.net game data (Battle.net
--   friends, any realm), and CHANNEL: a hidden chat channel shared by every player of the realm who has
--   the addon (the public feed). The game locks addon messages in some situations (instances,
--   encounters): messages wait in the queue and leave when the lock ends.
-- Serializer (from Guild Enhanced Forever): length-prefixed values, nested tables.
local _, ns = ...

local PREFIX = "Twittorc"
local CHUNK = 230
local CHANNEL_NAME = "TwittorcForever"

local CI = C_ChatInfo or {}
local Register = CI.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
local SendAddon = CI.SendAddonMessage or SendAddonMessage
if Register then Register(PREFIX) end

local Net = {}
ns.Net = Net
Net.PREFIX = PREFIX
Net.CHANNEL_NAME = CHANNEL_NAME

-- Serializer ----------------------------------------------------------------------------------------
local function ser(v, out)
  local t = type(v)
  if t == "string" then
    out[#out + 1] = "s" .. #v .. ":" .. v
  elseif t == "number" then
    out[#out + 1] = "n" .. tostring(v) .. ";"
  elseif t == "boolean" then
    out[#out + 1] = v and "T" or "F"
  elseif t == "table" then
    out[#out + 1] = "t"
    for k, val in pairs(v) do
      if type(k) == "string" or type(k) == "number" then
        local vt = type(val)
        if vt == "string" or vt == "number" or vt == "boolean" or vt == "table" then
          ser(k, out)
          ser(val, out)
        end
      end
    end
    out[#out + 1] = "e"
  end
end

function Net.Encode(v)
  local out = {}
  ser(v, out)
  return table.concat(out)
end

local function de(s, i, depth)
  local c = s:sub(i, i)
  if c == "s" then
    local colon = s:find(":", i + 1, true)
    if not colon then return nil, nil end
    local len = tonumber(s:sub(i + 1, colon - 1))
    if not len or len > 4000 then return nil, nil end
    return s:sub(colon + 1, colon + len), colon + len + 1
  elseif c == "n" then
    local semi = s:find(";", i + 1, true)
    if not semi then return nil, nil end
    return tonumber(s:sub(i + 1, semi - 1)), semi + 1
  elseif c == "T" then
    return true, i + 1
  elseif c == "F" then
    return false, i + 1
  elseif c == "t" then
    if depth > 6 then return nil, nil end
    local t, j, count = {}, i + 1, 0
    while j <= #s and s:sub(j, j) ~= "e" do
      local k, v
      k, j = de(s, j, depth + 1)
      if k == nil or not j then return nil, nil end
      v, j = de(s, j, depth + 1)
      if v == nil or not j then return nil, nil end
      t[k] = v
      count = count + 1
      if count > 300 then return nil, nil end
    end
    return t, j + 1
  end
  return nil, nil
end

function Net.Decode(s)
  if type(s) ~= "string" or s == "" then return nil end
  local ok, v = pcall(de, s, 1, 0)
  return ok and v or nil
end

-- Lockdown --------------------------------------------------------------------------------------------
local function locked()
  return CI.InChatMessagingLockdown and CI.InChatMessagingLockdown() and true or false
end
Net.Locked = locked

-- Public channel --------------------------------------------------------------------------------------
local channelId
local function chatFrames(fn)
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = _G["ChatFrame" .. i]
    if f then pcall(fn, f) end
  end
end

-- hides the channel from every chat window (it only carries addon data)
local function hideChannel()
  chatFrames(function(f)
    if ChatFrame_RemoveChannel then ChatFrame_RemoveChannel(f, CHANNEL_NAME)
    elseif ChatFrameUtil and ChatFrameUtil.RemoveChannel then ChatFrameUtil.RemoveChannel(f, CHANNEL_NAME) end
  end)
end

function Net.ChannelId()
  if not channelId or channelId == 0 then
    local id = GetChannelName(CHANNEL_NAME)
    channelId = (type(id) == "number" and id > 0) and id or nil
  end
  return channelId
end

function Net.JoinChannel()
  if not (ns.global and ns.global.publicChannel) then return end
  if Net.ChannelId() then hideChannel() return end
  local join = JoinTemporaryChannel or JoinChannelByName
  if join then pcall(join, CHANNEL_NAME) end
  C_Timer.After(2, function()
    channelId = nil
    Net.ChannelId()
    hideChannel()
    ns.Fire("NET_CHANNEL", Net.ChannelId() ~= nil)
  end)
end

function Net.LeaveChannel()
  if Net.ChannelId() and LeaveChannelByName then pcall(LeaveChannelByName, CHANNEL_NAME) end
  channelId = nil
end

-- the join / leave notices of the hidden channel stay out of the chat
function ns.AddChatFilter(event, fn)
  if ChatFrame_AddMessageEventFilter then
    pcall(ChatFrame_AddMessageEventFilter, event, fn)
  elseif ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
    pcall(ChatFrameUtil.AddMessageEventFilter, event, fn)
  end
end
local function aboutOurChannel(_, _, ...)
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if type(v) == "string" and not ns.Secret(v) and v:find(CHANNEL_NAME, 1, true) then return true end
  end
  return false
end
ns.AddChatFilter("CHAT_MSG_CHANNEL_NOTICE", aboutOurChannel)
ns.AddChatFilter("CHAT_MSG_CHANNEL_NOTICE_USER", aboutOurChannel)

-- the addon whispers followers and players whose profile is opened: when one is offline the game
-- says "No player named ... is currently playing"; that line stays out of the chat
local whispered = {}
function ns.Whispered(full)
  if full then whispered[(ns.NameOnly(full)):lower()] = GetTime() end
end
local notFound
do
  local fmt = ERR_CHAT_PLAYER_NOT_FOUND_S
  if type(fmt) == "string" then
    notFound = "^" .. fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
  end
end
ns.AddChatFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
  if not notFound or type(msg) ~= "string" or ns.Secret(msg) then return false end
  local who = msg:match(notFound)
  if not who then return false end
  local t = whispered[(ns.NameOnly(who)):lower()]
  return t ~= nil and GetTime() - t < 20
end)

-- Throttled queue -----------------------------------------------------------------------------------
local queues = { {}, {} } -- 1 urgent, 2 bulk
local tokens, MAX_TOKENS, RATE = 6, 6, 1.2
local RESULT = Enum and Enum.SendAddonMessageResult or {}
local function throttled(res)
  return res ~= nil and (res == RESULT.AddonMessageThrottle or res == RESULT.ChannelThrottle)
end

local function deliver(m)
  if m.channel == "BN" then
    if BNSendGameData then return pcall(BNSendGameData, m.target, PREFIX, m.text) end
    return
  end
  local target = m.target
  if m.channel == "CHANNEL" then
    target = Net.ChannelId()
    if not target then return end
  end
  local ok, res = pcall(SendAddon, PREFIX, m.text, m.channel, target)
  if ok then return res end
end

local pump = CreateFrame("Frame")
pump:Hide()
pump:SetScript("OnUpdate", function(self, e)
  tokens = math.min(MAX_TOKENS, tokens + e * RATE)
  if locked() then return end
  while tokens >= 1 do
    local q = queues[1][1] and queues[1] or queues[2][1] and queues[2]
    if not q then break end
    local m = table.remove(q, 1)
    if not m.cancel or not m.cancel() then
      local res = deliver(m)
      if throttled(res) then
        m.tries = (m.tries or 0) + 1
        if m.tries < 10 then table.insert(q, 1, m) end
        tokens = 0
        break
      end
      tokens = tokens - 1
    end
  end
  if not queues[1][1] and not queues[2][1] then self:Hide() end
end)

local function cut(s, size)
  local parts, i = {}, 1
  while i <= #s do
    local j = math.min(#s, i + size - 1)
    while j < #s and j > i do
      local b = s:byte(j + 1)
      if b < 0x80 or b >= 0xC0 then break end
      j = j - 1
    end
    parts[#parts + 1] = s:sub(i, j)
    i = j + 1
  end
  if #parts == 0 then parts[1] = "" end
  return parts
end

local msgCounter = math.random(1, 9999)

-- kind: short tag; data: any value; dests: { { channel, target }, ... }; bulk: lower priority;
-- cancel(): checked right before each piece leaves (true = not sent)
function Net.Send(kind, data, dests, bulk, cancel)
  if not SendAddon or not dests or not dests[1] then return end
  local payload = Net.Encode(data):gsub("\n", "\29")
  msgCounter = (msgCounter % 99999) + 1
  local parts = cut(payload, CHUNK)
  local q = queues[bulk and 2 or 1]
  for _, d in ipairs(dests) do
    for i, p in ipairs(parts) do
      q[#q + 1] = { text = kind .. "\31" .. msgCounter .. "\31" .. i .. "\31" .. #parts .. "\31" .. p,
        channel = d[1], target = d[2], cancel = cancel }
    end
  end
  pump:Show()
end

function Net.Waiting() return #queues[1] + #queues[2] end

-- Destinations ----------------------------------------------------------------------------------------
function Net.GroupDest()
  if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return { "INSTANCE_CHAT" } end
  if IsInRaid() then return { "RAID" } end
  if IsInGroup() then return { "PARTY" } end
end

-- online friends: { full = "Name-Realm", bn = gameAccountID or nil }
function Net.OnlineFriends()
  local list, seen = {}, {}
  if C_FriendList and C_FriendList.GetNumFriends then
    for i = 1, C_FriendList.GetNumFriends() or 0 do
      local info = C_FriendList.GetFriendInfoByIndex(i)
      if info and info.connected and info.name then
        local full = ns.Full(info.name)
        if full and not seen[full] then
          local e = { full = full, class = info.className }
          seen[full] = e
          list[#list + 1] = e
        end
      end
    end
  end
  if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
    local n = BNGetNumFriends() or 0
    for i = 1, n do
      local acc = C_BattleNet.GetFriendAccountInfo(i)
      local g = acc and acc.gameAccountInfo
      if g and g.isOnline and g.clientProgram == (BNET_CLIENT_WOW or "WoW") and g.characterName
          and (not g.wowProjectID or not WOW_PROJECT_ID or g.wowProjectID == WOW_PROJECT_ID) then
        local realmName = (g.realmName and g.realmName ~= "") and (g.realmName:gsub("[%s%-]", "")) or nil
        local full = realmName and (g.characterName .. "-" .. realmName) or ns.Full(g.characterName)
        if full and full ~= ns.Me() then
          local e = seen[full]
          if not e then
            e = { full = full }
            seen[full] = e
            list[#list + 1] = e
          end
          e.bn = g.gameAccountID
          e.btag = acc.accountName
          e.class = e.class or g.className
        end
      end
    end
  end
  return list
end

-- the way to reach one friend: Battle.net when possible (any realm), else a whisper
function Net.FriendDest(f)
  if f.bn then return { "BN", f.bn } end
  return { "WHISPER", f.full }
end

-- Receiving -------------------------------------------------------------------------------------------
local handlers = {}
function Net.On(kind, fn)
  handlers[kind] = handlers[kind] or {}
  table.insert(handlers[kind], fn)
end

local buffers = {}
local netLog = {}
function Net.Log(sender, kind, what)
  table.insert(netLog, string.format("%s %s %s: %s", date("%H:%M:%S"), tostring(sender), tostring(kind), tostring(what)))
  if #netLog > 40 then table.remove(netLog, 1) end
end
function Net.Debug()
  ns.Print(string.format("me %s, channel %s, lockdown %s, waiting %d", tostring(ns.Me()),
    tostring(Net.ChannelId()), tostring(locked()), Net.Waiting()))
  local peers, others, me = 0, 0, ns.Me()
  for _ in pairs(ns.global.peers) do peers = peers + 1 end
  for _, p in pairs(ns.Store.Coll("p")) do if p.by ~= me then others = others + 1 end end
  ns.Print(string.format("players with the addon seen: %d, posts from others: %d", peers, others))
  if #netLog == 0 then ns.Print("nothing received yet") end
  for _, l in ipairs(netLog) do ns.Print(l) end
end

-- a player who has the addon (badges, friend delivery)
local function seenPeer(full, bn)
  if not full or not ns.global then return end
  local p = ns.global.peers[full]
  if type(p) ~= "table" then p = {}; ns.global.peers[full] = p end
  p.t = ns.now()
  if bn then p.bn = bn end
end
Net.SeenPeer = seenPeer
function Net.IsPeer(full) return full ~= nil and ns.global and ns.global.peers[full] ~= nil end

local function receive(text, channel, senderFull, key, bn)
  local kind, id, i, n, piece = text:match("^([^\31]+)\31(%d+)\31(%d+)\31(%d+)\31(.*)$")
  if not kind then return end
  i, n = tonumber(i), tonumber(n)
  if not i or not n or n > 60 or i > n then return end
  local bkey = key .. "\31" .. id
  local buf = buffers[bkey]
  if not buf then
    buf = { parts = {}, got = 0, n = n, t = GetTime() }
    buffers[bkey] = buf
  end
  if not buf.parts[i] then
    buf.parts[i] = piece
    buf.got = buf.got + 1
  end
  if buf.got < buf.n then return end
  buffers[bkey] = nil
  local data = Net.Decode((table.concat(buf.parts):gsub("\29", "\n")))
  if data == nil then return end
  seenPeer(senderFull, bn)
  Net.Log(senderFull, kind, channel)
  for _, fn in ipairs(handlers[kind] or {}) do
    local ok, err = pcall(fn, data, senderFull, channel, bn)
    if not ok then geterrorhandler()(err) end
  end
end

ns.RegisterEvents({
  CHAT_MSG_ADDON = function(_, prefix, text, channel, sender)
    if ns.Secret(prefix, text, channel, sender) then return end
    if prefix ~= PREFIX or not text or not sender then return end
    local full = ns.Full(sender)
    if not full or full == ns.Me() then return end
    if ns.global and ns.global.blocked[full] then return end
    receive(text, channel, full, full)
  end,
  BN_CHAT_MSG_ADDON = function(_, prefix, text, channel, senderID)
    if ns.Secret(prefix, text, senderID) then return end
    if prefix ~= PREFIX or not text or not senderID then return end
    local full
    if C_BattleNet and C_BattleNet.GetGameAccountInfoByID then
      local g = C_BattleNet.GetGameAccountInfoByID(senderID)
      if g and g.characterName then
        full = (g.realmName and g.realmName ~= "") and (g.characterName .. "-" .. g.realmName:gsub("[%s%-]", ""))
          or ns.Full(g.characterName)
      end
    end
    if not full or full == ns.Me() then return end
    if ns.global and ns.global.blocked[full] then return end
    receive(text, "BN", full, "bn" .. senderID, senderID)
  end,
})

-- forgets pieces of messages that never completed
C_Timer.NewTicker(30, function()
  local t = GetTime()
  for k, b in pairs(buffers) do if t - b.t > 60 then buffers[k] = nil end end
end)

ns.OnLogin(function() Net.JoinChannel() end, 6)
