-- Twittorc (Forever): page in the game's options (Esc > Options > AddOns): icon, name, version, where
-- the settings are, and a button that opens the addon window.
local ADDON, ns = ...
local L = ns.L
local S = ns.Skin

local function closeGameSettings()
  if SettingsPanel and SettingsPanel:IsShown() then
    if SettingsPanel.Close then pcall(SettingsPanel.Close, SettingsPanel, true) else HideUIPanel(SettingsPanel) end
  end
  if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
  if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
end

local function buildSettingsPanel(panel)
  local icon = panel:CreateTexture(nil, "ARTWORK")
  icon:SetSize(48, 48)
  icon:SetPoint("TOPLEFT", 16, -16)
  icon:SetTexture(ns.ADDON_ICON)
  local title = S.Text(panel, "GameFontNormalHuge")
  title:SetPoint("LEFT", icon, "RIGHT", 12, 6)
  title:SetText(ns.TITLE)
  local version = S.Text(panel, "GameFontHighlightSmall", "muted")
  version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
  version:SetText("v" .. ns.VERSION .. " · " .. L["by Daeler"])
  local hint = S.Para(panel, "GameFontHighlight")
  hint:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -18)
  hint:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  hint:SetText(L["All settings are in the Twittorc window (Settings tab). You can also open it with /torc."])
  local open = S.Button(panel, L["Open Twittorc"], 200, 28, function()
    closeGameSettings()
    ns.UI.Open("settings")
  end)
  open:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -14)
end

local function registerSettings()
  local panel = CreateFrame("Frame")
  panel.name = ns.TITLE
  panel:SetScript("OnShow", function(self)
    if not self.built then self.built = true; buildSettingsPanel(self) end
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  end
end
registerSettings()
