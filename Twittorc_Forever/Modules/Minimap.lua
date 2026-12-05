-- Twittorc (Forever): the round gold minimap button of the game (31x31, tracking border) and the entry
-- in the game's addon menu (top right of the minimap), always there even when the button is hidden.
local ADDON, ns = ...
local L = ns.L

local M = {}
ns.Minimap = M

local OFFSET = 10

local function place(b)
  local a = math.rad(ns.global.minimapAngle or 200)
  local x, y = math.cos(a), math.sin(a)
  local w, h = Minimap:GetWidth() / 2 + OFFSET, Minimap:GetHeight() / 2 + OFFSET
  if GetMinimapShape and GetMinimapShape() == "SQUARE" then
    x = math.max(-w, math.min(x * (math.sqrt(2 * w ^ 2) - OFFSET), w))
    y = math.max(-h, math.min(y * (math.sqrt(2 * h ^ 2) - OFFSET), h))
  else
    x, y = x * w, y * h
  end
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

-- left: window, right: new shout, ctrl: photo studio
function M.Click(btn)
  if IsControlKeyDown() then ns.PhotoStudio.Open()
  elseif btn == "RightButton" then ns.Composer.Open()
  else ns.UI.Toggle() end
end

local function tooltip()
  GameTooltip:AddLine("Twittorc |cff33ff99Forever|r")
  local n = ns.Notifications and ns.Notifications.Unread() or 0
  if n > 0 then GameTooltip:AddLine(string.format(L["%d new notifications"], n), 1, 0.82, 0) end
  GameTooltip:AddLine(L["Left-click: open"], 1, 1, 1)
  GameTooltip:AddLine(L["Right-click: new shout"], 1, 1, 1)
  GameTooltip:AddLine(L["Ctrl-click: photo studio"], 1, 1, 1)
end

local function addToCompartment()
  local c = AddonCompartmentFrame
  if not (c and c.RegisterAddon) then return end
  pcall(c.RegisterAddon, c, {
    text = "Twittorc (Forever)",
    icon = ns.ADDON_ICON,
    notCheckable = true,
    func = function(_, input) M.Click(type(input) == "table" and input.buttonName or "LeftButton") end,
    funcOnEnter = function(menuButton)
      GameTooltip:SetOwner(menuButton, "ANCHOR_LEFT")
      tooltip()
      GameTooltip:Show()
    end,
    funcOnLeave = function() GameTooltip:Hide() end,
  })
end

function M.Apply()
  if M.button then M.button:SetShown(ns.global.minimap) end
end

ns.OnLogin(function()
  addToCompartment()
  local b = CreateFrame("Button", "TwittorcMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20); icon:SetPoint("TOPLEFT", 7, -5)
  icon:SetTexture(ns.ADDON_ICON)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53); border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b:SetScript("OnClick", function(_, btn) M.Click(btn) end)
  b:SetScript("OnDragStart", function(s)
    s:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      ns.global.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
      place(s)
    end)
  end)
  b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(s)
    GameTooltip:SetOwner(s, "ANCHOR_LEFT")
    tooltip()
    GameTooltip:AddLine(L["Drag: move"], 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place(b)
  Minimap:HookScript("OnSizeChanged", function() place(b) end)
  C_Timer.After(2, function() place(b) end)
  M.button = b
  M.Apply()
end)
