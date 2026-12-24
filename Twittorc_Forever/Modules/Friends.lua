-- Twittorc (Forever): friends. The game's friend list and Battle.net friends (WoW Forever characters)
-- merged, with a Twittorc badge for those who have the addon; the players I follow, my followers, and
-- suggestions.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI = ns.Store, ns.UI

local Friends = {}
ns.Friends = Friends

-- every friend: { full, online, area, level, class (file, when known), bn, btag }
function Friends.All()
  local list, byName = {}, {}
  if C_FriendList and C_FriendList.GetNumFriends then
    for i = 1, C_FriendList.GetNumFriends() or 0 do
      local info = C_FriendList.GetFriendInfoByIndex(i)
      if info and info.name then
        local full = ns.Full(info.name)
        if full then
          local e = { full = full, online = info.connected, area = info.area, level = info.level }
          byName[full] = e
          list[#list + 1] = e
        end
      end
    end
  end
  for _, f in ipairs(ns.Net.OnlineFriends()) do
    if f.bn then
      local e = byName[f.full]
      if not e then
        e = { full = f.full, online = true }
        byName[f.full] = e
        list[#list + 1] = e
      end
      e.bn, e.btag, e.online = f.bn, f.btag, true
    end
  end
  for _, e in ipairs(list) do
    e.class = ns.Identity.Look(e.full)
    e.peer = ns.Net.IsPeer(e.full)
  end
  table.sort(list, function(a, b)
    if a.online ~= b.online then return a.online and true or false end
    if (a.peer and true or false) ~= (b.peer and true or false) then return a.peer and true or false end
    return a.full < b.full
  end)
  return list
end

-- Row of a player (friends, guild, followers, search) ---------------------------------------------------
function ns.PersonRow(parent)
  local r = S.Box(parent, 0.6, "Button")
  r:SetHeight(48)
  r.avatar = S.Avatar(r, 36)
  r.avatar:SetPoint("LEFT", 8, 0)
  r.avatar:EnableMouse(false)
  r.name = S.Text(r, "GameFontNormal")
  r.name:SetPoint("TOPLEFT", r.avatar, "TOPRIGHT", 10, -2)
  r.badge = r:CreateTexture(nil, "OVERLAY")
  r.badge:SetSize(14, 14)
  r.badge:SetTexture(ns.ADDON_ICON)
  r.sub = S.Text(r, "GameFontHighlightSmall", "muted")
  r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
  r.sub:SetPoint("RIGHT", -190, 0)
  r.follow = S.Button(r, L["Follow"], 90, 22, function(self)
    local name = self:GetParent().full
    ns.Posts.Follow(name, not Store.IsFollowing(ns.Me(), name))
  end)
  r.follow:SetPoint("RIGHT", -10, 0)
  local function whisper(self)
    local row = self:GetParent()
    local bnTell = ChatFrame_SendBNetTell or (ChatFrameUtil and ChatFrameUtil.SendBNetTell)
    if row.bn and row.btag and bnTell then pcall(bnTell, row.btag) return end
    ns.Whisper(row.full)
  end
  if S.phone then
    r.whisper = S.IconButton(r, 20, "Interface\\Icons\\INV_Letter_15", L["Whisper"], whisper)
    r.sub:SetPoint("RIGHT", -144, 0)
    r.name:SetWidth(140)
  else
    r.whisper = S.Button(r, L["Whisper"], 80, 22, whisper)
  end
  r.whisper:SetPoint("RIGHT", r.follow, "LEFT", -6, 0)
  S.Hover(r, 12, 3)
  r:SetScript("OnClick", function(self) UI.OpenProfile(self.full) end)
  -- e = { full, sub, online, bn, btag, class }
  function r:SetPerson(e)
    self.full, self.bn, self.btag = e.full, e.bn, e.btag
    local c, ra, sx, av = ns.Identity.Look(e.full)
    c = c or e.class
    self.avatar:SetPicture(ra, sx, c, av)
    self.avatar:SetRing(ns.Stories.RingState(e.full))
    self.avatar:SetDesaturated(e.online == false)
    self.name:SetText(ns.ColoredName(e.full, c, S.phone))
    self.badge:SetShown(ns.Net.IsPeer(e.full) or e.full == ns.Me())
    self.badge:SetPoint("LEFT", self.name, "LEFT", math.min(140, self.name:GetStringWidth()) + 5, 0)
    self.sub:SetText(S.phone and ns.Handle(e.full) .. (e.sub and e.sub ~= "" and " · " .. e.sub or "") or e.sub or "")
    local me = e.full == ns.Me()
    self.follow:SetShown(not me)
    local following = Store.IsFollowing(ns.Me(), e.full)
    S.Primary(self.follow, not following)
    self.follow:SetText(following and L["Unfollow"] or L["Follow"])
    self.whisper:SetShown(not me and e.online ~= false)
  end
  return r
end

-- a list of person rows in a scroll area
function ns.PeopleList(container, emptyText)
  local pl = {}
  pl.scroll = S.Scroll(container)
  pl.scroll:SetAllPoints()
  pl.rows = S.Pool(function() return ns.PersonRow(pl.scroll.child) end)
  pl.heads = S.Pool(function() return S.Text(pl.scroll.child, "GameFontNormal") end)
  pl.empty = S.Para(pl.scroll.child, "GameFontDisable")
  pl.empty:SetJustifyH("CENTER")
  -- sections = { { title, { persons } }, ... }
  function pl:Set(sections, keep)
    self.rows:ReleaseAll(); self.heads:ReleaseAll()
    local width, y, any = self.scroll:Width(), 0, false
    for _, sec in ipairs(sections) do
      if #sec[2] > 0 then
        if sec[1] then
          local h = self.heads:Get()
          h:ClearAllPoints()
          h:SetPoint("TOPLEFT", 4, y - 4)
          h:SetText(sec[1] .. "  " .. ns.MUTED .. #sec[2] .. "|r")
          y = y - 26
        end
        for i = 1, math.min(#sec[2], 150) do
          local r = self.rows:Get()
          r:ClearAllPoints()
          r:SetPoint("TOPLEFT", 0, y)
          r:SetWidth(width)
          r:SetPerson(sec[2][i])
          y = y - 52
          any = true
        end
        y = y - 6
      end
    end
    self.empty:ClearAllPoints()
    self.empty:SetPoint("TOP", self.scroll.child, "TOP", 0, -30)
    self.empty:SetWidth(width - 60)
    self.empty:SetText(emptyText or L["Nobody here yet."])
    self.empty:SetShown(not any)
    self.scroll:SetContentHeight(-y + 10)
    if not keep then self.scroll:ScrollToTop() end
  end
  return pl
end

local function names(set, sub)
  local list = {}
  for name in pairs(set) do list[#list + 1] = { full = name, sub = sub and sub(name) } end
  table.sort(list, function(a, b) return a.full < b.full end)
  return list
end

UI.Register({
  id = "friends", sidebar = true,
  icon = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
  label = function() return L["Friends"] end,
  Build = function(self, c)
    self.tabs = {}
    local x, list = 0, {}
    for _, def in ipairs({ { "friends", L["Friends"] }, { "following", L["Following"] }, { "followers", L["Followers"] },
      { "suggest", L["Suggestions"] } }) do
      local t = S.Tab(c, def[2], function()
        self.tab = def[1]
        if def[1] == "friends" or def[1] == "suggest" then self.who = nil end
        self:Refresh(true)
      end)
      t:SetPoint("TOPLEFT", x, 0)
      x = x + t:GetWidth() + 2
      self.tabs[def[1]] = t
      list[#list + 1] = t
    end
    S.FitTabs(list, 352)
    local rule = S.Rule(c)
    rule:SetPoint("TOPLEFT", 0, -27); rule:SetPoint("TOPRIGHT", 0, -27)
    local body = CreateFrame("Frame", nil, c)
    body:SetPoint("TOPLEFT", 0, -34)
    body:SetPoint("BOTTOMRIGHT")
    self.list = ns.PeopleList(body, L["Nobody here yet."])
    self.hint = S.Text(c, "GameFontDisableSmall")
    self.hint:SetPoint("TOPRIGHT", 0, -8)
    if S.phone then
      rule:Hide()
      body:SetPoint("TOPLEFT", 0, -54)
      self.hint:ClearAllPoints()
      self.hint:SetPoint("TOPLEFT", 6, -35)
    end
    self.tab = "friends"
  end,
  -- arg: nil, or { tab = "following" / "followers", who = player } (from a profile's counters)
  Show = function(self, arg)
    self.who = nil
    if type(arg) == "table" then
      if arg.tab == "following" or arg.tab == "followers" then self.tab = arg.tab end
      if arg.who and arg.who ~= ns.Me() then self.who = arg.who end
    end
    self:Refresh(true)
  end,
  Refresh = function(self, fresh)
    for k, t in pairs(self.tabs) do t:SetSelected(k == self.tab) end
    local me = self.who or ns.Me()
    self.hint:SetText(self.who and ns.ColoredName(self.who, (ns.Identity.Look(self.who))) or "")
    if self.tab == "friends" then
      local all = Friends.All()
      local bn, game, offline = {}, {}, {}
      for _, e in ipairs(all) do
        local sub = {}
        if e.online then
          if e.level and e.level > 0 then sub[#sub + 1] = string.format(L["Level %d"], e.level) end
          if e.area then sub[#sub + 1] = e.area end
        else
          sub[#sub + 1] = L["Offline"]
        end
        if e.peer then sub[#sub + 1] = "|cffffd100Twittorc|r" end
        e.sub = table.concat(sub, " · ")
        if not e.online then offline[#offline + 1] = e
        elseif e.bn then bn[#bn + 1] = e
        else game[#game + 1] = e end
      end
      self.list:Set({ { L["Battle.net friends"], bn }, { L["Friends in game"], game }, { L["Offline"], offline } }, not fresh)
      local peers = 0
      for _, e in ipairs(all) do if e.peer then peers = peers + 1 end end
      self.hint:SetText(string.format(L["%d of your friends have Twittorc"], peers))
    elseif self.tab == "following" then
      self.list:Set({ { nil, names(Store.Following(me), function(n)
        return not self.who and Store.IsFollowing(n, me) and L["Follows you"] or nil end) } }, not fresh)
    elseif self.tab == "followers" then
      self.list:Set({ { nil, names(Store.Followers(me), function(n)
        return not self.who and Store.IsFollowing(me, n) and L["You follow each other"] or nil end) } }, not fresh)
    else
      local list = {}
      for _, s in ipairs(UI.Suggestions(30)) do list[#list + 1] = { full = s.name } end
      self.list:Set({ { nil, list } }, not fresh)
    end
  end,
})

ns.RegisterEvents({
  FRIENDLIST_UPDATE = function() UI.Refresh() end,
  BN_FRIEND_INFO_CHANGED = function() UI.Refresh() end,
})
ns.On("PEER", function() UI.Refresh() end)
