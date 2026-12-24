-- Twittorc (Forever): home page. "For you" (the whole network, newest first) and "Following" (the players I
-- follow, my friends and my guild, newest first), stories along the top, a box to write.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI = ns.Store, ns.UI

local Feed = {}
ns.Feed = Feed

-- players whose posts are in "Following"
function Feed.Circle()
  local me = ns.Me()
  local set = { [me] = true }
  for u in pairs(Store.Following(me)) do set[u] = true end
  for _, f in ipairs(ns.Net.OnlineFriends()) do set[f.full] = true end
  if ns.GuildMembers then for _, m in ipairs(ns.GuildMembers()) do set[m.full] = true end end
  return set
end

-- "For you": interactions, freshness, and a boost for the people I know
function Feed.Score(p, circle, following)
  local o = ns.Posts.Original(p) or p
  local age = math.max(0, ns.now() - (p.t or 0)) / 3600
  local s = 1 + Store.GratzCount(o.id) * 3 + Store.ReplyCount(o.id) * 2 + Store.EchoCount(o.id) * 3
  if o.ph then s = s + 2 end
  if following[p.by] then s = s + 12 elseif circle[p.by] then s = s + 8 end
  return s / ((age + 2) ^ 1.3)
end

function Feed.ForYou()
  local circle, following = Feed.Circle(), Store.Following(ns.Me())
  local since = ns.now() - 10 * 86400
  local list = Store.Posts(function(p)
    return not p.re and p.k ~= "s" and p.k ~= "r" and (p.t or 0) > since and UI.Visible(p)
  end)
  -- newest first, always (the same time: the most popular first)
  local scored = {}
  for _, p in ipairs(list) do scored[#scored + 1] = { p = p, t = p.t or 0, s = Feed.Score(p, circle, following) } end
  table.sort(scored, function(a, b)
    if a.t ~= b.t then return a.t > b.t end
    return a.s > b.s
  end)
  local out = {}
  for i = 1, math.min(#scored, 300) do out[i] = scored[i].p end
  return out
end

function Feed.Following()
  local circle = Feed.Circle()
  local seenOrig = {}
  local list = Store.Posts(function(p)
    if p.re or p.k == "s" or not circle[p.by] or not UI.Visible(p) then return false end
    -- one card per post even when several people echoed it
    local key = p.k == "r" and p.rp or p.id
    if seenOrig[key] then return false end
    seenOrig[key] = true
    return true
  end, 300)
  return list
end

UI.Register({
  id = "home", sidebar = true,
  icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
  label = function() return L["Home"] end,
  Build = function(self, c)
    self.tabs = {}
    local function tab(key, text, x)
      local t = S.Tab(c, text, function() ns.global.feedTab = key; self:Show() end)
      t:SetPoint("TOPLEFT", x, 0)
      self.tabs[key] = t
      return t
    end
    local a = tab("foryou", L["For you"], 0)
    local b = tab("following", L["Following"], a:GetWidth() + 4)
    S.FitTabs({ a, b }, 352)
    local rule = S.Rule(c)
    rule:SetPoint("TOPLEFT", 0, -27)
    rule:SetPoint("TOPRIGHT", 0, -27)
    if S.phone then
      rule:Hide()
      self.right = S.IconButton(c, 24, "Interface\\Icons\\INV_Misc_Spyglass_02", L["Photo studio"], function() ns.PhotoStudio.Open() end)
    end
    local body = CreateFrame("Frame", nil, c)
    body:SetPoint("TOPLEFT", 0, -34)
    body:SetPoint("BOTTOMRIGHT")
    self.list = ns.FeedList.Create(body, L["Nothing here yet. Be the first to shout, follow players, or wait a moment: posts arrive from your guild, friends and realm."])
    -- header: stories + "what's happening" box
    local header = CreateFrame("Frame", nil, self.list.scroll.child)
    self.list.header = header
    self.stories = ns.Stories.CreateBar(header)
    self.stories:SetPoint("TOPLEFT", 0, 0)
    self.stories:SetPoint("TOPRIGHT", 0, 0)
    local box = S.Box(header, 0.82, "Button")
    box:SetHeight(48)
    box:SetPoint("TOPLEFT", self.stories, "BOTTOMLEFT", 0, -6)
    box:SetPoint("TOPRIGHT", self.stories, "BOTTOMRIGHT", 0, -6)
    box.avatar = S.Avatar(box, 32)
    box.avatar:SetPoint("LEFT", 10, 0)
    box.avatar:EnableMouse(false)
    box.text = S.Text(box, "GameFontDisable")
    box.text:SetPoint("LEFT", box.avatar, "RIGHT", 10, 0)
    box.text:SetText(L["What's happening in Azeroth?"])
    box.photo = S.IconButton(box, 24, "Interface\\Icons\\INV_Misc_Spyglass_02", L["Photo studio"], function() ns.PhotoStudio.Open() end)
    box.photo:SetPoint("RIGHT", -12, 0)
    box.photo:SetShown(not S.phone) -- (in the header of the phone)
    box:SetScript("OnClick", function() ns.Composer.Open() end)
    S.Hover(box, 12, 4)
    self.box = box
    header:SetHeight(1)
    self.header = header
  end,
  Show = function(self) self:Refresh(true) end,
  Refresh = function(self, fresh)
    local key = ns.global.feedTab == "following" and "following" or "foryou"
    for k, t in pairs(self.tabs) do t:SetSelected(k == key) end
    self.box.avatar:SetName(ns.Me())
    local sh = self.stories:Refresh()
    self.header:SetHeight(sh + 6 + 48 + (S.phone and 4 or 0))
    self.header:Show()
    local list = key == "following" and Feed.Following() or Feed.ForYou()
    if fresh or self.key ~= key then
      self.key = key
      self.list:SetPosts(list)
    else
      self.list:SetPosts(list, true)
    end
  end,
})
