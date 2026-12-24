-- Twittorc (Forever): notifications. Gratz, comments, echoes, quotes, mentions and new followers that
-- concern me, with an unread counter on the side tab and the minimap button, and one chat line for
-- comments, mentions and follows (setting).
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI = ns.Store, ns.UI

local Notifs = {}
ns.Notifications = Notifs

local MAX = 150
local ready = false

local TEXT = {
  gratz = "%s gave a gratz to your post",
  reply = "%s commented on your post",
  echo = "%s echoed your post",
  quote = "%s quoted your post",
  mention = "%s mentioned you",
  follow = "%s started following you",
  vote = "%s voted in your poll",
}
local ICON = {
  gratz = ns.Posts.ICONS.gratz, reply = ns.Posts.ICONS.reply, echo = ns.Posts.ICONS.echo,
  quote = ns.Posts.ICONS.echo, mention = "Interface\\Icons\\INV_Letter_15", follow = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend",
  vote = "Interface\\Icons\\INV_Misc_Note_05",
}

function Notifs.Unread()
  local seen, n = ns.global.notifSeen or 0, 0
  for _, e in ipairs(ns.global.notifs) do if e.t > seen then n = n + 1 end end
  return n
end

local function updateBadge()
  UI.SetBadge("notifs", Notifs.Unread())
  ns.Fire("NOTIFS")
end

local function add(kind, by, post)
  if not by or by == ns.Me() or ns.global.blocked[by] or ns.global.muted[by] then return end
  local key = kind .. "|" .. by .. "|" .. (post or "")
  for _, e in ipairs(ns.global.notifs) do if e.key == key then return end end
  table.insert(ns.global.notifs, 1, { key = key, kind = kind, by = by, post = post, t = ns.now() })
  while #ns.global.notifs > MAX do table.remove(ns.global.notifs) end
  updateBadge()
  if ready then
    ns.Fire("NOTIFY", kind, by, string.format(L[TEXT[kind]], ns.ColoredName(by, (ns.Identity.Look(by)), true)))
  end
  if ready and ns.global.chatNotify and (kind == "reply" or kind == "mention" or kind == "follow" or kind == "quote") then
    ns.Print(string.format(L[TEXT[kind]], ns.ColoredName(by, (ns.Identity.Look(by)))) .. "  " .. ns.MUTED .. "(/torc)|r")
    ns.Sound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE)
  end
end

ns.On("RECORD", function(c, r, old)
  if not ns.global then return end
  local me = ns.Me()
  if c == "p" and not r.del and not old and r.by ~= me then
    local function mine(id) local p = id and Store.Post(id) return p and p.by == me end
    if r.re and mine(r.re) then add("reply", r.by, r.re) end
    if r.k == "r" and mine(r.rp) then add("echo", r.by, r.rp) end
    if r.q and mine(r.q) then add("quote", r.by, r.id) end
    if r.x then
      local short, full = ns.NameOnly(me):lower(), me:lower()
      local _, ments = Store.Tags(r.x)
      for _, m in ipairs(ments) do
        if m == short or m == full then add("mention", r.by, r.id) break end
      end
    end
  elseif c == "l" and r.on and r.by ~= me and not (old and old.on) then
    local p = Store.Post(r.p)
    if p and p.by == me then add("gratz", r.by, r.p) end
  elseif c == "o" and r.by ~= me and not old then
    local p = Store.Post(r.p)
    if p and p.by == me then add("vote", r.by, r.p) end
  elseif c == "f" and r.on and r.u == me and not (old and old.on) then
    add("follow", r.by)
  end
end)

local function row(parent)
  local r = S.Box(parent, 0.6, "Button")
  r:SetHeight(50)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(22, 22)
  r.icon:SetPoint("LEFT", 10, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- the phone: a glyph in place of the game's icon
  function r:SetKind(icon)
    self.icon:SetTexture(icon)
    if S.phone then
      ns.Phone.SetGlyph(self.icon, ns.Phone.GlyphOf(icon) or "bell")
      self.icon:SetVertexColor(unpack(S.C.gold))
    end
  end
  r.avatar = S.Avatar(r, 30)
  r.avatar:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
  r.avatar:EnableMouse(false)
  r.text = S.Text(r, "GameFontHighlight")
  r.text:SetPoint("TOPLEFT", r.avatar, "TOPRIGHT", 10, -1)
  r.text:SetPoint("RIGHT", S.phone and -54 or -70, 0)
  r.sub = S.Text(r, "GameFontHighlightSmall", "muted")
  r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -4)
  r.sub:SetPoint("RIGHT", -70, 0)
  r.time = S.Text(r, "GameFontDisableSmall")
  r.time:SetPoint("RIGHT", -10, 0)
  r.new = r:CreateTexture(nil, "OVERLAY")
  r.new:SetSize(3, 40)
  r.new:SetPoint("LEFT", 3, 0)
  r.new:SetColorTexture(unpack(S.C.gold))
  if S.phone then r.new:SetSize(3, 24) end
  S.Hover(r, 12, 3)
  r:SetScript("OnClick", function(self)
    if self.e.post then UI.OpenPost(self.e.post) else UI.OpenProfile(self.e.by) end
  end)
  return r
end

UI.Register({
  id = "notifs", sidebar = true,
  icon = "Interface\\Icons\\INV_Misc_Horn_01",
  label = function() return L["Notifications"] end,
  Build = function(self, c)
    self.title = S.Text(c, "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", 4, -4)
    self.title:SetText(L["Notifications"])
    self.clear = S.Button(c, L["Clear"], 80, 22, function()
      wipe(ns.global.notifs)
      updateBadge()
      self:Refresh(true)
    end)
    self.clear:SetPoint("TOPRIGHT", 0, 0)
    if S.phone then self.title:Hide(); self.right = self.clear end
    local body = CreateFrame("Frame", nil, c)
    body:SetPoint("TOPLEFT", 0, S.phone and -2 or -30)
    body:SetPoint("BOTTOMRIGHT")
    self.scroll = S.Scroll(body)
    self.scroll:SetAllPoints()
    self.rows = S.Pool(function() return row(self.scroll.child) end)
    self.empty = S.Para(self.scroll.child, "GameFontDisable")
    self.empty:SetJustifyH("CENTER")
    self.empty:SetText(L["No notification yet. Shout something!"])
  end,
  Show = function(self)
    self.lastSeen = ns.global.notifSeen or 0
    ns.global.notifSeen = ns.now()
    updateBadge()
    self:Refresh(true)
  end,
  Refresh = function(self, fresh)
    self.rows:ReleaseAll()
    local width, y = self.scroll:Width(), 0
    for i, e in ipairs(ns.global.notifs) do
      if i > 100 then break end
      local r = self.rows:Get()
      r.e = e
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", 0, y)
      r:SetWidth(width)
      r:SetKind(ICON[e.kind])
      r.avatar:SetName(e.by)
      r.text:SetText(string.format(L[TEXT[e.kind] or "%s"], ns.ColoredName(e.by, (ns.Identity.Look(e.by)), S.phone)))
      local p = e.post and Store.Post(e.post)
      r.sub:SetText(p and ns.CleanText(p.x or (p.ph and L["a photo"]) or "", 120) or "")
      r.time:SetText(ns.Ago(e.t))
      r.new:SetShown(e.t > (self.lastSeen or 0))
      y = y - 54
    end
    self.empty:ClearAllPoints()
    self.empty:SetPoint("TOP", self.scroll.child, "TOP", 0, -30)
    self.empty:SetWidth(width - 60)
    self.empty:SetShown(#ns.global.notifs == 0)
    self.scroll:SetContentHeight(-y + 10)
    if fresh then self.scroll:ScrollToTop() end
  end,
})

ns.OnLogin(function() updateBadge() end, 1)
ns.On("SYNC_READY", function() C_Timer.After(20, function() ready = true end) end)
