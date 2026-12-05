-- Twittorc (Forever): the local copy of the network.
--
-- Records are kept in collections (TwittorcForeverGlobal.records[coll][id]); every record has
-- id, by (author "Name-Realm"), v (version = server time of its last change), lt (when this copy
-- changed here). Collections:
--   p  posts:    k kind ("t" text, "p" photo, "s" story, "a" achievement, "l" level, "i" loot,
--                "b" boss, "r" echo), x text, t time, ph photo, re reply to (comment), rp echoed post,
--                q quoted post, au audience ("public", "friends", "guild"), pl poll, z zone,
--                c class, r race, s sex, del deleted
--   l  gratz:    id = post .. "|" .. by, p post, on
--   o  votes:    id = post .. "|" .. by, p post, o choice
--   f  follows:  id = by .. "|" .. u, u followed player, on
--   u  profiles: id = by
-- Indexes (memory only) are rebuilt at login and kept up to date.
local _, ns = ...

local Store = {}
ns.Store = Store

local COLLS = { "p", "l", "o", "f", "u" }
local KEEP_DAYS = 14
local MAX_POSTS = 2000
local STORY_LIFE = 86400

local idx -- (an empty index until the login rebuild: nothing breaks if the interface asks earlier)

local function coll(c)
  local r = ns.global.records
  r[c] = r[c] or {}
  return r[c]
end
Store.Coll = coll

local function newIndex()
  return {
    byAuthor = {},   -- author -> { post ids }
    replies = {},    -- post id -> { comment ids }
    echoes = {},     -- post id -> { echo post ids }
    gratz = {},      -- post id -> { [by] = true }
    gratzN = {},     -- post id -> count
    votes = {},      -- post id -> { [by] = choice }
    followers = {},  -- player -> { [by] = true }
    following = {},  -- player -> { [u] = true }
    tags = {},       -- "#tag" (lower) -> { post ids }
    mentions = {},   -- player (lower name) -> { post ids }
    copies = {},     -- Store.CopyKey(post id) -> post id (spots a post known under a wrong realm)
  }
end

local function addTo(t, k, v)
  local l = t[k]
  if not l then l = {}; t[k] = l end
  for _, x in ipairs(l) do if x == v then return end end
  l[#l + 1] = v
end
local function removeFrom(t, k, v)
  local l = t[k]
  if not l then return end
  for i, x in ipairs(l) do if x == v then table.remove(l, i) return end end
end

-- #hashtags and @mentions of a text
function Store.Tags(text)
  local tags, ments = {}, {}
  for tag in tostring(text or ""):gmatch("#([%w_\128-\255]+)") do tags[#tags + 1] = "#" .. tag:lower() end
  for n, sep, r in tostring(text or ""):gmatch("@([%w\128-\255]+)([%.%-]?)([%w'\128-\255]*)") do
    ments[#ments + 1] = ns.MentionKey((sep ~= "" and r ~= "") and (n .. "-" .. r) or n)
  end
  return tags, ments
end

local function indexPost(p, add)
  local f = add and addTo or removeFrom
  f(idx.byAuthor, p.by, p.id)
  local ck = Store.CopyKey and Store.CopyKey(p.id)
  if ck then idx.copies[ck] = add and p.id or nil end
  if p.re then f(idx.replies, p.re, p.id) end
  if p.rp then f(idx.echoes, p.rp, p.id) end
  local tags, ments = Store.Tags(p.x)
  for _, t in ipairs(tags) do f(idx.tags, t, p.id) end
  for _, m in ipairs(ments) do f(idx.mentions, m, p.id) end
end

local function indexRecord(c, r, add)
  if c == "p" then
    if not r.del then indexPost(r, add) end
  elseif c == "l" then
    local set = idx.gratz[r.p]
    if not set then set = {}; idx.gratz[r.p] = set end
    local on = add and r.on
    if on and not set[r.by] then idx.gratzN[r.p] = (idx.gratzN[r.p] or 0) + 1 end
    if not on and set[r.by] then idx.gratzN[r.p] = math.max(0, (idx.gratzN[r.p] or 1) - 1) end
    set[r.by] = on or nil
  elseif c == "o" then
    idx.votes[r.p] = idx.votes[r.p] or {}
    idx.votes[r.p][r.by] = add and r.o or nil
  elseif c == "f" then
    local on = add and r.on
    idx.followers[r.u] = idx.followers[r.u] or {}
    idx.following[r.by] = idx.following[r.by] or {}
    idx.followers[r.u][r.by] = on or nil
    idx.following[r.by][r.u] = on or nil
  end
end

idx = newIndex()

function Store.Rebuild()
  idx = newIndex()
  for _, c in ipairs(COLLS) do
    for _, r in pairs(coll(c)) do indexRecord(c, r, true) end
  end
end

-- Reading ---------------------------------------------------------------------------------------------
function Store.Get(c, id)
  local r = coll(c)[id]
  if r and not r.del then return r end
end
function Store.Post(id) return Store.Get("p", id) end
function Store.Profile(name) return Store.Get("u", name) end

-- every live post, filter(p) -> bool, newest first
function Store.Posts(filter, limit)
  local list = {}
  for _, p in pairs(coll("p")) do
    if not p.del and (not filter or filter(p)) then list[#list + 1] = p end
  end
  table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
  if limit and #list > limit then for i = #list, limit + 1, -1 do list[i] = nil end end
  return list
end

function Store.PostsBy(name)
  local list = {}
  for _, id in ipairs(idx.byAuthor[name] or {}) do
    local p = Store.Post(id)
    if p and not p.re then list[#list + 1] = p end
  end
  table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
  return list
end

function Store.Replies(id)
  local list = {}
  for _, rid in ipairs(idx.replies[id] or {}) do
    local p = Store.Post(rid)
    if p then list[#list + 1] = p end
  end
  table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
  return list
end
function Store.ReplyCount(id)
  local n = 0
  for _, rid in ipairs(idx.replies[id] or {}) do if Store.Post(rid) then n = n + 1 end end
  return n
end
function Store.EchoCount(id)
  local n = 0
  for _, rid in ipairs(idx.echoes[id] or {}) do if Store.Post(rid) then n = n + 1 end end
  return n
end
function Store.HasEchoed(id, by)
  for _, rid in ipairs(idx.echoes[id] or {}) do
    local p = Store.Post(rid)
    if p and p.by == by and not p.x then return p end
  end
end
function Store.GratzCount(id) return idx.gratzN[id] or 0 end
function Store.HasGratz(id, by) return idx.gratz[id] and idx.gratz[id][by] or false end
function Store.Votes(id) return idx.votes[id] or {} end
function Store.Followers(name) return idx.followers[name] or {} end
function Store.Following(name) return idx.following[name] or {} end
function Store.IsFollowing(by, u) return idx.following[by] and idx.following[by][u] or false end
function Store.CountSet(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
function Store.Tagged(tag) return idx.tags[tag:lower()] or {} end
function Store.Mentioning(name) return idx.mentions[name:lower()] or {} end
function Store.AllTags() return idx.tags end
function Store.Authors() return idx.byAuthor end
-- the post already known as the same post under another author name (a copy under a wrong realm)
function Store.CopyOf(id)
  local k = Store.CopyKey(id)
  local other = k and idx.copies[k]
  if other and other ~= id then return other end
end

-- a story still alive (24 h)
function Store.StoryAlive(p) return p.k == "s" and ns.now() - (p.t or 0) < STORY_LIFE end

-- Writing ---------------------------------------------------------------------------------------------
-- puts a record (from here or from the network). Returns true when kept.
function Store.Apply(c, rec)
  local s = coll(c)
  local old = s[rec.id]
  if old and (old.v or 0) > (rec.v or 0) then return false end
  if old and old.v == rec.v and not ((rec.by or "") > (old.by or "")) and not (rec.del and not old.del) then return false end
  if old then indexRecord(c, old, false) end
  rec.lt = ns.now()
  s[rec.id] = rec
  indexRecord(c, rec, true)
  ns.Fire("RECORD", c, rec, old)
  return true
end

-- Pruning ---------------------------------------------------------------------------------------------
-- kept: my posts, bookmarks, the players I follow and my friends; the rest goes after 14 days and
-- when there are too many; stories go after 24 h (mine stay when pinned to my profile)
function Store.Prune()
  local now, me = ns.now(), ns.Me()
  local following = idx and idx.following[me] or {}
  local bm, hl = ns.global.bookmarks, ns.db.highlights
  local friends = {}
  for _, f in ipairs(ns.Net.OnlineFriends()) do friends[f.full] = true end
  local p = coll("p")
  local function protected(r)
    return r.by == me or bm[r.id] or hl[r.id] or following[r.by] or friends[r.by]
  end
  local removed = {}
  local live = {}
  for id, r in pairs(p) do
    local age = now - (r.t or r.v or 0)
    if r.del and now - (r.v or 0) > 7 * 86400 then
      removed[id] = true
    elseif r.k == "s" and age > STORY_LIFE and not (r.by == me and hl[id]) and not (r.hl) then
      removed[id] = true
    elseif not protected(r) and age > KEEP_DAYS * 86400 then
      removed[id] = true
    elseif not r.del then
      live[#live + 1] = r
    end
  end
  if #live > MAX_POSTS then
    table.sort(live, function(a, b) return (a.t or 0) < (b.t or 0) end)
    local extra = #live - MAX_POSTS
    for _, r in ipairs(live) do
      if extra <= 0 then break end
      if not protected(r) then removed[r.id] = true; extra = extra - 1 end
    end
  end
  for id in pairs(removed) do p[id] = nil end
  for _, c in ipairs({ "l", "o" }) do
    for id, r in pairs(coll(c)) do if not p[r.p] then coll(c)[id] = nil end end
  end
  -- stale follows of nobody we know, deleted follows
  for id, r in pairs(coll("f")) do
    if not r.on and now - (r.v or 0) > 30 * 86400 then coll("f")[id] = nil end
  end
  Store.Rebuild()
end

-- Repair of names from the first test builds ----------------------------------------------------------
-- They saved names without a realm ("Daeler-"). Mine gets my realm back; another player's realm is
-- unknown, so those records go (their author sends them again). Some clients guessed their own realm
-- for everybody, which made copies of a player under a wrong realm ("Daeler-Maxxing" for
-- "Daeler-Backbi"): a post known under two authors with the same name and the same id is a copy, and
-- the author of copies is dropped with everything they "wrote".
local function fixName(n)
  if type(n) ~= "string" then return n end
  if n:sub(-1) == "-" then
    return n:sub(1, -2) == ns.NameOnly(ns.Me()) and ns.Me() or nil
  end
  if n:find(" ", 1, true) then return ns.Full(n) end
  return n
end
local function fixPostId(id)
  if type(id) ~= "string" then return id end
  local n, rest = id:match("^([^:|]+):(.+)$")
  if n then
    local f = fixName(n)
    return f and (f .. ":" .. rest) or nil
  end
  return id
end
local function swap(t, fix)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  for _, old in ipairs(keys) do
    local new = fix(old)
    if new ~= old then
      if new ~= nil then t[new] = t[old] end
      t[old] = nil
    end
  end
end

-- "daeler:6750a1b2003" for "Daeler-Backbi:6750a1b2003": the same post whatever the realm
function Store.CopyKey(id)
  local n, rest = tostring(id or ""):match("^([^:]+):(.+)$")
  if not n then return nil end
  return ns.NameOnly(n):lower() .. ":" .. rest
end

local function repairNames()
  for _, c in ipairs(COLLS) do
    local out = {}
    for id, r in pairs(coll(c)) do
      if type(r) == "table" then
        local keep = true
        r.by = fixName(r.by)
        if not r.by then keep = false end
        for _, k in ipairs({ "re", "rp", "q", "p" }) do r[k] = fixPostId(r[k]) end
        if r.u then r.u = fixName(r.u); if not r.u then keep = false end end
        if (c == "l" or c == "o") and not r.p then keep = false end
        if type(r.hl) == "table" then
          local hl = {}
          for _, h in ipairs(r.hl) do local v = fixPostId(h); if v then hl[#hl + 1] = v end end
          r.hl = hl
        end
        if keep then
          local nid = id
          if c == "p" then nid = fixPostId(id)
          elseif c == "l" or c == "o" then nid = r.p .. "|" .. r.by
          elseif c == "f" then nid = r.by .. "|" .. r.u
          elseif c == "u" then nid = r.by end
          if nid then r.id = nid; out[nid] = r end
        end
      end
    end
    ns.global.records[c] = out
  end
  -- copies under a wrong realm
  local me, byKey, ghosts = ns.Me(), {}, {}
  for id, r in pairs(coll("p")) do
    local k = Store.CopyKey(id)
    if k then byKey[k] = byKey[k] or {}; table.insert(byKey[k], r) end
  end
  for _, list in pairs(byKey) do
    if #list > 1 then
      local keeper
      for _, r in ipairs(list) do if r.by == me then keeper = r end end
      if not keeper then for _, r in ipairs(list) do if r.vf and not keeper then keeper = r end end end
      keeper = keeper or list[1]
      for _, r in ipairs(list) do if r.by ~= keeper.by then ghosts[r.by] = true end end
    end
  end
  ghosts[me] = nil
  if next(ghosts) then
    for _, c in ipairs(COLLS) do
      local s = coll(c)
      for id, r in pairs(s) do
        if ghosts[r.by] or (c == "f" and ghosts[r.u]) then s[id] = nil end
      end
    end
    for g in pairs(ghosts) do
      ns.global.peers[g] = nil
      ns.global.seen["f:" .. g] = nil
    end
  end
  swap(ns.global.bookmarks, fixPostId)
  swap(ns.db.highlights, fixPostId)
  swap(ns.global.peers, fixName)
  swap(ns.global.blocked, fixName)
  swap(ns.global.muted, fixName)
end

ns.OnLogin(function()
  local ok, err = pcall(repairNames)
  if not ok then geterrorhandler()(err) end
  Store.Rebuild()
  Store.Prune()
end)
