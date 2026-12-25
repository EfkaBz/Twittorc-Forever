-- Twittorc (Forever): the default theme, a phone. Same functions as Core/Skin.lua (the Forever theme),
-- drawn with our own textures (adds/UI) in the night blue and gold of the icon: pills, cards, switches,
-- sheets sliding up, action sheets, alerts, smooth scrolling. The handset itself is in UI/PhoneShell.lua.
local ADDON, ns = ...
local L = ns.L
local S = ns.Skin

local P = {}
ns.Phone = P

local DIR = "Interface\\AddOns\\" .. ADDON .. "\\adds\\UI\\"
local WHITE = S.WHITE
P.DIR = DIR
P.W, P.H, P.BEZEL = 372, 676, 13 -- the screen, and the frame around it
P.STATUS, P.HEADER, P.TABS = 32, 44, 64

local K = {
  bg = { 0.030, 0.042, 0.105 }, panel = { 0.062, 0.088, 0.205 }, card = { 0.092, 0.128, 0.285 },
  hover = { 0.150, 0.205, 0.420 }, press = { 0.070, 0.100, 0.230 }, field = { 0.040, 0.056, 0.138 },
  gold = { 1, 0.78, 0.18 }, goldHover = { 1, 0.86, 0.38 }, goldPress = { 0.86, 0.64, 0.10 }, ink = { 0.10, 0.075, 0.01 },
  text = { 0.95, 0.965, 1 }, muted = { 0.62, 0.68, 0.86 }, dim = { 0.46, 0.52, 0.70 },
  blue = { 0.20, 0.42, 1 }, red = { 0.93, 0.26, 0.28 },
}
P.K = K

-- Animations -----------------------------------------------------------------------------------------
local ease = {
  out = function(p) return 1 - (1 - p) ^ 3 end,
  inn = function(p) return p * p * p end,
  inOut = function(p) return p < 0.5 and 4 * p * p * p or 1 - (-2 * p + 2) ^ 3 / 2 end,
  back = function(p) local q = p - 1; return 1 + 2.4 * q * q * q + 1.4 * q * q end, -- goes a little past the end
  linear = function(p) return p end,
}
P.ease = ease

local live, batch = {}, {}
local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self, e)
  e = math.min(e, 0.05) -- a slow frame (a page being filled) must not eat the whole movement
  local n = 0
  for owner, set in pairs(live) do
    for key, tw in pairs(set) do
      n = n + 1
      local b = batch[n] or {}
      batch[n] = b
      b[1], b[2], b[3] = owner, key, tw
    end
  end
  for i = 1, n do
    local owner, key, tw = batch[i][1], batch[i][2], batch[i][3]
    batch[i][1], batch[i][3] = nil, nil
    if live[owner] and live[owner][key] == tw then -- (not replaced by an earlier one of this frame)
      tw.t = tw.t + e
      local p = math.min(1, tw.t / tw.d)
      if p >= 1 then
        live[owner][key] = nil
        if not next(live[owner]) then live[owner] = nil end
      end
      tw.step(tw.ease(p))
      if p >= 1 and tw.done then tw.done() end
    end
  end
  if not next(live) then self:Hide() end
end)

-- step(k): k goes from 0 to 1. One animation per owner and key: a new one takes the place of the old
function P.Tween(owner, key, dur, step, how, done)
  live[owner] = live[owner] or {}
  live[owner][key] = { t = 0, d = math.max(0.001, dur), step = step, ease = ease[how or "out"], done = done }
  step(0)
  runner:Show()
end
function P.Stop(owner, key)
  if live[owner] then
    live[owner][key] = nil
    if not next(live[owner]) then live[owner] = nil end
  end
end
function P.Running(owner, key) return live[owner] ~= nil and live[owner][key] ~= nil end

local function lerp(a, b, k) return a + (b - a) * k end

-- a picture jumps a little (never a text: letters drawn at every size are slow)
function P.Pop(tex, size, big)
  size = size or tex.popSize or tex:GetWidth()
  tex.popSize = size
  P.Tween(tex, "pop", 0.34, function(k)
    local s = size * (1 + ((big or 1.45) - 1) * math.sin(k * math.pi))
    tex:SetSize(s, s)
  end, "out", function() tex:SetSize(size, size) end)
end

-- Shapes ---------------------------------------------------------------------------------------------
local function discFor(r) return DIR .. (r <= 7 and "round32" or r <= 15 and "round64" or "round128") end

-- rounded rectangle of radius r filling rel (f by default). One color for its seven pieces.
function P.Round(f, r, color, layer, sub, rel)
  local o, parts = {}, {}
  rel = rel or f
  local function piece(tex, l, ri, t, b)
    local x = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    x:SetTexture(tex)
    if l then x:SetTexCoord(l, ri, t, b); x:SetSize(r, r) end
    parts[#parts + 1] = x
    return x
  end
  local disc = discFor(r)
  local tl, tr = piece(disc, 0, 0.5, 0, 0.5), piece(disc, 0.5, 1, 0, 0.5)
  local bl, br = piece(disc, 0, 0.5, 0.5, 1), piece(disc, 0.5, 1, 0.5, 1)
  tl:SetPoint("TOPLEFT", rel, "TOPLEFT"); tr:SetPoint("TOPRIGHT", rel, "TOPRIGHT")
  bl:SetPoint("BOTTOMLEFT", rel, "BOTTOMLEFT"); br:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT")
  local top, mid, bot = piece(WHITE), piece(WHITE), piece(WHITE)
  top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
  mid:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); mid:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
  bot:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bot:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
  o.parts = parts
  -- a pill has nothing between its two halves: an empty middle would still draw a thin line
  local shown = true
  local function fit()
    local h = rel:GetHeight()
    mid:SetShown(shown and (h == 0 or h > 2 * r + 0.5))
  end
  if rel.HookScript then rel:HookScript("OnSizeChanged", fit) end
  function o:SetColor(cr, g, b, a)
    if type(cr) == "table" then cr, g, b, a = cr[1], cr[2], cr[3], g or cr[4] end
    a = a or 1
    self.r, self.g, self.b, self.a = cr, g, b, a
    for _, x in ipairs(parts) do x:SetVertexColor(cr, g, b, a) end
  end
  function o:SetShown(on)
    shown = on and true or false
    for _, x in ipairs(parts) do x:SetShown(shown) end
    fit()
  end
  -- glides to another color
  function o:To(c, a, dur)
    local r0, g0, b0, a0 = self.r, self.g, self.b, self.a
    a = a or c[4] or 1
    P.Tween(self, "color", dur or 0.14, function(k)
      self:SetColor(lerp(r0, c[1], k), lerp(g0, c[2], k), lerp(b0, c[3], k), lerp(a0, a, k))
    end)
  end
  o:SetColor(color or K.card)
  fit()
  return o
end

-- nine pieces of a square picture around rel: cut = corner in the picture (0..0.5), size = on screen
function P.Slice(f, file, cut, size, out, color, layer, sub, rel, hollow)
  rel = rel or f
  local function piece(l, r, t, b)
    local x = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    x:SetTexture(DIR .. file)
    x:SetTexCoord(l, r, t, b)
    x:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
    return x
  end
  local c = 1 - cut
  local tl, tr, bl, br = piece(0, cut, 0, cut), piece(c, 1, 0, cut), piece(0, cut, c, 1), piece(c, 1, c, 1)
  for _, x in ipairs({ tl, tr, bl, br }) do x:SetSize(size, size) end
  tl:SetPoint("TOPLEFT", rel, "TOPLEFT", -out, out); tr:SetPoint("TOPRIGHT", rel, "TOPRIGHT", out, out)
  bl:SetPoint("BOTTOMLEFT", rel, "BOTTOMLEFT", -out, -out); br:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", out, -out)
  local t, b = piece(cut, c, 0, cut), piece(cut, c, c, 1)
  local l, r = piece(0, cut, cut, c), piece(c, 1, cut, c)
  t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
  b:SetPoint("TOPLEFT", bl, "TOPRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
  l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
  r:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
  if not hollow then
    local m = piece(cut, c, cut, c)
    m:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); m:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
  end
end

-- Glyphs (one sheet of 8 x 4) --------------------------------------------------------------------------
local GLYPHS = {}
for i, n in ipairs({ "home", "search", "plus", "bell", "user", "users", "shield", "bookmark", "gear", "camera", "chat",
  "echo", "mug", "share", "close", "back", "dots", "poll", "check", "menu", "down", "globe", "lock", "help", "battery",
  "star", "image", "pencil", "right", "trash", "eye", "bolt" }) do GLYPHS[n] = i - 1 end

function P.SetGlyph(tex, name)
  local i = GLYPHS[name] or 0
  local x, y = i % 8, math.floor(i / 8)
  tex:SetTexture(DIR .. "glyphs")
  tex:SetTexCoord(x / 8, (x + 1) / 8, y / 4, (y + 1) / 4)
end
function P.Glyph(parent, name, size, color, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetSize(size, size)
  P.SetGlyph(t, name)
  t:SetVertexColor(unpack(color or K.text))
  return t
end

-- the game icons given by the pages, and the glyph standing for them
local ICON_GLYPH = {
  ["interface\\icons\\inv_misc_spyglass_02"] = "camera", ["interface\\icons\\inv_misc_note_05"] = "poll",
  ["interface\\icons\\misc_arrowleft"] = "back", ["interface\\chatframe\\ui-chaticon-chat-up"] = "chat",
  ["interface\\icons\\ability_warrior_battleshout"] = "echo", ["interface\\icons\\inv_drink_04"] = "mug",
  ["interface\\icons\\inv_misc_book_09"] = "bookmark", ["interface\\icons\\inv_scroll_03"] = "share",
  ["interface\\icons\\inv_letter_15"] = "chat", ["interface\\icons\\achievement_guildperk_everybodysfriend"] = "user",
}
function P.GlyphOf(icon) return type(icon) == "string" and ICON_GLYPH[icon:lower()] or nil end

-- round button with a glyph
function P.RoundButton(parent, size, glyph, onClick, color)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.fill = P.Round(b, size / 2, { 1, 1, 1, 0.08 })
  b.icon = P.Glyph(b, glyph, size * 0.58, color)
  b.icon:SetPoint("CENTER")
  b:SetScript("OnEnter", function(self) self.fill:To({ 1, 1, 1, 0.17 }) end)
  b:SetScript("OnLeave", function(self) self.fill:To({ 1, 1, 1, 0.08 }) end)
  b:SetScript("OnMouseDown", function(self) P.Pop(self.icon, size * 0.58, 0.8) end)
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end

-- Fonts (the game's: the chat font for texts, the interface font for titles) ----------------------------
local FONTS = {
  GameFontNormalHuge = { 1, 21, "text" }, GameFontNormalLarge = { 1, 16, "text" }, GameFontNormal = { 1, 13, "text" },
  GameFontNormalSmall = { 1, 11, "text" }, GameFontHighlightHuge = { 2, 22, "text" }, GameFontHighlightLarge = { 2, 17, "text" },
  GameFontHighlight = { 2, 14, "text" }, GameFontHighlightSmall = { 2, 12, "text" },
  GameFontDisable = { 2, 14, "muted" }, GameFontDisableSmall = { 2, 12, "muted" }, TabLabel = { 2, 10.5, "muted" },
}
local fontObjects = {}
local function makeFonts()
  local title = ns.FontPath(ns.LANG)
  local body = title
  if ns.LANG == ns.ClientLang() and ChatFontNormal and ChatFontNormal.GetFont then body = ChatFontNormal:GetFont() or title end
  for name, d in pairs(FONTS) do
    local f = CreateFont("TwittorcPhone" .. name)
    f:SetFont(d[1] == 1 and title or body, d[2], "")
    f:SetTextColor(unpack(K[d[3]]))
    f:SetShadowColor(0, 0, 0, 0.35)
    f:SetShadowOffset(0.6, -0.6)
    fontObjects[name] = f
  end
end
function P.Font(name) return fontObjects[name] or fontObjects.GameFontHighlight end

-- The theme: takes the place of the functions of Core/Skin.lua --------------------------------------------
local T = {}

function T.Text(parent, font, color, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(P.Font(font or "GameFontHighlight"))
  if color then fs:SetTextColor(unpack(S.C[color] or color)) end
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end
function T.SetFont(fs, font) fs:SetFontObject(P.Font(font)) end

-- cards and wells: 0.82 = card, 0.88 and more = dark well (lists, text areas), less = light veil
function T.Box(parent, alpha, frameType)
  local f = CreateFrame(frameType or "Frame", nil, parent)
  alpha = alpha or 0.82
  if alpha >= 0.88 then f.fill = P.Round(f, 12, K.field)
  elseif alpha > 0.7 then f.fill = P.Round(f, 14, { K.card[1], K.card[2], K.card[3], 0.94 })
  else f.fill = P.Round(f, 12, { 1, 1, 1, 0.065 }) end
  return f
end

function T.Panel(parent)
  local f = CreateFrame("Frame", nil, parent)
  if parent == UIParent then
    P.Slice(f, "shadow", 0.42, 54, 26, { 0, 0, 0, 0.7 }, "BACKGROUND", -8)
    f.fill = P.Round(f, 14, K.card)
  else
    f.fill = P.Round(f, 14, { K.card[1], K.card[2], K.card[3], 0.94 })
  end
  return f
end

function T.Backdrop(f, _, bg)
  P.Round(f, 9, bg or K.field)
  return f
end

-- hover veil of a row or a card
function T.Hover(f, r) return P.Round(f, r or 12, { 1, 1, 1, 0.055 }, "HIGHLIGHT") end

function T.Rule(parent, alpha)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetHeight(1)
  t:SetColorTexture(1, 1, 1, (alpha or 0.6) * 0.13)
  return t
end

function T.CloseX(parent, onClick)
  local b = P.RoundButton(parent, 22, "close", onClick)
  b.fill:SetColor(0, 0, 0, 0.45)
  b:SetScript("OnEnter", function(self) self.fill:To(K.red) end)
  b:SetScript("OnLeave", function(self) self.fill:To({ 0, 0, 0, 0.45 }) end)
  return b
end

-- Buttons -------------------------------------------------------------------------------------------
local function paintButton(b, quick)
  local c
  if b.primary then
    c = b.down and K.goldPress or b.over and K.goldHover or K.gold
    b.label:SetTextColor(unpack(K.ink))
    b.label:SetShadowColor(0, 0, 0, 0)
  else
    c = b.down and { 1, 1, 1, 0.07 } or b.over and { 1, 1, 1, 0.22 } or { 1, 1, 1, 0.13 }
    b.label:SetTextColor(unpack(K.text))
    b.label:SetShadowColor(0, 0, 0, 0.35)
  end
  if quick then b.fill:SetColor(c) else b.fill:To(c) end
  b:SetAlpha(b:IsEnabled() and 1 or 0.38)
end

function T.Button(parent, text, width, height, onClick)
  local b = CreateFrame("Button", nil, parent)
  height = height or 26
  b:SetSize(width or 120, height)
  b.fitWidth = (width or 120) - 12
  b.fill = P.Round(b, math.min(height / 2, 15), { 1, 1, 1, 0.13 })
  b.label = T.Text(b, "GameFontNormal")
  b.label:SetPoint("CENTER", 0, 0)
  function b:SetText(t)
    self.label:SetWidth(0)
    self.label:SetFontObject(P.Font("GameFontNormal"))
    self.label:SetText(t or "")
    if self.label:GetStringWidth() > self.fitWidth then self.label:SetFontObject(P.Font("GameFontNormalSmall")) end
    if self.label:GetStringWidth() > self.fitWidth then self.label:SetWidth(self.fitWidth) end
    paintButton(self, true)
  end
  function b:GetText() return self.label:GetText() end
  b:HookScript("OnEnter", function(self) self.over = true; paintButton(self) end)
  b:HookScript("OnLeave", function(self) self.over = false; paintButton(self) end)
  b:HookScript("OnMouseDown", function(self)
    if self:IsEnabled() then self.down = true; paintButton(self); self.label:SetPoint("CENTER", 0, -1) end
  end)
  b:HookScript("OnMouseUp", function(self) self.down = false; paintButton(self); self.label:SetPoint("CENTER", 0, 0) end)
  b:HookScript("OnEnable", function(self) paintButton(self) end)
  b:HookScript("OnDisable", function(self) self.down = false; paintButton(self) end)
  b:SetText(text)
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end

-- the gold button of a page (one per page)
function T.Primary(b, on)
  b.primary = on ~= false
  paintButton(b, not b:IsVisible())
  return b
end

function T.IconButton(parent, size, icon, tooltip, onClick)
  local glyph = P.GlyphOf(icon)
  local b = P.RoundButton(parent, size + 6, glyph or "star", onClick)
  if not glyph then
    b.icon:SetTexture(icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
  if tooltip then S.Tooltip(b, tooltip) end
  return b
end

function T.Action(parent, icon, tooltip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(56, 24)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(17, 17)
  b.icon:SetPoint("CENTER", b, "LEFT", 12, 0)
  P.SetGlyph(b.icon, P.GlyphOf(icon) or "star")
  b.burst = b:CreateTexture(nil, "BACKGROUND")
  b.burst:SetTexture(DIR .. "glow")
  b.burst:SetBlendMode("ADD")
  b.burst:SetPoint("CENTER", b.icon)
  b.burst:Hide()
  b.count = T.Text(b, "GameFontHighlightSmall", "muted")
  b.count:SetPoint("LEFT", 25, 0)
  function b:Set(n, on, color)
    self.count:SetText(n and n > 0 and ns.Count(n) or "")
    self.on, self.color = on, color or K.gold
    local c = on and self.color or self.over and K.text or K.muted
    self.icon:SetVertexColor(unpack(c))
    self.count:SetTextColor(unpack(c))
  end
  b:SetScript("OnEnter", function(self) self.over = true; if not self.on then self.icon:SetVertexColor(unpack(K.text)) end end)
  b:SetScript("OnLeave", function(self) self.over = false; if not self.on then self.icon:SetVertexColor(unpack(K.muted)) end end)
  b:Set(0, false)
  if tooltip then S.Tooltip(b, tooltip) end
  -- the glyph jumps in a burst of light
  b:SetScript("OnClick", function(self, btn)
    P.Pop(self.icon, 17)
    local c = self.color or K.gold
    self.burst:SetVertexColor(c[1], c[2], c[3])
    self.burst:Show()
    P.Tween(self, "burst", 0.42, function(k)
      self.burst:SetSize(16 + 44 * k, 16 + 44 * k)
      self.burst:SetAlpha(0.8 * (1 - k))
    end, "out", function() self.burst:Hide() end)
    if onClick then onClick(self, btn) end
  end)
  return b
end

-- switch with a gliding knob
function T.Check(parent, label, onClick)
  local c = CreateFrame("CheckButton", nil, parent)
  c:SetSize(38, 22)
  c.track = P.Round(c, 11, { 1, 1, 1, 0.16 })
  c.knob = c:CreateTexture(nil, "ARTWORK")
  c.knob:SetSize(18, 18)
  c.knob:SetTexture(DIR .. "round64")
  c.label = T.Text(c, "GameFontHighlight")
  c.label:SetPoint("LEFT", c, "RIGHT", 8, 0)
  c.label:SetText(label or "")
  c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 10), 0, 0)
  c.k = 0
  local function put(k)
    c.k = k
    c.knob:SetPoint("CENTER", c, "LEFT", 11 + 16 * k, 0)
    c.track:SetColor(lerp(0.55, K.gold[1], k), lerp(0.62, K.gold[2], k), lerp(0.85, K.gold[3], k), lerp(0.25, 1, k))
  end
  local function paint()
    local to, from = c:GetChecked() and 1 or 0, c.k
    if from == to then return end
    if c:IsVisible() then P.Tween(c, "knob", 0.18, function(k) put(lerp(from, to, k)) end) else P.Stop(c, "knob"); put(to) end
  end
  put(0)
  local set = c.SetChecked
  function c:SetChecked(on) set(self, on); paint() end
  c:SetScript("PostClick", paint) -- (OnClick may be replaced by the page)
  c:SetScript("OnClick", function(self)
    ns.Sound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    if onClick then onClick(self, self:GetChecked()) end
  end)
  return c
end

function T.Edit(parent, width, search, maxLetters)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(width, 30)
  e:SetAutoFocus(false)
  e:SetFontObject(P.Font("GameFontHighlight"))
  e:SetTextInsets(search and 32 or 12, search and 28 or 12, 0, 0)
  if maxLetters then e:SetMaxLetters(maxLetters) end
  e.fill = P.Round(e, search and 15 or 10, search and { 1, 1, 1, 0.1 } or K.field)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  if search then
    local g = P.Glyph(e, "search", 17, K.muted)
    g:SetPoint("LEFT", 10, 0)
    e.Instructions = T.Text(e, "GameFontDisable")
    e.Instructions:SetPoint("LEFT", 32, 0)
    e.Instructions:SetPoint("RIGHT", -10, 0)
    e.Instructions:SetText(SEARCH or "")
    e.clear = P.RoundButton(e, 18, "close", function()
      e:SetText("")
      e:ClearFocus()
      if e.onClear then e.onClear() end
    end)
    e.clear:SetPoint("RIGHT", -7, 0)
    e.clear:Hide()
    e:HookScript("OnTextChanged", function(self)
      self.Instructions:SetShown(self:GetText() == "")
      self.clear:SetShown(self:GetText() ~= "")
    end)
    e:HookScript("OnEditFocusGained", function(self) self.fill:To({ 1, 1, 1, 0.18 }) end)
    e:HookScript("OnEditFocusLost", function(self) self.fill:To({ 1, 1, 1, 0.1 }) end)
  end
  return e
end

function T.Slider(parent, width, min, max, step, onChange)
  local s = CreateFrame("Slider", nil, parent)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(width, 20)
  local line = CreateFrame("Frame", nil, s)
  line:SetHeight(4)
  line:SetPoint("LEFT"); line:SetPoint("RIGHT")
  line:SetFrameLevel(s:GetFrameLevel())
  P.Round(s, 2, { 1, 1, 1, 0.16 }, "BACKGROUND", 0, line)
  s:SetThumbTexture(DIR .. "round64")
  local thumb = s:GetThumbTexture()
  thumb:SetSize(18, 18)
  local fill = s:CreateTexture(nil, "BORDER")
  fill:SetColorTexture(unpack(K.gold))
  fill:SetHeight(4)
  fill:SetPoint("LEFT", 1, 0)
  fill:SetPoint("RIGHT", thumb, "CENTER")
  s:SetMinMaxValues(min, max)
  s:SetValueStep(step or 1)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s:SetScript("OnValueChanged", function(_, v, user) if onChange then onChange(v, user) end end)
  s.label = T.Text(s, "GameFontDisableSmall")
  s.label:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 0)
  return s
end

-- Scrolling: glides to its place, thin bar shown while it moves --------------------------------------------
function T.Scroll(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(1, 1)
  sf:SetScrollChild(child)
  sf.child = child
  sf:EnableMouseWheel(true)
  local bar = CreateFrame("Frame", nil, sf)
  bar:SetWidth(3)
  bar:SetFrameLevel(sf:GetFrameLevel() + 60)
  bar:SetAlpha(0)
  P.Round(bar, 1.5, { 1, 1, 1, 0.5 })
  local pos, target, idle, max = 0, 0, 0, 0

  local function apply(v)
    pos = math.max(0, math.min(max, v))
    sf:SetVerticalScroll(pos)
    local h = sf:GetHeight()
    if max > 0 and h > 0 then
      local size = math.max(28, h * h / (h + max))
      bar:SetHeight(size)
      bar:ClearAllPoints()
      bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", sf.barOffset or 6, -(h - size) * pos / max)
    end
    if sf.onScroll then sf.onScroll(pos) end
  end
  local function glide(self, e)
    if math.abs(target - pos) > 0.4 then
      apply(pos + (target - pos) * math.min(1, e * 13))
      idle = 0
    else
      if pos ~= target then apply(target) end
      idle = idle + e
      if idle > 0.7 then
        self:SetScript("OnUpdate", nil)
        P.Tween(bar, "a", 0.3, function(k) bar:SetAlpha(1 - k) end)
      end
    end
  end
  local function move(v)
    target = math.max(0, math.min(max, v))
    if max <= 0 then return end
    P.Stop(bar, "a")
    bar:SetAlpha(1)
    idle = 0
    sf:SetScript("OnUpdate", glide)
  end
  sf:SetScript("OnMouseWheel", function(_, d) move(target - d * 95) end)
  sf:SetScript("OnSizeChanged", function(s, w)
    child:SetWidth(math.max(1, w or s:GetWidth()))
    s:UpdateBar()
  end)
  function sf:UpdateBar()
    max = math.max(0, (self.contentHeight or 0) - self:GetHeight())
    if max == 0 then bar:SetAlpha(0) end
    target = math.min(target, max)
    if pos > max then apply(max) end -- (never without need: onScroll may set the height again)
  end
  function sf:SetContentHeight(h)
    self.contentHeight = h
    child:SetHeight(math.max(1, h))
    self:UpdateBar()
  end
  function sf:ScrollToTop() target = 0; apply(0) end
  function sf:ScrollTo(v) move(v) end
  -- held with the mouse: follows it, then runs on a little when let go
  sf:EnableMouse(true) -- (held between two cards too)
  function sf.CanDrag() return max > 0 end
  function sf.DragBy(d)
    move(pos + d)
    apply(target)
  end
  function sf.DragEnd(speed)
    if math.abs(speed) > 60 then move(pos + math.max(-900, math.min(900, speed * 0.22))) end
  end
  function sf:Width() return math.max(1, self:GetWidth()) end
  return sf
end

-- Tabs: a segmented bar, a gold pill glides to the chosen one ---------------------------------------------
function T.Tab(parent, text, onClick)
  local t = CreateFrame("Button", nil, parent)
  t:SetHeight(28)
  t:SetFrameLevel(parent:GetFrameLevel() + 3)
  t.text = T.Text(t, "GameFontNormalSmall", "muted")
  t.text:SetPoint("CENTER")
  t.text:SetText(text)
  t:SetWidth(t.text:GetStringWidth() + 24)
  t:SetScript("OnEnter", function(self) if not self.selected then self.text:SetTextColor(unpack(K.text)) end end)
  t:SetScript("OnLeave", function(self) if not self.selected then self.text:SetTextColor(unpack(K.muted)) end end)
  t:SetScript("OnClick", function(self) ns.Sound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB); onClick(self) end)
  function t:SetSelected(sel)
    self.selected = sel
    self.text:SetTextColor(unpack(sel and K.ink or K.muted))
    self.text:SetShadowColor(0, 0, 0, sel and 0 or 0.35)
    if not sel then return end
    local pill = parent.tabPill
    if not pill then
      pill = CreateFrame("Frame", nil, parent)
      P.Round(pill, 12, K.gold)
      parent.tabPill = pill
    end
    if pill.on == self then return end
    local dx, w = 0, self:GetWidth()
    local x0, x1 = pill.on and pill:GetLeft(), self:GetLeft()
    local glide = x0 and x1 and self:IsVisible()
    local w0 = glide and pill:GetWidth() or w
    if glide then dx = x0 - x1 - 2 end
    pill.on = self
    pill:SetParent(self) -- hides with its tab
    pill:SetFrameLevel(parent:GetFrameLevel() + 2)
    P.Tween(pill, "move", glide and 0.24 or 0, function(k)
      pill:ClearAllPoints()
      pill:SetPoint("LEFT", self, "LEFT", 2 + dx * (1 - k), 0)
      pill:SetSize(lerp(w0, self:GetWidth() - 4, k), 24)
    end)
  end
  function t:SetLabel(s) self.text:SetText(s) end
  return t
end

-- the tabs share a width, on a dark bar
function T.FitTabs(list, width)
  local parent = list[1]:GetParent()
  local _, _, _, x, y = list[1]:GetPoint(1)
  local point = list[1]:GetPoint(1)
  if not parent.tabBack then
    parent.tabBack = CreateFrame("Frame", nil, parent)
    parent.tabBack:SetFrameLevel(parent:GetFrameLevel() + 1)
    P.Round(parent.tabBack, 14, K.field)
  end
  parent.tabBack:ClearAllPoints()
  parent.tabBack:SetPoint(point, parent, point, x, y)
  parent.tabBack:SetSize(width, 28)
  local function total()
    local n = 0
    for _, t in ipairs(list) do t.text:SetWidth(0); n = n + t.text:GetStringWidth() end
    return n
  end
  local sum = total()
  if sum + #list * 12 > width then
    for _, t in ipairs(list) do t.text:SetFontObject(P.Font("GameFontHighlightSmall")) end
    sum = total()
  end
  local pad = (width - sum) / #list
  for _, t in ipairs(list) do
    local w = t.text:GetStringWidth() + pad
    if pad < 6 then t.text:SetWidth(w - 6) end -- (a language with long words)
    t:SetWidth(w)
    t:ClearAllPoints()
    t:SetPoint(point, parent, point, x, y)
    x = x + w
  end
end

-- Sheets (the dialogs of the pages) -------------------------------------------------------------------------
-- a page of its own, over the phone: slides up from the bottom, closed by its cross, by dragging its
-- handle down or by a click on the darkened page behind
local stack = {}

local function place(f, off) f:SetPoint("BOTTOM", f:GetParent(), "BOTTOM", 0, -off) end

local function restack()
  local layer = P.phone and P.phone.sheets
  if not layer then return end
  local base = layer:GetFrameLevel()
  for i, f in ipairs(stack) do f:SetFrameLevel(base + i * 60) end
  local dim = P.phone.dim
  if #stack > 0 then dim:SetFrameLevel(base + #stack * 60 - 5) end
end

function P.Dim(on)
  local dim = P.phone.dim
  local from, to = dim:IsShown() and dim:GetAlpha() or 0, on and 1 or 0
  if on then dim:Show() end
  P.Tween(dim, "a", 0.22, function(k) dim:SetAlpha(lerp(from, to, k)) end, "out", function() if not on then dim:Hide() end end)
end

function T.Dialog(name, _, _, title)
  local phone = ns.UI.Ensure()
  local f = CreateFrame("Frame", name, phone.sheets)
  f.isSheet = true
  f:SetSize(P.W, P.H - P.STATUS - 8)
  f:EnableMouse(true)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function() end)
  place(f, 0)
  P.Round(f, 22, K.panel)
  f.header = CreateFrame("Frame", nil, f) -- (the pages hide or move it)
  f.header:SetPoint("TOPLEFT"); f.header:SetPoint("TOPRIGHT")
  f.header:SetHeight(46)
  local grip = f:CreateTexture(nil, "ARTWORK")
  grip:SetColorTexture(1, 1, 1, 0.25)
  grip:SetSize(38, 4)
  grip:SetPoint("TOP", 0, -6)
  f.title = T.Text(f, "GameFontNormalLarge")
  f.title:SetPoint("TOP", 0, -18)
  f.title:SetText(title or "")
  -- pulled down by its top
  local pull = CreateFrame("Frame", nil, f)
  pull:SetAllPoints(f.header)
  pull:SetFrameLevel(f:GetFrameLevel() + 1)
  pull:EnableMouse(true)
  pull:SetScript("OnMouseDown", function(self)
    local _, y0 = GetCursorPosition()
    self:SetScript("OnUpdate", function()
      local _, y = GetCursorPosition()
      f.pulled = math.max(0, (y0 - y) / f:GetEffectiveScale())
      place(f, f.pulled)
    end)
  end)
  pull:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    local from = f.pulled or 0
    f.pulled = nil
    if from > 110 then S.Close(f)
    elseif from > 0 then P.Tween(f, "slide", 0.2, function(k) place(f, from * (1 - k)) end) end
  end)
  f.close = P.RoundButton(f, 28, "close", function() S.Close(f) end)
  f.close:SetPoint("TOPLEFT", 12, -12)
  f.close:SetFrameLevel(f:GetFrameLevel() + 5)
  f:Hide()
  return f
end

local openPlain, closePlain = S.Open, S.Close
function T.Open(f, sound)
  if f.isPhone then return f.ShowPhone() end
  if not f.isSheet then return openPlain(f, sound) end
  if f:IsShown() and not f.closing and P.phone:IsShown() then return end
  P.phone.ShowFor()
  for i = #stack, 1, -1 do if stack[i] == f then table.remove(stack, i) end end
  stack[#stack + 1] = f
  f.closing = nil
  restack()
  P.Dim(true)
  f:Show()
  local h = f:GetHeight()
  P.Tween(f, "slide", 0.32, function(k) place(f, h * (1 - k)) end)
  ns.Sound(sound or SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
end

function T.Close(f, sound)
  if f.isPhone then return f.HidePhone() end
  if not f.isSheet then return closePlain(f, sound) end
  if not f:IsShown() or f.closing then return end
  f.closing = true
  for i = #stack, 1, -1 do if stack[i] == f then table.remove(stack, i) end end
  local function gone()
    f.closing = nil
    f:Hide()
    place(f, 0)
    restack()
  end
  if #stack == 0 then P.Dim(false) else P.phone.dim:SetFrameLevel(P.phone.sheets:GetFrameLevel() + #stack * 60 - 5) end
  if not f:IsVisible() then P.Stop(f, "slide"); gone() return end
  local from, h = f.pulled or 0, f:GetHeight()
  P.Tween(f, "slide", 0.22, function(k) place(f, lerp(from, h, k)) end, "inn", gone)
  ns.Sound(sound or SOUNDKIT and SOUNDKIT.IG_MAINMENU_CLOSE)
end

-- the topmost sheet closes (a click on the dark behind it)
function P.CloseTop()
  if #stack > 0 then S.Close(stack[#stack]) end
end

-- Action sheet and alerts (over the sheets) ------------------------------------------------------------------
local function overlay()
  local o = CreateFrame("Button", nil, P.phone.sheets)
  o:SetAllPoints()
  o:SetFrameLevel(P.phone.sheets:GetFrameLevel() + 500)
  o:EnableMouseWheel(true)
  o:SetScript("OnMouseWheel", function() end)
  o.dark = o:CreateTexture(nil, "BACKGROUND")
  o.dark:SetAllPoints()
  o.dark:SetColorTexture(0, 0, 0, 0.55)
  o:Hide()
  return o
end

local acts
local plainMenu = S.ContextMenu
function T.ContextMenu(owner, items)
  if not (P.phone and P.phone:IsShown()) then return plainMenu(owner, items) end
  if not acts then
    acts = overlay()
    acts.box = CreateFrame("Frame", nil, acts)
    acts.box:EnableMouse(true)
    acts.box:SetWidth(P.W - 20)
    P.Round(acts.box, 18, K.card)
    acts.rows = S.Pool(function()
      local r = CreateFrame("Button", nil, acts.box)
      r:SetHeight(42)
      r.text = T.Text(r, "GameFontHighlight")
      r.text:SetPoint("CENTER")
      r.line = T.Rule(r)
      r.line:SetPoint("TOPLEFT"); r.line:SetPoint("TOPRIGHT")
      T.Hover(r, 12)
      return r
    end)
    local function leave()
      local from = acts.at or 0
      P.Tween(acts, "slide", 0.18, function(k)
        acts.at = lerp(from, acts.box:GetHeight() + 30, k)
        acts.box:SetPoint("BOTTOM", 0, 22 - acts.at)
        acts.dark:SetAlpha(1 - k)
      end, "inn", function() acts:Hide() end)
    end
    acts.leave = leave
    acts:SetScript("OnClick", leave)
  end
  acts.rows:ReleaseAll()
  local list = {}
  for i, it in ipairs(items) do list[i] = it end
  list[#list + 1] = { CANCEL or "Cancel", function() end, nil, true }
  for i, it in ipairs(list) do
    local r = acts.rows:Get()
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 42)
    r:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 42)
    r.text:SetText(it[1])
    r.text:SetTextColor(unpack(it[3] and K.dim or it[4] and K.muted or K.text))
    r.line:SetShown(i > 1)
    r:SetEnabled(not it[3])
    r:SetScript("OnClick", function() acts.leave(); it[2]() end)
  end
  local h = #list * 42 + 8
  acts.box:SetHeight(h)
  acts:Show()
  P.Tween(acts, "slide", 0.28, function(k)
    acts.at = (h + 30) * (1 - k)
    acts.box:SetPoint("BOTTOM", 0, 22 - acts.at)
    acts.dark:SetAlpha(k)
  end)
  ns.Sound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON)
end

local alert
local function showAlert(text, link, fn)
  if not alert then
    alert = overlay()
    alert:SetFrameLevel(P.phone.sheets:GetFrameLevel() + 560)
    local b = CreateFrame("Frame", nil, alert)
    alert.box = b
    b:EnableMouse(true)
    b:SetWidth(300)
    P.Round(b, 20, K.card)
    b.text = S.Para(b, "GameFontHighlight")
    b.text:SetPoint("TOP", 0, -22)
    b.text:SetWidth(260)
    b.text:SetJustifyH("CENTER")
    b.edit = T.Edit(b, 260, false)
    b.edit:SetPoint("BOTTOM", 0, 62)
    b.edit:SetScript("OnTextChanged", function(self, user)
      if user then self:SetText(alert.link or ""); self:HighlightText() end -- a link to copy, not to change
    end)
    local function leave()
      b.edit:ClearFocus()
      P.Tween(alert, "a", 0.15, function(k) alert:SetAlpha(1 - k) end, "out", function() alert:Hide() end)
    end
    b.no = T.Button(b, CANCEL or "Cancel", 126, 32, leave)
    b.no:SetPoint("BOTTOMLEFT", 20, 18)
    b.yes = T.Primary(T.Button(b, OKAY or "OK", 126, 32, function()
      leave()
      if alert.fn then alert.fn() end
    end))
    alert.leave = leave
    b.edit:SetScript("OnEscapePressed", leave)
    b.edit:SetScript("OnEnterPressed", leave)
  end
  local b = alert.box
  alert.link, alert.fn = link, fn
  b.text:SetText(text)
  b.edit:SetShown(link ~= nil)
  b.no:SetShown(fn ~= nil)
  b.yes:ClearAllPoints()
  if fn then b.yes:SetPoint("BOTTOMRIGHT", -20, 18) else b.yes:SetPoint("BOTTOM", 0, 18) end
  b:SetHeight(b.text:GetStringHeight() + 22 + 20 + 50 + (link and 42 or 0))
  alert:Show()
  P.Tween(alert, "a", 0.26, function(k)
    alert:SetAlpha(math.min(1, k))
    b:SetPoint("CENTER", 0, -26 * (1 - k))
  end, "back")
  if link then b.edit:SetText(link); b.edit:SetFocus(); b.edit:HighlightText() end
end

local plainConfirm, plainCopy = S.Confirm, S.CopyPopup
function T.Confirm(text, fn)
  if not (P.phone and P.phone:IsShown()) then return plainConfirm(text, fn) end
  showAlert(text, nil, fn)
end
function T.CopyPopup(text, link)
  if not (P.phone and P.phone:IsShown()) then return plainCopy(text, link) end
  showAlert(text, link)
end

-- Escape: one step back at a time (alert, menu, sheet, side menu, page, then the phone itself)
function P.Escape()
  local f = P.phone
  if alert and alert:IsShown() then alert.leave()
  elseif acts and acts:IsShown() then acts.leave()
  elseif #stack > 0 then P.CloseTop()
  elseif f.drawer:IsShown() then f.drawer:Leave()
  elseif ns.UI.CanGoBack() then ns.UI.Back()
  else S.Close(f) end
end

-- drop-down menus open with a short slide, at the size of the phone
function T.MenuShown(menu)
  menu:SetScale(P.phone and P.phone:IsShown() and P.phone:GetScale() or 1)
  P.Tween(menu, "a", 0.14, function(k) menu:SetAlpha(k) end)
end

-- Theme choice ----------------------------------------------------------------------------------------------
-- "default" (phone) or "forever" (the game's own windows): read when the addon loads, changed with a reload
function S.ApplyTheme(theme)
  S.phone = theme ~= "forever"
  if not S.phone then return end
  makeFonts()
  for k, v in pairs({
    gold = K.gold, text = K.text, muted = K.muted, dim = K.dim, trim = { 1, 1, 1 }, well = K.field,
    good = { 0.36, 0.90, 0.56 }, bad = { 1, 0.42, 0.42 }, like = { 1, 0.62, 0.16 }, echo = { 0.36, 0.90, 0.56 },
    link = { 0.48, 0.70, 1 }, under = K.field, ring = { 0.25, 0.32, 0.56 }, ringNew = K.gold, ringSeen = { 0.42, 0.47, 0.62 },
    veil = { 1, 1, 1, 0.08 }, fill = { 0.20, 0.42, 1, 0.55 },
  }) do S.C[k] = v end
  ns.MUTED, ns.HANDLE = "|cff8c98c4", "|cff8c98c4"
  for k, fn in pairs(T) do S[k] = fn end
end
