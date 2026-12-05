-- Twittorc (Forever): my profile, shared with the network (collection "u").
-- class, race, sex, level, guild, title, achievement points, pinned and recent achievements,
-- mounts, pets, item level, bio, banner zone. Also the look of my character for photos.
local _, ns = ...
local Store = ns.Store

local Identity = {}
ns.Identity = Identity

local function num(v, max) v = tonumber(v); if v and v >= 0 and v <= (max or 1e9) then return math.floor(v) end end
local function str(v, max) return type(v) == "string" and v ~= "" and ns.CleanText(v, max or 60) or nil end
local function ids(t, n)
  if type(t) ~= "table" then return nil end
  local out = {}
  for i = 1, n do local v = num(t[i]); if v then out[#out + 1] = v end end
  return #out > 0 and out or nil
end

-- profile received from the network: only known fields, bounded
function Identity.Sanitize(r, out)
  out.c, out.r = str(r.c, 20), str(r.r, 30)
  out.s, out.lv = num(r.s, 3), num(r.lv, 200)
  out.g = str(r.g, 60)
  out.ti = num(r.ti, 100000)
  out.ap = num(r.ap)
  out.ach = ids(r.ach, 6)
  out.pin = ids(r.pin, 3)
  out.mo, out.pe, out.il = num(r.mo, 100000), num(r.pe, 100000), num(r.il, 10000)
  out.bio = str(r.bio, 640)
  out.dn = str(r.dn, 96) -- profile name (letters, spaces, accents; no colors or links)
  if out.dn and (ns.Len(out.dn) > ns.MAX_DISPLAY_NAME or not out.dn:find("%S")) then out.dn = nil end
  out.ban = num(r.ban, 100000)
  out.bbg = ns.Scene and ns.Scene.IsBackdrop(r.bbg) and r.bbg or nil -- banner backdrop / filter
  out.bfl = ns.Scene and ns.Scene.IsFilter(r.bfl) and r.bfl or nil
  out.av = r.av == "c" and "c" or num(r.av, 1e8) -- profile picture: "c" class emblem, icon file id
  out.prv = r.prv and true or nil
  out.hl = type(r.hl) == "table" and {} or nil
  if out.hl then
    for i = 1, 12 do if type(r.hl[i]) == "string" and #r.hl[i] < 120 then out.hl[#out.hl + 1] = r.hl[i] end end
  end
  return out
end

-- Look of my character (photos) ------------------------------------------------------------------------
local SLOTS = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 15, 16, 17, 19 }
function Identity.Appearance()
  local _, _, raceID = UnitRace("player")
  local app = { ri = raceID, s = UnitSex("player"), it = {} }
  -- the model number of my body: lets others draw me when their client can't build a custom race
  if C_PlayerInfo then
    for _, fn in ipairs({ C_PlayerInfo.GetNativeDisplayID, C_PlayerInfo.GetDisplayID }) do
      if type(fn) == "function" and not app.di then
        local ok, di = pcall(fn)
        if ok and type(di) == "number" and di > 0 and not ns.Secret(di) then app.di = di end
      end
    end
  end
  for _, slot in ipairs(SLOTS) do
    local source
    if C_Transmog and C_Transmog.GetSlotVisualInfo and TransmogUtil and TransmogUtil.GetTransmogLocation
        and Enum and Enum.TransmogType then
      local ok, info = pcall(function()
        local loc = TransmogUtil.GetTransmogLocation(slot, Enum.TransmogType.Appearance, Enum.TransmogModification.Main)
        return C_Transmog.GetSlotVisualInfo(loc)
      end)
      if ok and type(info) == "table" then
        local a = info.appliedSourceID
        if a and a > 0 and a ~= (Constants and Constants.Transmog and Constants.Transmog.NoTransmogID or 0) then source = a
        elseif info.baseSourceID and info.baseSourceID > 0 then source = info.baseSourceID end
      end
    end
    if source then
      app.it[#app.it + 1] = source
    else
      local item = GetInventoryItemID("player", slot)
      if item then app.it[#app.it + 1] = "item:" .. item end
    end
  end
  return app
end

-- Achievements ----------------------------------------------------------------------------------------
function Identity.Recent()
  if not GetLatestCompletedAchievements then return {} end
  local list = { GetLatestCompletedAchievements() }
  local out = {}
  for i = 1, math.min(6, #list) do if type(list[i]) == "number" then out[#out + 1] = list[i] end end
  return out
end

-- every completed achievement with points, newest first (pin picker)
local completedCache
function Identity.Completed()
  if completedCache then return completedCache end
  local list = {}
  if GetCategoryList and GetCategoryNumAchievements then
    for _, cat in ipairs(GetCategoryList() or {}) do
      local n = GetCategoryNumAchievements(cat) or 0
      for i = 1, n do
        local id, name, points, completed, month, day, year, _, _, icon = GetAchievementInfo(cat, i)
        if id and completed then
          list[#list + 1] = { id = id, name = name, points = points or 0, icon = icon,
            when = (year or 0) * 10000 + (month or 0) * 100 + (day or 0) }
        end
      end
    end
  end
  table.sort(list, function(a, b) if a.when ~= b.when then return a.when > b.when end return a.points > b.points end)
  completedCache = list
  return list
end

-- Counters --------------------------------------------------------------------------------------------
local function mounts()
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return nil end
  local n = 0
  for _, id in ipairs(C_MountJournal.GetMountIDs() or {}) do
    local collected = select(11, C_MountJournal.GetMountInfoByID(id))
    if collected then n = n + 1 end
  end
  return n
end
local function pets()
  if not (C_PetJournal and C_PetJournal.GetNumPets) then return nil end
  local _, owned = C_PetJournal.GetNumPets()
  return owned
end

-- my profile as shared
function Identity.Build()
  local _, class = UnitClass("player")
  local _, race = UnitRace("player")
  local guild = GetGuildInfo("player")
  local il
  if GetAverageItemLevel then local _, eq = GetAverageItemLevel(); il = eq and math.floor(eq) end
  local hl = {}
  for id in pairs(ns.db.highlights) do hl[#hl + 1] = id end
  return {
    id = ns.Me(), by = ns.Me(),
    c = class, r = race, s = UnitSex("player"), lv = UnitLevel("player"),
    g = ns.Safe(guild),
    ti = GetCurrentTitle and GetCurrentTitle() or nil,
    ap = GetTotalAchievementPoints and GetTotalAchievementPoints() or nil,
    ach = Identity.Recent(),
    pin = #ns.db.pins > 0 and ns.db.pins or nil,
    mo = mounts(), pe = pets(), il = il,
    bio = ns.db.bio ~= "" and ns.db.bio or nil,
    dn = ns.db.displayName,
    ban = ns.db.banner ~= 0 and ns.db.banner or nil,
    av = ns.db.avatar,
    bbg = ns.db.bannerBg, bfl = ns.db.bannerFilter,
    prv = ns.db.privateProfile or nil,
    hl = #hl > 0 and hl or nil,
  }
end

local function same(a, b)
  if not b then return false end
  for _, k in ipairs({ "c", "r", "s", "lv", "g", "ti", "ap", "mo", "pe", "il", "bio", "dn", "ban", "bbg", "bfl", "av", "prv" }) do
    if a[k] ~= b[k] then return false end
  end
  local function list(x) return table.concat(x or {}, ",") end
  return list(a.ach) == list(b.ach) and list(a.pin) == list(b.pin) and list(a.hl) == list(b.hl)
end

-- shares my profile when it changed (force: anyway, e.g. once per session)
function Identity.Publish(force)
  if not ns.Sync then return end
  local rec = Identity.Build()
  local old = Store.Coll("u")[rec.id]
  if not force and same(rec, old) then return end
  ns.Sync.Put("u", rec, true)
  ns.Fire("PROFILE_CHANGED")
end

-- the profile of a player (mine is always fresh)
function Identity.Get(name)
  if name == ns.Me() then
    local p = Store.Coll("u")[name]
    if not p then p = Identity.Build() end
    return p
  end
  return Store.Profile(name)
end

-- class / race / sex / profile picture of a player from what we know (profile, then any post)
function Identity.Look(name)
  if name == ns.Me() then
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    return class, race, UnitSex("player"), ns.db and ns.db.avatar
  end
  local p = Identity.Get(name)
  if p and p.c then return p.c, p.r, p.s, p.av end
  for _, id in ipairs(Store.Authors()[name] or {}) do
    local post = Store.Post(id)
    if post and post.c then return post.c, post.r, post.s, p and p.av end
  end
  -- a guildmate we have no profile of yet: their class from the roster (class emblem)
  if ns.GuildMembers then
    for _, m in ipairs(ns.GuildMembers()) do
      if m.full == name and m.class then return m.class, nil, nil, p and p.av end
    end
  end
  return nil, nil, nil, p and p.av
end

ns.OnLogin(function() Identity.Publish(true) end, 18)
ns.RegisterEvents({
  ACHIEVEMENT_EARNED = function() completedCache = nil; C_Timer.After(3, Identity.Publish) end,
  PLAYER_LEVEL_UP = function() C_Timer.After(3, Identity.Publish) end,
  PLAYER_GUILD_UPDATE = function() if ns.Sync and ns.Sync.Started() then C_Timer.After(5, Identity.Publish) end end,
})
