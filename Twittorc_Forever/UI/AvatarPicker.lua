-- Twittorc (Forever): profile picture chooser. The race portrait (default), the class emblem, or any
-- icon: one of my mounts, one of my pets, or any icon of the game. Only a number travels on the network.
local _, ns = ...
local L = ns.L
local S = ns.Skin

local Picker = {}
ns.AvatarPicker = Picker

local CELL, GAP = 40, 6
local frame
local state = { av = nil, source = "mounts", list = {} }

-- Icon lists (built once) ------------------------------------------------------------------------------
local cache = {}

local function addIcon(list, seen, icon)
  if type(icon) == "number" and icon > 0 and not seen[icon] then
    seen[icon] = true
    list[#list + 1] = icon
  end
end

local function mountIcons()
  local list, seen = {}, {}
  local J = C_MountJournal
  if J and J.GetMountIDs and J.GetMountInfoByID then
    for _, id in ipairs(J.GetMountIDs() or {}) do
      local ok, _, _, icon, _, _, _, _, _, _, _, collected = pcall(J.GetMountInfoByID, id)
      if ok and collected then addIcon(list, seen, icon) end
    end
  end
  return list
end

local function petIcons()
  local list, seen = {}, {}
  local P = C_PetJournal
  if P and P.GetNumPets and P.GetPetInfoByIndex then
    local ok, n = pcall(P.GetNumPets)
    for i = 1, (ok and n or 0) do
      local ok2, _, _, owned, _, _, _, _, _, icon = pcall(P.GetPetInfoByIndex, i)
      if ok2 and owned then addIcon(list, seen, icon) end
    end
  end
  return list
end

local function gameIcons()
  local list, seen = {}, {}
  for _, fn in ipairs({ GetLooseMacroIcons, GetMacroIcons, GetLooseMacroItemIcons, GetMacroItemIcons }) do
    if type(fn) == "function" then
      local t = {}
      pcall(fn, t)
      for _, icon in ipairs(t) do addIcon(list, seen, tonumber(icon)) end
    end
  end
  return list
end

local SOURCES = {
  { key = "mounts", label = function() return L["My mounts"] end, build = mountIcons },
  { key = "pets", label = function() return L["My pets"] end, build = petIcons },
  { key = "all", label = function() return L["All icons"] end, build = gameIcons },
}

local function listOf(key)
  if not cache[key] then
    for _, s in ipairs(SOURCES) do if s.key == key then cache[key] = s.build() end end
  end
  return cache[key] or {}
end

-- Window ----------------------------------------------------------------------------------------------
local function preview()
  local _, class = UnitClass("player")
  local _, race = UnitRace("player")
  frame.avatar:SetPicture(race, UnitSex("player"), class, state.av)
  frame.raceBtn:SetEnabled(state.av ~= nil)
  frame.classBtn:SetEnabled(state.av ~= "c")
end

-- only the rows in view are drawn: "All icons" holds thousands
local function render()
  local list = state.list
  local step = CELL + GAP
  local cols = math.max(1, math.floor((frame.scroll:Width() + GAP) / step))
  local rows = math.ceil(#list / cols)
  frame.scroll:SetContentHeight(rows * step)
  local first = math.floor(frame.scroll:GetVerticalScroll() / step)
  local last = math.min(rows - 1, first + math.ceil(frame.scroll:GetHeight() / step) + 1)
  frame.cells:ReleaseAll()
  for row = first, last do
    for col = 0, cols - 1 do
      local icon = list[row * cols + col + 1]
      if not icon then break end
      local b = frame.cells:Get()
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", col * step, -row * step)
      b.icon:SetTexture(icon)
      b.value = icon
      b.sel:SetShown(state.av == icon)
    end
  end
  frame.empty:SetShown(#list == 0)
end

local function showSource(key)
  state.source = key
  state.list = listOf(key)
  for k, t in pairs(frame.tabs) do t:SetSelected(k == key) end
  frame.scroll:ScrollToTop()
  render()
end

local function cell()
  local b = CreateFrame("Button", nil, frame.scroll.child)
  b:SetSize(CELL, CELL)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.sel = b:CreateTexture(nil, "OVERLAY")
  b.sel:SetPoint("TOPLEFT", -4, 4); b.sel:SetPoint("BOTTOMRIGHT", 4, -4)
  b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  b.sel:SetBlendMode("ADD")
  b.sel:SetVertexColor(unpack(S.C.gold))
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnClick", function(self)
    state.av = self.value
    ns.Sound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON)
    preview()
    render()
  end)
  return b
end

local function create()
  frame = S.Dialog("TwittorcAvatarPicker", 480, 540, L["Profile picture"])
  if not S.phone then frame:SetFrameStrata("FULLSCREEN_DIALOG") end

  frame.avatar = S.Avatar(frame, 72)
  frame.avatar:SetPoint("TOPLEFT", 24, -40)
  frame.avatar:EnableMouse(false)
  frame.raceBtn = S.Button(frame, L["Race portrait"], 150, 24, function() state.av = nil; preview(); render() end)
  frame.raceBtn:SetPoint("TOPLEFT", frame.avatar, "TOPRIGHT", 16, -8)
  frame.classBtn = S.Button(frame, L["Class emblem"], 150, 24, function() state.av = "c"; preview(); render() end)
  frame.classBtn:SetPoint("LEFT", frame.raceBtn, "RIGHT", 8, 0)
  local hint = S.Text(frame, "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", frame.raceBtn, "BOTTOMLEFT", 2, -10)
  hint:SetText(L["Or pick an icon below."])

  frame.tabs = {}
  local x = 20
  for _, s in ipairs(SOURCES) do
    local t = S.Tab(frame, s.label(), function() showSource(s.key) end)
    t:SetPoint("TOPLEFT", x, -124)
    x = x + t:GetWidth() + 2
    frame.tabs[s.key] = t
  end
  local box = S.Box(frame, 0.9)
  box:SetPoint("TOPLEFT", 18, -152)
  box:SetPoint("BOTTOMRIGHT", -18, 52)
  frame.scroll = S.Scroll(box)
  frame.scroll:SetPoint("TOPLEFT", 8, -8)
  frame.scroll:SetPoint("BOTTOMRIGHT", -6, 8)
  frame.scroll.onScroll = render
  frame.scroll:HookScript("OnSizeChanged", function() if frame:IsShown() then render() end end)
  frame.cells = S.Pool(cell)
  frame.empty = S.Para(box, "GameFontDisable")
  frame.empty:SetPoint("TOP", 0, -40)
  frame.empty:SetWidth(360)
  frame.empty:SetJustifyH("CENTER")
  frame.empty:SetText(L["Nothing to show here."])

  frame.use = S.Button(frame, L["Use this picture"], 150, 24, function()
    S.Close(frame)
    if frame.onPick then frame.onPick(state.av) end
  end)
  frame.use:SetPoint("BOTTOMRIGHT", -20, 18)
  frame.cancel = S.Button(frame, CANCEL or "Cancel", 100, 24, function() S.Close(frame) end)
  frame.cancel:SetPoint("RIGHT", frame.use, "LEFT", -8, 0)
  if S.phone then
    local w = frame:GetWidth() - 28
    frame.avatar:SetPoint("TOPLEFT", 16, -56)
    frame.raceBtn:SetWidth(123); frame.raceBtn.fitWidth = 111; frame.raceBtn:SetText(L["Race portrait"])
    frame.classBtn:SetWidth(123); frame.classBtn.fitWidth = 111; frame.classBtn:SetText(L["Class emblem"])
    frame.raceBtn:SetPoint("TOPLEFT", frame.avatar, "TOPRIGHT", 12, -10)
    local list = {}
    for i, s in ipairs(SOURCES) do list[i] = frame.tabs[s.key] end
    for _, t in ipairs(list) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", 14, -142) end
    S.FitTabs(list, w)
    box:SetPoint("TOPLEFT", 14, -180)
    box:SetPoint("BOTTOMRIGHT", -14, 72)
    frame.empty:SetWidth(280)
    frame.cancel:Hide()
    frame.use:ClearAllPoints()
    frame.use:SetSize(w, 34)
    frame.use:SetPoint("BOTTOM", 0, 24)
    S.Primary(frame.use)
  end
end

-- current: nil / "c" / icon id; onPick(av) when the player confirms
function Picker.Open(current, onPick)
  if not frame then create() end
  state.av = current
  frame.onPick = onPick
  preview()
  S.Open(frame, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
  showSource(state.source)
end
