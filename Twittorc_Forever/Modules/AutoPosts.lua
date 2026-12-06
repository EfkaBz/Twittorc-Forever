-- Twittorc (Forever): moments worth sharing. An achievement, a new level, an epic item: a small toast
-- slides in and offers to share it (or it is posted right away, or nothing: settings). Boss kills are
-- never offered (too frequent). Only game events: never the combat log.
local _, ns = ...
local L = ns.L
local S = ns.Skin

local DURATION = 20   -- seconds a toast stays up (paused while the mouse is over it)
local W, H = 340, 84

local toast, queue = nil, {}

local function post(fields)
  ns.Posts.Create(fields)
end

local showNext

-- slides out (fade + small rise), then the next moment in the queue
local function done()
  if not toast or toast.leaving then return end
  toast.leaving = true
  toast.slideIn:Stop()
  toast.slideOut:Play()
end

local function finish()
  toast.leaving = nil
  toast:Hide()
  table.remove(queue, 1)
  if queue[1] then C_Timer.After(0.15, showNext) end
end

function showNext()
  local item = queue[1]
  if not item or toast.leaving then return end
  toast.icon:SetTexture(item.icon or ns.ADDON_ICON)
  toast.title:SetText(item.title)
  toast.text:SetText(item.text or "")
  toast.text:SetTextColor(1, 1, 1)
  toast.more:SetText(#queue > 1 and ("+" .. (#queue - 1)) or "")
  toast.share:Enable(); toast.write:Enable()
  toast.share:Show(); toast.write:Show()
  toast.item = item
  toast.left = DURATION
  toast.bar:SetMinMaxValues(0, DURATION)
  toast.bar:SetValue(DURATION)
  toast.bar:Show()
  toast.glow:SetAlpha(0)
  toast:SetAlpha(1)
  toast:Show()
  toast.slideIn:Play()
  ns.Sound(SOUNDKIT and SOUNDKIT.UI_IG_STORE_WINDOW_OPEN_BUTTON or 856)
end

-- the toast says it is shared for a moment, then leaves
local function shared()
  toast.share:Hide(); toast.write:Hide()
  toast.bar:Hide()
  toast.text:SetText(L["Shared on Twittorc!"])
  toast.text:SetTextColor(unpack(S.C.good))
  toast.glow:SetAlpha(0)
  toast.flash:Play()
  toast.left = 1.4
  ns.Sound(SOUNDKIT and SOUNDKIT.UI_70_ARTIFACT_FORGE_TOAST_TRAIT_AVAILABLE or 857)
end

local function savePos()
  local point, _, rel, x, y = toast:GetPoint(1)
  ns.global.toastPos = { point, rel, x, y }
end

local function create()
  toast = S.Panel(UIParent)
  toast:SetSize(W, H)
  local pos = ns.global.toastPos
  if pos then toast:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else toast:SetPoint("TOP", 0, -150) end
  toast:SetFrameStrata("DIALOG")
  toast:SetClampedToScreen(true)
  toast:EnableMouse(true)
  toast:SetMovable(true)
  toast:RegisterForDrag("LeftButton")
  toast:SetScript("OnDragStart", function(self) self:StartMoving() end)
  toast:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
  toast:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then done() end end)

  -- soft gold glow behind everything, brighter on hover
  toast.glow = toast:CreateTexture(nil, "BACKGROUND", nil, 1)
  toast.glow:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  toast.glow:SetBlendMode("ADD")
  toast.glow:SetVertexColor(1, 0.82, 0)
  toast.glow:SetPoint("TOPLEFT", 4, -4)
  toast.glow:SetPoint("BOTTOMRIGHT", -4, 4)
  toast.glow:SetAlpha(0)

  -- header: emblem, addon name, queue count
  toast.brand = toast:CreateTexture(nil, "OVERLAY")
  toast.brand:SetSize(14, 14)
  toast.brand:SetPoint("TOPLEFT", 12, -9)
  toast.brand:SetTexture(ns.EMBLEM)
  toast.name = S.Text(toast, "GameFontDisableSmall")
  toast.name:SetPoint("LEFT", toast.brand, "RIGHT", 4, 0)
  toast.name:SetText("Twittorc")
  toast.more = S.Text(toast, "GameFontNormalSmall")
  toast.more:SetPoint("RIGHT", toast, "TOPRIGHT", -28, -16)

  -- icon in a gold frame
  local holder = CreateFrame("Frame", nil, toast, "BackdropTemplate")
  S.Backdrop(holder, S.LIST, { 0, 0, 0, 1 }, { 1, 0.82, 0, 1 })
  holder:SetSize(46, 46)
  holder:SetPoint("TOPLEFT", 12, -26)
  toast.icon = holder:CreateTexture(nil, "ARTWORK")
  toast.icon:SetPoint("TOPLEFT", 4, -4)
  toast.icon:SetPoint("BOTTOMRIGHT", -4, 4)
  toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  toast.title = S.Text(toast, "GameFontNormal")
  toast.title:SetPoint("TOPLEFT", holder, "TOPRIGHT", 10, 1)
  toast.title:SetPoint("RIGHT", -14, 0)
  toast.text = S.Text(toast, "GameFontHighlightSmall")
  toast.text:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -3)
  toast.text:SetPoint("RIGHT", -14, 0)

  toast.share = S.Button(toast, L["Share"], 96, 20, function()
    local item = toast.item
    if item then post(item.fields) end
    shared()
  end)
  toast.share:SetPoint("BOTTOMLEFT", holder, "BOTTOMRIGHT", 8, -1)
  toast.write = S.Button(toast, L["Add a word"], 110, 20, function()
    local item = toast.item
    done()
    if item then
      ns.Composer.Open({ extra = item.fields, x = item.fields.x, extraTitle = item.title .. ": " .. (item.text or "") })
    end
  end)
  toast.write:SetPoint("LEFT", toast.share, "RIGHT", 4, 0)

  toast.close = CreateFrame("Button", nil, toast, "UIPanelCloseButton")
  toast.close:SetSize(24, 24)
  toast.close:SetPoint("TOPRIGHT", -3, -3)
  toast.close:SetScript("OnClick", done)

  -- time left: thin gold bar along the bottom edge
  toast.bar = CreateFrame("StatusBar", nil, toast)
  toast.bar:SetStatusBarTexture(S.WHITE)
  toast.bar:SetStatusBarColor(1, 0.82, 0, 0.75)
  toast.bar:SetHeight(2)
  toast.bar:SetPoint("BOTTOMLEFT", 6, 5)
  toast.bar:SetPoint("BOTTOMRIGHT", -6, 5)
  local track = toast.bar:CreateTexture(nil, "BACKGROUND")
  track:SetAllPoints()
  track:SetColorTexture(0, 0, 0, 0.5)

  -- animations: slide down + fade in, rise + fade out, a flash once shared
  toast.slideIn = toast:CreateAnimationGroup()
  local a = toast.slideIn:CreateAnimation("Alpha")
  a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.25)
  local t = toast.slideIn:CreateAnimation("Translation")
  t:SetOffset(0, 18); t:SetDuration(0); t:SetOrder(1)
  local t2 = toast.slideIn:CreateAnimation("Translation")
  t2:SetOffset(0, -18); t2:SetDuration(0.3); t2:SetSmoothing("OUT"); t2:SetOrder(1)

  toast.slideOut = toast:CreateAnimationGroup()
  local o = toast.slideOut:CreateAnimation("Alpha")
  o:SetFromAlpha(1); o:SetToAlpha(0); o:SetDuration(0.25)
  local ot = toast.slideOut:CreateAnimation("Translation")
  ot:SetOffset(0, 14); ot:SetDuration(0.25); ot:SetSmoothing("IN")
  toast.slideOut:SetToFinalAlpha(true)
  toast.slideOut:SetScript("OnFinished", finish)

  toast.flash = toast.glow:CreateAnimationGroup()
  local f1 = toast.flash:CreateAnimation("Alpha")
  f1:SetFromAlpha(0); f1:SetToAlpha(0.6); f1:SetDuration(0.15); f1:SetOrder(1)
  local f2 = toast.flash:CreateAnimation("Alpha")
  f2:SetFromAlpha(0.6); f2:SetToAlpha(0); f2:SetDuration(0.6); f2:SetOrder(2)

  toast:SetScript("OnUpdate", function(self, e)
    if self.leaving then return end
    local over = self:IsMouseOver()
    -- hover glow, eased
    local target = over and 0.18 or 0
    local g = self.glow:GetAlpha()
    if not self.flash:IsPlaying() and math.abs(g - target) > 0.005 then
      self.glow:SetAlpha(g + (target - g) * math.min(1, e * 10))
    end
    if over and self.share:IsShown() then return end
    self.left = (self.left or 0) - e
    if self.bar:IsShown() then self.bar:SetValue(math.max(0, self.left)) end
    if self.left <= 0 then done() end
  end)
  toast:Hide()
end

-- item = { setting, title, text, icon, fields (post) }
local function moment(item)
  local mode = ns.global.autoShare
  if mode == "off" or not ns.global[item.setting] then return end
  if mode == "auto" then post(item.fields); ns.Print(L["Shared on Twittorc!"]) return end
  if not toast then create() end
  queue[#queue + 1] = item
  if #queue == 1 then showNext()
  elseif toast:IsShown() then toast.more:SetText("+" .. (#queue - 1)) end
end

local LOOT_SELF
local function lootPattern()
  if LOOT_SELF then return LOOT_SELF end
  local f = LOOT_ITEM_SELF or "You receive loot: %s."
  local escaped = f:gsub("([%(%)%.%-%+%[%]%*%?%^%$])", "%%%1")
  LOOT_SELF = "^" .. escaped:gsub("%%s", "(.+)") .. "$"
  return LOOT_SELF
end

local loginAt = GetTime()
ns.RegisterEvents({
  ACHIEVEMENT_EARNED = function(_, id, already)
    if already or not id or ns.Secret(id) then return end
    local _, name, points, _, _, _, _, _, _, icon, _, isGuild = GetAchievementInfo(id)
    if not name or isGuild then return end
    moment({ setting = "shareAch", title = L["Achievement earned"], text = name .. (points and points > 0 and (" (" .. points .. ")") or ""),
      icon = icon, fields = { k = "a", ach = id } })
  end,
  PLAYER_LEVEL_UP = function(_, level)
    if not level or ns.Secret(level) then return end
    moment({ setting = "shareLevel", title = L["Level up!"], text = string.format(L["Reached level %d"], level),
      icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight", fields = { k = "l", lv = level } })
  end,
  CHAT_MSG_LOOT = function(_, msg)
    if type(msg) ~= "string" or ns.Secret(msg) or GetTime() - loginAt < 10 then return end
    local link = msg:match(lootPattern())
    if not link then return end
    local itemString = link:match("(item:[%d:%-]+)")
    local id = itemString and tonumber(itemString:match("item:(%d+)"))
    if not id then return end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    local name, _, quality, _, _, _, _, _, _, icon = getInfo(id)
    if not quality or quality < 4 then return end
    moment({ setting = "shareLoot", title = L["Epic loot"], text = name, icon = icon,
      fields = { k = "i", item = "item:" .. id } })
  end,
})
