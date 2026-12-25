-- Twittorc (Forever): the game's own look, as in Dungeon Quests Forever and the Forever theme of
-- Books on map Forever: portrait window with the icon in the round, spellbook parchment, dark box
-- with a gold border for the content, gold-bordered dark panels, the game's buttons, check boxes,
-- search boxes and sliders. Only scroll bars and drop-down menus are drawn here (the game's menu
-- system does not exist on this client).
local ADDON, ns = ...
local L = ns.L

local S = {}
ns.Skin = S

local WHITE = "Interface\\Buttons\\WHITE8x8"
S.WHITE = WHITE

-- palette (gold and brown, the game's yellow)
S.C = {
  gold = { 1, 0.82, 0 }, text = { 1, 1, 1 }, muted = { 0.66, 0.62, 0.52 }, dim = { 0.5, 0.47, 0.4 },
  trim = { 0.6, 0.5, 0.2 }, good = { 0.3, 0.9, 0.4 }, bad = { 1, 0.35, 0.35 }, well = { 0.04, 0.03, 0.02 },
  like = { 1, 0.45, 0.2 }, echo = { 0.35, 0.85, 0.45 }, link = { 0.45, 0.75, 1 },
  under = { 0.05, 0.04, 0.03 }, ring = { 0.85, 0.68, 0.25 }, ringNew = { 1, 0.78, 0.1 }, ringSeen = { 0.45, 0.42, 0.36 },
  veil = { 1, 0.82, 0, 0.14 }, fill = { 0.8, 0.6, 0.1, 0.35 },
}
local C = S.C
-- (the default theme, Core/Phone.lua, takes the place of these colors and of the functions below)
function S.Hex(c) return string.format("ff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

-- Backdrops -----------------------------------------------------------------------------------------
S.DIALOG = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  tile = true, tileSize = 32, edgeSize = 24,
  insets = { left = 6, right = 6, top = 6, bottom = 6 },
}
S.SMALL = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  tile = true, tileSize = 32, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
S.LIST = { -- fine gold line (post cards, lists, edit boxes)
  bgFile = WHITE,
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
S.SLIDER = {
  bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
  edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
  tile = true, tileSize = 8, edgeSize = 8,
  insets = { left = 3, right = 3, top = 6, bottom = 6 },
}

function S.Backdrop(f, def, bg, border)
  if not f.SetBackdrop then
    if not (Mixin and BackdropTemplateMixin) then return f end
    Mixin(f, BackdropTemplateMixin)
    f:HookScript("OnSizeChanged", f.OnBackdropSizeChanged)
  end
  f:SetBackdrop(def)
  f:SetBackdropColor(unpack(bg or { 1, 1, 1, 1 }))
  f:SetBackdropBorderColor(unpack(border or { 1, 1, 1, 1 }))
  return f
end

-- small dark panel, thin gold border (side columns, menus, toasts)
function S.Panel(parent)
  local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  return S.Backdrop(f, S.SMALL)
end

-- dark box with a fine gold line (cards, lists)
function S.Box(parent, alpha, frameType)
  local f = CreateFrame(frameType or "Frame", nil, parent, "BackdropTemplate")
  return S.Backdrop(f, S.LIST, { 0.04, 0.03, 0.02, alpha or 0.82 }, { 0.6, 0.5, 0.2, 0.9 })
end

local function atlasExists(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end
S.AtlasExists = atlasExists

-- Texts ---------------------------------------------------------------------------------------------
function S.Text(parent, font, color, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", font or "GameFontHighlight")
  if color then fs:SetTextColor(unpack(C[color] or color)) end
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end

-- wrapped text block
function S.Para(parent, font, color)
  local fs = S.Text(parent, font, color)
  fs:SetWordWrap(true)
  if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
  fs:SetJustifyV("TOP")
  return fs
end

-- another font on a text
function S.SetFont(fs, font) fs:SetFontObject(_G[font]) end

-- light of a row under the mouse
function S.Hover(f, _, inset)
  inset = inset or 0
  local hl = f:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  hl:SetBlendMode("ADD")
  hl:SetPoint("TOPLEFT", inset, -inset); hl:SetPoint("BOTTOMRIGHT", -inset, inset)
  return hl
end

-- the main button of a page, tabs sharing a width: only drawn differently by the default theme
function S.Primary(b) return b end
function S.FitTabs() end

function S.CloseX(parent, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
  b:SetSize(24, 24)
  b:SetScript("OnClick", onClick)
  return b
end

-- Fades ---------------------------------------------------------------------------------------------
local fades = {}
local fader = CreateFrame("Frame")
fader:Hide()
fader:SetScript("OnUpdate", function(self, e)
  local any
  for f, st in pairs(fades) do
    st.t = st.t + e
    local p = math.min(1, st.t / st.dur)
    f:SetAlpha(st.from + (st.to - st.from) * p)
    if p >= 1 then
      fades[f] = nil
      if st.done then st.done(f) end
    else
      any = true
    end
  end
  if not any and not next(fades) then self:Hide() end
end)
function S.Fade(f, from, to, dur, done)
  f:SetAlpha(from)
  fades[f] = { from = from, to = to, dur = dur or 0.15, t = 0, done = done }
  fader:Show()
end

-- shows with a short fade and the book sound
function S.Open(f, sound)
  if f:IsShown() then return end
  f:Show()
  S.Fade(f, 0, 1, 0.15)
  ns.Sound(sound or SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_OPEN)
end
function S.Close(f, sound)
  if not f:IsShown() then return end
  ns.Sound(sound or SOUNDKIT and SOUNDKIT.IG_SPELLBOOK_CLOSE)
  S.Fade(f, f:GetAlpha(), 0, 0.12, function(fr) fr:Hide(); fr:SetAlpha(1) end)
end
function S.Toggle(f)
  if f:IsShown() then S.Close(f) else S.Open(f) end
end

function S.Draggable(f, handle, onStop)
  f:SetMovable(true)
  for _, h in ipairs(type(handle) == "table" and handle[1] and handle or { handle or f }) do
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() f:StartMoving() end)
    h:SetScript("OnDragStop", function()
      f:StopMovingOrSizing()
      if onStop then onStop(f) end
    end)
  end
end

-- Windows -------------------------------------------------------------------------------------------
local HEADER = 60

local function parchment(f, top)
  local page = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  page:SetPoint("TOPLEFT", 6, -top)
  page:SetPoint("BOTTOMRIGHT", -6, 6)
  if atlasExists("spellbook-background-evergreen-left") then
    page:SetAtlas("spellbook-background-evergreen-left")
  else
    page:SetTexture("Interface\\Spellbook\\Spellbook-Page-1")
    page:SetTexCoord(0, 0.86, 0, 0.9)
  end
  return page
end

-- the game's portrait window: icon in the round, title + version along the top, red close button,
-- row of controls under the title (f.titleBar, right side anchored to f.corner), parchment and a
-- dark gold-bordered box holding the content (f.inset)
function S.Window(name, width, height, title)
  local ok, f = pcall(CreateFrame, "Frame", name, UIParent, "PortraitFrameTemplate")
  if not ok or not f then
    f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    S.Backdrop(f, S.DIALOG)
    f.CloseButton = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.CloseButton:SetPoint("TOPRIGHT", -4, -4)
  end
  f:SetSize(width, height)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:SetToplevel(true)

  local tex = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
  if not tex then
    tex = f:CreateTexture(nil, "OVERLAY")
    tex:SetSize(58, 58)
    tex:SetPoint("TOPLEFT", -5, 7)
  end
  tex:SetTexture(ns.ADDON_ICON)
  if tex.SetMask then pcall(tex.SetMask, tex, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  f.portraitTex = tex

  f.title = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
  if not f.title then
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", 0, -5)
  end
  f.title:SetText(title or "")

  f.dragStrip = CreateFrame("Frame", nil, f)
  f.dragStrip:SetPoint("TOPLEFT", 58, 0)
  f.dragStrip:SetPoint("TOPRIGHT", -28, 0)
  f.dragStrip:SetHeight(22)

  f.parchment = parchment(f, HEADER)
  f.inset = S.Box(f, 0.88)
  f.inset:SetPoint("TOPLEFT", 8, -(HEADER + 2))
  f.inset:SetPoint("BOTTOMRIGHT", -8, 8)

  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 58, -22)
  bar:SetPoint("TOPRIGHT", -6, -22)
  bar:SetHeight(HEADER - 24)
  f.titleBar = bar
  f.corner = CreateFrame("Frame", nil, bar)
  f.corner:SetSize(1, 1)
  f.corner:SetPoint("RIGHT", bar, "RIGHT", 0, 0)

  f.close = f.CloseButton
  f.close:SetScript("OnClick", function() S.Close(f) end)
  S.Draggable(f, { f.dragStrip, bar })
  if name then tinsert(UISpecialFrames, name) end
  f:Hide()
  return f
end

-- resize grip in the bottom right corner
function S.Resizable(f, minW, minH, maxW, maxH, onStop)
  f:SetResizable(true)
  if f.SetResizeBounds then f:SetResizeBounds(minW, minH, maxW, maxH)
  elseif f.SetMinResize then f:SetMinResize(minW, minH); f:SetMaxResize(maxW, maxH) end
  local g = CreateFrame("Button", nil, f)
  g:SetSize(16, 16)
  g:SetPoint("BOTTOMRIGHT", -3, 3)
  g:SetFrameLevel(f:GetFrameLevel() + 20)
  g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  g:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
  g:SetScript("OnMouseUp", function()
    f:StopMovingOrSizing()
    if onStop then onStop(f) end
  end)
  return g
end

-- dialog box of the game (gold border, header plate with the title)
function S.Dialog(name, width, height, title)
  local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  S.Backdrop(f, S.DIALOG)
  f:SetSize(width, height)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  local header = f:CreateTexture(nil, "ARTWORK")
  header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
  header:SetSize(320, 64)
  header:SetPoint("TOP", 0, 12)
  f.header = header
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOP", header, "TOP", 0, -14)
  f.title:SetText(title or "")
  local drag = CreateFrame("Frame", nil, f)
  drag:SetPoint("TOPLEFT", header, "TOPLEFT", 60, 0)
  drag:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -60, 24)
  S.Draggable(f, drag)
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  f.close:SetPoint("TOPRIGHT", -2, -2)
  f.close:SetScript("OnClick", function() S.Close(f, SOUNDKIT and SOUNDKIT.IG_MAINMENU_CLOSE) end)
  if name then tinsert(UISpecialFrames, name) end
  f:Hide()
  return f
end

-- Buttons -------------------------------------------------------------------------------------------
-- the game's red panel button; a text too wide for it takes the small font
function S.Button(parent, text, width, height, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 120, height or 24)
  b.fitWidth = (width or 120) - 8
  local setText = b.SetText
  function b:SetText(t)
    self:SetNormalFontObject(GameFontNormal)
    setText(self, t or "")
    local fs = self:GetFontString()
    local small = fs and fs:GetStringWidth() > self.fitWidth
    self:SetNormalFontObject(small and GameFontNormalSmall or GameFontNormal)
    self:SetHighlightFontObject(small and GameFontHighlightSmall or GameFontHighlight)
    self:SetDisabledFontObject(small and GameFontDisableSmall or GameFontDisable)
  end
  b:SetText(text)
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end

-- tooltip helper
function S.Tooltip(frame, title, line)
  frame:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(type(title) == "function" and title() or title, 1, 0.82, 0)
    local l = type(line) == "function" and line() or line
    if l then GameTooltip:AddLine(l, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- square icon button (game icon, square glow on hover)
function S.IconButton(parent, size, icon, tooltip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexture(icon)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
  hl:SetBlendMode("ADD")
  hl:SetAllPoints()
  b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
  if tooltip then S.Tooltip(b, tooltip) end
  if onClick then b:SetScript("OnClick", onClick) end
  return b
end

-- post action: small icon + count; on = colored
function S.Action(parent, icon, tooltip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(58, 20)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 2, 0)
  b.icon:SetTexture(icon)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.count = S.Text(b, "GameFontHighlightSmall", "muted")
  b.count:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(WHITE)
  hl:SetVertexColor(1, 0.82, 0, 0.08)
  hl:SetAllPoints()
  function b:Set(n, on, color)
    self.count:SetText(n and n > 0 and ns.Count(n) or "")
    if on then
      self.icon:SetDesaturated(false)
      self.icon:SetVertexColor(1, 1, 1)
      self.count:SetTextColor(unpack(color or C.gold))
    else
      self.icon:SetDesaturated(true)
      self.icon:SetVertexColor(0.85, 0.85, 0.85)
      self.count:SetTextColor(unpack(C.muted))
    end
  end
  b:Set(0, false)
  if tooltip then S.Tooltip(b, tooltip) end
  b:SetScript("OnClick", function(self, btn)
    if onClick then onClick(self, btn) end
  end)
  return b
end

-- the game's check box with a label (the label is clickable too)
function S.Check(parent, label, onClick)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(26, 26)
  if c.text then c.text:SetText("") end
  if c.Text then c.Text:SetText("") end
  c.label = S.Text(c, "GameFontHighlight")
  c.label:SetPoint("LEFT", c, "RIGHT", 2, 1)
  c.label:SetText(label or "")
  c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 8), 0, 0)
  if onClick then c:SetScript("OnClick", function(self) ns.Sound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON); onClick(self, self:GetChecked()) end) end
  return c
end

-- one-line edit box: the game's search box (magnifier, clear button) or input box
function S.Edit(parent, width, search, maxLetters)
  local ok, e = pcall(CreateFrame, "EditBox", nil, parent, search and "SearchBoxTemplate" or "InputBoxTemplate")
  if not ok then e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate") end
  e:SetSize(width, 20)
  e:SetAutoFocus(false)
  if maxLetters then e:SetMaxLetters(maxLetters) end
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return e
end

-- multi-line text area in a dark box; area.edit is the edit box. onChange(text)
function S.TextArea(parent, maxBytes, onChange)
  local box = S.Box(parent, 0.9)
  local sf = CreateFrame("ScrollFrame", nil, box)
  sf:SetPoint("TOPLEFT", 8, -7)
  sf:SetPoint("BOTTOMRIGHT", -8, 7)
  local e = CreateFrame("EditBox", nil, sf)
  e:SetMultiLine(true)
  e:SetAutoFocus(false)
  e:SetFontObject(ChatFontNormal)
  e:SetWidth(200)
  e:SetTextInsets(0, 0, 0, 0)
  if maxBytes then e:SetMaxBytes(maxBytes) end
  sf:SetScrollChild(e)
  sf:SetScript("OnSizeChanged", function(_, w) e:SetWidth(math.max(20, w)) end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnCursorChanged", function(self, _, y, _, h)
    local top, height = sf:GetVerticalScroll(), sf:GetHeight()
    y = -y
    if y < top then sf:SetVerticalScroll(y)
    elseif y + h > top + height then sf:SetVerticalScroll(y + h - height) end
  end)
  e:SetScript("OnTextChanged", function(self, user) if onChange then onChange(self:GetText(), user) end end)
  box:EnableMouse(true)
  box:SetScript("OnMouseDown", function() e:SetFocus() end)
  box.edit = e
  box.placeholder = S.Text(box, "GameFontDisable")
  box.placeholder:SetPoint("TOPLEFT", 9, -8)
  e:HookScript("OnTextChanged", function(self) box.placeholder:SetShown(self:GetText() == "") end)
  return box
end

-- Slider (the game's horizontal slider look) ----------------------------------------------------------
function S.Slider(parent, width, min, max, step, onChange)
  local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
  S.Backdrop(s, S.SLIDER)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(width, 17)
  s:SetHitRectInsets(0, 0, -6, -6)
  s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  s:SetMinMaxValues(min, max)
  s:SetValueStep(step or 1)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s:SetScript("OnValueChanged", function(self, v, user) if onChange then onChange(v, user) end end)
  s.label = S.Text(s, "GameFontNormalSmall")
  s.label:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 2)
  return s
end

-- Scrolling with the button held ----------------------------------------------------------------------
-- a press anywhere in an area (even on a card or a button), then a movement up or down: the content
-- follows the mouse, and letting go is not a click. area.DragBy(d) moves it, area.DragEnd(speed) lets go.
local DRAG_START = 6
local dragger = CreateFrame("Frame")
dragger:Hide()
local drag = {} -- area, focus, swipe, x, y (cursor at the last frame), on, speed

local function cursor(area)
  local x, y = GetCursorPosition()
  local s = area:GetEffectiveScale()
  return x / s, y / s
end

-- the pressed button gets its click back
local function dragRelease()
  local b, click, checked = drag.button, drag.click, drag.checked
  drag.button, drag.click, drag.checked, drag.ended = nil, nil, nil, nil
  if not b then return end
  if click and not b:GetScript("OnClick") then b:SetScript("OnClick", click) end -- (or the one set by a refresh meanwhile)
  if checked ~= nil and b:GetChecked() ~= checked then b:SetChecked(checked) end
end

local function dragStop()
  dragger:Hide()
  local area, on = drag.area, drag.on
  drag.area, drag.focus, drag.on = nil, nil, nil
  if not on then return end
  if area.DragEnd then area.DragEnd(GetTime() - drag.moved < 0.08 and drag.speed or 0) end
  drag.ended = true
  C_Timer.After(0, function() if drag.ended then dragRelease() end end) -- (once the click of this release is past)
end

-- true while an area is dragged, until the click of the release is past
function S.Dragged() return drag.on or drag.ended or false end

dragger:SetScript("OnUpdate", function(_, e)
  local area = drag.area
  if not IsMouseButtonDown("LeftButton") or not area:IsVisible() then dragStop() return end
  local x, y = cursor(area)
  if not drag.on then
    local dx, dy = math.abs(x - drag.x), math.abs(y - drag.y)
    if drag.swipe and dx >= DRAG_START and dx > dy then dragStop() return end -- (a row that slides sideways)
    if dy < DRAG_START then return end
    drag.on, drag.speed, drag.moved, drag.y = true, 0, GetTime(), y
    local b = drag.focus
    if b.IsObjectType and b:IsObjectType("Button") then
      drag.button, drag.click = b, b:GetScript("OnClick")
      if b:IsObjectType("CheckButton") then drag.checked = b:GetChecked() end
      b:SetScript("OnClick", nil)
    end
    return
  end
  local d = y - drag.y
  drag.y = y
  if d ~= 0 then drag.moved = GetTime(); area.DragBy(d) end
  drag.speed = drag.speed * 0.6 + d / math.max(e, 0.001) * 0.4
end)

dragger:RegisterEvent("GLOBAL_MOUSE_DOWN")
dragger:SetScript("OnEvent", function(_, _, button)
  if button ~= "LeftButton" then return end
  if drag.area then dragStop() end
  if drag.ended then dragRelease() end
  local focus
  if GetMouseFoci then focus = GetMouseFoci()[1] elseif GetMouseFocus then focus = GetMouseFocus() end
  local f, swipe = focus, false
  while f and f ~= UIParent and not (f.IsForbidden and f:IsForbidden()) do
    if f.DragBy then
      if f.CanDrag() then
        drag.area, drag.focus, drag.swipe = f, focus, swipe
        drag.x, drag.y = cursor(f)
        dragger:Show()
      end
      return
    end
    local kind = f:GetObjectType()
    if kind == "EditBox" or kind == "Slider" then return end -- (they need the drag themselves)
    swipe = swipe or f.swipe
    f = f:GetParent()
  end
end)

-- Scroll area ---------------------------------------------------------------------------------------
-- content goes into area.child; area:SetContentHeight(h) after filling
function S.Scroll(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(1, 1)
  sf:SetScrollChild(child)
  sf.child = child
  sf:EnableMouseWheel(true)

  local bar = CreateFrame("Slider", nil, sf, "BackdropTemplate")
  bar:SetOrientation("VERTICAL")
  bar:SetWidth(5)
  bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
  bar:SetBackdrop({ bgFile = WHITE })
  bar:SetBackdropColor(1, 0.82, 0, 0.06)
  bar:SetThumbTexture(WHITE)
  bar:GetThumbTexture():SetSize(5, 36)
  bar:GetThumbTexture():SetVertexColor(0.8, 0.65, 0.2, 0.9)
  bar:SetMinMaxValues(0, 0)
  bar:SetValue(0)
  bar:SetScript("OnValueChanged", function(_, v)
    sf:SetVerticalScroll(v)
    if sf.onScroll then sf.onScroll(v) end
  end)
  sf.bar = bar

  sf:SetScript("OnMouseWheel", function(_, d)
    local _, max = bar:GetMinMaxValues()
    bar:SetValue(math.max(0, math.min(max, bar:GetValue() - d * 60)))
  end)
  sf:SetScript("OnSizeChanged", function(s, w)
    child:SetWidth(math.max(1, (w or s:GetWidth()) - 10))
    s:UpdateBar()
  end)
  function sf:UpdateBar()
    local max = math.max(0, (self.contentHeight or 0) - self:GetHeight())
    bar:SetMinMaxValues(0, max)
    if bar:GetValue() > max then bar:SetValue(max) end
    bar:SetShown(max > 0)
  end
  function sf:SetContentHeight(h)
    self.contentHeight = h
    child:SetHeight(math.max(1, h))
    self:UpdateBar()
  end
  function sf:ScrollToTop() bar:SetValue(0); self:SetVerticalScroll(0) end
  sf:EnableMouse(true) -- (held between two cards too)
  function sf.CanDrag() return select(2, bar:GetMinMaxValues()) > 0 end
  function sf.DragBy(d)
    local _, max = bar:GetMinMaxValues()
    bar:SetValue(math.max(0, math.min(max, bar:GetValue() + d)))
  end
  function sf:Width() return math.max(1, self:GetWidth() - 10) end
  return sf
end

-- pool of frames created on demand
function S.Pool(create)
  local p = { used = 0, frames = {} }
  function p:Get()
    self.used = self.used + 1
    local f = self.frames[self.used]
    if not f then f = create(); self.frames[self.used] = f end
    f:Show()
    return f
  end
  function p:ReleaseAll()
    for i = 1, #self.frames do self.frames[i]:Hide() end
    self.used = 0
  end
  return p
end

-- Tabs ----------------------------------------------------------------------------------------------
-- text tab with a gold underline when selected (inside the dark box)
function S.Tab(parent, text, onClick)
  local t = CreateFrame("Button", nil, parent)
  t:SetHeight(26)
  t.text = S.Text(t, "GameFontNormal")
  t.text:SetPoint("CENTER", 0, 1)
  t.text:SetText(text)
  t:SetWidth(t.text:GetStringWidth() + 28)
  t.line = t:CreateTexture(nil, "ARTWORK")
  t.line:SetPoint("BOTTOMLEFT", 6, 0); t.line:SetPoint("BOTTOMRIGHT", -6, 0); t.line:SetHeight(2)
  t.line:SetColorTexture(1, 0.82, 0, 1)
  local hl = t:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture(WHITE); hl:SetVertexColor(1, 0.82, 0, 0.06); hl:SetAllPoints()
  t:SetScript("OnClick", function(self) ns.Sound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB); onClick(self) end)
  function t:SetSelected(sel)
    self.line:SetShown(sel)
    if sel then self.text:SetTextColor(1, 0.82, 0) else self.text:SetTextColor(0.66, 0.62, 0.52) end
  end
  function t:SetLabel(s) self.text:SetText(s); self:SetWidth(self.text:GetStringWidth() + 28) end
  return t
end

-- side tab of the quest log (outside the window, on its right edge), with an unread badge
function S.SideTab(parent, icon, tooltip, onClick)
  local t = CreateFrame("Button", nil, parent)
  t.icon = t:CreateTexture(nil, "ARTWORK")
  t.icon:SetTexture(icon)
  local function side(tex, name)
    tex:SetAtlas(name, true)
    tex:SetWidth(tex:GetWidth() + 8)
    tex:SetPoint("CENTER")
  end
  if atlasExists("questlog-tab-side") then
    t:SetSize(51, 55)
    local bg = t:CreateTexture(nil, "BACKGROUND")
    side(bg, "questlog-tab-side")
    t.icon:SetSize(30, 30)
    t.icon:SetPoint("CENTER", -2, 1)
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.selected = t:CreateTexture(nil, "OVERLAY")
    side(t.selected, "QuestLog-Tab-side-Glow-select")
    local hl = t:CreateTexture(nil, "HIGHLIGHT")
    side(hl, "QuestLog-Tab-side-Glow-hover")
    hl:SetBlendMode("ADD")
  else
    t:SetSize(42, 42)
    local bg = t:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.04, 0.02, 1)
    t.icon:SetPoint("TOPLEFT", 4, -4)
    t.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    t.icon:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    local border = CreateFrame("Frame", nil, t, "BackdropTemplate")
    border:SetPoint("TOPLEFT", -3, 3)
    border:SetPoint("BOTTOMRIGHT", 3, -3)
    border:SetBackdrop({ edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 16 })
    t.selected = border:CreateTexture(nil, "OVERLAY")
    t.selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    t.selected:SetBlendMode("ADD")
    t.selected:SetAllPoints(t.icon)
    local hl = t:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints(t.icon)
  end
  t.selected:Hide()
  -- unread counter (red bubble)
  t.badge = CreateFrame("Frame", nil, t)
  t.badge:SetSize(18, 18)
  t.badge:SetPoint("TOPRIGHT", -2, -2)
  t.badge:SetFrameLevel(t:GetFrameLevel() + 5)
  local bb = t.badge:CreateTexture(nil, "ARTWORK")
  bb:SetAllPoints()
  bb:SetTexture(WHITE)
  bb:SetVertexColor(0.8, 0.1, 0.08, 1)
  if bb.SetMask then pcall(bb.SetMask, bb, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  t.badge.text = S.Text(t.badge, "GameFontHighlightSmall")
  t.badge.text:SetPoint("CENTER", 0, 0)
  t.badge:Hide()
  function t:SetBadge(n)
    self.badge:SetShown(n and n > 0)
    self.badge.text:SetText(n and (n > 99 and "99" or tostring(n)) or "")
  end
  function t:SetSelected(sel) self.selected:SetShown(sel) end
  S.Tooltip(t, tooltip)
  t:SetScript("OnClick", function(self) ns.Sound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB); onClick(self) end)
  return t
end

-- Drop-down menu ------------------------------------------------------------------------------------
-- game button with a little arrow; the menu is a gold-bordered dark panel, closed by a click anywhere.
-- options: table or function returning { { value, text }, ... }
function S.Dropdown(parent, width, options, getValue, onSelect, tooltip)
  local b = S.Button(parent, "", width, 22)
  b.fitWidth = width - 22
  if S.phone then
    ns.Phone.Glyph(b, "down", 12, C.muted, "OVERLAY"):SetPoint("RIGHT", -9, 0)
    b.label:SetPoint("CENTER", -6, 0)
  else
    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    arrow:SetSize(12, 12)
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetRotation(-math.pi / 2)
  end

  local menu, catcher
  local rows = {}
  local function opts() return type(options) == "function" and options() or options end
  local function close()
    if menu then menu:Hide() end
    if catcher then catcher:Hide() end
  end
  -- current value; nil while the owner is not filled yet (a dialog built before it is opened)
  local function current()
    local ok, v = pcall(getValue)
    if ok then return v end
  end
  local function refresh()
    local v = current()
    for _, o in ipairs(opts()) do if o[1] == v then b:SetText(o[2]) return end end
    b:SetText("")
  end
  b.Refresh = refresh

  local function open()
    if not menu then
      catcher = CreateFrame("Button", nil, UIParent)
      catcher:SetAllPoints(UIParent)
      catcher:SetFrameStrata("TOOLTIP")
      catcher:RegisterForClicks("AnyUp")
      catcher:SetScript("OnClick", close)
      menu = S.Panel(UIParent)
      menu:SetFrameStrata("TOOLTIP")
      menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
      menu:SetClampedToScreen(true)
      menu:EnableMouse(true)
    end
    local list, v = opts(), current()
    local w = math.max(width, 120)
    for i, o in ipairs(list) do
      local r = rows[i]
      if not r then
        r = CreateFrame("Button", nil, menu)
        r:SetHeight(20)
        r.text = S.Text(r, "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 20, 0)
        r.check = r:CreateTexture(nil, "ARTWORK")
        r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        r.check:SetSize(16, 16)
        r.check:SetPoint("LEFT", 2, 0)
        if S.phone then
          ns.Phone.SetGlyph(r.check, "check")
          r.check:SetVertexColor(unpack(C.gold))
          r.check:SetSize(13, 13)
        end
        S.Hover(r, 8)
        rows[i] = r
      end
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 20)
      r:SetPoint("TOPRIGHT", -8, -8 - (i - 1) * 20)
      r.text:SetText(o[2])
      w = math.max(w, r.text:GetStringWidth() + 46)
      r.check:SetShown(o[1] == v)
      r:SetScript("OnClick", function()
        close()
        ns.Sound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        onSelect(o[1])
        refresh()
      end)
      r:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    menu:SetSize(w, #list * 20 + 16)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
    catcher:Show()
    menu:Show()
    if S.MenuShown then S.MenuShown(menu) end
  end
  b:SetScript("OnClick", function()
    if menu and menu:IsShown() then close() else open() end
  end)
  b:HookScript("OnHide", close)
  if tooltip then S.Tooltip(b, tooltip) end
  refresh()
  return b
end

-- context menu at the cursor: items = { { text, fn, disabled }, ... }
local ctx, ctxCatcher, ctxRows = nil, nil, {}
function S.ContextMenu(owner, items)
  if not ctx then
    ctxCatcher = CreateFrame("Button", nil, UIParent)
    ctxCatcher:SetAllPoints(UIParent)
    ctxCatcher:SetFrameStrata("TOOLTIP")
    ctxCatcher:RegisterForClicks("AnyUp")
    ctxCatcher:SetScript("OnClick", function() ctx:Hide(); ctxCatcher:Hide() end)
    ctx = S.Panel(UIParent)
    ctx:SetFrameStrata("TOOLTIP")
    ctx:SetFrameLevel(ctxCatcher:GetFrameLevel() + 10)
    ctx:SetClampedToScreen(true)
    ctx:EnableMouse(true)
  end
  local w = 140
  for i, it in ipairs(items) do
    local r = ctxRows[i]
    if not r then
      r = CreateFrame("Button", nil, ctx)
      r:SetHeight(20)
      r.text = S.Text(r, "GameFontHighlightSmall")
      r.text:SetPoint("LEFT", 8, 0)
      local hl = r:CreateTexture(nil, "HIGHLIGHT")
      hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
      hl:SetBlendMode("ADD")
      hl:SetAllPoints()
      ctxRows[i] = r
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 6, -8 - (i - 1) * 20)
    r:SetPoint("TOPRIGHT", -6, -8 - (i - 1) * 20)
    r.text:SetText(it[1])
    r.text:SetTextColor(unpack(it[3] and C.dim or C.text))
    r:SetEnabled(not it[3])
    w = math.max(w, r.text:GetStringWidth() + 30)
    r:SetScript("OnClick", function() ctx:Hide(); ctxCatcher:Hide(); it[2]() end)
    r:Show()
  end
  for i = #items + 1, #ctxRows do ctxRows[i]:Hide() end
  ctx:SetSize(w, #items * 20 + 16)
  local x, y = GetCursorPosition()
  local sc = UIParent:GetEffectiveScale()
  ctx:ClearAllPoints()
  ctx:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc, y / sc)
  ctxCatcher:Show()
  ctx:Show()
end

-- Avatars -------------------------------------------------------------------------------------------
local RACE_ATLAS = {
  Human = "human", Orc = "orc", Dwarf = "dwarf", NightElf = "nightelf", Scourge = "undead", Tauren = "tauren",
  Gnome = "gnome", Troll = "troll", Goblin = "goblin", BloodElf = "bloodelf", Draenei = "draenei",
  Worgen = "worgen", Pandaren = "pandaren", Nightborne = "nightborne", HighmountainTauren = "highmountain",
  VoidElf = "voidelf", LightforgedDraenei = "lightforged", ZandalariTroll = "zandalari", KulTiran = "kultiran",
  DarkIronDwarf = "darkirondwarf", Vulpera = "vulpera", MagharOrc = "magharorc", Mechagnome = "mechagnome",
  Dracthyr = "dracthyr", EarthenDwarf = "earthen",
}

-- round portrait: race picture, class icon when the race art is missing; ring = gold (story) circle
function S.Avatar(parent, size)
  local a = CreateFrame("Button", nil, parent)
  a:SetSize(size, size)
  -- round pieces are our own images (adds/ring, adds/disc): a mask does not cut a plain color texture
  -- on this client, which left a square frame. Only the picture itself goes through the portrait mask.
  local RING = "Interface\\AddOns\\" .. ADDON .. "\\adds\\ring"
  local DISC = "Interface\\AddOns\\" .. ADDON .. "\\adds\\disc"
  -- dark disc behind the picture
  a.under = a:CreateTexture(nil, "BACKGROUND")
  a.under:SetAllPoints()
  a.under:SetTexture(DISC)
  a.under:SetVertexColor(unpack(C.under))
  -- the picture, inside the ring. The round cut is a mask of its own, placed on the circle: the picture
  -- may then be larger than the circle, which hides the square frame drawn around every game icon
  -- (a masked texture can't be cropped with tex coords).
  local inset = size * 0.075
  a.tex = a:CreateTexture(nil, "ARTWORK")
  if a.CreateMaskTexture and a.tex.AddMaskTexture then
    a.mask = a:CreateMaskTexture()
    a.mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    a.mask:SetPoint("TOPLEFT", inset, -inset)
    a.mask:SetPoint("BOTTOMRIGHT", -inset, inset)
    a.tex:AddMaskTexture(a.mask)
  elseif a.tex.SetMask then
    pcall(a.tex.SetMask, a.tex, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  end
  -- zoom: 0 for portraits (made for a circle), more for square icons (their frame stays outside)
  function a:Zoom(z)
    local w = self:GetWidth()
    local grow = self.mask and (w - 2 * inset) * (z or 0) or 0
    self.tex:ClearAllPoints()
    self.tex:SetPoint("TOPLEFT", inset - grow, -(inset - grow))
    self.tex:SetPoint("BOTTOMRIGHT", -(inset - grow), inset - grow)
  end
  a:Zoom(0)
  -- the circle follows a resize (cards change the avatar size)
  a:SetScript("OnSizeChanged", function(self, w)
    inset = (w or self:GetWidth()) * 0.075
    if self.mask then
      self.mask:ClearAllPoints()
      self.mask:SetPoint("TOPLEFT", inset, -inset)
      self.mask:SetPoint("BOTTOMRIGHT", -inset, inset)
    end
    self.circ:ClearAllPoints()
    self.circ:SetPoint("TOPLEFT", inset, -inset)
    self.circ:SetPoint("BOTTOMRIGHT", -inset, inset)
    self:Zoom(self.zoom)
  end)
  -- class icons cut from a sheet: no mask (a masked texture can't take tex coords; these are round already)
  a.circ = a:CreateTexture(nil, "ARTWORK", nil, 1)
  a.circ:SetPoint("TOPLEFT", inset, -inset)
  a.circ:SetPoint("BOTTOMRIGHT", -inset, inset)
  a.circ:Hide()
  -- gold ring on top, hiding the edge of the picture
  a.ring = a:CreateTexture(nil, "OVERLAY")
  a.ring:SetAllPoints()
  a.ring:SetTexture(RING)
  a.ring:SetVertexColor(unpack(C.ring))
  local hl = a:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(a.circ)
  hl:SetTexture(DISC)
  hl:SetVertexColor(1, 0.9, 0.5, 0.15)
  -- race file name ("Orc"), sex (2 male, 3 female), class file name
  function a:SetPlayer(race, sex, class)
    local r = race and RACE_ATLAS[race]
    local g = sex == 3 and "female" or "male"
    self.circ:Hide()
    self.tex:Show()
    self.zoom = 0
    if r and atlasExists("raceicon128-" .. r .. "-" .. g) then
      self.tex:SetAtlas("raceicon128-" .. r .. "-" .. g)
      self.zoom = 0.06
    elseif class and atlasExists("classicon-" .. class:lower()) then
      self.tex:SetAtlas("classicon-" .. class:lower())
      self.zoom = 0.1
    elseif class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
      self.tex:Hide()
      self.circ:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
      self.circ:SetTexCoord(unpack(CLASS_ICON_TCOORDS[class]))
      self.circ:Show()
    else
      -- nothing known about this player yet: the Twittorc emblem
      self.tex:SetTexture(ns.EMBLEM)
    end
    self:Zoom(self.zoom)
  end
  -- picture chosen by the player: av = nil (race portrait), "c" (class emblem), or an icon file id
  function a:SetPicture(race, sex, class, av)
    if av == "c" and class then
      self:SetPlayer(nil, nil, class)
    elseif type(av) == "number" then
      self.circ:Hide()
      self.tex:Show()
      self.tex:SetTexture(av)
      self.zoom = 0.16
      self:Zoom(self.zoom)
    else
      self:SetPlayer(race, sex, class)
    end
  end
  -- a player by full name, with the picture of their profile
  function a:SetName(full)
    local c, r, s, av = ns.Identity.Look(full)
    self:SetPicture(r, s, c, av)
  end
  -- grey for players offline
  function a:SetDesaturated(on)
    self.tex:SetDesaturated(on)
    self.circ:SetDesaturated(on)
  end
  -- story ring: bright gold (unseen story), dim (seen), trim (none)
  function a:SetRing(state)
    self.ring:SetVertexColor(unpack(state == "new" and C.ringNew or state == "seen" and C.ringSeen or C.ring))
  end
  return a
end

-- thin gold rule
function S.Rule(parent, alpha)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetHeight(1)
  t:SetColorTexture(0.6, 0.5, 0.2, alpha or 0.6)
  return t
end

-- Popups --------------------------------------------------------------------------------------------
-- link to copy (the game cannot open web pages)
StaticPopupDialogs["TWITTORC_COPY"] = {
  text = "%s",
  button1 = OKAY,
  hasEditBox = true,
  editBoxWidth = 300,
  OnShow = function(self, data)
    local box = self.editBox or self.EditBox
    if box then box:SetText(data or ""); box:HighlightText(); box:SetFocus() end
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
  EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}
function S.CopyPopup(text, link)
  StaticPopup_Show("TWITTORC_COPY", text, nil, link)
end

StaticPopupDialogs["TWITTORC_CONFIRM"] = {
  text = "%s",
  button1 = YES, button2 = NO,
  OnAccept = function(_, data) if data then data() end end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}
function S.Confirm(text, fn)
  StaticPopup_Show("TWITTORC_CONFIRM", text, nil, fn)
end
