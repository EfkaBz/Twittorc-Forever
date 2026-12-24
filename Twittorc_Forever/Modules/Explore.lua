-- Twittorc (Forever): Explore. Without a search: top posts of the last two days and the latest
-- photos. With a search: players whose name matches, then posts (#tag, @player or words).
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI = ns.Store, ns.UI

local function topPosts()
  local since = ns.now() - 2 * 86400
  local list = Store.Posts(function(p)
    return not p.re and p.k ~= "r" and p.k ~= "s" and (p.t or 0) > since and UI.Visible(p)
  end)
  table.sort(list, function(a, b)
    local sa = Store.GratzCount(a.id) * 3 + Store.ReplyCount(a.id) * 2 + Store.EchoCount(a.id) * 3
    local sb = Store.GratzCount(b.id) * 3 + Store.ReplyCount(b.id) * 2 + Store.EchoCount(b.id) * 3
    if sa ~= sb then return sa > sb end
    return (a.t or 0) > (b.t or 0)
  end)
  return list
end

local function search(q)
  q = (q or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local lq = q:lower()
  local people, posts = {}, {}
  if lq == "" then return people, posts end
  if lq:sub(1, 1) == "#" then
    for _, id in ipairs(Store.Tagged(lq)) do
      local p = Store.Post(id)
      if p and UI.Visible(p) then posts[#posts + 1] = p end
    end
  else
    local who = lq:gsub("^@", "")
    local seen = {}
    local function addPerson(full)
      if seen[full] or ns.global.blocked[full] then return end
      if ns.NameOnly(full):lower():find(who, 1, true) or full:lower():find(who, 1, true)
        or ns.DisplayName(full):lower():find(who, 1, true)
          or ns.Handle(full):find(who, 1, true) then
        seen[full] = true
        local prof = Store.Profile(full)
        people[#people + 1] = { full = full, sub = prof and prof.g and ("<" .. prof.g .. ">") or nil }
      end
    end
    for full in pairs(Store.Authors()) do addPerson(full) end
    for full in pairs(ns.global.records.u or {}) do addPerson(full) end
    if lq:sub(1, 1) ~= "@" then
      for _, p in ipairs(Store.Posts(function(p)
        return p.x and p.x:lower():find(lq, 1, true) and UI.Visible(p)
      end, 200)) do posts[#posts + 1] = p end
    else
      for _, id in ipairs(Store.Mentioning(ns.MentionKey(who))) do
        local p = Store.Post(id)
        if p and UI.Visible(p) then posts[#posts + 1] = p end
      end
    end
  end
  table.sort(posts, function(a, b) return (a.t or 0) > (b.t or 0) end)
  table.sort(people, function(a, b) return a.full < b.full end)
  return people, posts
end

-- the dark bar behind the tabs of the phone
local function c_tabs(page, on)
  local back = page.container.tabBack
  if back then back:SetShown(on) end
end

UI.Register({
  id = "explore", sidebar = true,
  icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
  label = function() return L["Explore"] end,
  Build = function(self, c)
    self.titleFs = S.Text(c, "GameFontNormalLarge")
    self.titleFs:SetPoint("TOPLEFT", 4, -4)
    self.tabs = {}
    local x, list = 0, {}
    for _, def in ipairs({ { "top", L["Top"] }, { "photos", L["Photos"] }, { "latest", L["Latest"] } }) do
      local t = S.Tab(c, def[2], function() self.tab = def[1]; self:Refresh(true) end)
      t:SetPoint("TOPLEFT", x, -26)
      x = x + t:GetWidth() + 2
      self.tabs[def[1]] = t
      list[#list + 1] = t
    end
    local rule = S.Rule(c)
    rule:SetPoint("TOPLEFT", 0, -53); rule:SetPoint("TOPRIGHT", 0, -53)
    local body = CreateFrame("Frame", nil, c)
    body:SetPoint("TOPLEFT", 0, -60)
    body:SetPoint("BOTTOMRIGHT")
    self.list = ns.FeedList.Create(body, L["No result."])
    -- people found (above the posts)
    self.header = CreateFrame("Frame", nil, self.list.scroll.child)
    self.list.header = self.header
    self.rows = S.Pool(function() return ns.PersonRow(self.header) end)
    self.tab = "top"
    if S.phone then -- the search box is in the header; trends and players to follow above the top posts
      self.titleFs:Hide(); rule:Hide()
      for _, t in ipairs(list) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", 0, 0) end
      S.FitTabs(list, 352)
      self.body = body
      self.side = UI.BuildSidebar(self.header)
      self.side:SetPoint("TOPLEFT"); self.side:SetPoint("TOPRIGHT")
      self.side:SetHeight(10)
    end
  end,
  Show = function(self, q)
    self.query = q
    self:Refresh(true)
  end,
  Refresh = function(self, fresh)
    local q = self.query
    local searching = q and q:match("%S")
    for k, t in pairs(self.tabs) do t:SetSelected(k == self.tab); t:SetShown(not searching) end
    self.rows:ReleaseAll()
    if S.phone then
      self.body:SetPoint("TOPLEFT", 0, searching and 0 or -36)
      c_tabs(self, not searching)
      self.side:SetShown(not searching and self.tab == "top")
    end
    if searching then
      self.titleFs:SetText(string.format(L["Results for \"%s\""], q))
      local people, posts = search(q)
      local width = self.list.scroll:Width()
      local y = 0
      for i = 1, math.min(#people, 5) do
        local r = self.rows:Get()
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, y)
        r:SetWidth(width)
        r:SetPerson(people[i])
        y = y - 52
      end
      self.header:SetHeight(math.max(1, -y))
      self.header:SetShown(#people > 0)
      self.list:SetPosts(posts, not fresh)
    else
      self.titleFs:SetText(L["Explore Azeroth"])
      self.header:SetShown(S.phone and self.tab == "top" or false)
      if self.header:IsShown() then
        self.side:Refresh()
        self.header:SetHeight(self.side.trends:GetHeight() + 8 + self.side.who:GetHeight() + 48)
      end
      local list
      if self.tab == "photos" then
        list = Store.Posts(function(p) return p.ph and not p.re and p.k ~= "s" and UI.Visible(p) end, 100)
      elseif self.tab == "latest" then
        list = Store.Posts(function(p) return not p.re and p.k ~= "r" and p.k ~= "s" and UI.Visible(p) end, 200)
      else
        list = topPosts()
      end
      self.list:SetPosts(list, not fresh)
    end
  end,
})
