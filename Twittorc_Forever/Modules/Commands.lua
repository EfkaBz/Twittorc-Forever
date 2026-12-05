-- Twittorc (Forever): slash commands. /torc or /twittorc
--   (nothing)        open / close the window
--   shout [text]     new shout (the text is put in the box)
--   photo            photo studio
--   profile [name]   a player's page (mine without a name)
--   notifs           notifications
--   version [on|off] new version alert
--   net              network state (debug)
local _, ns = ...
local L = ns.L

SLASH_TWITTORC1, SLASH_TWITTORC2 = "/torc", "/twittorc"
SlashCmdList.TWITTORC = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then ns.UI.Toggle()
  elseif cmd == "shout" or cmd == "post" then ns.Composer.Open({ x = rest ~= "" and rest or nil })
  elseif cmd == "photo" then ns.PhotoStudio.Open()
  elseif cmd == "profile" then ns.UI.Open("profile", rest ~= "" and ns.FullFromInput(rest) or ns.Me())
  elseif cmd == "notifs" then ns.UI.Open("notifs")
  elseif cmd == "settings" or cmd == "options" then ns.UI.Open("settings")
  elseif cmd == "version" then ns.VersionCommand(rest:lower())
  elseif cmd == "net" then ns.Net.Debug()
  elseif cmd == "model" then
    -- debug: how the last photo of a distant player was drawn
    local m = CreateFrame("DressUpModel")
    ns.Print(string.format("SetCustomRace %s, SetDisplayInfo %s, TryOn %s, Undress %s",
      tostring(m.SetCustomRace ~= nil), tostring(m.SetDisplayInfo ~= nil), tostring(m.TryOn ~= nil), tostring(m.Undress ~= nil)))
    local t = ns.Scene.lastTry
    if not t then ns.Print("no distant player drawn yet (open a photo of another player)") return end
    ns.Print(string.format("race %s sex %s, %d items: custom race %s%s, same body %s",
      tostring(t.ri), tostring(t.s), t.items or 0, tostring(t.ok), t.err and (" (" .. t.err .. ")") or "", tostring(t.same)))
  else
    ns.Print(L["Commands: /torc, /torc shout, /torc photo, /torc profile <name>, /torc version on|off"])
  end
end

-- "thrall" -> "Thrall-Realm"
function ns.FullFromInput(s)
  s = s:gsub("^@", ""):gsub("^%s+", ""):gsub("%s+$", "")
  -- "Daeler Backbi" (name and realm with a space, as the whisper shows them) -> "Daeler-Backbi"
  if s:find(" ", 1, true) and not s:find("-", 1, true) then s = s:gsub("%s+", "-") end
  if s:find("-", 1, true) then
    local n, r = s:match("^([^%-]+)%-(.+)$")
    return (n:sub(1, 1):upper() .. n:sub(2):lower()) .. "-" .. r
  end
  return ns.Posts.ResolveMention(s:sub(1, 1):upper() .. s:sub(2):lower())
end

-- first login: say hello once
ns.OnLogin(function()
  if not ns.global.welcomed then
    ns.global.welcomed = true
    ns.Print(L["Welcome! Open the social network of Azeroth with /torc or the minimap button."])
  end
end, 12)
