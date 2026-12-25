-- Twittorc (Forever): the player page. Banner, portrait, name, title, guild, bio, counters, follow,
-- and tabs: Shouts, Photos (grid), Achievements, Mentions, Highlights.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI, Identity = ns.Store, ns.UI, ns.Identity

local Profile = {}
ns.Profile = Profile

local BANNER_H, AVATAR, OVER = 150, 96, 48 -- (smaller on the phone)
local TABS = { "posts", "photos", "ach", "mentions", "hl" }
local TAB_LABELS = function() return {
  posts = L["Shouts"], photos = L["Photos"], ach = L["Achievements"], mentions = L["Mentions"], hl = L["Highlights"],
} end

local function titleText(ti, name)
  if not ti or ti == 0 or not GetTitleName then return nil end
  local t = GetTitleName(ti)
  if not t or t == "" then return nil end
  t = t:gsub("^%s+", ""):gsub("%s+$", "")
  return t
end

-- race file name -> name: the localized name is only known for our own race
local function raceName(race)
  if not race then return "" end
  local _, mine = UnitRace("player")
  if mine == race then return (UnitRace("player")) end
  return race
end

local function className(class)
  if not class then return "" end
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
end

-- known friends / guildmates (private profiles show details only to them)
local function close(name)
  if name == ns.Me() then return true end
  for _, f in ipairs(ns.Net.OnlineFriends()) do if f.full == name then return true end end
  if ns.GuildMembers then for _, m in ipairs(ns.GuildMembers()) do if m.full == name then return true end end end
  return Store.IsFollowing(name, ns.Me())
end

-- Achievements tab ------------------------------------------------------------------------------------
local function achRow(parent)
  local r = S.Box(parent, 0.6, "Button")
  r:SetHeight(46)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(34, 34)
  r.icon:SetPoint("LEFT", 8, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = S.Text(r, "GameFontNormal")
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -2)
  r.name:SetPoint("RIGHT", -60, 0)
  r.desc = S.Text(r, "GameFontHighlightSmall", "muted")
  r.desc:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
  r.desc:SetPoint("RIGHT", -60, 0)
  r.points = S.Text(r, "GameFontNormalLarge")
  r.points:SetPoint("RIGHT", -14, 0)
  r.pin = r:CreateTexture(nil, "OVERLAY")
  r.pin:SetSize(16, 16)
  r.pin:SetPoint("TOPRIGHT", -4, -4)
  r.pin:SetTexture("Interface\\COMMON\\FavoritesIcon")
  r:SetScript("OnEnter", function(self)
    if not self.id or not GetAchievementLink then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local link = GetAchievementLink(self.id)
    if link then pcall(GameTooltip.SetHyperlink, GameTooltip, link) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function r:SetAch(id, pinned)
    self.id = id
    local _, name, points, _, _, _, _, desc, _, icon = GetAchievementInfo(id)
    self.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    self.name:SetText(name or ("#" .. id))
    self.desc:SetText(desc or "")
    self.points:SetText(points and points > 0 and points or "")
    self.pin:SetShown(pinned and true or false)
  end
  return r
end

-- Photo grid ------------------------------------------------------------------------------------------
local function photoTile(parent)
  local t = CreateFrame("Button", nil, parent)
  t.scene = ns.Scene.Create(t)
  t.scene:SetAllPoints()
  t.scene:EnableMouse(false)
  t.gratz = S.Text(t, "GameFontHighlightSmall")
  t.gratz:SetPoint("TOPRIGHT", -6, -6)
  local hl = t:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.12)
  t:SetScript("OnClick", function(self) if self.id then UI.OpenPost(self.id) end end)
  return t
end

-- Page ------------------------------------------------------------------------------------------------
UI.Register({
  id = "profile", sidebar = false,
  icon = "Interface\\Icons\\INV_Misc_Head_Orc_01",
  label = function() return L["Profile"] end,
  Build = function(self, c)
    if S.phone then BANNER_H, AVATAR, OVER = 130, 82, 42 end
    self.scroll = S.Scroll(c)
    self.scroll:SetAllPoints()
    local ch = self.scroll.child
    -- links of the page: #tags and @names of the bio, the follower / following counters
    ch:SetHyperlinksEnabled(true)
    ch:SetScript("OnHyperlinkClick", function(_, link)
      if S.Dragged() then return end
      local list = link:match("^torclist:(%a+)$")
      if list then UI.Open("friends", { tab = list, who = self.name or ns.Me() }, true)
      else ns.Posts.OnLink(link) end
    end)
    self.banner = ns.Scene.Create(ch)
    self.banner:SetPoint("TOPLEFT", 0, 0)
    self.banner:SetPoint("TOPRIGHT", 0, 0)
    self.banner:SetHeight(BANNER_H)
    -- my own banner: a click opens the banner chooser
    self.banner:EnableMouse(true)
    self.banner:SetScript("OnMouseUp", function()
      if self.name ~= ns.Me() or S.Dragged() then return end
      Profile.EditBanner(ns.db.banner ~= 0 and ns.db.banner or nil, ns.db.bannerBg, ns.db.bannerFilter, function(m, bg, fl)
        ns.db.banner = m or 0
        ns.db.bannerBg = bg ~= "map" and bg or nil
        ns.db.bannerFilter = fl ~= "golden" and fl or nil
        Identity.Publish()
        UI.Refresh(true)
      end)
    end)
    if self.banner.place then
      self.banner.place:ClearAllPoints()
      self.banner.place:SetPoint("BOTTOMLEFT", 18 + AVATAR + 14, 8)
      self.banner.place:SetPoint("RIGHT", -60, 0)
    end
    self.avatar = S.Avatar(ch, AVATAR)
    self.avatar:SetPoint("TOPLEFT", self.banner, "BOTTOMLEFT", S.phone and 10 or 18, OVER)
    self.avatar:SetFrameLevel(self.banner:GetFrameLevel() + 10)
    self.avatar:SetScript("OnClick", function()
      if self.name and ns.Stories.RingState(self.name) then ns.Stories.Play(self.name)
      elseif self.name == ns.Me() then
        ns.AvatarPicker.Open(ns.db.avatar, function(av)
          ns.db.avatar = av
          ns.Identity.Publish()
          UI.Refresh(true)
        end)
      end
    end)
    self.nameFs = S.Text(ch, "GameFontNormalHuge")
    self.nameFs:SetPoint("TOPLEFT", self.avatar, "BOTTOMLEFT", 0, -8)
    self.handle = S.Text(ch, "GameFontDisable")
    self.handle:SetPoint("LEFT", self.nameFs, "RIGHT", 8, -2)
    self.titleFs = S.Text(ch, "GameFontNormal")
    self.titleFs:SetPoint("TOPLEFT", self.nameFs, "BOTTOMLEFT", 0, -4)
    if S.phone then -- the handle has its own line
      self.nameFs:SetWidth(330)
      self.handle:ClearAllPoints()
      self.handle:SetPoint("TOPLEFT", self.nameFs, "BOTTOMLEFT", 0, -3)
      self.titleFs:SetPoint("TOPLEFT", self.handle, "BOTTOMLEFT", 0, -4)
      self.titleFs:SetWidth(330)
    end
    self.line = S.Text(ch, "GameFontHighlightSmall", "muted")
    self.line:SetPoint("TOPLEFT", self.titleFs, "BOTTOMLEFT", 0, -4)
    self.bio = S.Para(ch, "GameFontHighlight")
    self.bio:SetPoint("TOPLEFT", self.line, "BOTTOMLEFT", 0, -8)
    self.stats = S.Text(ch, "GameFontHighlight")
    self.statsBtn = {}
    -- buttons (right, under the banner)
    self.follow = S.Button(ch, L["Follow"], 110, 24, function()
      local name = self.name
      ns.Posts.Follow(name, not Store.IsFollowing(ns.Me(), name))
    end)
    self.follow:SetPoint("TOPRIGHT", self.banner, "BOTTOMRIGHT", -8, -8)
    self.whisper = S.Button(ch, L["Whisper"], 90, 24, function()
      ns.Whisper(self.name)
    end)
    self.whisper:SetPoint("RIGHT", self.follow, "LEFT", -6, 0)
    self.edit = S.Button(ch, L["Edit profile"], 130, 24, function() Profile.Edit() end)
    self.edit:SetPoint("TOPRIGHT", self.banner, "BOTTOMRIGHT", -8, -8)
    self.followsYou = S.Text(ch, "GameFontDisableSmall")
    self.followsYou:SetPoint("TOPRIGHT", self.follow, "BOTTOMRIGHT", 0, -4)
    -- tabs
    self.tabBar = CreateFrame("Frame", nil, ch)
    self.tabBar:SetHeight(28)
    self.tabs = {}
    local x, list = 0, {}
    local labels = TAB_LABELS()
    for _, key in ipairs(TABS) do
      local t = S.Tab(self.tabBar, labels[key], function() self.tab = key; self:Refresh(true) end)
      t:SetPoint("LEFT", x, 0)
      x = x + t:GetWidth() + 2
      self.tabs[key] = t
      list[#list + 1] = t
    end
    if S.phone then
      for _, t in ipairs(list) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", 0, 0) end
      S.FitTabs(list, 352)
    end
    self.tabRule = S.Rule(self.tabBar)
    self.tabRule:SetPoint("BOTTOMLEFT"); self.tabRule:SetPoint("BOTTOMRIGHT")
    self.tabRule:SetShown(not S.phone)
    -- content pools
    self.cards = S.Pool(function() return ns.PostCard.Create(ch) end)
    self.tiles = S.Pool(function() return photoTile(ch) end)
    self.achRows = S.Pool(function() return achRow(ch) end)
    self.heads = S.Pool(function() return S.Text(ch, "GameFontNormal") end)
    self.empty = S.Para(ch, "GameFontDisable")
    self.empty:SetJustifyH("CENTER")
    self.tab = "posts"
  end,
  Show = function(self, name)
    if self.name ~= name then self.tab = "posts" end
    self.name = name or ns.Me()
    ns.Sync.Fetch(self.name)
    self:Refresh(true)
  end,
  Refresh = function(self, fresh)
    local name = self.name or ns.Me()
    local me = name == ns.Me()
    local p = Identity.Get(name) or {}
    local width = self.scroll:Width()
    -- banner: the chosen zone, else the zone of their last photo, else mine
    local ban = p.ban
    if not ban then
      for _, post in ipairs(Store.PostsBy(name)) do if post.ph and post.ph.m then ban = post.ph.m break end end
    end
    ban = ban or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
    self.banner:SetWidth(width)
    self.banner:Render({ m = ban, bg = p.bbg or "map", banner = true, fl = p.bfl or "golden" })
    local c, r, s, av = Identity.Look(name)
    self.avatar:SetPicture(r, s, c, av)
    self.avatar:SetRing(ns.Stories.RingState(name))
    self.nameFs:SetText(ns.ColoredName(name, c, true))
    self.handle:SetText(ns.Handle(name))
    local title = titleText(p.ti)
    if ns.IsCreator(name) then
      -- the creator of the addon: crown and title, before the in-game title
      local creator = ns.CROWN .. " |cffffd100" .. L["Creator of Twittorc"] .. "|r"
      title = title and title ~= "" and (creator .. "  " .. ns.HANDLE .. "·|r  " .. title) or creator
    end
    self.titleFs:SetText(title or "")
    local bits = {}
    if p.lv then bits[#bits + 1] = string.format(L["Level %d"], p.lv) end
    if r then bits[#bits + 1] = raceName(r) end
    if c then bits[#bits + 1] = className(c) end
    if p.g then bits[#bits + 1] = "<" .. p.g .. ">" end
    self.line:SetText(table.concat(bits, " · "))
    local private = p.prv and not close(name)
    self.bio:SetWidth(width - 36)
    self.bio:SetText(private and (ns.MUTED .. L["Private profile: details are shown to friends, guildmates and followers they follow back."] .. "|r")
      or (p.bio and ns.Posts.Format(p.bio)) or (me and (ns.MUTED .. L["Add a bio with Edit profile."] .. "|r") or ""))
    -- counters
    local posts = Store.PostsBy(name)
    local stats = {
      string.format("|cffffffff%s|r %s", ns.Count(#posts), L["Shouts"]),
      string.format("|Htorclist:followers|h|cffffffff%s|r %s|h", ns.Count(Store.CountSet(Store.Followers(name))), L["Followers"]),
      string.format("|Htorclist:following|h|cffffffff%s|r %s|h", ns.Count(Store.CountSet(Store.Following(name))), L["Following"]),
    }
    if p.ap and not private then stats[#stats + 1] = string.format("|cffffd100%s|r %s", ns.Count(p.ap), L["Achievement points"]) end
    if p.il and not private then stats[#stats + 1] = string.format("|cffffffff%d|r %s", p.il, L["Item level"]) end
    if p.mo and not private then stats[#stats + 1] = string.format("|cffffffff%d|r %s", p.mo, L["Mounts"]) end
    if p.pe and not private then stats[#stats + 1] = string.format("|cffffffff%d|r %s", p.pe, L["Pets"]) end
    self.stats:SetTextColor(unpack(S.C.muted))
    self.stats:SetWidth(width - 36)
    self.stats:SetWordWrap(true)
    self.stats:SetText(table.concat(stats, "    "))
    self.stats:ClearAllPoints()
    self.stats:SetPoint("TOPLEFT", self.bio, "BOTTOMLEFT", 0, -10)
    -- buttons
    self.edit:SetShown(me)
    self.follow:SetShown(not me)
    self.whisper:SetShown(not me)
    local following = Store.IsFollowing(ns.Me(), name)
    S.Primary(self.follow, not following)
    self.follow:SetText(following and L["Unfollow"] or L["Follow"])
    self.followsYou:SetText((not me and Store.IsFollowing(name, ns.Me())) and L["Follows you"] or "")
    -- tabs
    for key, t in pairs(self.tabs) do t:SetSelected(key == self.tab) end
    local top = 150 - 48 + 96 + 8 + 20 + 4 + 14 + 4 + 12 + 8 + self.bio:GetStringHeight() + 10 + self.stats:GetStringHeight() + 14
    if S.phone then
      self.line:SetWidth(width - 20)
      top = BANNER_H - OVER + AVATAR + 12
      for _, fs in ipairs({ self.nameFs, self.handle, self.titleFs, self.line, self.bio, self.stats }) do
        top = top + fs:GetStringHeight() + 5
      end
      top = top + 14
    end
    self.tabBar:ClearAllPoints()
    self.tabBar:SetPoint("TOPLEFT", 0, -top)
    self.tabBar:SetWidth(width)
    local y = -top - 34
    self.cards:ReleaseAll(); self.tiles:ReleaseAll(); self.achRows:ReleaseAll(); self.heads:ReleaseAll()
    self.empty:Hide()
    local function empty(text)
      self.empty:ClearAllPoints()
      self.empty:SetPoint("TOP", self.scroll.child, "TOP", 0, y - 20)
      self.empty:SetWidth(width - 60)
      self.empty:SetText(text)
      self.empty:Show()
      y = y - 70
    end
    local function cards(list)
      for i = 1, math.min(#list, 40) do
        local card = self.cards:Get()
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", 0, y)
        y = y - card:Set(list[i], width) - (S.phone and 10 or 6)
      end
    end
    local function visible(list)
      local out = {}
      for _, post in ipairs(list) do if UI.Visible(post) or post.by == ns.Me() then out[#out + 1] = post end end
      return out
    end
    if self.tab == "posts" then
      local list = visible(posts)
      if #list == 0 then empty(me and L["You have not shouted yet. Say hello to Azeroth!"] or L["No shout received from this player yet."]) end
      cards(list)
    elseif self.tab == "photos" then
      local list = {}
      for _, post in ipairs(posts) do if post.ph then list[#list + 1] = post end end
      if #list == 0 then empty(L["No photo yet."]) end
      local cols = 3
      local tw = math.floor((width - (cols - 1) * 6) / cols)
      local th = math.floor(tw * 0.75)
      for i = 1, math.min(#list, 18) do
        local t = self.tiles:Get()
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", col * (tw + 6), y - row * (th + 6))
        t:SetSize(tw, th)
        t.id = list[i].id
        t.scene:Render(list[i].ph, list[i].by)
        local g = Store.GratzCount(list[i].id)
        t.gratz:SetText(g > 0 and ("|T" .. ns.Posts.ICONS.gratz .. ":12:12|t " .. g) or "")
      end
      y = y - math.ceil(math.min(#list, 18) / cols) * (th + 6)
    elseif self.tab == "ach" then
      if private then
        empty(L["Private profile."])
      else
        local pinned = {}
        for _, id in ipairs(p.pin or {}) do pinned[id] = true end
        local function head(text)
          local h = self.heads:Get()
          h:ClearAllPoints()
          h:SetPoint("TOPLEFT", 4, y - 4)
          h:SetText(text)
          y = y - 24
        end
        local function rows(ids)
          for _, id in ipairs(ids) do
            local row = self.achRows:Get()
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, y)
            row:SetWidth(width)
            row:SetAch(id, pinned[id])
            y = y - 50
          end
        end
        if p.pin and #p.pin > 0 then head(L["Pinned achievements"]); rows(p.pin) end
        if p.ach and #p.ach > 0 then head(L["Recent achievements"]); rows(p.ach) end
        if not (p.pin and #p.pin > 0) and not (p.ach and #p.ach > 0) then empty(L["No achievement shared yet."]) end
      end
    elseif self.tab == "mentions" then
      local list = {}
      for _, id in ipairs(Store.Mentioning(ns.MentionKey(ns.NameOnly(name)))) do
        local post = Store.Post(id)
        if post and UI.Visible(post) then list[#list + 1] = post end
      end
      for _, id in ipairs(Store.Mentioning(name)) do
        local post = Store.Post(id)
        if post and UI.Visible(post) then
          local dup = false
          for _, q in ipairs(list) do if q.id == id then dup = true end end
          if not dup then list[#list + 1] = post end
        end
      end
      table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
      if #list == 0 then empty(L["Nobody mentioned this player yet."]) end
      cards(list)
    elseif self.tab == "hl" then
      local list = {}
      for _, id in ipairs(p.hl or {}) do
        local post = Store.Post(id)
        if post then list[#list + 1] = post end
      end
      if #list == 0 then empty(me and L["Pin your best stories and photos here with the ... menu of a post."] or L["No highlight yet."]) end
      cards(list)
    end
    self.scroll:SetContentHeight(-y + 10)
    if fresh then self.scroll:ScrollToTop() end
  end,
})

-- Banner chooser --------------------------------------------------------------------------------------
-- a zone of the world (its map art), or a plain backdrop, with a filter; preview on top
local bannerPicker
local bstate = { m = nil, bg = "map", fl = "golden", banner = true }
local ROW_H = 22

local function labeled(list)
  return function()
    local out = {}
    for _, o in ipairs(list) do out[#out + 1] = { o[1], L[o[2]] } end
    return out
  end
end

local function allZones() return ns.Scene.Zones() end

local TILE_W, TILE_H, TILE_GAP = 160, 64, 8

-- the three kinds of banner: a zone map, an illustration of the game, a texture
local function galleryItems(tab)
  local out = {}
  if tab == "art" then
    for _, a in ipairs(ns.Scene.Art()) do out[#out + 1] = { key = a.key, label = a.label } end
  else
    for _, o in ipairs(ns.Scene.BACKDROPS) do
      if o[1] ~= "map" then out[#out + 1] = { key = o[1], label = L[o[2]] } end
    end
  end
  return out
end

local function bannerPreview()
  bannerPicker.scene:Render(bstate, nil, true)
  local text
  if bstate.bg == "map" then
    text = (bstate.m and ns.Scene.Place({ m = bstate.m })) or L["zone of your last photo"]
  else
    local a = ns.Scene.ArtOf(bstate.bg)
    if a then text = a.label end
    for _, o in ipairs(ns.Scene.BACKDROPS) do if o[1] == bstate.bg then text = L[o[2]] end end
  end
  bannerPicker.zoneText:SetText(text or "")
end

local function bannerList()
  local f = bannerPicker
  f.rows:ReleaseAll(); f.tiles:ReleaseAll()
  local zones = f.tab == "map"
  f.search:SetShown(zones); f.here:SetShown(zones)
  if zones then
    local q = (f.search:GetText() or ""):lower()
    local list = {}
    for _, z in ipairs(allZones()) do
      if q == "" or z.name:lower():find(q, 1, true) then list[#list + 1] = z end
    end
    f.scroll:SetContentHeight(#list * ROW_H)
    local first = math.floor(f.scroll:GetVerticalScroll() / ROW_H)
    local last = math.min(#list, first + math.ceil(f.scroll:GetHeight() / ROW_H) + 1)
    for i = first + 1, last do
      local z = list[i]
      local r = f.rows:Get()
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
      r:SetPoint("RIGHT", f.scroll.child, "RIGHT")
      r.id = z.id
      r.text:SetText(z.name)
      r.sel:SetShown(bstate.bg == "map" and bstate.m == z.id)
    end
    f.empty:SetShown(#list == 0)
    return
  end
  -- gallery of thumbnails
  local items = galleryItems(f.tab)
  local cols = math.max(1, math.floor((f.scroll:Width() + TILE_GAP) / (TILE_W + TILE_GAP)))
  local w = math.floor((f.scroll:Width() - (cols - 1) * TILE_GAP) / cols)
  local h = math.floor(w * TILE_H / TILE_W)
  local rows = math.ceil(#items / cols)
  f.scroll:SetContentHeight(rows * (h + TILE_GAP + 16))
  for i, it in ipairs(items) do
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    local t = f.tiles:Get()
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", col * (w + TILE_GAP), -row * (h + TILE_GAP + 16))
    t:SetSize(w, h)
    t.key = it.key
    ns.Scene.DrawBackdrop(t.tex, it.key, w, h)
    t.label:SetText(it.label)
    t.sel:SetShown(bstate.bg == it.key)
  end
  f.empty:SetShown(#items == 0)
end

local function setTab(tab)
  bannerPicker.tab = tab
  for k, t in pairs(bannerPicker.tabs) do t:SetSelected(k == tab) end
  bannerPicker.scroll:ScrollToTop()
  bannerList()
end

local function buildBannerPicker()
  local f = S.Dialog("TwittorcBannerPicker", 560, 610, L["Banner"])
  bannerPicker = f
  if not S.phone then f:SetFrameStrata("FULLSCREEN_DIALOG") end
  f.scene = ns.Scene.Create(f)
  f.scene:SetPoint("TOPLEFT", 20, -40)
  f.scene:SetSize(520, 130)
  f.zoneText = S.Text(f, "GameFontHighlightSmall", "muted")
  f.zoneText:SetPoint("TOPLEFT", f.scene, "BOTTOMLEFT", 2, -6)

  -- kind of banner
  f.tabs = {}
  local x = 20
  for _, def in ipairs({ { "map", L["Zone maps"] }, { "art", L["Illustrations"] }, { "tex", L["Textures"] } }) do
    local t = S.Tab(f, def[2], function() setTab(def[1]) end)
    t:SetPoint("TOPLEFT", x, -196)
    x = x + t:GetWidth() + 2
    f.tabs[def[1]] = t
  end
  local fl = S.Text(f, "GameFontNormal")
  fl:SetPoint("TOPRIGHT", -190, -202)
  fl:SetText(L["Filter"])
  f.flLabel = fl
  f.fl = S.Dropdown(f, 160, labeled(ns.Scene.FILTERS), function() return bstate.fl end, function(v)
    bstate.fl = v
    bannerPreview()
  end)
  f.fl:SetPoint("TOPRIGHT", -20, -198)
  local rule = S.Rule(f)
  rule:SetPoint("TOPLEFT", 20, -224); rule:SetPoint("TOPRIGHT", -20, -224)

  f.search = S.Edit(f, 300, true, 40)
  f.search:SetPoint("TOPLEFT", 26, -236)
  f.search:HookScript("OnTextChanged", function() f.scroll:ScrollToTop(); bannerList() end)
  f.here = S.Button(f, L["Use the zone I'm in"], 190, 22, function()
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if m then bstate.m = m; bstate.bg = "map"; bannerPreview(); bannerList() end
  end)
  f.here:SetPoint("TOPRIGHT", -20, -234)

  local box = S.Box(f, 0.9)
  box:SetPoint("TOPLEFT", 18, -264)
  box:SetPoint("BOTTOMRIGHT", -18, 52)
  f.scroll = S.Scroll(box)
  f.scroll:SetPoint("TOPLEFT", 8, -8)
  f.scroll:SetPoint("BOTTOMRIGHT", -6, 8)
  f.scroll.onScroll = function() if f.tab == "map" then bannerList() end end
  f.rows = S.Pool(function()
    local r = CreateFrame("Button", nil, f.scroll.child)
    r:SetHeight(ROW_H)
    r.text = S.Text(r, "GameFontHighlight")
    r.text:SetPoint("LEFT", 8, 0)
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints()
    r.sel:SetColorTexture(unpack(S.C.veil))
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.07)
    r:SetScript("OnClick", function(self)
      bstate.m = self.id
      bstate.bg = "map"
      bannerPreview(); bannerList()
    end)
    return r
  end)
  -- thumbnail: the art, a gold edge, its name under it
  f.tiles = S.Pool(function()
    local t = CreateFrame("Button", nil, f.scroll.child, "BackdropTemplate")
    t.tex = t:CreateTexture(nil, "ARTWORK")
    t.tex:SetPoint("TOPLEFT", 2, -2); t.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    t:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
    t:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    t.sel = t:CreateTexture(nil, "OVERLAY")
    t.sel:SetPoint("TOPLEFT", -3, 3); t.sel:SetPoint("BOTTOMRIGHT", 3, -3)
    t.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    t.sel:SetBlendMode("ADD")
    t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    t.label = S.Text(t, "GameFontHighlightSmall")
    t.label:SetPoint("TOP", t, "BOTTOM", 0, -2)
    t:SetScript("OnClick", function(self)
      bstate.bg = self.key
      bannerPreview(); bannerList()
    end)
    return t
  end)
  f.empty = S.Para(box, "GameFontDisable")
  f.empty:SetPoint("TOP", 0, -30)
  f.empty:SetWidth(400)
  f.empty:SetJustifyH("CENTER")
  f.empty:SetText(L["Nothing to show here."])

  f.use = S.Button(f, L["Use this banner"], 150, 24, function()
    S.Close(f)
    if f.onPick then f.onPick(bstate.m, bstate.bg, bstate.fl) end
  end)
  f.use:SetPoint("BOTTOMRIGHT", -20, 18)
  f.cancel = S.Button(f, CANCEL or "Cancel", 100, 24, function() S.Close(f) end)
  f.cancel:SetPoint("RIGHT", f.use, "LEFT", -8, 0)
  if S.phone then
    local w = f:GetWidth() - 28
    f.scene:SetPoint("TOPLEFT", 14, -54)
    f.scene:SetSize(w, 116)
    local list = { f.tabs.map, f.tabs.art, f.tabs.tex }
    for _, t in ipairs(list) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", 14, -196) end
    S.FitTabs(list, w)
    fl:ClearAllPoints()
    fl:SetPoint("TOPLEFT", 18, -238)
    f.fl:ClearAllPoints()
    f.fl:SetPoint("TOPRIGHT", -14, -233)
    rule:Hide()
    f.search:SetWidth(178)
    f.search:SetPoint("TOPLEFT", 14, -264)
    f.here:SetWidth(158); f.here.fitWidth = 146; f.here:SetHeight(28); f.here:SetText(L["Use the zone I'm in"])
    f.here:SetPoint("TOPRIGHT", -14, -265)
    box:SetPoint("TOPLEFT", 14, -302)
    box:SetPoint("BOTTOMRIGHT", -14, 72)
    f.empty:SetWidth(280)
    f.cancel:Hide()
    f.use:ClearAllPoints()
    f.use:SetSize(w, 34)
    f.use:SetPoint("BOTTOM", 0, 24)
    S.Primary(f.use)
  end
end

-- m: uiMapID (nil = zone of the last photo), bg: backdrop key, fl: filter key
function Profile.EditBanner(m, bg, fl, onPick)
  if not bannerPicker then buildBannerPicker() end
  bstate.m = m or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
  bstate.bg, bstate.fl = bg or "map", fl or "golden"
  bannerPicker.onPick = onPick
  bannerPicker.search:SetText("")
  bannerPicker.fl:Refresh()
  S.Open(bannerPicker, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
  bannerPreview()
  setTab(bstate.bg == "map" and "map" or (ns.Scene.ArtOf(bstate.bg) and "art" or "tex"))
end

-- text of a banner for the editor
local function bannerText(m, bg)
  if bg and bg ~= "map" then
    local a = ns.Scene.ArtOf(bg)
    if a then return a.label end
    for _, o in ipairs(ns.Scene.BACKDROPS) do if o[1] == bg then return L[o[2]] end end
  end
  return (m and m ~= 0 and ns.Scene.Place({ m = m })) or L["zone of your last photo"]
end

-- Edit profile ----------------------------------------------------------------------------------------
local editor
local function buildEditor()
  editor = S.Dialog("TwittorcProfileEditor", 520, 624, L["Edit profile"])
  -- profile picture
  editor.avatar = S.Avatar(editor, 52)
  editor.avatar:SetPoint("TOPLEFT", 22, -38)
  editor.avatar:EnableMouse(false)
  local avLabel = S.Text(editor, "GameFontNormal")
  avLabel:SetPoint("TOPLEFT", editor.avatar, "TOPRIGHT", 12, -6)
  avLabel:SetText(L["Profile picture"])
  editor.avChange = S.Button(editor, L["Change picture"], 150, 22, function()
    ns.AvatarPicker.Open(editor.av, function(av)
      editor.av = av
      local _, class = UnitClass("player")
      local _, race = UnitRace("player")
      editor.avatar:SetPicture(race, UnitSex("player"), class, av)
    end)
  end)
  editor.avChange:SetPoint("TOPLEFT", avLabel, "BOTTOMLEFT", -2, -6)

  -- profile name (the @handle does not change)
  local nameLabel = S.Text(editor, "GameFontNormal")
  nameLabel:SetPoint("TOPLEFT", 270, -44)
  nameLabel:SetText(L["Profile name"])
  editor.name = S.Edit(editor, 220, false, ns.MAX_DISPLAY_NAME)
  editor.name:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 6, -6)
  editor.nameHint = S.Text(editor, "GameFontDisableSmall")
  editor.nameHint:SetPoint("TOPLEFT", editor.name, "BOTTOMLEFT", -6, -4)
  editor.nameHint:SetWidth(230)
  editor.nameHint:SetJustifyH("LEFT")

  local bioLabel = S.Text(editor, "GameFontNormal")
  bioLabel:SetPoint("TOPLEFT", 22, -102)
  bioLabel:SetText(L["Bio"])
  editor.count = S.Text(editor, "GameFontDisableSmall")
  editor.count:SetPoint("TOPRIGHT", -22, -104)
  editor.bio = S.TextArea(editor, 640, function(text)
    local left = 160 - ns.Len(text)
    editor.count:SetText(tostring(left))
    editor.count:SetTextColor(unpack(left < 0 and S.C.bad or S.C.muted))
  end)
  editor.bio:SetPoint("TOPLEFT", 20, -120)
  editor.bio:SetPoint("TOPRIGHT", -20, -120)
  editor.bio:SetHeight(70)
  editor.bio.placeholder:SetText(L["Tell Azeroth who you are..."])

  local banLabel = S.Text(editor, "GameFontNormal")
  banLabel:SetPoint("TOPLEFT", 22, -204)
  banLabel:SetText(L["Banner"])
  editor.banText = S.Text(editor, "GameFontHighlightSmall", "muted")
  editor.banText:SetPoint("LEFT", banLabel, "RIGHT", 10, 0)
  editor.banHere = S.Button(editor, L["Change banner"], 170, 22, function()
    Profile.EditBanner(editor.ban ~= 0 and editor.ban or nil, editor.bbg, editor.bfl, function(m, bg, fl)
      editor.ban, editor.bbg, editor.bfl = m or 0, bg, fl
      editor.banText:SetText(bannerText(editor.ban, bg))
    end)
  end)
  editor.banHere:SetPoint("TOPRIGHT", -20, -200)

  editor.private = S.Check(editor, L["Private profile (details for friends and guild only)"])
  editor.private:SetPoint("TOPLEFT", 18, -232)

  local pinLabel = S.Text(editor, "GameFontNormal")
  pinLabel:SetPoint("TOPLEFT", 22, -268)
  pinLabel:SetText(L["Pinned achievements (up to 3)"])
  local list = S.Box(editor, 0.9)
  list:SetPoint("TOPLEFT", 18, -286)
  list:SetPoint("BOTTOMRIGHT", -18, 52)
  editor.scroll = S.Scroll(list)
  editor.scroll:SetPoint("TOPLEFT", 6, -6)
  editor.scroll:SetPoint("BOTTOMRIGHT", -6, 6)
  editor.rows = S.Pool(function()
    local r = S.Check(editor.scroll.child, "")
    if not S.phone then r:SetSize(24, 24) end
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20)
    r.icon:SetPoint("LEFT", r, "RIGHT", S.phone and 8 or 2, 0)
    S.SetFont(r.label, "GameFontHighlightSmall")
    r.label:ClearAllPoints()
    r.label:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.label:SetWidth(S.phone and 240 or 380)
    r:SetScript("OnClick", function(self)
      if self:GetChecked() then
        if #editor.pins >= 3 then self:SetChecked(false) return end
        table.insert(editor.pins, self.id)
      else
        for i, id in ipairs(editor.pins) do if id == self.id then table.remove(editor.pins, i) break end end
      end
    end)
    return r
  end)

  editor.save = S.Button(editor, SAVE or L["Save"], 120, 24, function()
    local bio = ns.CleanText(editor.bio.edit:GetText(), 640)
    if ns.Len(bio) > 160 then return end
    ns.db.bio = bio
    local name = ns.CleanText(editor.name:GetText(), 96):gsub("%s+", " ")
    if ns.Len(name) > ns.MAX_DISPLAY_NAME then return end
    -- empty, or the character name itself: back to the character name
    ns.db.displayName = (name ~= "" and name ~= ns.NameOnly(ns.Me())) and name or nil
    ns.db.banner = editor.ban or 0
    ns.db.bannerBg = editor.bbg ~= "map" and editor.bbg or nil
    ns.db.bannerFilter = editor.bfl ~= "golden" and editor.bfl or nil
    ns.db.avatar = editor.av
    ns.db.privateProfile = editor.private:GetChecked() and true or false
    ns.db.pins = editor.pins
    Identity.Publish()
    S.Close(editor)
    UI.Refresh(true)
  end)
  editor.save:SetPoint("BOTTOMRIGHT", -20, 18)
  editor.cancel = S.Button(editor, CANCEL or "Cancel", 100, 24, function() S.Close(editor) end)
  editor.cancel:SetPoint("RIGHT", editor.save, "LEFT", -8, 0)
  if S.phone then
    local w = editor:GetWidth() - 28
    editor.avatar:SetPoint("TOPLEFT", 16, -56)
    nameLabel:ClearAllPoints()
    nameLabel:SetPoint("TOPLEFT", 18, -122)
    editor.name:SetWidth(w)
    editor.name:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", -4, -6)
    editor.nameHint:SetPoint("TOPLEFT", editor.name, "BOTTOMLEFT", 4, -4)
    editor.nameHint:SetWidth(w)
    bioLabel:SetPoint("TOPLEFT", 18, -196)
    editor.count:SetPoint("TOPRIGHT", -18, -198)
    editor.bio:SetPoint("TOPLEFT", 14, -214)
    editor.bio:SetPoint("TOPRIGHT", -14, -214)
    banLabel:SetPoint("TOPLEFT", 18, -296)
    editor.banHere:SetPoint("TOPRIGHT", -14, -292)
    editor.banText:SetPoint("RIGHT", editor.banHere, "LEFT", -8, 0)
    editor.private:SetPoint("TOPLEFT", 16, -326)
    editor.private.label:SetWordWrap(true)
    editor.private.label:SetWidth(w - 50)
    editor.private:SetHitRectInsets(0, -(w - 40), 0, 0)
    pinLabel:SetPoint("TOPLEFT", 18, -364)
    list:SetPoint("TOPLEFT", 14, -382)
    list:SetPoint("BOTTOMRIGHT", -14, 72)
    editor.cancel:Hide()
    editor.save:ClearAllPoints()
    editor.save:SetSize(w, 34)
    editor.save:SetPoint("BOTTOM", 0, 24)
    S.Primary(editor.save)
  end
end

function Profile.Edit()
  if not editor then buildEditor() end
  editor.bio.edit:SetText(ns.db.bio or "")
  editor.name:SetText(ns.db.displayName or ns.NameOnly(ns.Me()))
  editor.nameHint:SetText(string.format(L["Your handle stays %s."], ns.Handle(ns.Me())))
  editor.av = ns.db.avatar
  editor.avatar:SetName(ns.Me())
  editor.ban, editor.bbg, editor.bfl = ns.db.banner, ns.db.bannerBg or "map", ns.db.bannerFilter or "golden"
  editor.banText:SetText(bannerText(editor.ban, editor.bbg))
  editor.private:SetChecked(ns.db.privateProfile)
  editor.pins = {}
  for _, id in ipairs(ns.db.pins) do editor.pins[#editor.pins + 1] = id end
  editor.rows:ReleaseAll()
  local y = 0
  local pinned = {}
  for _, id in ipairs(editor.pins) do pinned[id] = true end
  for i, a in ipairs(Identity.Completed()) do
    if i > 200 then break end
    local r = editor.rows:Get()
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, y)
    r.id = a.id
    r.icon:SetTexture(a.icon)
    r.label:SetText(a.name .. (a.points > 0 and ("  |cffffd100" .. a.points .. "|r") or ""))
    r:SetChecked(pinned[a.id] or false)
    y = y - 26
  end
  editor.scroll:SetContentHeight(-y)
  S.Open(editor, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
end
