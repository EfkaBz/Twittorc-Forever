-- Twittorc (Forever): posts shared in the chat. "Share in the chat" writes "[Twittorc] Name: text
-- {torc:id}"; players who have the addon see a gold link that opens the post (and a request for it when
-- it is not here yet); the others read the text and the name of the addon.
local ADDON, ns = ...
local L = ns.L

local PATTERN = "{torc:([^}%s]+)}"

local function linkFor(id)
  return "|cffffd100|Haddon:" .. ADDON .. ":post:" .. id .. "|h[" .. L["Open in Twittorc"] .. "]|h|r"
end

local function filter(_, _, msg, ...)
  if type(msg) ~= "string" or ns.Secret(msg) then return false end
  if not msg:find("{torc:", 1, true) then return false end
  return false, (msg:gsub(PATTERN, linkFor)), ...
end

local EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY",
  "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT",
  "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER",
  "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL" }
for _, e in ipairs(EVENTS) do ns.AddChatFilter(e, filter) end

-- asks the network for a post we do not have yet (whisper to its author, else guild / channel)
local function fetch(id)
  local author = id:match("^(.-):[%x]+%d%d%d$")
  local dests = {}
  if author and ns.Net.IsPeer(author) then dests[#dests + 1] = { "WHISPER", author } end
  if IsInGuild() then dests[#dests + 1] = { "GUILD" } end
  if ns.Net.ChannelId() then dests[#dests + 1] = { "CHANNEL" } end
  ns.Net.Send("G", { id = id }, dests)
end

-- someone asks for a post: whoever has it sends it (live answer, cancelled when sent by another)
ns.Net.On("G", function(d, sender, channel)
  if type(d) ~= "table" or type(d.id) ~= "string" then return end
  local p = ns.Store.Post(d.id)
  if not p or (p.au or "public") ~= "public" then return end
  local send = {}
  for k, v in pairs(p) do if k ~= "lt" and k ~= "vf" then send[k] = v end end
  local dest = (channel == "GUILD" or channel == "CHANNEL") and { channel } or { "WHISPER", sender }
  C_Timer.After(math.random() * 2, function()
    ns.Net.Send("A", { c = "p", r = send }, { dest })
  end)
end)

local opening
local function open(id)
  if ns.Store.Post(id) then ns.UI.OpenPost(id) return end
  fetch(id)
  ns.Print(L["Looking for this post..."])
  opening = id
  C_Timer.After(6, function() if opening == id then opening = nil end end)
end
ns.On("RECORD", function(c, r)
  if c == "p" and opening and r.id == opening then
    opening = nil
    ns.UI.OpenPost(r.id)
  end
end)

local function onLink(link)
  if type(link) ~= "string" then return end
  local addon, kind, id = link:match("^addon:([^:]+):(%a+):(.+)$")
  if addon ~= ADDON then return end
  if kind == "post" then open(id) end
  return true
end

-- the game sends clicks on addon links to the event registry (recent clients) or to SetItemRef
local handledAt = 0
local function handle(link)
  if GetTime() == handledAt then return end
  if onLink(link) then handledAt = GetTime() end
end
if EventRegistry and EventRegistry.RegisterCallback then
  EventRegistry:RegisterCallback("SetItemRef", function(_, link) handle(link) end, ADDON)
end
if SetItemRef then hooksecurefunc("SetItemRef", function(link) handle(link) end) end
