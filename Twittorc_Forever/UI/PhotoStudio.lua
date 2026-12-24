-- Twittorc (Forever): the Photo studio. Composes a photo of my character where I stand (pose, angle,
-- zoom, filter, backdrop, frame), and can also save a real screenshot (interface hidden) to the disk.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Scene = ns.Scene

local Studio = {}
ns.PhotoStudio = Studio

local W, H = 640, 560
local frame, ph, onDone

local function labeled(list)
  return function()
    local out = {}
    for _, o in ipairs(list) do out[#out + 1] = { o[1], L[o[2]] } end
    return out
  end
end

-- real screenshot without the interface (not in combat: hiding the interface is protected then)
local function realScreenshot()
  if InCombatLockdown() then ns.Print(L["Not possible in combat."]) return end
  local shown = UIParent:IsShown()
  if shown then UIParent:Hide() end
  C_Timer.After(0.1, function()
    Screenshot()
    C_Timer.After(0.4, function()
      if shown and not InCombatLockdown() then UIParent:Show() end
      ns.Print(L["Screenshot saved in the Screenshots folder of the game."])
    end)
  end)
end

local function create()
  frame = S.Dialog("TwittorcPhotoStudio", W, H, L["Photo studio"])
  frame.scene = Scene.Create(frame)
  frame.scene:SetPoint("TOP", 0, -40)
  frame.scene:SetSize(W - 40, math.floor((W - 40) * 0.56))
  -- drag on the picture turns the character
  frame.scene:EnableMouse(true)
  frame.scene:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  frame.scene:SetScript("OnMouseUp", function(self) self.dragX = nil end)
  frame.scene:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    local d = (x - self.dragX) / 2
    self.dragX = x
    local v = ((ph.f or 0) + d + 180) % 360 - 180
    self:SetFacingDeg(math.floor(v))
    frame.rotate:SetValue(math.floor(v))
  end)
  frame.scene:EnableMouseWheel(true)
  frame.scene:SetScript("OnMouseWheel", function(_, d)
    frame.zoom:SetValue(math.max(0, math.min(100, (ph.z or 30) + d * 8)))
  end)

  local top = -40 - frame.scene:GetHeight() - 14
  local col1, col2 = 24, W / 2 + 6

  frame.labels = {}
  local function label(text, x, y)
    local fs = S.Text(frame, "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    frame.labels[#frame.labels + 1] = fs
    return fs
  end
  label(L["Pose"], col1, top)
  frame.pose = S.Dropdown(frame, 150, labeled(Scene.POSES), function() return ph.a end, function(v) frame.scene:SetPose(v) end)
  frame.pose:SetPoint("TOPLEFT", col1 + 80, top + 4)
  label(L["Filter"], col2, top)
  frame.filter = S.Dropdown(frame, 150, labeled(Scene.FILTERS), function() return ph.fl end,
    function(v) ph.fl = v; frame.scene:Render(ph, ns.Me(), true) end)
  frame.filter:SetPoint("TOPLEFT", col2 + 80, top + 4)
  top = top - 32
  label(L["Backdrop"], col1, top)
  frame.backdrop = S.Dropdown(frame, 150, labeled(Scene.BACKDROPS), function() return ph.bg end,
    function(v) ph.bg = v; frame.scene:Render(ph, ns.Me(), true) end)
  frame.backdrop:SetPoint("TOPLEFT", col1 + 80, top + 4)
  frame.frameCheck = S.Check(frame, L["Gold frame"], function(_, on) ph.fr = on or nil; frame.scene:Render(ph, ns.Me(), true) end)
  frame.frameCheck:SetPoint("TOPLEFT", col2, top + 6)
  top = top - 44
  frame.rotate = S.Slider(frame, W / 2 - 50, -180, 180, 5, function(v, user)
    if user then frame.scene:SetFacingDeg(v) end
    frame.rotate.label:SetText(L["Angle"])
  end)
  frame.rotate:SetPoint("TOPLEFT", col1, top)
  frame.zoom = S.Slider(frame, W / 2 - 50, 0, 100, 5, function(v)
    frame.scene:SetZoom(v)
    frame.zoom.label:SetText(L["Zoom"])
  end)
  frame.zoom:SetPoint("TOPLEFT", col2, top)

  frame.shot = S.Button(frame, L["Real screenshot"], 150, 24, realScreenshot)
  frame.shot:SetPoint("BOTTOMLEFT", 20, 18)
  S.Tooltip(frame.shot, L["Real screenshot"], L["Saves a full screen picture without the interface in the Screenshots folder of the game (to share outside the game)."])
  frame.retake = S.Button(frame, L["Retake here"], 130, 24, function()
    local keep = { a = ph.a, f = ph.f, z = ph.z, fl = ph.fl, fr = ph.fr, bg = ph.bg }
    ph = Scene.Capture()
    for k, v in pairs(keep) do ph[k] = v end
    frame.scene:Render(ph, ns.Me(), true)
  end)
  frame.retake:SetPoint("LEFT", frame.shot, "RIGHT", 8, 0)
  frame.use = S.Button(frame, L["Use this photo"], 150, 24, function()
    local done = onDone
    S.Close(frame)
    if done then done(Scene.Sanitize(ph)) else ns.Composer.Open({ ph = Scene.Sanitize(ph) }) end
  end)
  frame.use:SetPoint("BOTTOMRIGHT", -20, 18)
  frame.hint = S.Text(frame, "GameFontDisableSmall")
  frame.hint:SetPoint("BOTTOM", 0, 48)
  frame.hint:SetText(L["Drag the picture to turn, wheel to zoom."])
end

-- the phone: one column under the picture
local function toPhone()
  local w = frame:GetWidth() - 28
  frame.scene:SetPoint("TOP", 0, -54)
  frame.scene:SetSize(w, math.floor(w * 0.7))
  local y = -54 - frame.scene:GetHeight() - 8
  frame.hint:ClearAllPoints()
  frame.hint:SetPoint("TOP", 0, y)
  y = y - 24
  for i, row in ipairs({ frame.pose, frame.filter, frame.backdrop }) do
    row:ClearAllPoints()
    row:SetPoint("TOPRIGHT", -14, y)
    frame.labels[i]:ClearAllPoints()
    frame.labels[i]:SetPoint("TOPLEFT", 18, y - 5)
    y = y - 32
  end
  frame.frameCheck:ClearAllPoints()
  frame.frameCheck:SetPoint("TOPLEFT", 16, y)
  y = y - 44
  for i, s in ipairs({ frame.rotate, frame.zoom }) do
    s:ClearAllPoints()
    s:SetWidth(w / 2 - 10)
    s:SetPoint("TOPLEFT", 16 + (i - 1) * (w / 2 + 6), y)
  end
  frame.shot:ClearAllPoints()
  frame.shot:SetPoint("BOTTOMLEFT", 14, 66)
  frame.retake:ClearAllPoints()
  frame.retake:SetPoint("BOTTOMRIGHT", -14, 66)
  frame.use:ClearAllPoints()
  frame.use:SetSize(w, 34)
  frame.use:SetPoint("BOTTOM", 0, 24)
  S.Primary(frame.use)
end

-- done(ph): called with the photo (else a new post is opened with it)
function Studio.Open(done)
  if not frame then
    create()
    if S.phone then toPhone() end
  end
  onDone = done
  ph = Scene.Capture()
  frame:Show()
  frame.scene:Render(ph, ns.Me(), true)
  frame.rotate:SetValue(ph.f)
  frame.zoom:SetValue(ph.z)
  frame.frameCheck:SetChecked(ph.fr and true or false)
  frame.pose.Refresh(); frame.filter.Refresh(); frame.backdrop.Refresh()
  frame:Hide()
  S.Open(frame, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
end
