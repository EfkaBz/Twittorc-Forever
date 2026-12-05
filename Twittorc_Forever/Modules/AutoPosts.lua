-- Twittorc (Forever): moments worth sharing. An achievement, a new level, an epic item, the first kill
-- of a boss: a small toast offers to share it (or it is posted right away, or nothing: settings).
-- Only game events: never the combat log.
local _, ns = ...
local L = ns.L
local S = ns.Skin

local toast, queue = nil, {}

local function post(fields)
  ns.Posts.Create(fields)
  ns.Print(L["Shared on Twittorc!"])
end

local function showNext()
  local item = queue[1]
  if not item then toast:Hide() return end
  toast.icon:SetTexture(item.icon or ns.ADDON_ICON)
  toast.title:SetText(item.title)
  toast.text:SetText(item.text or "")
  toast.item = item
  toast.left = 25
  if not toast:IsShown() then S.Open(toast, SOUNDKIT and SOUNDKIT.UI_IG_STORE_WINDOW_OPEN_BUTTON or 856) end
end

local function done()
  table.remove(queue, 1)
  showNext()
end

local function create()
  toast = S.Panel(UIParent)
  toast:SetSize(360, 78)
  toast:SetPoint("TOP", 0, -150)
  toast:SetFrameStrata("DIALOG")
  toast:EnableMouse(true)
  S.Draggable(toast, toast)
  toast.icon = toast:CreateTexture(nil, "ARTWORK")
  toast.icon:SetSize(42, 42)
  toast.icon:SetPoint("LEFT", 14, 0)
  toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  toast.brand = toast:CreateTexture(nil, "OVERLAY")
  toast.brand:SetSize(18, 18)
  toast.brand:SetPoint("BOTTOMRIGHT", toast.icon, "BOTTOMRIGHT", 6, -6)
  toast.brand:SetTexture(ns.EMBLEM)
  toast.title = S.Text(toast, "GameFontNormal")
  toast.title:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 12, -2)
  toast.title:SetPoint("RIGHT", -30, 0)
  toast.text = S.Text(toast, "GameFontHighlightSmall")
  toast.text:SetPoint("TOPLEFT", toast.title, "BOTTOMLEFT", 0, -3)
  toast.text:SetPoint("RIGHT", -30, 0)
  toast.share = S.Button(toast, L["Share"], 90, 20, function()
    local item = toast.item
    if item then post(item.fields) end
    done()
  end)
  toast.share:SetPoint("BOTTOMLEFT", toast.icon, "BOTTOMRIGHT", 10, -2)
  toast.write = S.Button(toast, L["Add a word"], 100, 20, function()
    local item = toast.item
    done()
    if item then
      ns.Composer.Open({ extra = item.fields, x = item.fields.x, extraTitle = item.title .. ": " .. (item.text or "") })
    end
  end)
  toast.write:SetPoint("LEFT", toast.share, "RIGHT", 6, 0)
  toast.close = CreateFrame("Button", nil, toast, "UIPanelCloseButton")
  toast.close:SetPoint("TOPRIGHT", -2, -2)
  toast.close:SetScript("OnClick", done)
  toast:SetScript("OnUpdate", function(self, e)
    self.left = (self.left or 0) - e
    if self.left <= 0 and not self:IsMouseOver() then done() end
  end)
  toast:Hide()
end

-- item = { kind setting, title, text, icon, fields (post) }
local function moment(item)
  local mode = ns.global.autoShare
  if mode == "off" or not ns.global[item.setting] then return end
  if mode == "auto" then post(item.fields) return end
  if not toast then create() end
  queue[#queue + 1] = item
  if #queue == 1 then showNext() end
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
  ENCOUNTER_END = function(_, encounterID, name, difficultyID, _, success)
    if ns.Secret(encounterID, name, difficultyID, success) or success ~= 1 or not encounterID then return end
    ns.db.bosses = ns.db.bosses or {}
    local key = encounterID .. ":" .. (difficultyID or 0)
    if ns.db.bosses[key] then return end
    ns.db.bosses[key] = ns.now()
    local diff = difficultyID and GetDifficultyInfo and GetDifficultyInfo(difficultyID)
    local text = name .. (diff and (" (" .. diff .. ")") or "")
    moment({ setting = "shareBoss", title = L["Boss down"], text = text,
      icon = "Interface\\Icons\\Achievement_Boss_Ragnaros",
      fields = { k = "b", x = string.format(L["First victory against %s!"], text) } })
  end,
})
