-- Twittorc (Forever): post actions (ns.Posts) and the post card of every feed.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store = ns.Store

local Posts = {}
ns.Posts = Posts

Posts.MAX_CHARS = 280

Posts.ICONS = {
  reply = "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up",
  echo = "Interface\\Icons\\Ability_Warrior_BattleShout",
  gratz = "Interface\\Icons\\INV_Drink_04",
  save = "Interface\\Icons\\INV_Misc_Book_09",
  share = "Interface\\Icons\\INV_Scroll_03",
}

-- Actions ---------------------------------------------------------------------------------------------
function Posts.Create(fields)
  local _, class = UnitClass("player")
  local _, race = UnitRace("player")
  local rec = {
    id = ns.Sync.NewId(), t = ns.now(), k = fields.k or "t",
    x = fields.x and ns.CleanText(fields.x, 1200) or nil,
    ph = fields.ph, re = fields.re, rp = fields.rp, q = fields.q, pl = fields.pl,
    au = fields.au or "public", ach = fields.ach, item = fields.item, lv = fields.lv,
    z = ns.Safe(GetZoneText()), c = class, r = race, s = UnitSex("player"),
  }
  if rec.x == "" then rec.x = nil end
  ns.Sync.Put("p", rec)
  ns.Sound(SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE)
  ns.Fire("POSTED", rec)
  return rec
end

function Posts.ToggleGratz(id)
  local me = ns.Me()
  local on = not Store.HasGratz(id, me)
  ns.Sync.Put("l", { id = id .. "|" .. me, p = id, on = on })
  if on then ns.Sound(SOUNDKIT and SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_RANKUP or 851) end
end

function Posts.ToggleEcho(id)
  local mine = Store.HasEchoed(id, ns.Me())
  if mine then Posts.Delete(mine.id) return end
  local p = Store.Post(id)
  if not p then return end
  if p.rp and p.k == "r" then id = p.rp end -- echo of an echo: the original
  Posts.Create({ k = "r", rp = id, au = "public" })
end

function Posts.Delete(id)
  local p = Store.Post(id)
  if not p or p.by ~= ns.Me() then return end
  ns.Sync.Put("p", { id = id, del = true, t = p.t })
  ns.db.highlights[id] = nil
  ns.Fire("POSTED")
end

function Posts.Vote(id, choice)
  local me = ns.Me()
  ns.Sync.Put("o", { id = id .. "|" .. me, p = id, o = choice })
end

function Posts.Follow(name, on)
  if not name or name == ns.Me() then return end
  local me = ns.Me()
  ns.Sync.Put("f", { id = me .. "|" .. name, u = name, on = on and true or false })
  -- their posts so far, straight from them
  if on then ns.Sync.Fetch(name) end
  ns.Fire("FOLLOW_CHANGED", name)
end

function Posts.ToggleBookmark(id)
  local bm = ns.global.bookmarks
  if bm[id] then bm[id] = nil else bm[id] = ns.now() end
end

function Posts.ToggleHighlight(id)
  local hl = ns.db.highlights
  if hl[id] then hl[id] = nil else hl[id] = ns.now() end
  ns.Identity.Publish()
end

-- a line for the chat: other players with the addon get a link that opens the post
function Posts.ShareToChat(id)
  local p = Store.Post(id)
  if not p then return end
  local excerpt = (p.x or (p.ph and L["a photo"]) or ""):gsub("%s+", " ")
  if ns.Len(excerpt) > 60 then excerpt = ns.CleanText(excerpt, 60) .. "..." end
  local text = string.format("[Twittorc] %s: %s {torc:%s}", ns.Short(p.by), excerpt, p.id)
  local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
  if open then pcall(open, text) end
end

-- the post an echo shows
function Posts.Original(p)
  if p.k == "r" and p.rp then return Store.Post(p.rp), p end
  return p
end

-- Rich text -------------------------------------------------------------------------------------------
-- #tags and @mentions become links (clicked in the card: search / profile)
function Posts.Format(text)
  if not text then return "" end
  text = text:gsub("#([%w_\128-\255]+)", function(tag)
    return "|Htorc:tag:" .. tag .. "|h|c" .. S.Hex(S.C.link) .. "#" .. tag .. "|r|h"
  end)
  text = text:gsub("@([%w\128-\255]+)([%.%-]?)([%w'\128-\255]*)", function(n, sep, r)
    local who, tail = n, ""
    if sep ~= "" and r ~= "" then who = n .. "." .. r else tail = sep end
    return "|Htorc:user:" .. who .. "|h|c" .. S.Hex(S.C.link) .. ns.Handle(Posts.ResolveMention(who)) .. "|r|h" .. tail
  end)
  return text
end

-- full name from a mention ("thrall", "thrall.realm" or "Thrall-Realm")
local function knownNames()
  local set = {}
  for name in pairs(Store.Authors()) do set[name] = true end
  for name in pairs(Store.Coll("u")) do set[name] = true end
  return set
end
function Posts.ResolveMention(who)
  local key = ns.MentionKey(who)
  local withRealm = key:find("-", 1, true)
  local known = knownNames()
  local here = key .. "-" .. ns.Realm():lower()
  for name in pairs(known) do
    local l = name:lower()
    if l == key or (not withRealm and l == here) then return name end
  end
  if not withRealm then
    for name in pairs(known) do
      if ns.NameOnly(name):lower() == key then return name end
    end
  end
  -- unknown player: rebuilt from the mention, capitalized like the game does
  local function cap(s) return s:sub(1, 1):upper() .. s:sub(2) end
  local n, r = key:match("^([^%-]+)%-(.+)$")
  if n then return cap(n) .. "-" .. cap(r) end
  return ns.Full(cap(key))
end

function Posts.OnLink(link)
  local kind, value = link:match("^torc:(%a+):(.+)$")
  if kind == "tag" then ns.UI.Search("#" .. value)
  elseif kind == "user" then ns.UI.OpenProfile(Posts.ResolveMention(value))
  elseif kind == "post" then ns.UI.OpenPost(value) end
end

local function audienceText(au)
  if au == "friends" then return "|TInterface\\FriendsFrame\\UI-Toast-FriendOnlineIcon:12:12|t " .. L["Friends"] end
  if au == "guild" then return "|TInterface\\GossipFrame\\TabardGossipIcon:12:12|t " .. L["Guild"] end
end

-- The card --------------------------------------------------------------------------------------------
local PostCard = {}
ns.PostCard = PostCard

local PAD, AV = 10, 40

local function itemText(item)
  local id = tonumber(item and item:match("item:(%d+)"))
  if not id then return nil end
  local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  local name, link, quality, _, _, _, _, _, _, icon = getInfo(id)
  if not name then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return "item " .. id, "Interface\\Icons\\INV_Misc_QuestionMark"
  end
  return link or name, icon
end

local function special(p)
  if p.k == "a" and p.ach then
    local _, name, points, _, _, _, _, desc, _, icon = GetAchievementInfo(p.ach)
    if name then
      return icon, "|cffffd100" .. L["Achievement earned"] .. "|r", name .. (points and points > 0 and ("  |cffffd100" .. points .. "|r") or ""), desc
    end
  elseif p.k == "l" and p.lv then
    return "Interface\\Icons\\Spell_Holy_SurgeOfLight", "|cffffd100" .. L["Level up!"] .. "|r",
      string.format(L["Reached level %d"], p.lv)
  elseif p.k == "i" and p.item then
    local text, icon = itemText(p.item)
    return icon, "|cffffd100" .. L["Epic loot"] .. "|r", text
  elseif p.k == "b" and p.x then
    return "Interface\\Icons\\Achievement_Boss_Ragnaros", "|cffffd100" .. L["Boss down"] .. "|r", nil
  end
end

function PostCard.Create(parent)
  local c = S.Box(parent, 0.82, "Button")
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c:SetHyperlinksEnabled(true)
  c:SetScript("OnHyperlinkClick", function(_, link) if not S.Dragged() then Posts.OnLink(link) end end)
  local hl = c:CreateTexture(nil, "BACKGROUND", nil, 2)
  hl:SetPoint("TOPLEFT", 3, -3); hl:SetPoint("BOTTOMRIGHT", -3, 3)
  hl:SetColorTexture(1, 0.82, 0, 0.035)
  hl:Hide()
  if S.phone then
    c:SetScript("OnEnter", function() c.fill:To(ns.Phone.K.hover, 0.7) end)
    c:SetScript("OnLeave", function() c.fill:To(ns.Phone.K.card, 0.94) end)
  else
    c:SetScript("OnEnter", function() hl:Show() end)
    c:SetScript("OnLeave", function() hl:Hide() end)
  end

  c.top = S.Text(c, "GameFontDisableSmall")      -- "Echoed by X" / "Replying to X"
  c.avatar = S.Avatar(c, AV)
  c.name = S.Text(c, "GameFontNormal")
  c.meta = S.Text(c, "GameFontDisableSmall")
  c.nameBtn = CreateFrame("Button", nil, c)
  c.nameBtn:SetAllPoints(c.name)
  c.text = S.Para(c, "GameFontHighlight")
  c.text:SetSpacing(2)

  -- achievement / level / loot block
  c.sp = S.Box(c, 0.6, "Button")
  c.sp.icon = c.sp:CreateTexture(nil, "ARTWORK")
  c.sp.icon:SetSize(36, 36)
  c.sp.icon:SetPoint("LEFT", 8, 0)
  c.sp.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  c.sp.title = S.Text(c.sp, "GameFontNormalSmall")
  c.sp.title:SetPoint("TOPLEFT", c.sp.icon, "TOPRIGHT", 8, -1)
  c.sp.title:SetPoint("RIGHT", -8, 0)
  c.sp.line = S.Text(c.sp, "GameFontHighlight")
  c.sp.line:SetPoint("TOPLEFT", c.sp.title, "BOTTOMLEFT", 0, -3)
  c.sp.line:SetPoint("RIGHT", -8, 0)
  c.sp:SetScript("OnEnter", function(self)
    local p = c.shownPost
    if not p then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if p.k == "a" and p.ach and GetAchievementLink then
      local link = GetAchievementLink(p.ach)
      if link then pcall(GameTooltip.SetHyperlink, GameTooltip, link) end
    elseif p.k == "i" and p.item then
      pcall(GameTooltip.SetHyperlink, GameTooltip, p.item)
    end
    GameTooltip:Show()
  end)
  c.sp:SetScript("OnLeave", function() GameTooltip:Hide() end)

  c.scene = ns.Scene.Create(c)

  -- quoted post
  c.quote = S.Box(c, 0.5, "Button")
  c.quote.name = S.Text(c.quote, "GameFontNormalSmall")
  c.quote.name:SetPoint("TOPLEFT", 8, -7)
  c.quote.text = S.Para(c.quote, "GameFontHighlightSmall")
  c.quote.text:SetPoint("TOPLEFT", c.quote.name, "BOTTOMLEFT", 0, -3)
  c.quote:SetScript("OnClick", function() if c.quotedId then ns.UI.OpenPost(c.quotedId) end end)

  -- poll
  c.poll = CreateFrame("Frame", nil, c)
  c.poll.rows = {}
  c.poll.foot = S.Text(c.poll, "GameFontDisableSmall")

  -- actions
  c.actions = CreateFrame("Frame", nil, c)
  c.actions:SetHeight(20)
  c.reply = S.Action(c.actions, Posts.ICONS.reply, L["Reply"], function() ns.UI.OpenPost(c.post.id, true) end)
  c.echo = S.Action(c.actions, Posts.ICONS.echo, nil, function(_, btn)
    if btn == "RightButton" then ns.Composer.Open({ q = c.orig.id }) return end
    Posts.ToggleEcho(c.orig.id)
  end)
  c.echo:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  S.Tooltip(c.echo, L["Echo"], L["Share with your followers. Right-click: quote"])
  c.gratz = S.Action(c.actions, Posts.ICONS.gratz, L["Gratz!"], function() Posts.ToggleGratz(c.orig.id) end)
  c.save = S.Action(c.actions, Posts.ICONS.save, L["Save"], function()
    Posts.ToggleBookmark(c.orig.id)
    c:RefreshActions()
  end)
  c.share = S.Action(c.actions, Posts.ICONS.share, L["Share in the chat"], function() Posts.ShareToChat(c.orig.id) end)
  local GAP = S.phone and 6 or 18
  c.reply:SetPoint("LEFT", 0, 0)
  c.echo:SetPoint("LEFT", c.reply, "RIGHT", GAP, 0)
  c.gratz:SetPoint("LEFT", c.echo, "RIGHT", GAP, 0)
  c.save:SetPoint("LEFT", c.gratz, "RIGHT", GAP, 0)
  c.share:SetPoint("LEFT", c.save, "RIGHT", GAP, 0)
  c.more = CreateFrame("Button", nil, c.actions)
  c.more:SetSize(26, 20)
  c.more:SetPoint("RIGHT", 0, 0)
  c.more.text = S.Text(c.more, "GameFontNormalLarge", "muted")
  c.more.text:SetPoint("CENTER", 0, 4)
  c.more.text:SetText("...")
  if S.phone then
    c.more.text:Hide()
    c.more.icon = ns.Phone.Glyph(c.more, "dots", 18, S.C.muted)
    c.more.icon:SetPoint("CENTER")
    c.more:SetScript("OnEnter", function(self) self.icon:SetVertexColor(1, 1, 1) end)
    c.more:SetScript("OnLeave", function(self) self.icon:SetVertexColor(unpack(S.C.muted)) end)
  end
  c.more:SetScript("OnClick", function() PostCard.Menu(c.orig, c.post) end)

  c.avatar:SetScript("OnClick", function() ns.UI.OpenProfile(c.orig.by) end)
  c.nameBtn:SetScript("OnClick", function() ns.UI.OpenProfile(c.orig.by) end)
  c:SetScript("OnClick", function(_, btn)
    if btn == "RightButton" then PostCard.Menu(c.orig, c.post) return end
    if c.opts and c.opts.detail then return end
    ns.UI.OpenPost(c.orig.re and c.orig.re or c.orig.id)
  end)

  function c:RefreshActions()
    local o, me = self.orig, ns.Me()
    self.reply:Set(Store.ReplyCount(o.id), false)
    self.echo:Set(Store.EchoCount(o.id), Store.HasEchoed(o.id, me) ~= nil, S.C.echo)
    self.gratz:Set(Store.GratzCount(o.id), Store.HasGratz(o.id, me), S.C.like)
    self.save:Set(0, ns.global.bookmarks[o.id] ~= nil)
    self.share:Set(0, not S.phone)
  end

  -- fills the card; returns its height for this width. opts: detail (thread view), compact (comment)
  function c:Set(post, width, opts)
    self.post, self.opts = post, opts or {}
    local orig, echo = Posts.Original(post)
    if not orig then orig = post end
    self.orig = orig
    self.shownPost = orig
    self:SetWidth(width)
    local y = -PAD
    -- header line
    if echo and echo ~= orig then
      self.top:SetText("|T" .. Posts.ICONS.echo .. ":12:12|t " .. string.format(L["%s echoed"], ns.ColoredName(echo.by, echo.c)))
    elseif orig.re and not self.opts.detail and not self.opts.compact then
      local parent = Store.Post(orig.re)
      self.top:SetText(string.format(L["Replying to %s"], parent and ns.ColoredName(parent.by, parent.c) or "?"))
    else
      self.top:SetText("")
    end
    self.top:ClearAllPoints()
    if (self.top:GetText() or "") ~= "" then -- (nil when empty)
      self.top:SetPoint("TOPLEFT", PAD + AV + 10, y)
      y = y - 16
    end
    -- author
    local av = self.opts.compact and 30 or AV
    self.avatar:SetSize(av, av)
    self.avatar:ClearAllPoints()
    self.avatar:SetPoint("TOPLEFT", PAD, y)
    local cl, ra, sx, pic = ns.Identity.Look(orig.by)
    if not cl then cl, ra, sx = orig.c, orig.r, orig.s end
    self.avatar:SetPicture(ra, sx, cl, pic)
    self.avatar:SetRing(ns.Stories and ns.Stories.RingState(orig.by))
    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", self.avatar, "TOPRIGHT", 10, -1)
    self.name:SetText(ns.ColoredName(orig.by, cl) .. (orig.vf and "" or " " .. ns.MUTED .. "*|r"))
    self.meta:ClearAllPoints()
    if S.phone then -- two lines: name, then time and place
      self.meta:SetPoint("TOPLEFT", self.avatar, "TOPRIGHT", 10, -19)
      self.meta:SetWidth(width - 2 * PAD - av - 10)
      self.name:SetWidth(width - 2 * PAD - av - 10)
    else
      self.meta:SetPoint("LEFT", self.name, "RIGHT", 6, 0)
    end
    local meta = (S.phone and "" or "· ") .. ns.Ago(orig.t)
    if orig.z and orig.z ~= "" then meta = meta .. " · " .. orig.z end
    local au = audienceText(orig.au)
    if au then meta = meta .. " · " .. au end
    if orig.k == "s" then meta = meta .. " · |cffffd100" .. L["Story"] .. "|r" end
    self.meta:SetText(meta)
    local inner = width - (PAD + av + 10) - PAD
    local x0 = PAD + av + 10
    y = y - 18
    if S.phone then
      if self.opts.compact then
        y = y - 17
      else -- the post itself takes the whole width, under the author
        x0, inner = PAD + 2, width - 2 * PAD - 4
        y = y + 18 - av - 9
      end
    end
    -- text
    self.text:ClearAllPoints()
    if orig.x then
      self.text:SetPoint("TOPLEFT", x0, y)
      self.text:SetWidth(inner)
      self.text:SetText(Posts.Format(orig.x))
      self.text:Show()
      y = y - self.text:GetStringHeight() - 8
    else
      self.text:SetText("")
      self.text:Hide()
    end
    -- achievement / level / loot
    local icon, title, line = special(orig)
    if icon then
      self.sp:ClearAllPoints()
      self.sp:SetPoint("TOPLEFT", x0, y)
      self.sp:SetSize(inner, 50)
      self.sp.icon:SetTexture(icon)
      self.sp.title:SetText(title or "")
      self.sp.line:SetText(line or "")
      self.sp:Show()
      y = y - 58
    else
      self.sp:Hide()
    end
    -- photo
    if orig.ph then
      local h = math.floor(inner * (S.phone and 0.7 or 0.56))
      self.scene:ClearAllPoints()
      self.scene:SetPoint("TOPLEFT", x0, y)
      self.scene:SetSize(inner, h)
      self.scene:Render(orig.ph, orig.by)
      y = y - h - 8
    else
      self.scene:Hide()
    end
    -- quote
    local quoted = orig.q and Store.Post(orig.q)
    if quoted then
      self.quotedId = quoted.id
      self.quote:ClearAllPoints()
      self.quote:SetPoint("TOPLEFT", x0, y)
      self.quote:SetWidth(inner)
      self.quote.name:SetText(ns.ColoredName(quoted.by, quoted.c) .. " " .. ns.MUTED .. "· " .. ns.Ago(quoted.t) .. "|r")
      self.quote.text:SetWidth(inner - 16)
      self.quote.text:SetText(quoted.x or (quoted.ph and L["a photo"]) or "")
      local qh = 7 + 14 + 3 + math.min(60, self.quote.text:GetStringHeight()) + 8
      self.quote:SetHeight(qh)
      self.quote:Show()
      y = y - qh - 8
    else
      self.quotedId = nil
      self.quote:Hide()
    end
    -- poll
    if orig.pl then
      y = y - self:LayoutPoll(orig, x0, y, inner) - 6
    else
      self.poll:Hide()
    end
    -- actions
    if self.opts.compact then
      self.actions:ClearAllPoints()
      self.actions:SetPoint("TOPLEFT", x0, y)
      self.actions:SetWidth(inner)
      self.share:Hide(); self.save:Hide(); self.echo:Hide(); self.reply:Hide()
      self.gratz:ClearAllPoints()
      self.gratz:SetPoint("LEFT", 0, 0)
    else
      self.actions:ClearAllPoints()
      self.actions:SetPoint("TOPLEFT", x0 - 2, y)
      self.actions:SetWidth(inner + 2)
      self.share:Show(); self.save:Show(); self.echo:Show(); self.reply:Show()
      self.gratz:ClearAllPoints()
      self.gratz:SetPoint("LEFT", self.echo, "RIGHT", GAP, 0)
    end
    self:RefreshActions()
    y = y - 20 - PAD
    local height = math.max(-y, av + 2 * PAD)
    self:SetHeight(height)
    return height
  end

  function c:LayoutPoll(p, x0, y, inner)
    local poll = self.poll
    poll:ClearAllPoints()
    poll:SetPoint("TOPLEFT", x0, y)
    poll:SetWidth(inner)
    local votes = Store.Votes(p.id)
    local counts, total, mine = {}, 0, votes[ns.Me()]
    for _, o in pairs(votes) do counts[o] = (counts[o] or 0) + 1; total = total + 1 end
    local ended = ns.now() > (p.pl.e or 0)
    local showResults = mine or ended or p.by == ns.Me()
    local h = 0
    for i, opt in ipairs(p.pl.o) do
      local r = poll.rows[i]
      if not r then
        r = S.Box(poll, 0.5, "Button")
        r:SetHeight(24)
        r.fill = r:CreateTexture(nil, "ARTWORK") -- (part of the votes)
        r.fill:SetPoint("TOPLEFT", 3, -3)
        r.fill:SetPoint("BOTTOMLEFT", 3, 3)
        r.fill:SetColorTexture(unpack(S.C.fill))
        r.text = S.Text(r, "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 10, 0)
        r.pct = S.Text(r, "GameFontNormalSmall")
        r.pct:SetPoint("RIGHT", -10, 0)
        S.Hover(r, 12)
        poll.rows[i] = r
      end
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, -h)
      r:SetWidth(inner)
      r.text:SetText((mine == i and "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t " or "") .. opt)
      local pct = total > 0 and (counts[i] or 0) / total or 0
      if showResults then
        local full = math.max(1, (inner - 6) * pct)
        local fresh = S.phone and not r.fill:IsShown() and self.pollShown == p.id
        r.fill:Show()
        if fresh then -- I just voted: the bars grow
          ns.Phone.Tween(r, "vote", 0.5, function(k) r.fill:SetWidth(math.max(1, full * k)) end)
        elseif not ns.Phone.Running(r, "vote") or self.pollShown ~= p.id then
          ns.Phone.Stop(r, "vote")
          r.fill:SetWidth(full)
        end
        r.pct:SetText(math.floor(pct * 100 + 0.5) .. "%")
      else
        r.fill:Hide()
        r.pct:SetText("")
      end
      r:SetScript("OnClick", function()
        if ended then return end
        Posts.Vote(p.id, i)
      end)
      r:Show()
      h = h + 28
    end
    for i = #p.pl.o + 1, #poll.rows do poll.rows[i]:Hide() end
    poll.foot:ClearAllPoints()
    poll.foot:SetPoint("TOPLEFT", 0, -h)
    local left = (p.pl.e or 0) - ns.now()
    local status = ended and L["Final results"] or (left > 3600 and string.format(L["%d h left"], left / 3600)
      or string.format(L["%d min left"], math.max(1, left / 60)))
    poll.foot:SetText(string.format(L["%d votes"], total) .. " · " .. status)
    h = h + 16
    poll:SetHeight(h)
    self.pollShown = p.id
    poll:Show()
    return h
  end

  return c
end

-- "..." menu of a post
function PostCard.Menu(post, shown)
  if not post then return end
  local me = ns.Me()
  local items = {}
  if post.by == me then
    items[#items + 1] = { L["Delete"], function() S.Confirm(L["Delete this post?"], function() Posts.Delete(post.id) end) end }
    if post.k == "s" or post.ph then
      items[#items + 1] = { ns.db.highlights[post.id] and L["Remove from my highlights"] or L["Pin to my highlights"],
        function() Posts.ToggleHighlight(post.id) end }
    end
  else
    local following = Store.IsFollowing(me, post.by)
    items[#items + 1] = { (following and L["Unfollow %s"] or L["Follow %s"]):format(ns.Short(post.by)),
      function() Posts.Follow(post.by, not following) end }
    items[#items + 1] = { L["Whisper"], function()
      ns.Whisper(post.by)
    end }
    items[#items + 1] = { ns.global.muted[post.by] and L["Unmute"] or L["Mute"], function()
      ns.global.muted[post.by] = not ns.global.muted[post.by] or nil
      ns.Fire("POSTED")
    end }
    items[#items + 1] = { L["Block"], function()
      S.Confirm(string.format(L["Block %s? Their posts will no longer reach you."], ns.Short(post.by)), function()
        ns.global.blocked[post.by] = true
        ns.Fire("POSTED")
      end)
    end }
    items[#items + 1] = { L["Hide this post"], function() ns.global.hidden[post.id] = true; ns.Fire("POSTED") end }
  end
  items[#items + 1] = { L["Quote"], function() ns.Composer.Open({ q = post.id }) end }
  items[#items + 1] = { L["Share in the chat"], function() Posts.ShareToChat(post.id) end }
  S.ContextMenu(nil, items)
end
