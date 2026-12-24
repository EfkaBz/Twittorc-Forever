-- Twittorc (Forever): my guild. Name, message of the day, the guild's feed (posts of its members) and
-- its members (online first, rank, level, zone, Twittorc badge).
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI = ns.Store, ns.UI

local members, membersAt = {}, 0

local function requestRoster()
  if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
end

local function readRoster()
  members = {}
  if not IsInGuild() then return end
  for i = 1, GetNumGuildMembers() or 0 do
    local name, rank, rankIndex, level, _, zone, note, _, online, _, class = GetGuildRosterInfo(i)
    if name and not ns.Secret(name) then
      local full = ns.Full(name)
      if full then
        members[#members + 1] = { full = full, rank = rank, rankIndex = rankIndex, level = level, zone = zone,
          note = note, online = online, class = class, peer = ns.Net.IsPeer(full) }
      end
    end
  end
  membersAt = GetTime()
end

-- every guildmate (cached; asked again to the server now and then)
function ns.GuildMembers()
  if GetTime() - membersAt > 60 then requestRoster() end
  return members
end

ns.RegisterEvents({
  GUILD_ROSTER_UPDATE = function()
    readRoster()
    UI.Refresh()
  end,
  PLAYER_GUILD_UPDATE = function() requestRoster() end,
})
ns.OnLogin(requestRoster, 4)

UI.Register({
  id = "guild", sidebar = true,
  icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
  label = function() return L["Guild"] end,
  Build = function(self, c)
    self.head = S.Box(c, 0.6)
    self.head:SetPoint("TOPLEFT"); self.head:SetPoint("TOPRIGHT")
    self.head:SetHeight(70)
    self.head.icon = self.head:CreateTexture(nil, "ARTWORK")
    self.head.icon:SetSize(48, 48)
    self.head.icon:SetPoint("LEFT", 12, 0)
    self.head.icon:SetTexture("Interface\\Icons\\INV_Shirt_GuildTabard_01")
    self.head.name = S.Text(self.head, "GameFontNormalLarge")
    self.head.name:SetPoint("TOPLEFT", self.head.icon, "TOPRIGHT", 12, -2)
    self.head.info = S.Text(self.head, "GameFontHighlightSmall", "muted")
    self.head.info:SetPoint("TOPLEFT", self.head.name, "BOTTOMLEFT", 0, -4)
    self.head.motd = S.Text(self.head, "GameFontHighlightSmall")
    self.head.motd:SetPoint("TOPLEFT", self.head.info, "BOTTOMLEFT", 0, -4)
    self.head.motd:SetPoint("RIGHT", -12, 0)
    self.tabs = {}
    local x, list = 0, {}
    for _, def in ipairs({ { "feed", L["Guild feed"] }, { "members", L["Members"] } }) do
      local t = S.Tab(c, def[2], function() self.tab = def[1]; self:Refresh(true) end)
      t:SetPoint("TOPLEFT", x, -76)
      x = x + t:GetWidth() + 2
      self.tabs[def[1]] = t
      list[#list + 1] = t
    end
    S.FitTabs(list, 352)
    local rule = S.Rule(c)
    rule:SetPoint("TOPLEFT", 0, -103); rule:SetPoint("TOPRIGHT", 0, -103)
    rule:SetShown(not S.phone)
    self.feedBody = CreateFrame("Frame", nil, c)
    self.feedBody:SetPoint("TOPLEFT", 0, -110)
    self.feedBody:SetPoint("BOTTOMRIGHT")
    self.feed = ns.FeedList.Create(self.feedBody, L["No post from your guild yet. Tell your guildmates about Twittorc!"])
    self.memBody = CreateFrame("Frame", nil, c)
    self.memBody:SetPoint("TOPLEFT", 0, -110)
    self.memBody:SetPoint("BOTTOMRIGHT")
    self.people = ns.PeopleList(self.memBody)
    self.tab = "feed"
  end,
  Show = function(self) requestRoster(); self:Refresh(true) end,
  Refresh = function(self, fresh)
    for k, t in pairs(self.tabs) do t:SetSelected(k == self.tab) end
    if not IsInGuild() then
      self.head.name:SetText(L["No guild"])
      self.head.info:SetText(L["Join a guild to see its feed and members here."])
      self.head.motd:SetText("")
      self.feed:SetPosts({})
      self.people:Set({})
      self.feedBody:SetShown(self.tab == "feed")
      self.memBody:SetShown(self.tab == "members")
      return
    end
    local gname = GetGuildInfo("player")
    local online, peers = 0, 0
    local set = {}
    for _, m in ipairs(members) do
      set[m.full] = true
      if m.online then online = online + 1 end
      if m.peer then peers = peers + 1 end
    end
    self.head.name:SetText("<" .. (ns.Safe(gname) or "?") .. ">")
    self.head.info:SetText(string.format(L["%d members, %d online, %d on Twittorc"], #members, online, peers))
    local motd = GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
    self.head.motd:SetText(motd ~= "" and ("|cffffd100" .. L["Message of the day"] .. ":|r " .. motd) or "")
    self.feedBody:SetShown(self.tab == "feed")
    self.memBody:SetShown(self.tab == "members")
    if self.tab == "feed" then
      local list = Store.Posts(function(p)
        return set[p.by] and not p.re and p.k ~= "s" and UI.Visible(p)
      end, 300)
      self.feed:SetPosts(list, not fresh)
    else
      local on, off = {}, {}
      local sorted = {}
      for _, m in ipairs(members) do sorted[#sorted + 1] = m end
      table.sort(sorted, function(a, b)
        if a.online ~= b.online then return a.online end
        if a.rankIndex ~= b.rankIndex then return (a.rankIndex or 99) < (b.rankIndex or 99) end
        return a.full < b.full
      end)
      for _, m in ipairs(sorted) do
        local sub = { m.rank or "", string.format(L["Level %d"], m.level or 0) }
        if m.online and m.zone then sub[#sub + 1] = m.zone end
        if m.peer then sub[#sub + 1] = "|cffffd100Twittorc|r" end
        local e = { full = m.full, class = m.class, online = m.online, sub = table.concat(sub, " · ") }
        if m.online then on[#on + 1] = e else off[#off + 1] = e end
      end
      self.people:Set({ { L["Online"], on }, { L["Offline"], off } }, not fresh)
    end
  end,
})
