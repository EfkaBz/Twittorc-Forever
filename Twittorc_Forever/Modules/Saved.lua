-- Twittorc (Forever): saved posts (bookmarks), newest saved first.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, UI = ns.Store, ns.UI

UI.Register({
  id = "saved", sidebar = true,
  icon = "Interface\\Icons\\INV_Misc_Book_09",
  label = function() return L["Saved"] end,
  Build = function(self, c)
    local title = S.Text(c, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 4, -4)
    title:SetText(L["Saved posts"])
    title:SetShown(not S.phone)
    local body = CreateFrame("Frame", nil, c)
    body:SetPoint("TOPLEFT", 0, S.phone and -2 or -30)
    body:SetPoint("BOTTOMRIGHT")
    self.list = ns.FeedList.Create(body, L["Save posts to find them here. Saved posts are kept."])
  end,
  Show = function(self) self:Refresh(true) end,
  Refresh = function(self, fresh)
    local bm = ns.global.bookmarks
    local list = {}
    for id, t in pairs(bm) do
      local p = Store.Post(id)
      if p then list[#list + 1] = { p = p, t = t } end
    end
    table.sort(list, function(a, b) return a.t > b.t end)
    local posts = {}
    for i, e in ipairs(list) do posts[i] = e.p end
    self.list:SetPosts(posts, not fresh)
  end,
})
