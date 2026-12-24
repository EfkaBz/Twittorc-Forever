-- Twittorc (Forever): settings page of the window (language, network, notifications, automatic
-- posts, privacy, blocked players, minimap button, version alert).
local _, ns = ...
local L = ns.L
local S = ns.Skin
local UI = ns.UI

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
    local phone = S.phone
    local group -- the phone: each part is a card, labels on the left, controls on the right
    local function close()
      if group then group:SetHeight(group.y0 - y); y = y - 12 end
      group = nil
    end
    local function head(text)
      close()
      local h = S.Text(ch, phone and "GameFontNormal" or "GameFontNormalLarge", phone and "muted" or nil)
      if phone then
        h:SetPoint("TOPLEFT", 6, y)
        h:SetText(text)
        y = y - 20
        group = S.Box(ch, 0.82)
        group:SetFrameLevel(ch:GetFrameLevel())
        group:SetPoint("TOPLEFT", 0, y)
        group:SetPoint("RIGHT", ch, "RIGHT")
        group.y0 = y
        return
      end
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
      if phone then
        cb.label:SetWordWrap(true)
        cb.label:SetWidth(270)
        local h = math.max(40, cb.label:GetStringHeight() + 18)
        cb:ClearAllPoints()
        cb:SetPoint("TOPRIGHT", -12, y - (h - 22) / 2)
        cb.label:ClearAllPoints()
        cb.label:SetPoint("LEFT", ch, "TOPLEFT", 14, y - h / 2)
        cb:SetHitRectInsets(-290, 0, -6, -6)
        y = y - h + 28
      end
      if tip then S.Tooltip(cb, label, tip) end
      cb.get = get
      checks[#checks + 1] = cb
      y = y - 28
      return cb
    end
    local function g(key) return function() return ns.global[key] end end
    local function sg(key) return function(v) ns.global[key] = v end end

    -- a label and its drop-down menu
    local function row(label, drop)
      if not phone then return end
      label:SetPoint("TOPLEFT", 14, y - 12)
      drop:ClearAllPoints()
      drop:SetPoint("TOPRIGHT", -12, y - 9)
      y = y - 8
    end

    head(L["General"])
    local langLabel = S.Text(ch, "GameFontHighlight")
    langLabel:SetPoint("TOPLEFT", 12, y - 4)
    langLabel:SetText(L["Language"])
    local langs = { { "auto", L["Game language"] } }
    for _, l in ipairs(ns.LANGS) do langs[#langs + 1] = { l[1], l[3] } end
    self.lang = S.Dropdown(ch, 150, langs, function() return ns.global.lang end, function(v)
      ns.global.lang = v
      S.Confirm(L["The language changes after reloading the interface. Reload now?"], ReloadUI)
    end)
    self.lang:SetPoint("LEFT", langLabel, "RIGHT", 14, 0)
    row(langLabel, self.lang)
    y = y - 32
    if phone then
      self.right = UI.ThemeDropdown(c, 104)
      -- size of the phone: applied when the mouse lets go (the slider would run away from it)
      local size
      size = S.Slider(ch, 324, 70, 140, 5, function(v)
        size.value = math.floor(v + 0.5)
        size.label:SetText(L["Phone size"] .. "  " .. size.value .. "%")
      end)
      size:SetPoint("TOPLEFT", 14, y - 26)
      size:SetScript("OnMouseUp", function()
        local w, old = ns.global.phone, ns.Phone.phone.Fit()
        ns.global.phoneScale = size.value / 100
        local new = ns.Phone.phone.Fit()
        if w then w.x, w.y = (w.x or 0) * old / new, (w.y or 0) * old / new end
        ns.Phone.phone.Place()
        UI.Refresh(true)
      end)
      self.size = size
      y = y - 54
    end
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
    if phone then -- long choices: the menu has its own line
      modeLabel:SetPoint("TOPLEFT", 14, y - 12)
      self.mode:SetWidth(324)
      self.mode.fitWidth = 290
      self.mode.Refresh()
      self.mode:ClearAllPoints()
      self.mode:SetPoint("TOPLEFT", 14, y - 34)
      y = y - 36
    end
    y = y - 32
    check(L["Achievements"], nil, g("shareAch"), sg("shareAch"))
    check(L["Level up"], nil, g("shareLevel"), sg("shareLevel"))
    check(L["Epic loot"], nil, g("shareLoot"), sg("shareLoot"))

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
    if phone then
      blockedLabel:SetPoint("TOPLEFT", 14, y - 10)
      self.blockedText:SetPoint("TOPLEFT", 14, y - 30)
      self.unblock:SetPoint("TOPRIGHT", ch, "TOPRIGHT", -12, y - 34)
    end
    y = y - 70

    head(L["About"])
    self.about = S.Para(ch, "GameFontHighlightSmall")
    self.about:SetPoint("TOPLEFT", 12, y)
    self.about:SetPoint("RIGHT", ch, "RIGHT", -12, 0)
    if phone then self.about:SetPoint("TOPLEFT", 14, y - 12) end
    y = y - 90
    close()
    self.checks = checks
    self.height = -y
  end,
  Show = function(self) self:Refresh() self.scroll:ScrollToTop() end,
  Refresh = function(self)
    for _, cb in ipairs(self.checks) do cb:SetChecked(cb.get() and true or false) end
    self.lang.Refresh()
    if self.size then self.size:SetValue((ns.global.phoneScale or 1) * 100) end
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
