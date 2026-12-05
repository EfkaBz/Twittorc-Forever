-- Twittorc (Forever): sharing records between players.
--
-- Live: a change is sent at once ("P") to every place its audience reaches:
--   public  -> hidden realm channel + guild + group + friends who have the addon
--   guild   -> guild
--   friends -> friends who have the addon (whisper or Battle.net)
-- Catch-up: at login (and after a chat lockdown) a player asks "what changed since t?" ("Q"). On the
-- realm channel and in the guild the others answer with what they know ("A"), each answer cancelled
-- when someone else sent the same record first. Friends and group members answer with their own
-- records only. Hello ("H") finds which friends have the addon.
-- Live changes are only accepted from their author; answers may come from anyone, but never delete.
local _, ns = ...
local Net, Store = ns.Net, ns.Store

local Sync = {}
ns.Sync = Sync

local KINDS = { t = 1, p = 1, s = 1, a = 1, l = 1, i = 1, b = 1, r = 1 }
local AUDIENCES = { public = 1, friends = 1, guild = 1 }
local MAX_ANSWER = 60

local function str(v, max) return type(v) == "string" and v ~= "" and #v <= (max or 120) and v or nil end

-- Validation ------------------------------------------------------------------------------------------
local function sanitize(c, r)
  if type(r) ~= "table" or not str(r.id) or not str(r.by, 64) or type(r.v) ~= "number" then return end
  if r.v > ns.now() + 600 then return end
  if not r.by:find("-", 1, true) then return end
  local out = { id = r.id, by = r.by, v = r.v }
  if c == "p" then
    if r.id:sub(1, #r.by + 1) ~= r.by .. ":" then return end
    out.t = tonumber(r.t) or r.v
    if r.del then out.del = true; return out end
    if out.t > ns.now() + 600 then return end
    out.k = KINDS[r.k] and r.k or "t"
    out.x = r.x and ns.CleanText(r.x, 1200) or nil
    if out.x == "" then out.x = nil end
    out.re, out.rp, out.q = str(r.re), str(r.rp), str(r.q)
    out.au = AUDIENCES[r.au] and r.au or "public"
    out.z = str(r.z, 80)
    out.c, out.r = str(r.c, 20), str(r.r, 30)
    out.s = tonumber(r.s)
    out.lv = tonumber(r.lv)
    out.ach = tonumber(r.ach)
    out.item = str(r.item, 40)
    out.hl = r.hl and true or nil
    if r.ph and ns.Scene then out.ph = ns.Scene.Sanitize(r.ph) end
    if type(r.pl) == "table" and type(r.pl.o) == "table" then
      local o = {}
      for i = 1, 4 do
        local s = r.pl.o[i] and ns.CleanText(r.pl.o[i], 100)
        if s and s ~= "" then o[#o + 1] = s end
      end
      if #o >= 2 then out.pl = { o = o, e = tonumber(r.pl.e) or (out.t + 86400) } end
    end
    if not out.x and not out.ph and not out.rp and not out.ach and not out.item and not out.lv and not out.pl then return end
    return out
  elseif c == "l" then
    if not str(r.p) or r.id ~= r.p .. "|" .. r.by then return end
    out.p, out.on = r.p, r.on and true or false
    return out
  elseif c == "o" then
    local o = tonumber(r.o)
    if not str(r.p) or r.id ~= r.p .. "|" .. r.by or not o or o < 1 or o > 4 then return end
    out.p, out.o = r.p, math.floor(o)
    return out
  elseif c == "f" then
    if not str(r.u, 64) or r.id ~= r.by .. "|" .. r.u then return end
    out.u, out.on = r.u, r.on and true or false
    return out
  elseif c == "u" then
    if r.id ~= r.by then return end
    return ns.Identity and ns.Identity.Sanitize(r, out)
  end
end
Sync.Sanitize = sanitize

-- Audiences -------------------------------------------------------------------------------------------
local function audienceOf(c, r)
  if c == "p" then return r.au or "public" end
  if c == "l" or c == "o" then
    local p = Store.Post(r.p)
    return p and (p.au or "public") or "public"
  end
  return "public"
end

-- friends who have the addon, as destinations
function Sync.FriendDests()
  local d = {}
  for _, f in ipairs(Net.OnlineFriends()) do
    if Net.IsPeer(f.full) then d[#d + 1] = Net.FriendDest(f) end
  end
  return d
end

-- a friend of mine (in game or Battle.net), online
function Sync.Friend(name)
  for _, f in ipairs(Net.OnlineFriends()) do
    if f.full == name then return f end
  end
end

-- players who follow me, have the addon and were heard from lately (so most likely online), outside
-- my guild and my friends (those already get everything)
local MAX_FOLLOWER_WHISPERS = 20
local function followerDests(skip)
  local d, me, now = {}, ns.Me(), ns.now()
  local guild = {}
  if IsInGuild() and ns.GuildMembers then for _, m in ipairs(ns.GuildMembers()) do guild[m.full] = true end end
  for name in pairs(Store.Followers(me)) do
    local p = ns.global.peers[name]
    if #d >= MAX_FOLLOWER_WHISPERS then break end
    if type(p) == "table" and now - (p.t or 0) < 3600 and not guild[name] and not skip[name] then
      d[#d + 1] = { "WHISPER", name }
      ns.Whispered(name)
    end
  end
  return d
end

function Sync.Dests(au)
  local d = {}
  if au == "public" and ns.global.publicChannel and Net.ChannelId() then d[#d + 1] = { "CHANNEL" } end
  if (au == "public" or au == "guild") and IsInGuild() then d[#d + 1] = { "GUILD" } end
  if au == "public" then
    local g = Net.GroupDest()
    if g then d[#d + 1] = g end
  end
  local friends = {}
  if au == "public" or au == "friends" then
    for _, f in ipairs(Net.OnlineFriends()) do
      friends[f.full] = true
      if Net.IsPeer(f.full) then d[#d + 1] = Net.FriendDest(f) end
    end
  end
  if au == "public" then
    for _, f in ipairs(followerDests(friends)) do d[#d + 1] = f end
  end
  return d
end

-- asks a player directly for their own records (their posts, profile, follows): when I follow them
-- or open their profile. Once a minute at most per player.
local fetched = {}
function Sync.Fetch(name)
  if not name or name == ns.Me() or not name:find("-", 1, true) then return end
  if fetched[name] and GetTime() - fetched[name] < 60 then return end
  fetched[name] = GetTime()
  local f = Sync.Friend(name)
  local dest = f and Net.FriendDest(f) or { "WHISPER", name }
  if dest[1] == "WHISPER" then ns.Whispered(name) end
  Net.Send("Q", { s = math.max(0, ns.now() - 14 * 86400), own = true }, { dest })
end

-- Writing ---------------------------------------------------------------------------------------------
function Sync.Put(c, rec, bulk)
  local old = Store.Coll(c)[rec.id]
  rec.by = rec.by or ns.Me()
  rec.v = math.max(ns.now(), old and ((old.v or 0) + 1) or 0)
  rec.vf = true
  Store.Apply(c, rec)
  local send = {}
  for k, v in pairs(rec) do if k ~= "lt" and k ~= "vf" then send[k] = v end end
  Net.Send("P", { c = c, r = send }, Sync.Dests(audienceOf(c, rec)), bulk)
  return rec
end

local counter = 0
function Sync.NewId()
  counter = (counter + 1) % 1000
  return string.format("%s:%x%03d", ns.Me(), ns.now(), counter)
end

-- Receiving -------------------------------------------------------------------------------------------
local pendingSend = {}   -- coll .. id -> version waiting to be sent in an answer
local recent = {}        -- author -> { times of new posts } (anti-spam)

local function spam(by)
  local t, list = ns.now(), recent[by] or {}
  recent[by] = list
  while list[1] and t - list[1] > 600 do table.remove(list, 1) end
  if #list >= 25 then return true end
  list[#list + 1] = t
  return false
end

local function accept(d, sender, live)
  if type(d) ~= "table" or type(d.c) ~= "string" then return end
  local rec = sanitize(d.c, d.r)
  if not rec then return end
  if ns.global.blocked[rec.by] then return end
  local key = d.c .. "\31" .. rec.id
  if pendingSend[key] and rec.v >= pendingSend[key] then pendingSend[key] = nil end
  local old = Store.Coll(d.c)[rec.id]
  if live then
    -- live changes come from their author only
    if sender ~= rec.by then return end
    rec.vf = true
  else
    if rec.del then return end -- deletions only from the author
    -- a copy of a post already known under another realm (old builds guessed realms)
    if d.c == "p" and Store.CopyOf(rec.id) then return end
    -- what came from its author is only replaced by the author (profiles, follows, gratz and votes too:
    -- nobody can rewrite another player's profile through an answer)
    if old and old.vf and not (old.v < rec.v and sender == rec.by) then return end
    if sender == rec.by then rec.vf = true end
  end
  if d.c == "p" and not old and spam(rec.by) then return end
  Store.Apply(d.c, rec)
end

Net.On("P", function(d, sender) accept(d, sender, true) end)
Net.On("A", function(d, sender) accept(d, sender, false) end)

-- "what changed since s?": d = { s = since, own = only the answerer's records }
local function answer(d, sender, channel, bn)
  if type(d) ~= "table" or type(d.s) ~= "number" then return end
  local dests, scope
  if channel == "CHANNEL" then
    if not Net.ChannelId() then return end
    dests, scope = { { "CHANNEL" } }, { public = true }
  elseif channel == "GUILD" then
    dests, scope = { { "GUILD" } }, { public = true, guild = true }
  elseif channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT" then
    dests, scope = { { channel } }, { public = true }
  else -- a friend, a follower or a curious player (whisper or Battle.net)
    dests = { bn and { "BN", bn } or { "WHISPER", sender } }
    scope = { public = true, friends = (bn or Sync.Friend(sender)) and true or nil }
  end
  local own = d.own or (channel ~= "CHANNEL" and channel ~= "GUILD")
  local me = ns.Me()
  local list = {}
  for _, c in ipairs({ "u", "f", "p", "l", "o" }) do
    for _, r in pairs(Store.Coll(c)) do
      if (r.lt or r.v) > d.s and (not own or r.by == me) and not r.del and scope[audienceOf(c, r)] then
        if c ~= "p" or r.k ~= "s" or Store.StoryAlive(r) then list[#list + 1] = { c = c, r = r } end
      end
    end
  end
  table.sort(list, function(a, b) return (a.r.v or 0) > (b.r.v or 0) end)
  local shared = channel == "CHANNEL" or channel == "GUILD"
  C_Timer.After(shared and (1 + math.random() * 5) or 0.5, function()
    for i = 1, math.min(#list, MAX_ANSWER) do
      local c, r = list[i].c, list[i].r
      local key, v = c .. "\31" .. r.id, r.v
      local send = {}
      for k, val in pairs(r) do if k ~= "lt" and k ~= "vf" then send[k] = val end end
      if shared then pendingSend[key] = v end
      Net.Send("A", { c = c, r = send }, dests, true, shared and function() return pendingSend[key] ~= v end or nil)
    end
  end)
end
Net.On("Q", answer)

-- Hello: who among my friends has the addon -----------------------------------------------------------
local function since(name)
  local s = ns.global.seen[name] or 0
  return math.max(0, s - 600, ns.now() - 7 * 86400)
end

Net.On("H", function(d, sender, channel, bn)
  if type(d) ~= "table" then return end
  local dest = bn and { "BN", bn } or { "WHISPER", sender }
  if not d.r then Net.Send("H", { r = true, v = ns.VERSION }, { dest }) end
  -- their own posts since we last heard from them
  Net.Send("Q", { s = since("f:" .. sender), own = true }, { dest }, true)
  ns.global.seen["f:" .. sender] = ns.now()
  ns.Fire("PEER", sender)
end)

local helloed = {}
function Sync.HelloFriends()
  for _, f in ipairs(Net.OnlineFriends()) do
    if not helloed[f.full] then
      helloed[f.full] = true
      Net.Send("H", { v = ns.VERSION }, { Net.FriendDest(f) }, true)
    end
  end
end

-- Start / catch-up ------------------------------------------------------------------------------------
local started, missedSince, lastAsk = false, nil, 0

local function ask(s)
  if IsInGuild() then Net.Send("Q", { s = s }, { { "GUILD" } }) end
  if Net.ChannelId() then Net.Send("Q", { s = s }, { { "CHANNEL" } }) end
end

local function markSeen()
  if Net.Locked() then return end
  ns.global.seen.last = ns.now()
end

function Sync.Start()
  if started then return end
  started = true
  local last = ns.global.seen.last or 0
  local s = math.max(0, last - 600, ns.now() - 7 * 86400)
  ask(s)
  local g = Net.GroupDest()
  if g then Net.Send("Q", { s = ns.now() - 2 * 86400, own = true }, { g }, true) end
  Sync.HelloFriends()
  -- my changes that may not have left before logout
  local me = ns.Me()
  for _, c in ipairs({ "p", "l", "o", "f" }) do
    for _, r in pairs(Store.Coll(c)) do
      if r.by == me and (r.lt or r.v) > last - 600 then
        local send = {}
        for k, v in pairs(r) do if k ~= "lt" and k ~= "vf" then send[k] = v end end
        -- sent as live changes: they come from me, so deletions are accepted too
        Net.Send("P", { c = c, r = send }, Sync.Dests(audienceOf(c, r)), true)
      end
    end
  end
  markSeen()
  C_Timer.NewTicker(60, markSeen)
  ns.Fire("SYNC_READY")
end
function Sync.Started() return started end

C_Timer.NewTicker(5, function()
  if not started then return end
  if Net.Locked() then
    missedSince = missedSince or ns.now()
  elseif missedSince and GetTime() - lastAsk > 30 then
    lastAsk = GetTime()
    local s = missedSince
    missedSince = nil
    ask(math.max(0, s - 120))
  end
end)

local lastGroup
ns.RegisterEvents({
  PLAYER_LOGOUT = function() markSeen() end,
  GROUP_ROSTER_UPDATE = function()
    local g = Net.GroupDest()
    local key = g and g[1]
    if key and key ~= lastGroup and started then
      C_Timer.After(3, function()
        local d = Net.GroupDest()
        if d then Net.Send("Q", { s = ns.now() - 2 * 86400, own = true }, { d }, true) end
      end)
    end
    lastGroup = key
  end,
  FRIENDLIST_UPDATE = function() if started then C_Timer.After(2, Sync.HelloFriends) end end,
  BN_FRIEND_ACCOUNT_ONLINE = function() if started then C_Timer.After(5, Sync.HelloFriends) end end,
})

ns.OnLogin(function() Sync.Start() end, 14)
