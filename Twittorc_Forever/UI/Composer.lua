-- Twittorc (Forever): writing a post (text, photo, poll, story, audience, reply, quote).
local _, ns = ...
local L = ns.L
local S = ns.Skin
local Store, Posts = ns.Store, ns.Posts

local Composer = {}
ns.Composer = Composer

local W = 540
local frame, state

local AUDIENCES = function()
  return { { "public", L["Everyone"] }, { "friends", L["Friends"] }, { "guild", L["Guild"] } }
end
local DURATIONS = function()
  return { { 3600, L["1 hour"] }, { 6 * 3600, L["6 hours"] }, { 86400, L["1 day"] }, { 3 * 86400, L["3 days"] } }
end

local function text() return frame.area.edit:GetText() or "" end

-- the phone: one column, "Shout!" at the top right
local function layoutPhone(y, inner)
  frame.avatar:SetPoint("TOPLEFT", 14, y)
  frame.area:SetPoint("TOPLEFT", 66, y)
  frame.area:SetSize(inner - 52, 128)
  y = y - 134
  frame.counter:SetPoint("TOPRIGHT", -18, y)
  frame.bottom:SetPoint("TOPLEFT", 14, y)
  frame.bottom:SetPoint("TOPRIGHT", -14, y)
  y = y - 74
  if state.ph then
    frame.scene:SetPoint("TOPLEFT", 14, y)
    frame.scene:SetSize(inner, math.floor(inner * (state.poll and 0.5 or 0.7)))
    frame.scene:Render(state.ph, ns.Me())
    y = y - frame.scene:GetHeight() - 12
  end
  if state.poll then
    frame.pollBox:SetPoint("TOPLEFT", 14, y)
    frame.pollBox:SetSize(inner, 4 * 36 + 34)
  end
end

local function layout()
  local y = S.phone and -56 or -36
  -- context (reply / quote)
  local ctx = ""
  if state.re then
    local p = Store.Post(state.re)
    ctx = string.format(L["Replying to %s"], p and ns.ColoredName(p.by, p.c) or "?")
  elseif state.q then
    local p = Store.Post(state.q)
    ctx = L["Quote"] .. ": " .. (p and (ns.ColoredName(p.by, p.c) .. " |cffcccccc" .. ns.CleanText(p.x or "", 80) .. "|r") or "")
  elseif state.extraTitle then
    ctx = "|cffffd100" .. state.extraTitle .. "|r"
  end
  frame.context:SetText(ctx)
  frame.context:SetShown(ctx ~= "")
  if ctx ~= "" then y = y - 18 end
  if S.phone then
    for _, f in ipairs({ frame.avatar, frame.area, frame.counter, frame.bottom, frame.scene, frame.pollBox }) do f:ClearAllPoints() end
    frame.scene:SetShown(state.ph ~= nil)
    frame.removePhoto:SetShown(state.ph ~= nil)
    frame.pollBox:SetShown(state.poll and true or false)
    layoutPhone(y, frame:GetWidth() - 28)
    return
  end

  frame.avatar:ClearAllPoints()
  frame.avatar:SetPoint("TOPLEFT", 18, y)
  frame.area:ClearAllPoints()
  frame.area:SetPoint("TOPLEFT", 70, y)
  frame.area:SetSize(W - 88, 96)
  y = y - 100
  frame.counter:ClearAllPoints()
  frame.counter:SetPoint("TOPRIGHT", -18, y)
  y = y - 18

  if state.ph then
    frame.scene:ClearAllPoints()
    frame.scene:SetPoint("TOPLEFT", 70, y)
    frame.scene:SetSize(W - 88, math.floor((W - 88) * 0.56))
    frame.scene:Render(state.ph, ns.Me())
    frame.removePhoto:Show()
    y = y - frame.scene:GetHeight() - 8
  else
    frame.scene:Hide()
    frame.removePhoto:Hide()
  end

  if state.poll then
    frame.pollBox:ClearAllPoints()
    frame.pollBox:SetPoint("TOPLEFT", 70, y)
    frame.pollBox:SetSize(W - 88, 4 * 26 + 34)
    frame.pollBox:Show()
    y = y - frame.pollBox:GetHeight() - 8
  else
    frame.pollBox:Hide()
  end

  frame.bottom:ClearAllPoints()
  frame.bottom:SetPoint("TOPLEFT", 16, y - 4)
  frame.bottom:SetPoint("TOPRIGHT", -16, y - 4)
  y = y - 70
  frame:SetHeight(-y)
end

local function refreshCounter()
  local n = ns.Len(text())
  local left = Posts.MAX_CHARS - n
  frame.counter:SetText(tostring(left))
  if left < 0 then frame.counter:SetTextColor(1, 0.3, 0.3)
  elseif left < 20 then frame.counter:SetTextColor(1, 0.82, 0)
  else frame.counter:SetTextColor(unpack(S.C.muted)) end
  local hasContent = n > 0 or state.ph or state.extra
  local pollOk = true
  if state.poll then
    local filled = 0
    for _, e in ipairs(frame.pollEdits) do if (e:GetText() or ""):match("%S") then filled = filled + 1 end end
    pollOk = filled >= 2 and n > 0
  end
  frame.post:SetEnabled(hasContent and left >= 0 and pollOk)
end

local function submit()
  local x = ns.CleanText(text(), 1200)
  if ns.Len(x) > Posts.MAX_CHARS then return end
  local fields = { x = x ~= "" and x or nil, ph = state.ph, re = state.re, q = state.q, au = state.au }
  if state.story and not state.re then fields.k = "s" elseif state.ph then fields.k = "p" else fields.k = "t" end
  if state.poll then
    local o = {}
    for _, e in ipairs(frame.pollEdits) do
      local s = ns.CleanText(e:GetText(), 100)
      if s ~= "" then o[#o + 1] = s end
    end
    if #o >= 2 then fields.pl = { o = o, e = ns.now() + state.pollTime } end
  end
  -- a shared moment (achievement, level, loot, boss) with a few words
  if state.extra then
    for k, v in pairs(state.extra) do if k ~= "x" then fields[k] = v end end
  end
  -- a reply keeps the audience of its post
  if state.re then
    local p = Store.Post(state.re)
    fields.au = p and p.au or "public"
  end
  Posts.Create(fields)
  frame.area.edit:SetText("")
  S.Close(frame)
end

-- the pieces that have another place on the phone
local function toPhone()
  frame.context:SetPoint("TOPLEFT", 18, -54)
  S.Primary(frame.post)
  frame.post:SetParent(frame)
  frame.post:SetFrameLevel(frame.close:GetFrameLevel())
  frame.post:SetHeight(30)
  frame.post:ClearAllPoints()
  frame.post:SetPoint("TOPRIGHT", -12, -11)
  frame.removePhoto:SetPoint("TOPRIGHT", frame.scene, "TOPRIGHT", -8, -8)
  frame.photoBtn:ClearAllPoints()
  frame.photoBtn:SetPoint("TOPLEFT", 0, 0)
  frame.pollBtn:ClearAllPoints()
  frame.pollBtn:SetPoint("LEFT", frame.photoBtn, "RIGHT", 8, 0)
  frame.story:ClearAllPoints()
  frame.story:SetPoint("LEFT", frame.pollBtn, "RIGHT", 12, 0)
  frame.audience:ClearAllPoints()
  frame.audience:SetPoint("TOPRIGHT", 0, -38)
  frame.audience:SetWidth(130)
  frame.hint:ClearAllPoints()
  frame.hint:SetPoint("TOPLEFT", 2, -42)
  frame.hint:SetPoint("RIGHT", frame.audience, "LEFT", -8, 0)
  frame.hint:SetWordWrap(true)
  for i, e in ipairs(frame.pollEdits) do
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", 0, -(i - 1) * 36)
    e:SetWidth(frame:GetWidth() - 28)
    e.hintText:SetPoint("LEFT", 12, 0)
  end
  frame.durLabel:ClearAllPoints()
  frame.durLabel:SetPoint("TOPLEFT", 2, -4 * 36 - 8)
end

local function create()
  frame = S.Dialog("TwittorcComposer", W, 300, L["New shout"])
  frame.context = S.Text(frame, "GameFontNormalSmall")
  frame.context:SetPoint("TOPLEFT", 20, -34)
  frame.context:SetPoint("RIGHT", -20, 0)

  frame.avatar = S.Avatar(frame, 42)
  frame.area = S.TextArea(frame, 1200, function() refreshCounter() end)
  frame.area.placeholder:SetText(L["What's happening in Azeroth?"])
  frame.area.edit:SetScript("OnEscapePressed", function() S.Close(frame) end)
  frame.counter = S.Text(frame, "GameFontNormalSmall")

  frame.scene = ns.Scene.Create(frame)
  frame.removePhoto = S.CloseX(frame, function() state.ph = nil; layout(); refreshCounter() end)
  frame.removePhoto:SetPoint("TOPRIGHT", frame.scene, "TOPRIGHT", 2, 2)
  frame.removePhoto:SetFrameLevel(frame.scene:GetFrameLevel() + 10)

  -- poll
  frame.pollBox = CreateFrame("Frame", nil, frame)
  frame.pollEdits = {}
  for i = 1, 4 do
    local e = S.Edit(frame.pollBox, W - 110, false, 100)
    e:SetPoint("TOPLEFT", 6, -(i - 1) * 26)
    local ph = S.Text(e, "GameFontDisableSmall")
    e.hintText = ph
    ph:SetPoint("LEFT", 2, 0)
    ph:SetText(string.format(L["Choice %d"], i) .. (i > 2 and (" (" .. L["optional"] .. ")") or ""))
    e:SetScript("OnTextChanged", function(self) ph:SetShown(self:GetText() == ""); refreshCounter() end)
    e:SetScript("OnEditFocusGained", function() ph:Hide() end)
    e:SetScript("OnEditFocusLost", function(self) ph:SetShown(self:GetText() == "") end)
    frame.pollEdits[i] = e
  end
  local durLabel = S.Text(frame.pollBox, "GameFontNormalSmall")
  durLabel:SetPoint("TOPLEFT", 6, -4 * 26 - 6)
  durLabel:SetText(L["Poll length"])
  frame.durLabel = durLabel
  frame.pollDur = S.Dropdown(frame.pollBox, 110, DURATIONS, function() return state.pollTime end,
    function(v) state.pollTime = v end)
  frame.pollDur:SetPoint("LEFT", durLabel, "RIGHT", 10, 0)

  -- bottom row
  local bottom = CreateFrame("Frame", nil, frame)
  bottom:SetHeight(56)
  frame.bottom = bottom
  frame.photoBtn = S.IconButton(bottom, 26, "Interface\\Icons\\INV_Misc_Spyglass_02", L["Photo studio"], function()
    ns.PhotoStudio.Open(function(ph) state.ph = ph; Composer.Show() end)
  end)
  frame.photoBtn:SetPoint("TOPLEFT", 54, 0)
  frame.pollBtn = S.IconButton(bottom, 26, "Interface\\Icons\\INV_Misc_Note_05", L["Poll"], function()
    state.poll = not state.poll
    layout(); refreshCounter()
  end)
  frame.pollBtn:SetPoint("LEFT", frame.photoBtn, "RIGHT", 8, 0)
  frame.story = S.Check(bottom, L["Story (24 h)"], function(_, on) state.story = on end)
  frame.story:SetPoint("LEFT", frame.pollBtn, "RIGHT", 10, 0)
  S.Tooltip(frame.story, L["Story"], L["Shown at the top of the feed for 24 hours, then gone (unless you pin it to your highlights)."])

  frame.post = S.Button(bottom, L["Shout!"], 100, 26, submit)
  frame.post:SetPoint("TOPRIGHT", 0, 0)
  frame.audience = S.Dropdown(bottom, 110, AUDIENCES, function() return state.au end, function(v) state.au = v end,
    L["Who can see it"])
  frame.audience:SetPoint("RIGHT", frame.post, "LEFT", -8, 0)
  frame.hint = S.Text(bottom, "GameFontDisableSmall")
  frame.hint:SetPoint("TOPLEFT", 54, -34)
  frame.hint:SetPoint("RIGHT", 0, 0)
  frame.hint:SetText(L["Tip: #tags and @Name work. Ctrl+Enter to post."])
  frame.area.edit:SetScript("OnKeyDown", function(_, key)
    if key == "ENTER" and IsControlKeyDown() and frame.post:IsEnabled() then submit() end
  end)
  if S.phone then toPhone() end
end

function Composer.Show()
  if not frame then return end
  layout()
  refreshCounter()
  S.Open(frame, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN)
  frame.area.edit:SetFocus()
end

-- opts: re (reply to), q (quote), ph (photo), x (text), story
function Composer.Open(opts)
  opts = opts or {}
  if not frame then create() end
  frame.avatar:SetName(ns.Me())
  state = { re = opts.re, q = opts.q, ph = opts.ph, au = "public", story = opts.story, poll = false, pollTime = 86400,
    extra = opts.extra, extraTitle = opts.extraTitle }
  if ns.db.privateProfile then state.au = "friends" end
  frame.title:SetText(opts.re and L["Reply"] or opts.q and L["Quote"] or L["New shout"])
  frame.area.edit:SetText(opts.x or "")
  for _, e in ipairs(frame.pollEdits) do e:SetText("") end
  frame.story:SetChecked(opts.story and true or false)
  frame.story:SetShown(not opts.re)
  frame.pollBtn:SetShown(not opts.re)
  frame.audience:SetShown(not opts.re)
  frame.audience.Refresh()
  frame.pollDur.Refresh()
  frame:Hide()
  Composer.Show()
end
