-- Twittorc (Forever): the handset of the default theme. Frame, status bar with its island (which grows to
-- announce news), header, tab bar, side menu, sheets layer; the app opens from the minimap button and goes
-- back into it, pages slide over one another. UI/MainWindow.lua builds it and tells it which page to show.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local P = ns.Phone

local W, H, B = P.W, P.H, P.BEZEL
local K = P.K
local TABS = { "home", "explore", "+", "notifs", "friends" }
local GLYPH = { home = "home", explore = "search", notifs = "bell", friends = "users" }

local function lerp(a, b, k) return a + (b - a) * k end

local function layer(parent, level)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  f:SetFrameLevel(level)
  return f
end

-- Status bar ------------------------------------------------------------------------------------------
local function buildStatus(f, base)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", B, -B); bar:SetPoint("TOPRIGHT", -B, -B)
  bar:SetHeight(P.STATUS)
  bar:SetFrameLevel(base + 860)
  bar.clock = S.Text(bar, "GameFontNormal")
  bar.clock:SetPoint("CENTER", bar, "LEFT", 62, -3)
  -- network: 1 bar = alone, 2 = guild or group, 3 = realm feed, 4 = realm feed and players met lately
  local sig = CreateFrame("Frame", nil, bar)
  sig:SetSize(20, 14)
  sig:SetPoint("CENTER", bar, "RIGHT", -76, -3)
  sig:EnableMouse(true)
  sig.bars = {}
  for i = 1, 4 do
    local t = sig:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(1, 1, 1)
    t:SetSize(3, 2 + i * 2.4)
    t:SetPoint("BOTTOMLEFT", (i - 1) * 4.6, 1)
    sig.bars[i] = t
  end
  S.Tooltip(sig, L["Network"], function()
    return string.format(L["%d players with Twittorc seen in the last 30 min"], sig.online or 0) .. "\n"
      .. (ns.Net.ChannelId() and L["Realm feed: connected"] or L["Realm feed: off"])
  end)
  local bat = P.Glyph(bar, "battery", 26, K.text)
  bat:SetPoint("LEFT", sig, "RIGHT", 3, 0)
  -- closes the phone: a small cross in the corner, faint until the mouse is over it
  local x = CreateFrame("Button", nil, bar)
  x:SetSize(22, 22)
  x:SetPoint("CENTER", bar, "RIGHT", -20, -3)
  local disc = P.Round(x, 11, { 1, 1, 1, 0 })
  local cross = P.Glyph(x, "close", 13, K.text)
  cross:SetPoint("CENTER")
  cross:SetAlpha(0.5)
  local function over(on)
    local a = cross:GetAlpha()
    P.Tween(x, "over", 0.15, function(k) cross:SetAlpha(lerp(a, on and 1 or 0.5, k)) end)
    disc:To({ 1, 1, 1, on and 0.14 or 0 })
  end
  x:SetScript("OnClick", function() S.Close(f) end)
  S.Tooltip(x, CLOSE or "Close")
  x:HookScript("OnEnter", function() over(true) end)
  x:HookScript("OnLeave", function() over(false) end)
  function bar:Refresh()
    local h, m = GetGameTime()
    self.clock:SetText(string.format("%02d:%02d", h or 0, m or 0))
    local n, t = 0, ns.now()
    for _, p in pairs(ns.global.peers) do if type(p) == "table" and t - (p.t or 0) < 1800 then n = n + 1 end end
    sig.online = n
    local level = ns.Net.ChannelId() and (n > 0 and 4 or 3) or (IsInGuild() or IsInGroup()) and 2 or 1
    for i, b in ipairs(sig.bars) do b:SetAlpha(i <= level and 1 or 0.28) end
  end
  return bar
end

-- The island: black pill at the top; grows with a glyph and a line of text, then shrinks back
local function buildIsland(f, base)
  local w0, h0 = 96, 24
  local isl = CreateFrame("Button", nil, f)
  isl:SetSize(w0, h0)
  isl:SetPoint("TOP", 0, -B - 5)
  isl:SetFrameLevel(base + 870)
  P.Round(isl, 12, { 0, 0, 0 })
  local lens = isl:CreateTexture(nil, "ARTWORK")
  lens:SetTexture(P.DIR .. "round32")
  lens:SetSize(8, 8)
  lens:SetPoint("RIGHT", -8, 0)
  lens:SetVertexColor(0.09, 0.13, 0.32)
  local body = CreateFrame("Frame", nil, isl)
  body:SetAllPoints()
  body.glyph = P.Glyph(body, "bell", 18, K.gold)
  body.glyph:SetPoint("LEFT", 12, 0)
  body.text = S.Text(body, "GameFontHighlight")
  body.text:SetPoint("LEFT", 38, 0)
  body.text:SetPoint("RIGHT", -14, 0)
  body:Hide()
  isl:EnableMouse(false)
  local serial = 0
  local function size(k)
    isl.k = k
    isl:SetSize(lerp(w0, W - 28, k), lerp(h0, 36, k))
  end
  function isl:Say(glyph, text, onClick)
    if not f:IsVisible() then return end
    serial = serial + 1
    local mine = serial
    P.SetGlyph(body.glyph, glyph)
    body.text:SetText(text)
    self.go = onClick
    self:EnableMouse(onClick ~= nil)
    local from = self.k or 0
    lens:Hide()
    body:Show()
    body:SetAlpha(0)
    P.Tween(self, "size", 0.38, function(k) size(lerp(from, 1, k)); body:SetAlpha(math.max(0, math.min(1, k * 2 - 1))) end, "back")
    P.Pop(body.glyph, 18, 1.5)
    C_Timer.After(3.2, function() if mine == serial then self:Rest() end end)
  end
  function isl:Rest()
    local from = self.k or 0
    self:EnableMouse(false)
    P.Tween(self, "size", 0.3, function(k) size(from * (1 - k)); body:SetAlpha(1 - math.min(1, k * 2.5)) end, "inOut", function()
      body:Hide()
      lens:Show()
    end)
  end
  isl:SetScript("OnClick", function(self) if self.go then self.go() end; self:Rest() end)
  return isl
end

-- Tab bar ---------------------------------------------------------------------------------------------
local function buildTabs(f, content, pages)
  local bar = CreateFrame("Frame", nil, content)
  bar:SetPoint("BOTTOMLEFT"); bar:SetPoint("BOTTOMRIGHT")
  bar:SetHeight(P.TABS)
  bar:SetFrameLevel(content:GetFrameLevel() + 40)
  bar:EnableMouse(true)
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(K.panel[1], K.panel[2], K.panel[3], 1)
  local rule = S.Rule(bar)
  rule:SetPoint("TOPLEFT"); rule:SetPoint("TOPRIGHT")
  -- light over the chosen tab, glides from one to the other
  local mark = CreateFrame("Frame", nil, bar)
  mark:SetSize(30, 3)
  P.Round(mark, 1.5, K.gold)
  local halo = mark:CreateTexture(nil, "BACKGROUND", nil, -1)
  halo:SetTexture(P.DIR .. "glow")
  halo:SetVertexColor(K.gold[1], K.gold[2], K.gold[3], 0.28)
  halo:SetSize(84, 46)
  halo:SetPoint("CENTER", mark, "CENTER", 0, 0)
  halo:SetTexCoord(0, 1, 0.5, 1)
  halo:SetPoint("CENTER", 0, -22)
  mark:Hide()

  local tabs, w = {}, W / #TABS
  for i, id in ipairs(TABS) do
    local x = (i - 0.5) * w
    if id == "+" then
      local b = CreateFrame("Button", nil, bar)
      b:SetSize(42, 42)
      b:SetPoint("CENTER", bar, "TOPLEFT", x, -26)
      local glow = b:CreateTexture(nil, "BACKGROUND", nil, -2)
      glow:SetTexture(P.DIR .. "glow")
      glow:SetVertexColor(K.gold[1], K.gold[2], K.gold[3])
      glow:SetPoint("CENTER")
      glow:SetSize(84, 84)
      glow:SetAlpha(0.22)
      b.fill = P.Round(b, 21, K.gold)
      b.icon = P.Glyph(b, "plus", 24, K.ink)
      b.icon:SetPoint("CENTER")
      b:SetScript("OnEnter", function() b.fill:To(K.goldHover); P.Tween(b, "g", 0.2, function(k) glow:SetAlpha(0.22 + 0.3 * k) end) end)
      b:SetScript("OnLeave", function() b.fill:To(K.gold); P.Tween(b, "g", 0.3, function(k) glow:SetAlpha(0.52 - 0.3 * k) end) end)
      b:SetScript("OnMouseDown", function() b.fill:To(K.goldPress, 1, 0.05); P.Pop(b.icon, 24, 0.75) end)
      b:SetScript("OnMouseUp", function() b.fill:To(K.gold) end)
      b:SetScript("OnClick", function() ns.Composer.Open() end)
      S.Tooltip(b, L["New shout"])
      bar.shout = b
    else
      local t = CreateFrame("Button", nil, bar)
      t:SetSize(w, 50)
      t:SetPoint("TOPLEFT", x - w / 2, 0)
      t.icon = P.Glyph(t, GLYPH[id], 23, K.muted)
      t.icon:SetPoint("CENTER", 0, 5)
      t.text = S.Text(t, "TabLabel")
      t.text:SetPoint("BOTTOM", 0, 2)
      t.text:SetText(pages[id].label())
      if t.text:GetStringWidth() > w - 2 then t.text:SetWidth(w - 2) end
      -- unread counter
      t.badge = CreateFrame("Frame", nil, t)
      t.badge:SetSize(17, 17)
      t.badge:SetPoint("CENTER", t.icon, "TOPRIGHT", 1, -3)
      P.Round(t.badge, 8.5, K.red)
      t.badge.text = S.Text(t.badge, "TabLabel", "text")
      t.badge.text:SetPoint("CENTER", 0, 0)
      t.badge:Hide()
      function t:SetBadge(n)
        n = n or 0
        self.badge.text:SetText(n > 99 and "99" or n)
        if n > (self.n or 0) and self:IsVisible() then
          P.Tween(self.badge, "drop", 0.45, function(k) self.badge:SetPoint("CENTER", self.icon, "TOPRIGHT", 1, -3 + 12 * (1 - k)) end, "back")
        end
        self.n = n
        self.badge:SetShown(n > 0)
      end
      function t:SetSelected(on)
        self.on = on
        local c = on and K.gold or self.over and K.text or K.muted
        self.icon:SetVertexColor(unpack(c))
        self.text:SetTextColor(unpack(c))
        if not on then return end
        if mark:IsShown() then
          local from = mark.x
          P.Tween(mark, "x", 0.28, function(k)
            mark.x = lerp(from, x, k)
            mark:SetPoint("TOP", bar, "TOPLEFT", mark.x, 0)
          end)
        else
          P.Stop(mark, "x")
          mark.x = x
          mark:SetPoint("TOP", bar, "TOPLEFT", x, 0)
          mark:Show()
        end
      end
      t:SetScript("OnEnter", function(self) self.over = true; self:SetSelected2() end)
      t:SetScript("OnLeave", function(self) self.over = false; self:SetSelected2() end)
      function t:SetSelected2()
        if self.on then return end
        local c = self.over and K.text or K.muted
        self.icon:SetVertexColor(unpack(c)); self.text:SetTextColor(unpack(c))
      end
      t:SetScript("OnClick", function(self)
        ns.Sound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB)
        P.Pop(self.icon, 23, 1.25)
        ns.UI.OpenTab(id)
      end)
      tabs[id] = t
    end
  end
  function bar:Select(id)
    local any
    for pid, t in pairs(tabs) do t:SetSelected(pid == id); any = any or pid == id end
    if not any then mark:Hide() end
  end
  return bar, tabs
end

-- Side menu -------------------------------------------------------------------------------------------
local function buildDrawer(f)
  local d = CreateFrame("Button", nil, f.sheets)
  d:SetAllPoints()
  d:SetFrameLevel(f.sheets:GetFrameLevel() + 400)
  d:EnableMouseWheel(true)
  d:SetScript("OnMouseWheel", function() end)
  local dark = d:CreateTexture(nil, "BACKGROUND")
  dark:SetAllPoints()
  dark:SetColorTexture(0, 0, 0, 0.55)
  local box = CreateFrame("Frame", nil, d)
  local bw = 268
  box:SetSize(bw, H)
  box:EnableMouse(true)
  local bg = box:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(unpack(K.panel))
  box.avatar = S.Avatar(box, 60)
  box.avatar:SetPoint("TOPLEFT", 20, -48)
  box.name = S.Text(box, "GameFontNormalLarge")
  box.name:SetPoint("TOPLEFT", box.avatar, "BOTTOMLEFT", 0, -12)
  box.name:SetWidth(bw - 40)
  box.handle = S.Text(box, "GameFontDisable")
  box.handle:SetPoint("TOPLEFT", box.name, "BOTTOMLEFT", 0, -4)
  box.stats = S.Text(box, "GameFontHighlightSmall", "muted")
  box.stats:SetPoint("TOPLEFT", box.handle, "BOTTOMLEFT", 0, -10)
  local rule = S.Rule(box)
  rule:SetPoint("TOPLEFT", 20, -194); rule:SetPoint("TOPRIGHT", -20, -194)

  local function put(k)
    d.k = k
    box:SetPoint("TOPLEFT", -bw * (1 - k), 0)
    dark:SetAlpha(k)
  end
  function d:Leave(after)
    local from = self.k or 1
    P.Tween(self, "x", 0.2, function(k) put(from * (1 - k)) end, "inOut", function() self:Hide() end)
    if after then after() end
  end
  d:SetScript("OnClick", function(self) self:Leave() end)
  box.avatar:SetScript("OnClick", function() d:Leave(function() ns.UI.OpenTab("profile") end) end)

  local rows, y = {}, -206
  for _, def in ipairs({
    { "user", L["Profile"], "profile" }, { "shield", L["Guild"], "guild" }, { "bookmark", L["Saved"], "saved" },
    { "camera", L["Photo studio"], function() ns.PhotoStudio.Open() end }, { "gear", L["Settings"], "settings" },
    { "help", L["Bug"], function() S.CopyPopup(L["Report a bug or share an idea on our Discord (Ctrl+C to copy):"], ns.DISCORD) end },
  }) do
    local r = CreateFrame("Button", nil, box)
    r:SetSize(bw - 20, 44)
    r.y = y
    S.Hover(r, 12)
    r.icon = P.Glyph(r, def[1], 22, K.text)
    r.icon:SetPoint("LEFT", 12, 0)
    r.text = S.Text(r, "GameFontNormal")
    r.text:SetPoint("LEFT", 46, 0)
    r.text:SetText(def[2])
    r:SetScript("OnClick", function()
      ns.Sound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON)
      d:Leave(type(def[3]) == "function" and def[3] or function() ns.UI.OpenTab(def[3]) end)
    end)
    rows[#rows + 1] = r
    y = y - 46
  end
  local foot = S.Text(box, "GameFontDisableSmall")
  foot:SetPoint("BOTTOMLEFT", 22, 30)
  foot:SetText(ns.TITLE .. " · v" .. ns.VERSION)

  function d:Enter()
    local me = ns.Me()
    box.avatar:SetName(me)
    box.name:SetText(ns.ColoredName(me, (ns.Identity.Look(me)), true))
    box.handle:SetText(ns.Handle(me))
    local Store = ns.Store
    box.stats:SetText(string.format("|cffffffff%s|r %s    |cffffffff%s|r %s",
      ns.Count(Store.CountSet(Store.Following(me))), L["Following"], ns.Count(Store.CountSet(Store.Followers(me))), L["Followers"]))
    self:Show()
    P.Tween(self, "x", 0.28, put)
    -- the lines come one after the other
    P.Tween(self, "rows", 0.5, function(k)
      for i, r in ipairs(rows) do
        local q = math.max(0, math.min(1, k * 2.2 - i * 0.2))
        r:SetAlpha(q)
        r:SetPoint("TOPLEFT", 10 - 26 * (1 - q), r.y)
      end
    end)
    ns.Sound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
  end
  d:Hide()
  return d
end

-- The launch picture: emblem on the wallpaper, shown while the phone grows out of the minimap button -------
local function buildLaunch(f, base)
  local s = CreateFrame("Frame", nil, f)
  s:SetPoint("TOPLEFT", B, -B); s:SetPoint("BOTTOMRIGHT", -B, B)
  s:SetFrameLevel(base + 800)
  local bg = s:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetTexture(P.DIR .. "wallpaper")
  local halo = s:CreateTexture(nil, "BORDER")
  halo:SetTexture(P.DIR .. "glow")
  halo:SetVertexColor(0.25, 0.48, 1)
  halo:SetBlendMode("ADD")
  halo:SetPoint("CENTER", 0, 30)
  halo:SetSize(330, 330)
  local art = CreateFrame("Frame", nil, s)
  art:SetSize(150, 150)
  art:SetPoint("CENTER", 0, 30)
  art:SetClipsChildren(true)
  s.emblem = art:CreateTexture(nil, "ARTWORK")
  s.emblem:SetPoint("CENTER")
  s.emblem:SetSize(150, 150)
  s.emblem:SetTexture(ns.EMBLEM)
  local shine = art:CreateTexture(nil, "OVERLAY")
  shine:SetTexture(P.DIR .. "shine")
  shine:SetBlendMode("ADD")
  shine:SetSize(130, 200)
  shine:SetAlpha(0)
  s.word = S.Text(s, "GameFontNormalHuge", "gold")
  s.word:SetPoint("TOP", art, "BOTTOM", 0, -10)
  s.word:SetText("Twittorc")
  s.word:SetAlpha(0)
  -- first opening: the emblem lands, a streak of light crosses it, the name rises
  function s:Show1(done)
    P.Tween(self, "land", 0.45, function(k) self.emblem:SetSize(lerp(96, 150, k), lerp(96, 150, k)) end, "back")
    P.Tween(self, "halo", 1.1, function(k) halo:SetAlpha(0.25 + 0.6 * math.sin(k * math.pi)) end, "linear")
    P.Tween(self, "word", 0.75, function(k)
      local q = math.max(0, k * 1.8 - 0.8)
      self.word:SetAlpha(q)
      self.word:SetPoint("TOP", art, "BOTTOM", 0, -24 + 14 * q)
    end)
    P.Tween(self, "shine", 0.95, function(k)
      local q = math.max(0, k * 1.6 - 0.6)
      shine:SetPoint("CENTER", art, "CENTER", lerp(-150, 150, q), 0)
      shine:SetAlpha(q > 0 and q < 1 and 0.75 or 0)
    end, "inOut", done)
  end
  function s:Rest()
    halo:SetAlpha(0.45)
    self.word:SetAlpha(0)
    shine:SetAlpha(0)
    self.emblem:SetSize(150, 150)
  end
  s:Hide()
  return s
end

-- The phone ---------------------------------------------------------------------------------------------
-- pages: registered pages by id
function P.Build(name, pages)
  local f = CreateFrame("Frame", name, UIParent)
  P.phone = f
  f.isPhone = true
  f:SetSize(W + 2 * B, H + 2 * B)
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  local base = f:GetFrameLevel()
  P.Slice(f, "shadow", 0.42, 78, 36, { 0, 0, 0, 0.85 }, "BACKGROUND", -8)
  P.Slice(f, "shadow", 0.42, 70, 20, { 0.16, 0.34, 1, 0.20 }, "BACKGROUND", -7)

  -- the screen cuts everything drawn in it; the frame of the handset covers its corners
  local screen = CreateFrame("Frame", nil, f)
  screen:SetPoint("TOPLEFT", B, -B); screen:SetPoint("BOTTOMRIGHT", -B, B)
  screen:SetFrameLevel(base + 1)
  screen:SetClipsChildren(true)
  local paper = screen:CreateTexture(nil, "BACKGROUND")
  paper:SetAllPoints()
  paper:SetTexture(P.DIR .. "wallpaper")
  local content = layer(screen, base + 2)
  f.content = content
  f.sheets = layer(screen, base + 200)
  f.dim = CreateFrame("Button", nil, f.sheets)
  f.dim:SetAllPoints()
  f.dim:EnableMouseWheel(true)
  f.dim:SetScript("OnMouseWheel", function() end)
  f.dim:SetScript("OnClick", P.CloseTop)
  local dark = f.dim:CreateTexture(nil, "BACKGROUND")
  dark:SetAllPoints()
  dark:SetColorTexture(0, 0, 0, 0.6)
  f.dim:Hide()
  local rim = layer(f, base + 900)
  P.Slice(rim, "phone", 0.375, 48, 0, { 1, 1, 1 }, "ARTWORK", 0, nil, true)
  -- side keys
  for _, key in ipairs({ { "LEFT", 118, 26 }, { "LEFT", 164, 48 }, { "LEFT", 222, 48 }, { "RIGHT", 178, 76 } }) do
    local t = f:CreateTexture(nil, "BACKGROUND", nil, -5)
    t:SetColorTexture(0.36, 0.43, 0.66)
    t:SetSize(4, key[3])
    if key[1] == "LEFT" then t:SetPoint("TOPRIGHT", f, "TOPLEFT", 1.5, -key[2]) else t:SetPoint("TOPLEFT", f, "TOPRIGHT", -1.5, -key[2]) end
  end

  f.status = buildStatus(f, base)
  f.island = buildIsland(f, base)
  f.launch = buildLaunch(f, base)
  f.tabbar, f.tabs = buildTabs(f, content, pages)

  -- header: my picture (side menu) or back, title or search, a button of the page
  local head = CreateFrame("Frame", nil, content)
  head:SetPoint("TOPLEFT", 0, -P.STATUS); head:SetPoint("TOPRIGHT", 0, -P.STATUS)
  head:SetHeight(P.HEADER)
  head:SetFrameLevel(base + 42)
  f.head = head
  head.me = S.Avatar(head, 32)
  head.me:SetPoint("LEFT", 12, 0)
  f.back = P.RoundButton(head, 30, "back", function() ns.UI.Back() end)
  f.back:SetPoint("LEFT", 13, 0)
  head.title = S.Text(head, "GameFontNormalLarge")
  head.title:SetPoint("CENTER")
  head.title:SetJustifyH("CENTER")
  head.title:SetWidth(W - 130)
  head.logo = head:CreateTexture(nil, "ARTWORK")
  head.logo:SetTexture(ns.EMBLEM)
  head.logo:SetSize(36, 36)
  head.logo:SetPoint("CENTER")
  f.search = S.Edit(head, W - 54 - 14, true, 60)
  f.search:SetPoint("LEFT", 54, 0)
  f.search.onClear = function() ns.UI.Open("explore") end

  -- pages
  f.main = CreateFrame("Frame", nil, content)
  f.main:SetPoint("TOPLEFT", 0, -P.STATUS - P.HEADER)
  f.main:SetPoint("BOTTOMRIGHT", 0, P.TABS)
  f.main:SetFrameLevel(base + 3)
  f.main:SetClipsChildren(true)

  f.drawer = buildDrawer(f)
  head.me:SetScript("OnClick", function() f.drawer:Enter() end)

  -- home indicator: closes the app
  local home = CreateFrame("Button", nil, f)
  home:SetSize(160, 16)
  home:SetPoint("BOTTOM", 0, B)
  home:SetFrameLevel(base + 865)
  local line = CreateFrame("Frame", nil, home)
  line:SetSize(122, 4)
  line:SetPoint("CENTER", 0, -1)
  local fill = P.Round(line, 2, { 1, 1, 1, 0.75 })
  home:SetScript("OnEnter", function() fill:To({ 1, 1, 1, 1 }); P.Tween(line, "w", 0.18, function(k) line:SetWidth(122 + 20 * k) end) end)
  home:SetScript("OnLeave", function() fill:To({ 1, 1, 1, 0.75 }); P.Tween(line, "w", 0.18, function(k) line:SetWidth(142 - 20 * k) end) end)
  home:SetScript("OnClick", function() S.Close(f) end)
  S.Tooltip(home, CLOSE or "Close")

  -- moved by its top only: the edge, the status bar and the header (elsewhere, a held button scrolls the page)
  f.status:SetHitRectInsets(-B, -B, -B, 0)
  S.Draggable(f, { f.status, head }, function()
    local p, _, rp, x, y = f:GetPoint(1)
    ns.global.phone = { p = p, rp = rp, x = x, y = y }
  end)

  -- the size chosen in the settings, never taller than the screen
  function f.Fit() return math.min(ns.global.phoneScale or 1, (UIParent:GetHeight() - 8) / f:GetHeight()) end
  local function home_()
    local w = ns.global.phone
    f:ClearAllPoints()
    f:SetScale(f.Fit())
    if w then f:SetPoint(w.p or "CENTER", UIParent, w.rp or "CENTER", w.x or 0, w.y or 0) else f:SetPoint("CENTER") end
  end
  f.Place = home_
  home_()

  local function bare(on) -- only the launch picture (no text is drawn while the size changes)
    content:SetShown(not on)
    f.sheets:SetShown(not on)
    f.status:SetShown(not on)
    f.launch:SetShown(on)
    f.launch:SetAlpha(1)
  end

  -- from (or to) the minimap button: moves and scales between the button and the place of the phone
  local function travel(from, to, dur, how, done)
    local scale = f.Fit()
    home_()
    local ex, ey = f:GetCenter()
    if not ex then done() return end
    ex, ey = ex * scale, ey * scale
    local sx, sy = ex, ey - 260
    local b = ns.Minimap and ns.Minimap.button
    if b and b:IsVisible() and b:GetCenter() then
      local r = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
      sx, sy = b:GetCenter()
      sx, sy = sx * r, sy * r
    end
    f:SetClampedToScreen(false)
    P.Tween(f, "travel", dur, function(k)
      local q = lerp(from, to, k)
      local s = scale * math.max(0.05, lerp(0.06, 1, q))
      f:SetScale(s)
      f:ClearAllPoints()
      f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", lerp(sx, ex, q) / s, lerp(sy, ey, q) / s)
      f:SetAlpha(math.max(0, math.min(1, q * 4)))
    end, how, function()
      home_()
      f:SetAlpha(1)
      f:SetClampedToScreen(true)
      done()
    end)
  end

  local function reveal() -- the page appears under the launch picture
    bare(false)
    ns.UI.EnsurePage() -- (texts wrap differently while the phone is tiny: measured again at its real size)
    f.launch:Show()
    P.Tween(f.launch, "a", 0.28, function(k)
      f.launch:SetAlpha(1 - k)
      content:SetAlpha(k)
    end, "out", function() f.launch:Hide() end)
    if ns.Notifications then ns.UI.SetBadge("notifs", ns.Notifications.Unread()) end
  end

  function f.ShowPhone()
    if f:IsShown() and not f.leaving then return end
    f.leaving = nil
    f:Show()
    f.launch:Rest()
    f.status:Refresh()
    ns.Sound(SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN)
    bare(true)
    travel(0, 1, 0.36, "back", function()
      if f.greeted then reveal() else f.greeted = true; f.launch:Show1(reveal) end
    end)
  end
  -- a sheet wants the phone (new shout from the minimap button...): no greeting, straight to it
  function f.ShowFor()
    if f:IsShown() and not f.leaving then
      if f.launch:IsShown() then f.Settle() end
      return
    end
    f.leaving = nil
    f.greeted = true
    f:Show()
    f.Settle()
    ns.UI.EnsurePage()
  end
  function f.HidePhone()
    if not f:IsShown() or f.leaving then return end
    f.leaving = true
    ns.Sound(SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE)
    f.launch:Rest()
    bare(true)
    travel(1, 0, 0.24, "inOut", function() f.leaving = nil; f:Hide() end)
  end
  -- everything in its place at once (a movement was cut short: Escape, reload of the page)
  function f.Settle()
    P.Stop(f, "travel"); P.Stop(f.launch, "a"); P.Stop(f.launch, "shine")
    f.leaving = nil
    bare(false)
    content:SetAlpha(1)
    f:SetAlpha(1)
    f:SetClampedToScreen(true)
    home_()
    f.status:Refresh()
  end
  f:SetScript("OnHide", function()
    if f:IsShown() then return end -- (only the interface is hidden: Alt+Z, a screenshot)
    if f.esc then f.esc.off = true; f.esc:Hide() end
    f.Settle()
    GameTooltip:Hide()
  end)
  local tick = 0
  f:SetScript("OnUpdate", function(_, e)
    tick = tick + e
    if tick > 5 then tick = 0; f.status:Refresh() end
  end)

  -- Pages: how = "push" (deeper: from the right), "pop" (back: from the left), "tab" (side by side), nil = at once
  local function put(c, dx)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f.main, "TOPLEFT", 10 + dx, -2)
    c:SetPoint("BOTTOMRIGHT", f.main, "BOTTOMRIGHT", -10 + dx, 0)
  end
  f.Put = put
  local finish
  -- fill: draws the new page, once it has its size
  function f.Go(prev, page, how, fill)
    if finish then finish() end
    local new, old = page.container, prev and prev ~= page and prev.container or nil
    -- header
    local root = page.id ~= "explore"
    head.title:SetShown(root and page.id ~= "home")
    head.title:SetText(page.label and page.label() or "")
    head.logo:SetShown(page.id == "home")
    f.search:SetShown(not root)
    head.me:SetName(ns.Me())
    if prev and prev.right then prev.right:Hide() end
    if page.right then
      page.right:SetParent(head)
      page.right:SetFrameLevel(head:GetFrameLevel() + 2)
      page.right:ClearAllPoints()
      page.right:SetPoint("RIGHT", -12, 0)
      page.right:Show()
    end
    if f.tabs[page.id] or not (how == "push" or how == "pop") then f.tabbar:Select(page.id) end -- (deeper: the same tab)
    local start = how == "push" and W or how == "pop" and -W * 0.35 or how == "right" and W * 0.3 or how == "left" and -W * 0.3 or 0
    put(new, start)
    new:SetAlpha(1)
    new:Show()
    fill()
    if start == 0 or not content:IsVisible() then
      if old then old:Hide() end
      put(new, 0)
      return
    end
    local out = how == "push" and -W * 0.35 or how == "pop" and W or -start
    -- the page on top is the one that travels the whole width
    new:SetFrameLevel(f.main:GetFrameLevel() + (how == "pop" and 1 or 12))
    if old then old:SetFrameLevel(f.main:GetFrameLevel() + (how == "pop" and 12 or 1)) end
    finish = function()
      finish = nil
      P.Stop(f, "page")
      put(new, 0)
      new:SetAlpha(1)
      if old then old:Hide(); old:SetAlpha(1); put(old, 0) end
    end
    P.Tween(f, "page", (how == "push" or how == "pop") and 0.3 or 0.22, function(k)
      put(new, start * (1 - k))
      new:SetAlpha(math.min(1, 0.15 + k * 1.1))
      if old then put(old, out * k); old:SetAlpha(1 - k) end
    end, "out", function() if finish then finish() end end)
  end

  -- the game hides this empty frame when Escape is pressed: it comes back as long as the phone is there
  local esc = CreateFrame("Frame", name .. "Escape", UIParent)
  esc:SetSize(1, 1)
  esc:SetPoint("BOTTOMLEFT")
  esc:Hide()
  esc:SetScript("OnHide", function(self)
    if self.off or self:IsShown() then return end -- (closed with the phone, or the whole interface is hidden)
    P.Escape()
    C_Timer.After(0, function() if f:IsShown() and not f.leaving then self:Show() end end)
  end)
  f.esc = esc
  tinsert(UISpecialFrames, name .. "Escape")
  f:SetScript("OnShow", function() esc.off = nil; esc:Show() end)
  f:Hide()
  return f
end

-- News on the island -------------------------------------------------------------------------------------
local NEWS = { gratz = "mug", reply = "chat", echo = "echo", quote = "echo", mention = "chat", follow = "user", vote = "poll" }
ns.On("NOTIFY", function(kind, _, text)
  if S.phone and P.phone then
    P.phone.island:Say(NEWS[kind] or "bell", text, function() ns.UI.OpenTab("notifs") end)
  end
end)
ns.On("POSTED", function(rec)
  if S.phone and P.phone and rec then P.phone.island:Say("check", L["Shared on Twittorc!"]) end
end)
