-- Twittorc (Forever): the main window. Default theme: the phone of UI/PhoneShell.lua. Forever theme:
-- portrait window of the game, side tabs of the quest log on
-- its right edge, search and "Shout!" in the row under the title, pages in the dark box, and a right
-- column (trends, who to follow) on the feed pages.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store = ns.Store

local UI = {}
ns.UI = UI

local pages, order = {}, {}
local frame, current, history = nil, nil, {}
local SIDE_W = 236
local P = ns.Phone

-- pages: { id, icon, label, sidebar, Build(page, container), Show(page, arg), Refresh(page) }
function UI.Register(page)
  pages[page.id] = page
  if page.icon then order[#order + 1] = page end
end

-- Feed list (shared by every page that shows posts) --------------------------------------------------
local FeedList = {}
ns.FeedList = FeedList
local PAGE_SIZE = 25

function FeedList.Create(container, emptyText)
  local fl = { shown = PAGE_SIZE }
  fl.scroll = S.Scroll(container)
  fl.scroll:SetAllPoints()
  local child = fl.scroll.child
  fl.cards = S.Pool(function() return ns.PostCard.Create(child) end)
  fl.header = nil -- optional frame drawn above the cards (set by the page)
  fl.empty = S.Para(child, "GameFontDisable")
  fl.empty:SetJustifyH("CENTER")
  fl.empty:SetText(emptyText or L["Nothing here yet."])
  function fl:SetEmptyText(text) self.empty:SetText(text) end
  fl.more = S.Button(child, L["Show more"], 140, 24, function()
    fl.shown = fl.shown + PAGE_SIZE
    fl:Render(true)
  end)

  -- a new width: cards laid out again (next frame, once)
  fl.scroll:HookScript("OnSizeChanged", function()
    if fl.resizePending or not fl.list then return end
    fl.resizePending = true
    C_Timer.After(0, function() fl.resizePending = false; fl:Render(true) end)
  end)

  function fl:SetPosts(list, keepScroll)
    self.list = list
    if not keepScroll then self.shown = PAGE_SIZE end
    self:Render(keepScroll)
  end

  function fl:Render(keepScroll)
    local width = self.scroll:Width()
    if width < 50 then width = container:GetWidth() - 10 end
    local y = 0
    if self.header and self.header:IsShown() then
      self.header:ClearAllPoints()
      self.header:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
      self.header:SetWidth(width)
      y = y - self.header:GetHeight() - 6
    end
    self.cards:ReleaseAll()
    local list = self.list or {}
    local n = math.min(#list, self.shown)
    for i = 1, n do
      local c = self.cards:Get()
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
      local h = c:Set(list[i], width, self.cardOpts)
      y = y - h - (S.phone and 10 or 6)
      -- a page just opened: the first cards show up one after the other
      P.Stop(c, "in")
      c:SetAlpha(1)
      if S.phone and not keepScroll and i <= 6 then
        local wait, dur = i * 0.05, 0.28
        P.Tween(c, "in", wait + dur, function(k) c:SetAlpha(math.max(0, (k * (wait + dur) - wait) / dur)) end, "linear")
      end
    end
    self.empty:ClearAllPoints()
    if #list == 0 then
      self.empty:SetPoint("TOP", child, "TOP", 0, y - 30)
      self.empty:SetWidth(width - 40)
      self.empty:Show()
      y = y - 90
    else
      self.empty:Hide()
    end
    self.more:ClearAllPoints()
    if #list > n then
      self.more:SetPoint("TOP", child, "TOP", 0, y - 6)
      self.more:Show()
      y = y - 40
    else
      self.more:Hide()
    end
    self.scroll:SetContentHeight(-y + 10)
    if not keepScroll then self.scroll:ScrollToTop() end
  end
  return fl
end

-- what a player should not see (blocked, muted, hidden, or a private audience they are not in)
function UI.Visible(p)
  local g = ns.global
  if g.blocked[p.by] or g.muted[p.by] or g.hidden[p.id] then return false end
  if p.k == "r" and p.rp then
    local o = Store.Post(p.rp)
    if not o or g.blocked[o.by] or g.muted[o.by] or g.hidden[o.id] then return false end
  end
  if p.k == "s" and not Store.StoryAlive(p) then return false end
  if g.wordFilter and p.x and ns.ProfanityFilter and ns.ProfanityFilter(p.x) then return false end
  return true
end

-- Right column ----------------------------------------------------------------------------------------
local function trending(hours, n)
  local since = ns.now() - hours * 3600
  local list = {}
  for tag, ids in pairs(Store.AllTags()) do
    local c = 0
    for _, id in ipairs(ids) do
      local p = Store.Post(id)
      if p and (p.t or 0) > since then c = c + 1 end
    end
    if c > 0 then list[#list + 1] = { tag = tag, n = c } end
  end
  table.sort(list, function(a, b) return a.n > b.n end)
  for i = #list, n + 1, -1 do list[i] = nil end
  return list
end
UI.Trending = trending

-- players to follow: friends and guildmates with the addon first, then the most active authors
function UI.Suggestions(n)
  local me = ns.Me()
  local following = Store.Following(me)
  local score = {}
  local since = ns.now() - 3 * 86400
  for name, ids in pairs(Store.Authors()) do
    if name ~= me and not following[name] and not ns.global.blocked[name] then
      local s = 0
      for _, id in ipairs(ids) do
        local p = Store.Post(id)
        if p and (p.t or 0) > since then s = s + 1 + Store.GratzCount(id) * 0.5 end
      end
      if s > 0 then score[name] = s end
    end
  end
  for _, f in ipairs(ns.Net.OnlineFriends()) do
    if ns.Net.IsPeer(f.full) and not following[f.full] then score[f.full] = (score[f.full] or 0) + 50 end
  end
  if ns.GuildMembers then
    for _, m in ipairs(ns.GuildMembers()) do
      if m.peer and not following[m.full] and m.full ~= me then score[m.full] = (score[m.full] or 0) + 20 end
    end
  end
  local list = {}
  for name, s in pairs(score) do list[#list + 1] = { name = name, s = s } end
  table.sort(list, function(a, b) return a.s > b.s end)
  for i = #list, n + 1, -1 do list[i] = nil end
  return list
end

function UI.BuildSidebar(parent)
  local side = CreateFrame("Frame", nil, parent)
  side.trends = S.Panel(side)
  side.trends:SetPoint("TOPLEFT", 0, 0)
  side.trends:SetPoint("TOPRIGHT", 0, 0)
  side.trends.title = S.Text(side.trends, "GameFontNormal")
  side.trends.title:SetPoint("TOPLEFT", 14, -12)
  side.trends.title:SetText(L["Trending in Azeroth"])
  side.trends.rows = {}
  for i = 1, 6 do
    local r = CreateFrame("Button", nil, side.trends)
    r:SetHeight(30)
    r:SetPoint("TOPLEFT", 10, -32 - (i - 1) * 32)
    r:SetPoint("TOPRIGHT", -10, -32 - (i - 1) * 32)
    r.rank = S.Text(r, "GameFontDisableSmall")
    r.rank:SetPoint("TOPLEFT", 4, -2)
    r.tag = S.Text(r, "GameFontHighlight")
    r.tag:SetPoint("TOPLEFT", 4, -13)
    r.tag:SetPoint("RIGHT", -4, 0)
    S.Hover(r, 12)
    r:SetScript("OnClick", function(self) if self.value then UI.Search(self.value) end end)
    side.trends.rows[i] = r
  end
  side.trends.empty = S.Para(side.trends, "GameFontDisableSmall")
  side.trends.empty:SetPoint("TOPLEFT", 14, -36)
  side.trends.empty:SetPoint("RIGHT", -14, 0)
  side.trends.empty:SetText(L["No trend yet. Start one with a #tag!"])

  side.who = S.Panel(side)
  side.who:SetPoint("TOPLEFT", side.trends, "BOTTOMLEFT", 0, -8)
  side.who:SetPoint("TOPRIGHT", side.trends, "BOTTOMRIGHT", 0, -8)
  side.who.title = S.Text(side.who, "GameFontNormal")
  side.who.title:SetPoint("TOPLEFT", 14, -12)
  side.who.title:SetText(L["Who to follow"])
  side.who.rows = {}
  for i = 1, 4 do
    local r = CreateFrame("Button", nil, side.who)
    r:SetHeight(36)
    r:SetPoint("TOPLEFT", 10, -32 - (i - 1) * 38)
    r:SetPoint("TOPRIGHT", -10, -32 - (i - 1) * 38)
    r.avatar = S.Avatar(r, 30)
    r.avatar:SetPoint("LEFT", 2, 0)
    r.avatar:EnableMouse(false)
    r.name = S.Text(r, "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r.avatar, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", -64, 0)
    r.follow = S.Button(r, L["Follow"], 60, 20, function(self)
      ns.Posts.Follow(self:GetParent().value, true)
    end)
    S.Primary(r.follow)
    r.follow:SetPoint("RIGHT", 0, 0)
    S.Hover(r, 12)
    r:SetScript("OnClick", function(self) UI.OpenProfile(self.value) end)
    side.who.rows[i] = r
  end
  side.who.empty = S.Para(side.who, "GameFontDisableSmall")
  side.who.empty:SetPoint("TOPLEFT", 14, -36)
  side.who.empty:SetPoint("RIGHT", -14, 0)
  side.who.empty:SetText(L["Players you may know will show up here."])

  side.online = S.Text(side, "GameFontDisableSmall")
  side.online:SetPoint("TOPLEFT", side.who, "BOTTOMLEFT", 10, -8)
  side.online:SetPoint("RIGHT", -10, 0)
  side.online:SetWordWrap(true)

  function side:Refresh()
    local tr = trending(24, 6)
    if #tr < 3 then tr = trending(24 * 7, 6) end
    for i, r in ipairs(self.trends.rows) do
      local t = tr[i]
      if t then
        r.value = t.tag
        r.rank:SetText(string.format(L["%d. Trending"], i) .. " · " .. string.format(L["%s shouts"], ns.Count(t.n)))
        r.tag:SetText(t.tag)
        r:Show()
      else
        r:Hide()
      end
    end
    self.trends.empty:SetShown(#tr == 0)
    self.trends:SetHeight(math.max(1, #tr) * 32 + 44)
    local sg = UI.Suggestions(4)
    for i, r in ipairs(self.who.rows) do
      local s = sg[i]
      if s then
        r.value = s.name
        r.avatar:SetName(s.name)
        r.name:SetText(ns.ColoredName(s.name, (ns.Identity.Look(s.name))))
        r:Show()
      else
        r:Hide()
      end
    end
    self.who.empty:SetShown(#sg == 0)
    self.who:SetHeight(math.max(1, #sg) * 38 + 44)
    local online, t = 0, ns.now()
    for _, p in pairs(ns.global.peers) do if type(p) == "table" and t - (p.t or 0) < 1800 then online = online + 1 end end
    self.online:SetText(string.format(L["%d players with Twittorc seen in the last 30 min"], online)
      .. "\n" .. (ns.Net.ChannelId() and L["Realm feed: connected"] or L["Realm feed: off"]))
  end
  return side
end

-- Window ----------------------------------------------------------------------------------------------
local function savePos(f)
  local p, _, rp, x, y = f:GetPoint(1)
  ns.global.window = { p = p, rp = rp, x = x, y = y, w = f:GetWidth(), h = f:GetHeight() }
end

-- theme choice: phone, or the game's own windows
function UI.ThemeDropdown(parent, width)
  return S.Dropdown(parent, width, { { "default", L["Default"] }, { "forever", "Forever" } },
    function() return ns.global.theme == "forever" and "forever" or "default" end,
    function(v)
      if v == ns.global.theme then return end
      ns.global.theme = v
      S.Confirm(L["The theme changes after reloading the interface. Reload now?"], ReloadUI)
    end, L["Theme"])
end

local function create()
  if S.phone then
    frame = P.Build("TwittorcFrame", pages)
    frame.search.Instructions:SetText(L["Search players, #tags, words"])
    frame.search:SetScript("OnEnterPressed", function(self)
      self:ClearFocus()
      UI.Open("explore", self:GetText())
    end)
    return
  end
  frame = S.Window("TwittorcFrame", 960, 660, ns.TITLE .. "  |cffd0d0d0v" .. ns.VERSION .. "|r")
  local w = ns.global.window
  if w and w.w then
    frame:SetSize(w.w, w.h)
    frame:ClearAllPoints()
    frame:SetPoint(w.p or "CENTER", UIParent, w.rp or "CENTER", w.x or 0, w.y or 0)
  end
  S.Draggable(frame, { frame.dragStrip, frame.titleBar }, savePos)
  S.Resizable(frame, 820, 540, 1600, 1200, function(f) savePos(f); UI.Refresh(true) end)

  -- title row: back, search | shout, language, bug
  local bar = frame.titleBar
  frame.back = S.IconButton(bar, 22, "Interface\\Icons\\misc_arrowleft", L["Back"], function() UI.Back() end)
  frame.back:SetPoint("LEFT", 6, -2)
  frame.back.icon:SetTexCoord(0, 1, 0, 1)
  frame.search = S.Edit(bar, 230, true, 60)
  frame.search:SetPoint("LEFT", frame.back, "RIGHT", 12, 0)
  frame.search:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    UI.Search(self:GetText())
  end)
  if frame.search.Instructions then frame.search.Instructions:SetText(L["Search players, #tags, words"]) end

  frame.bug = S.Button(bar, L["Bug"], 50, 22, function()
    S.CopyPopup(L["Report a bug or share an idea on our Discord (Ctrl+C to copy):"], ns.DISCORD)
  end)
  frame.bug:SetPoint("RIGHT", frame.corner, "RIGHT", -4, -2)
  frame.shout = S.Button(bar, "+ " .. L["Shout!"], 120, 24, function() ns.Composer.Open() end)
  frame.shout:SetPoint("RIGHT", frame.bug, "LEFT", -8, 0)
  frame.photo = S.IconButton(bar, 24, "Interface\\Icons\\INV_Misc_Spyglass_02", L["Photo studio"], function()
    ns.PhotoStudio.Open()
  end)
  frame.photo:SetPoint("RIGHT", frame.shout, "LEFT", -8, 0)
  frame.theme = UI.ThemeDropdown(bar, 104)
  frame.theme:SetPoint("RIGHT", frame.photo, "LEFT", -10, 0)

  -- content
  local inset = frame.inset
  frame.side = UI.BuildSidebar(inset)
  frame.side:SetPoint("TOPRIGHT", -10, -10)
  frame.side:SetPoint("BOTTOMRIGHT", -10, 10)
  frame.side:SetWidth(SIDE_W)
  frame.main = CreateFrame("Frame", nil, inset)
  frame.main:SetPoint("TOPLEFT", 10, -10)
  frame.main:SetPoint("BOTTOMRIGHT", -10, 10)

  -- side tabs on the right edge (the quest log's)
  frame.tabs = {}
  for i, page in ipairs(order) do
    local t = S.SideTab(frame, page.icon, page.label(), function() history = {}; UI.Open(page.id) end)
    t:SetPoint("TOPLEFT", frame, "TOPRIGHT", -2, -40 - (i - 1) * 58)
    t.pageId = page.id
    frame.tabs[page.id] = t
  end
  if ns.Notifications then UI.SetBadge("notifs", ns.Notifications.Unread()) end

  frame:HookScript("OnShow", function() UI.Refresh() end)
  frame:HookScript("OnSizeChanged", function()
    if frame.sizeTimer then return end
    frame.sizeTimer = C_Timer.NewTimer(0.05, function() frame.sizeTimer = nil; UI.Refresh(true) end)
  end)
end

local function ensure() if not frame then create() end return frame end
UI.Ensure = ensure
function UI.Frame() return frame end

-- the phone: the page slides in from its side. how: "push" (deeper), "pop" (back), else by the order of the tabs
local function openPhone(page, arg, remember, how)
  local prev = current
  if not page.container then
    page.container = CreateFrame("Frame", nil, frame.main)
    frame.Put(page.container, 0)
    page:Build(page.container)
  end
  current, page.arg = page, arg
  if not frame:IsShown() then
    how = nil
    S.Open(frame)
  elseif remember then how = "push"
  elseif not how and prev and prev ~= page then
    local a, b = 99, 99
    for i, p in ipairs(order) do if p == prev then a = i end; if p == page then b = i end end
    how = b < a and "left" or "right"
  end
  frame.back:SetShown(#history > 0)
  frame.head.me:SetShown(#history == 0)
  frame.Go(prev, page, how, function() page:Show(arg) end)
end

-- a page of the tab bar or of the side menu: starts a new history
function UI.OpenTab(id, arg)
  history = {}
  UI.Open(id, arg)
end
function UI.EnsurePage()
  if current then UI.Refresh(true) else UI.Open("home") end
end

-- opens a page (arg: what to show in it); remember: keep the current page in the back history
function UI.Open(id, arg, remember, how)
  ensure()
  local page = pages[id]
  if not page then return end
  if remember and current then history[#history + 1] = { id = current.id, arg = current.arg } end
  if S.phone then return openPhone(page, arg, remember, how) end
  if current and current ~= page and current.container then current.container:Hide() end
  if not page.container then
    page.container = CreateFrame("Frame", nil, frame.main)
    page:Build(page.container)
  end
  current = page
  page.arg = arg
  page.container:ClearAllPoints()
  page.container:SetPoint("TOPLEFT", frame.main, "TOPLEFT", 0, 0)
  page.container:SetPoint("BOTTOMRIGHT", frame.main, "BOTTOMRIGHT", page.sidebar and -(SIDE_W + 10) or 0, 0)
  page.container:Show()
  frame.side:SetShown(page.sidebar and true or false)
  for pid, t in pairs(frame.tabs) do t:SetSelected(pid == (page.tab or id)) end
  frame.back:SetShown(#history > 0)
  if not frame:IsShown() then S.Open(frame) end
  page:Show(arg)
  if page.sidebar then frame.side:Refresh() end
end

function UI.CanGoBack() return #history > 0 end
function UI.Back()
  local h = table.remove(history)
  if h then UI.Open(h.id, h.arg, nil, "pop") else UI.Open("home") end
end

function UI.Toggle()
  ensure()
  if frame:IsShown() then S.Close(frame) return end
  UI.Open(current and current.id or "home", current and current.arg)
end

function UI.OpenProfile(name)
  if not name then return end
  UI.Open("profile", name, true)
end
function UI.OpenPost(id, reply)
  if not id then return end
  UI.Open("post", { id = id, reply = reply }, true)
end
function UI.Search(text)
  ensure()
  frame.search:SetText(text or "")
  UI.Open("explore", text, true)
end

-- redraws the current page (keeps its scroll); soon: after a short delay, merging bursts
local pendingRefresh
function UI.Refresh(now)
  if not frame or not frame:IsShown() or not current then return end
  if not now then
    if pendingRefresh then return end
    pendingRefresh = C_Timer.NewTimer(0.4, function() pendingRefresh = nil; UI.Refresh(true) end)
    return
  end
  if current.Refresh then current:Refresh() else current:Show(current.arg) end
  if current.sidebar and frame.side then frame.side:Refresh() end
end

function UI.SetBadge(id, n)
  if frame and frame.tabs[id] then frame.tabs[id]:SetBadge(n) end
end

ns.On("RECORD", function() UI.Refresh() end)
ns.On("POSTED", function() UI.Refresh() end)
ns.On("FOLLOW_CHANGED", function() UI.Refresh() end)

-- Post detail page (thread) ------------------------------------------------------------------------
UI.Register({
  id = "post", tab = "home", sidebar = true,
  label = function() return L["Shouts"] end,
  Build = function(self, c)
    self.list = FeedList.Create(c, L["This post is not here (deleted, or not received yet)."])
    self.header = CreateFrame("Frame", nil, self.list.scroll.child)
    self.list.header = self.header
    self.card = ns.PostCard.Create(self.header)
    self.card:SetPoint("TOPLEFT")
    self.replyBtn = S.Button(self.header, L["Reply"], 110, 24, function()
      if self.postId then ns.Composer.Open({ re = self.postId }) end
    end)
    S.Primary(self.replyBtn)
    self.rule = S.Rule(self.header)
    self.title = S.Text(self.header, "GameFontNormal")
    self.list.cardOpts = { compact = true, detail = true }
  end,
  Show = function(self, arg)
    self.postId = arg and arg.id
    self:Refresh(true)
    if arg and arg.reply and self.postId then
      arg.reply = nil
      ns.Composer.Open({ re = self.postId })
    end
  end,
  Refresh = function(self, fresh)
    local p = self.postId and Store.Post(self.postId)
    if not p then
      self.header:Hide()
      self.list:SetEmptyText(L["This post is not here (deleted, or not received yet)."])
      self.list:SetPosts({})
      return
    end
    -- the post is here: an empty list only means nobody answered yet
    self.list:SetEmptyText(L["No comment yet. Be the first to reply!"])
    local orig = ns.Posts.Original(p) or p
    if orig ~= p then self.postId = orig.id end
    local width = self.list.scroll:Width()
    local h = self.card:Set(orig, width, { detail = true })
    self.replyBtn:ClearAllPoints()
    self.replyBtn:SetPoint("TOPRIGHT", self.header, "TOPRIGHT", 0, -h - 8)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", self.header, "TOPLEFT", 4, -h - 12)
    local replies = {}
    for _, r in ipairs(Store.Replies(orig.id)) do if UI.Visible(r) then replies[#replies + 1] = r end end
    self.title:SetText(string.format(L["%d comments"], #replies))
    self.rule:ClearAllPoints()
    self.rule:SetPoint("TOPLEFT", self.header, "TOPLEFT", 0, -h - 38)
    self.rule:SetPoint("TOPRIGHT", self.header, "TOPRIGHT", 0, -h - 38)
    self.header:SetHeight(h + 42)
    self.header:Show()
    self.list:SetPosts(replies, not fresh)
  end,
})
