-- Twittorc (Forever): settings page of the window (language, network, notifications, automatic
-- posts, privacy, blocked players, minimap button, version alert).
local _, ns = ...
local L = ns.L
local S = ns.Skin
local UI = ns.UI

StaticPopupDialogs["TWITTORC_RELOAD"] = {
  text = "%s",
  button1 = ACCEPT or "OK", button2 = CANCEL or "Cancel",
  OnAccept = function() ReloadUI() end,
  timeout = 0, whileDead = true, hideOnEscape = true,
}

-- a few words a player may not want to read (optional filter, English and French basics)
local BAD = { "fuck", "shit", "bitch", "cunt", "nigger", "fagot", "faggot", "pute", "salope", "connard", "enculé", "encule", "nègre" }
function ns.ProfanityFilter(text)
  local l = text:lower()
  for _, w in ipairs(BAD) do if l:find(w, 1, true) then return true end end
  return false
end

UI.Register({
  id = "settings", sidebar = false,
  icon = "Interface\\Icons\\Trade_Engineering",
  label = function() return L["Settings"] end,
  Build = function(self, c)
    self.scroll = S.Scroll(c)
    self.scroll:SetAllPoints()
    local ch = self.scroll.child
    local y = -4
    local checks = {}
    local function head(text)
      local h = S.Text(ch, "GameFontNormalLarge")
      h:SetPoint("TOPLEFT", 4, y - 6)
      h:SetText(text)
      local rule = S.Rule(ch)
      rule:SetPoint("TOPLEFT", 4, y - 28)
      rule:SetPoint("RIGHT", ch, "RIGHT", -4, 0)
      y = y - 38
    end
    local function check(label, tip, get, set)
      local cb = S.Check(ch, label, function(_, on) set(on and true or false); UI.Refresh() end)
      cb:SetPoint("TOPLEFT", 8, y)
      if tip then S.Tooltip(cb, label, tip) end
      cb.get = get
      checks[#checks + 1] = cb
      y = y - 28
      return cb
    end
    local function g(key) return function() return ns.global[key] end end
    local function sg(key) return function(v) ns.global[key] = v end end

    head(L["General"])
    local langLabel = S.Text(ch, "GameFontHighlight")
    langLabel:SetPoint("TOPLEFT", 12, y - 4)
    langLabel:SetText(L["Language"])
    local langs = { { "auto", L["Game language"] } }
    for _, l in ipairs(ns.LANGS) do langs[#langs + 1] = { l[1], l[3] } end
    self.lang = S.Dropdown(ch, 150, langs, function() return ns.global.lang end, function(v)
      ns.global.lang = v
      StaticPopup_Show("TWITTORC_RELOAD", L["The language changes after reloading the interface. Reload now?"])
    end)
    self.lang:SetPoint("LEFT", langLabel, "RIGHT", 14, 0)
    y = y - 32
    check(L["Minimap button"], nil, g("minimap"), function(v) ns.global.minimap = v; if ns.Minimap then ns.Minimap.Apply() end end)
    check(L["Sounds"], nil, g("sound"), sg("sound"))
    check(L["New version alert"], L["Compares your version with the other players who have the addon."],
      function() return not ns.global.noVersionCheck end, function(v) ns.global.noVersionCheck = not v or nil end)

    head(L["Network"])
    check(L["Realm feed (public channel)"], L["Shares public posts with every player of the realm who has Twittorc, through a hidden chat channel. Off: guild, group and friends only."],
      g("publicChannel"), function(v)
        ns.global.publicChannel = v
        if v then ns.Net.JoinChannel() else ns.Net.LeaveChannel() end
      end)
    check(L["Hide posts with rude words"], nil, g("wordFilter"), sg("wordFilter"))

    head(L["Notifications"])
    check(L["Comments, mentions and follows in the chat"], nil, g("chatNotify"), sg("chatNotify"))

    head(L["Automatic posts"])
    local modeLabel = S.Text(ch, "GameFontHighlight")
    modeLabel:SetPoint("TOPLEFT", 12, y - 4)
    modeLabel:SetText(L["When something happens"])
    self.mode = S.Dropdown(ch, 200, {
      { "ask", L["Ask me (share button)"] }, { "auto", L["Post it right away"] }, { "off", L["Do nothing"] },
    }, function() return ns.global.autoShare end, function(v) ns.global.autoShare = v end)
    self.mode:SetPoint("LEFT", modeLabel, "RIGHT", 14, 0)
    y = y - 32
    check(L["Achievements"], nil, g("shareAch"), sg("shareAch"))
    check(L["Level up"], nil, g("shareLevel"), sg("shareLevel"))
    check(L["Epic loot"], nil, g("shareLoot"), sg("shareLoot"))
    check(L["First boss kills"], nil, g("shareBoss"), sg("shareBoss"))

    head(L["Privacy"])
    check(L["Private profile (details for friends and guild only)"], nil,
      function() return ns.db.privateProfile end, function(v) ns.db.privateProfile = v; ns.Identity.Publish() end)
    local blockedLabel = S.Text(ch, "GameFontHighlight")
    blockedLabel:SetPoint("TOPLEFT", 12, y - 4)
    blockedLabel:SetText(L["Blocked and muted players"])
    self.blockedText = S.Para(ch, "GameFontHighlightSmall", "muted")
    self.blockedText:SetPoint("TOPLEFT", 12, y - 22)
    self.blockedText:SetPoint("RIGHT", ch, "RIGHT", -150, 0)
    self.unblock = S.Button(ch, L["Unblock all"], 130, 22, function()
      S.Confirm(L["Unblock and unmute every player?"], function()
        wipe(ns.global.blocked); wipe(ns.global.muted); wipe(ns.global.hidden)
        self:Refresh()
        UI.Refresh()
      end)
    end)
    self.unblock:SetPoint("TOPRIGHT", ch, "TOPRIGHT", -8, y)
    y = y - 70

    head(L["About"])
    self.about = S.Para(ch, "GameFontHighlightSmall")
    self.about:SetPoint("TOPLEFT", 12, y)
    self.about:SetPoint("RIGHT", ch, "RIGHT", -12, 0)
    y = y - 90
    self.checks = checks
    self.height = -y
  end,
  Show = function(self) self:Refresh() self.scroll:ScrollToTop() end,
  Refresh = function(self)
    for _, cb in ipairs(self.checks) do cb:SetChecked(cb.get() and true or false) end
    self.lang.Refresh()
    self.mode.Refresh()
    local names = {}
    for n in pairs(ns.global.blocked) do names[#names + 1] = ns.Short(n) .. " (" .. L["blocked"] .. ")" end
    for n in pairs(ns.global.muted) do names[#names + 1] = ns.Short(n) .. " (" .. L["muted"] .. ")" end
    self.blockedText:SetText(#names > 0 and table.concat(names, ", ") or L["Nobody."])
    local posts = 0
    for _ in pairs(ns.global.records.p or {}) do posts = posts + 1 end
    self.about:SetText(string.format("%s v%s · %s\n%s\n%s",
      ns.TITLE, ns.VERSION, L["by Daeler"],
      string.format(L["%d posts stored, %d players with Twittorc met."], posts, ns.Store.CountSet(ns.global.peers)),
      L["Commands: /torc, /torc shout, /torc photo, /torc profile <name>, /torc version on|off"]))
    self.scroll:SetContentHeight(self.height or 900)
  end,
})
