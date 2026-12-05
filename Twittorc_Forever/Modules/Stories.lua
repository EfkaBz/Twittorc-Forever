-- Twittorc (Forever): stories. Posts that live 24 hours, shown as round portraits at the top of the
-- home page (gold ring = not seen yet) and played full size one after the other.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store = ns.Store

local Stories = {}
ns.Stories = Stories

local DURATION = 6

local function seenKey(id) return "st:" .. id end

-- authors with a live story: { name, stories = { posts oldest first }, unseen }
function Stories.Authors()
  local by = {}
  for _, p in ipairs(Store.Posts(function(p) return Store.StoryAlive(p) and ns.UI.Visible(p) end)) do
    local a = by[p.by]
    if not a then a = { name = p.by, stories = {}, unseen = false, last = 0 }; by[p.by] = a end
    table.insert(a.stories, 1, p)
    if not ns.global.seen[seenKey(p.id)] then a.unseen = true end
    a.last = math.max(a.last, p.t or 0)
  end
  local list = {}
  local me = ns.Me()
  for _, a in pairs(by) do list[#list + 1] = a end
  table.sort(list, function(x, y)
    if (x.name == me) ~= (y.name == me) then return x.name == me end
    if x.unseen ~= y.unseen then return x.unseen end
    return x.last > y.last
  end)
  return list
end

-- ring of an avatar: "new", "seen" or nil
function Stories.RingState(name)
  local any, unseen = false, false
  for _, id in ipairs(Store.Authors()[name] or {}) do
    local p = Store.Post(id)
    if p and Store.StoryAlive(p) then
      any = true
      if not ns.global.seen[seenKey(p.id)] then unseen = true end
    end
  end
  if unseen then return "new" elseif any then return "seen" end
end

-- Bar --------------------------------------------------------------------------------------------------
function Stories.CreateBar(parent)
  local bar = S.Box(parent, 0.82)
  bar:SetHeight(92)
  bar.items = S.Pool(function()
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(62, 80)
    b.avatar = S.Avatar(b, 54)
    b.avatar:SetPoint("TOP", 0, -4)
    b.avatar:EnableMouse(false)
    b.name = S.Text(b, "GameFontHighlightSmall")
    b.name:SetPoint("TOP", b.avatar, "BOTTOM", 0, -3)
    b.name:SetWidth(62)
    b.name:SetJustifyH("CENTER")
    b.plus = b:CreateTexture(nil, "OVERLAY")
    b.plus:SetSize(18, 18)
    b.plus:SetPoint("BOTTOMRIGHT", b.avatar, "BOTTOMRIGHT", 2, -2)
    b.plus:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
    return b
  end)
  function bar:Refresh()
    self.items:ReleaseAll()
    local x = 10
    local me = ns.Me()
    local authors = Stories.Authors()
    local hasMine = authors[1] and authors[1].name == me
    -- my own: add a story
    if not hasMine then
      local b = self.items:Get()
      b:ClearAllPoints()
      b:SetPoint("LEFT", x, 0)
      b.avatar:SetName(ns.Me())
      b.avatar:SetRing(nil)
      b.name:SetText(L["Your story"])
      b.plus:Show()
      b:SetScript("OnClick", function() ns.PhotoStudio.Open(function(ph) ns.Composer.Open({ ph = ph, story = true }) end) end)
      x = x + 68
    end
    local width = self:GetWidth() > 10 and self:GetWidth() or 600
    for _, a in ipairs(authors) do
      if x + 62 > width - 6 then break end
      local b = self.items:Get()
      b:ClearAllPoints()
      b:SetPoint("LEFT", x, 0)
      b.avatar:SetName(a.name)
      b.avatar:SetRing(a.unseen and "new" or "seen")
      b.name:SetText(a.name == me and L["Your story"] or ns.DisplayName(a.name))
      b.plus:Hide()
      b:SetScript("OnClick", function() Stories.Play(a.name) end)
      x = x + 68
    end
    return self:GetHeight()
  end
  return bar
end

-- Viewer ----------------------------------------------------------------------------------------------
local viewer, queue, author, index, elapsed

local function show()
  local a = queue[author]
  local p = a and a.stories[index]
  if not p then
    -- end of the stories: stop the timer before the window fades out
    viewer.post = nil
    S.Close(viewer)
    ns.UI.Refresh()
    return
  end
  ns.global.seen[seenKey(p.id)] = ns.now()
  elapsed = 0
  -- progress bars
  for i, bar in ipairs(viewer.bars) do
    if i <= #a.stories then
      bar:Show()
      bar:ClearAllPoints()
      local w = (viewer:GetWidth() - 40 - (#a.stories - 1) * 4) / #a.stories
      bar:SetWidth(w)
      bar:SetPoint("TOPLEFT", 20 + (i - 1) * (w + 4), -16)
      bar.fill:SetWidth(i < index and w or 0.01)
    else
      bar:Hide()
    end
  end
  viewer.avatar:SetName(p.by)
  viewer.name:SetText(ns.ColoredName(p.by, (ns.Identity.Look(p.by))) .. "  |cff888888" .. ns.Ago(p.t) .. "|r")
  if p.ph then
    viewer.scene:Render(p.ph, p.by)
    viewer.text:ClearAllPoints()
    viewer.text:SetPoint("TOPLEFT", viewer.scene, "BOTTOMLEFT", 0, -10)
    viewer.text:SetPoint("RIGHT", viewer, "RIGHT", -20, 0)
    viewer.text:SetFontObject(GameFontHighlight)
  else
    viewer.scene:Hide()
    viewer.text:ClearAllPoints()
    viewer.text:SetPoint("TOPLEFT", 30, -120)
    viewer.text:SetPoint("RIGHT", viewer, "RIGHT", -30, 0)
    viewer.text:SetFontObject(GameFontHighlightHuge or GameFontHighlightLarge)
  end
  viewer.text:SetText(ns.Posts.Format(p.x or ""))
  viewer.post = p
  viewer.gratz:Set(Store.GratzCount(p.id), Store.HasGratz(p.id, ns.Me()), S.C.like)
end

local function step(d)
  local a = queue and queue[author]
  if not a then show() return end
  index = index + d
  if index < 1 then
    if author > 1 then author = author - 1; index = #queue[author].stories else index = 1 end
  elseif index > #a.stories then
    author = author + 1
    index = 1
  end
  show()
end

local function create()
  viewer = S.Dialog("TwittorcStoryViewer", 520, 470, "")
  viewer.header:Hide()
  viewer.bars = {}
  for i = 1, 12 do
    local b = CreateFrame("Frame", nil, viewer)
    b:SetHeight(3)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.2)
    b.fill = b:CreateTexture(nil, "ARTWORK")
    b.fill:SetPoint("TOPLEFT")
    b.fill:SetPoint("BOTTOMLEFT")
    b.fill:SetColorTexture(1, 0.82, 0, 1)
    viewer.bars[i] = b
  end
  viewer.avatar = S.Avatar(viewer, 32)
  viewer.avatar:SetPoint("TOPLEFT", 20, -26)
  viewer.avatar:SetScript("OnClick", function() if viewer.post then S.Close(viewer); ns.UI.OpenProfile(viewer.post.by) end end)
  viewer.name = S.Text(viewer, "GameFontNormal")
  viewer.name:SetPoint("LEFT", viewer.avatar, "RIGHT", 8, 0)
  viewer.scene = ns.Scene.Create(viewer)
  viewer.scene:SetPoint("TOPLEFT", 20, -66)
  viewer.scene:SetSize(480, 270)
  viewer.text = S.Para(viewer, "GameFontHighlight")
  viewer.text:SetJustifyH("CENTER")
  -- tap left / right
  local prev = CreateFrame("Button", nil, viewer)
  prev:SetPoint("TOPLEFT", 0, -60)
  prev:SetPoint("BOTTOMRIGHT", viewer, "BOTTOM", 0, 50)
  prev:SetScript("OnClick", function() step(-1) end)
  local nextB = CreateFrame("Button", nil, viewer)
  nextB:SetPoint("TOPRIGHT", 0, -60)
  nextB:SetPoint("BOTTOMLEFT", viewer, "BOTTOM", 0, 50)
  nextB:SetScript("OnClick", function() step(1) end)
  viewer.gratz = S.Action(viewer, ns.Posts.ICONS.gratz, L["Gratz!"], function()
    if viewer.post then ns.Posts.ToggleGratz(viewer.post.id); show() end
  end)
  viewer.gratz:SetPoint("BOTTOMLEFT", 22, 18)
  viewer.reply = S.Button(viewer, L["Reply"], 100, 22, function()
    if viewer.post then
      local id = viewer.post.id
      S.Close(viewer)
      ns.Composer.Open({ re = id })
    end
  end)
  viewer.reply:SetPoint("BOTTOMRIGHT", -20, 16)
  viewer.pause = false
  viewer:SetScript("OnUpdate", function(self, e)
    if not self.post or self.pause then return end
    elapsed = elapsed + e
    local bar = self.bars[index]
    if bar then bar.fill:SetWidth(math.max(0.01, bar:GetWidth() * math.min(1, elapsed / DURATION))) end
    if elapsed >= DURATION then step(1) end
  end)
  -- typing a reply or holding the mouse pauses
  for _, b in ipairs({ prev, nextB }) do
    b:SetScript("OnMouseDown", function() viewer.pause = true end)
    b:SetScript("OnMouseUp", function() viewer.pause = false end)
  end
end

function Stories.Play(name)
  if not viewer then create() end
  queue = Stories.Authors()
  author, index = 1, 1
  for i, a in ipairs(queue) do if a.name == name then author = i end end
  if not queue[author] then return end
  -- start on the first story not seen yet
  for i, p in ipairs(queue[author].stories) do
    if not ns.global.seen[seenKey(p.id)] then index = i break end
  end
  viewer:Show()
  show()
end

-- old "seen" marks go away
ns.OnLogin(function()
  local t = ns.now()
  for k, v in pairs(ns.global.seen) do
    if type(k) == "string" and k:sub(1, 3) == "st:" and t - (tonumber(v) or 0) > 3 * 86400 then ns.global.seen[k] = nil end
  end
end)
