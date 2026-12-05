-- Twittorc (Forever): photos.
-- An addon cannot show a screenshot file in the game, so a Twittorc photo is a scene rebuilt from a few
-- numbers, light enough to travel over the network: the art of a zone map as backdrop, the author's
-- character in 3D (pose, angle, zoom), a filter, a frame, and the place, hour and companions.
-- The character is drawn from the player when they are near (group, target), else from their race
-- and the appearances they wore, else as a postcard with their portrait.
local _, ns = ...
local L = ns.L
local S = ns.Skin

local Scene = {}
ns.Scene = Scene

-- poses: animation ids of the game (emotes)
Scene.POSES = {
  { 0, "Stand" }, { 67, "Wave" }, { 68, "Cheer" }, { 69, "Dance" }, { 70, "Laugh" }, { 66, "Bow" },
  { 113, "Salute" }, { 74, "Roar" }, { 82, "Flex" }, { 84, "Point" }, { 75, "Kneel" }, { 97, "Sit" },
}
Scene.FILTERS = {
  { "none", "Natural" }, { "golden", "Golden hour" }, { "sepia", "Old parchment" }, { "noir", "Black & white" },
  { "night", "Night" }, { "fel", "Fel" }, { "frost", "Frost" },
}
Scene.BACKDROPS = {
  { "map", "Zone map" }, { "rock", "Stone" }, { "marble", "Marble" }, { "parch", "Parchment" }, { "dark", "Night sky" },
}
local BG_FILES = {
  rock = "Interface\\FrameGeneral\\UI-Background-Rock",
  marble = "Interface\\FrameGeneral\\UI-Background-Marble",
  parch = "Interface\\Spellbook\\Spellbook-Page-1",
  dark = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
}
local FILTER_TINT = { -- overlay color, alpha, blend, desaturate the backdrop
  golden = { 1, 0.62, 0.15, 0.16, "ADD" },
  sepia = { 0.55, 0.38, 0.18, 0.32, "BLEND", true },
  noir = { 0.1, 0.1, 0.1, 0.35, "BLEND", true },
  night = { 0.05, 0.1, 0.35, 0.42, "BLEND" },
  fel = { 0.2, 0.9, 0.1, 0.16, "ADD" },
  frost = { 0.4, 0.7, 1, 0.18, "ADD" },
}
-- Illustrations of the game, as backdrops. WoW Forever has neither the dressing-room nor the talent
-- atlases, so the art comes from files this client really has:
--   * the lore painting of every dungeon and raid of the Encounter Journal ("e:<instanceID>");
--   * the loading screens of the old dungeons ("l:<name>").
-- Each entry: file, the used part of the file (l, r, t, b) and its size in pixels (for the crop).
-- loading screens: { key, file name, instance map ID for the localized name (optional) }. The first ones are
-- known on this client; the others are kept only when the game has the file (GetFileIDFromPath).
local LOADING = {
  { "wc", "LoadScreenWailingCaverns", 43 }, { "sfk", "LoadScreenShadowFangKeep", 33 },
  { "rfc", "LoadScreenRagefireChasm", 389 }, { "dm", "LoadScreenDeadmines", 36 },
  { "bfd", "LoadScreenBlackFathomDeeps", 48 }, { "sm", "LoadScreenScarletMonastery2", 189 },
  { "gnomer", "LoadScreenGnomeregan", 90 },
}
local KNOWN = #LOADING
for _, l in ipairs({
  { "sm1", "LoadScreenScarletMonastery", 189 }, { "stock", "LoadScreenStockade", 34 },
  { "stock2", "LoadScreenStormwindStockade", 34 }, { "rfk", "LoadScreenRazorfenKraul", 47 },
  { "rfd", "LoadScreenRazorfenDowns", 129 }, { "ulda", "LoadScreenUldaman", 70 },
  { "zf", "LoadScreenZulFarrak", 209 }, { "mara", "LoadScreenMaraudon", 349 },
  { "st", "LoadScreenSunkenTemple", 109 }, { "st2", "LoadScreenTempleOfAtalHakkar", 109 },
  { "brd", "LoadScreenBlackrockDepths", 230 }, { "brd2", "LoadScreenBlackRockDepths", 230 },
  { "brs", "LoadScreenBlackrockSpire", 229 }, { "brs2", "LoadScreenBlackRockSpire", 229 },
  { "dmaul", "LoadScreenDireMaul", 429 }, { "scholo", "LoadScreenScholomance", 289 },
  { "strat", "LoadScreenStratholme", 329 }, { "mc", "LoadScreenMoltenCore", 409 },
  { "ony", "LoadScreenOnyxiasLair", 249 }, { "ony2", "LoadScreenOnyxiaLair", 249 },
  { "bwl", "LoadScreenBlackwingLair", 469 }, { "bwl2", "LoadScreenBlackWingLair", 469 },
  { "zg", "LoadScreenZulGurub", 309 }, { "aq20", "LoadScreenAhnQirajRuins", 509 },
  { "aq40", "LoadScreenAhnQiraj", 531 }, { "aq40b", "LoadScreenAhnQirajTemple", 531 },
  { "naxx", "LoadScreenNaxxramas", 533 }, { "av", "LoadScreenAlteracValley", 30 },
  { "wsg", "LoadScreenWarsongGulch", 489 }, { "ab", "LoadScreenArathiBasin", 529 },
  { "kal", "LoadScreenKalimdor" }, { "kal2", "LoadScreenKalimdor2" },
  { "ek", "LoadScreenEasternKingdom" }, { "ek2", "LoadScreenEasternKingdom2" },
  { "ek3", "LoadScreenEasternKingdoms" }, { "outl", "LoadScreenOutland" }, { "north", "LoadScreenNorthrend" },
  { "dk", "LoadScreenDeathKnight" }, { "kara", "LoadScreenKarazhan", 532 }, { "gruul", "LoadScreenGruulsLair", 565 },
  { "bt", "LoadScreenBlackTemple", 564 }, { "swp", "LoadScreenSunwell", 580 }, { "tk", "LoadScreenTempestKeep", 550 },
  { "za", "LoadScreenZulAman", 568 }, { "cot", "LoadScreenCavernsOfTime", 269 }, { "auch", "LoadScreenAuchindoun" },
  { "coil", "LoadScreenCoilfang" }, { "hfc", "LoadScreenHellfireCitadel" }, { "hfr", "LoadScreenHellfireRaid" },
  { "mag", "LoadScreenMagtheridon", 544 }, { "ssc", "LoadScreenSerpentshrine", 548 },
  { "uld", "LoadScreenUlduar", 603 }, { "icc", "LoadScreenIcecrownCitadel", 631 }, { "voa", "LoadScreenVaultOfArchavon", 624 },
  { "eye", "LoadScreenEyeOfEternity", 616 }, { "os", "LoadScreenObsidianSanctum", 615 },
  { "toc", "LoadScreenArgentTournament" }, { "eots", "LoadScreenNetherBattleground", 566 },
  { "eots2", "LoadScreenEyeOfTheStorm", 566 }, { "sota", "LoadScreenStrandOfTheAncients", 607 },
  { "wg", "LoadScreenWintergrasp" }, { "ioc", "LoadScreenIsleOfConquest", 628 },
}) do LOADING[#LOADING + 1] = l end

local artCache, artByKey, artRetry, artRetried
function Scene.Art()
  if artCache and not (artRetry and GetTime() > artRetry) then return artCache end
  local list, seen = {}, {}
  local ejCount = 0
  -- Encounter Journal: every tier, dungeons then raids (the tier shown in the journal is put back after)
  if C_AddOns and C_AddOns.LoadAddOn and not (C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_EncounterJournal")) then
    pcall(C_AddOns.LoadAddOn, "Blizzard_EncounterJournal")
  end
  if EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex and EJ_GetInstanceInfo then
    pcall(function()
      local before = EJ_GetCurrentTier and EJ_GetCurrentTier()
      for tier = 1, EJ_GetNumTiers() do
        EJ_SelectTier(tier)
        for _, raid in ipairs({ false, true }) do
          for i = 1, 200 do
            local id, name = EJ_GetInstanceByIndex(i, raid)
            if not id then break end
            if not seen[id] then
              seen[id] = true
              local n, _, bgImage, _, loreImage = EJ_GetInstanceInfo(id)
              local file = (loreImage and loreImage ~= 0 and loreImage) or nil
              if file then
                list[#list + 1] = { key = "e:" .. id, file = file, coords = { 0, 0.76171875, 0, 0.66796875 },
                  w = 390, h = 171, label = n or name }
                ejCount = ejCount + 1
              end
            end
          end
        end
      end
      if before then EJ_SelectTier(before) end
    end)
  end
  local labels = {}
  for i, l in ipairs(LOADING) do
    local file = "Interface\\Glues\\LoadingScreens\\" .. l[2]
    local have = i <= KNOWN
    if not have and GetFileIDFromPath then
      local ok, id = pcall(GetFileIDFromPath, file)
      have = ok and id and id ~= 0
    end
    if have then
      local label = GetRealZoneText and l[3] and GetRealZoneText(l[3])
      if not label or label == "" then
        label = l[2]:gsub("^LoadScreen", ""):gsub("(%l)(%u)", "%1 %2"):gsub("%d$", "")
      end
      -- two files of the same place: number the second one
      labels[label] = (labels[label] or 0) + 1
      if labels[label] > 1 then label = label .. " " .. labels[label] end
      list[#list + 1] = { key = "l:" .. l[1], file = file, coords = { 0, 1, 0, 1 }, w = 1024, h = 768, label = label }
    end
  end
  -- the journal may not be ready in the first seconds: if it gave nothing, one more try a bit later
  artCache = list
  artRetry = ejCount == 0 and not artRetried and GetTime() + 20 or nil
  artRetried = true
  artByKey = {}
  for _, e in ipairs(list) do artByKey[e.key] = e end
  return list
end
local function artOf(key)
  if type(key) ~= "string" or not key:find(":", 1, true) then return nil end
  Scene.Art()
  return artByKey[key]
end
Scene.ArtOf = artOf

-- an illustration drawn to cover the whole frame (cropped in the middle, never stretched)
local function coverArt(tex, art, W, H)
  local l, r, t, b = art.coords[1], art.coords[2], art.coords[3], art.coords[4]
  local aw, ah = art.w, art.h
  if W > 1 and H > 1 and aw > 0 and ah > 0 then
    local frameRatio, artRatio = W / H, aw / ah
    if artRatio > frameRatio then -- art wider: crop the sides
      local keep = frameRatio / artRatio
      local mid, half = (l + r) / 2, (r - l) * keep / 2
      l, r = mid - half, mid + half
    else -- art taller: crop top and bottom (keep a bit more of the top: faces, skylines)
      local keep = artRatio / frameRatio
      local span = (b - t) * keep
      local top = t + (b - t - span) * 0.4
      t, b = top, top + span
    end
  end
  tex:SetTexture(art.file)
  tex:SetTexCoord(l, r, t, b)
end

-- a backdrop (illustration or texture) on any texture, for thumbnails
function Scene.DrawBackdrop(tex, key, W, H)
  local art = artOf(key)
  if art then coverArt(tex, art, W, H) return end
  tex:SetTexture(BG_FILES[key] or BG_FILES.rock)
  tex:SetTexCoord(0, 1, 0, 1)
end

local VALID = {}
for _, t in ipairs({ Scene.POSES, Scene.FILTERS, Scene.BACKDROPS }) do for _, o in ipairs(t) do VALID[o[1]] = true end end
local function inList(list, v)
  for _, o in ipairs(list) do if o[1] == v then return true end end
  return false
end
function Scene.IsBackdrop(v) return type(v) == "string" and (inList(Scene.BACKDROPS, v) or artOf(v) ~= nil) end
function Scene.IsFilter(v) return type(v) == "string" and inList(Scene.FILTERS, v) end

-- received photo: only known fields, bounded
function Scene.Sanitize(ph)
  if type(ph) ~= "table" then return nil end
  local function num(v, lo, hi) v = tonumber(v); if v and v >= lo and v <= hi then return v end end
  local out = {
    m = num(ph.m, 1, 100000),
    bg = Scene.IsBackdrop(ph.bg) and ph.bg or "map",
    a = num(ph.a, 0, 2000) or 0,
    f = num(ph.f, -360, 360) or 0,
    z = num(ph.z, 0, 100) or 30,
    fl = VALID[ph.fl] and type(ph.fl) == "string" and ph.fl or "none",
    fr = ph.fr and true or nil,
    zn = type(ph.zn) == "string" and ns.CleanText(ph.zn, 80) or nil,
    sz = type(ph.sz) == "string" and ns.CleanText(ph.sz, 80) or nil,
    x = num(ph.x, 0, 1000), y = num(ph.y, 0, 1000),
    h = num(ph.h, 0, 23),
  }
  if type(ph.w) == "table" then
    out.w = {}
    for i = 1, 4 do if type(ph.w[i]) == "string" and #ph.w[i] < 64 then out.w[#out.w + 1] = ns.CleanText(ph.w[i], 64) end end
  end
  if type(ph.app) == "table" then
    local app = { ri = num(ph.app.ri, 1, 200), s = num(ph.app.s, 1, 3), di = num(ph.app.di, 1, 10000000), it = {} }
    if type(ph.app.it) == "table" then
      for i = 1, 16 do
        local v = ph.app.it[i]
        if type(v) == "number" and v > 0 and v < 10000000 then app.it[#app.it + 1] = v
        elseif type(v) == "string" and v:match("^item:%d+$") then app.it[#app.it + 1] = v end
      end
    end
    if app.ri then out.app = app end
  end
  return out
end

-- the scene as it is right now (Photo studio)
function Scene.Capture()
  local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local x, y
  if m and C_Map.GetPlayerMapPosition then
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, m, "player")
    if ok and pos then
      local px, py = pos:GetXY()
      if px and not ns.Secret(px, py) then x, y = math.floor(px * 1000), math.floor(py * 1000) end
    end
  end
  local h = GetGameTime and GetGameTime() or nil
  local with = {}
  if IsInGroup() then
    local prefix = IsInRaid() and "raid" or "party"
    local n = IsInRaid() and GetNumGroupMembers() or GetNumSubgroupMembers()
    for i = 1, n do
      local u = prefix .. i
      local name, realm = UnitName(u)
      if name and not ns.Secret(name) and not UnitIsUnit(u, "player") and #with < 4 then
        with[#with + 1] = (realm and realm ~= "") and (name .. "-" .. realm) or ns.Full(name)
      end
    end
  end
  return {
    m = m, bg = "map", a = 0, f = 20, z = 30, fl = "none", fr = true,
    zn = ns.Safe(GetZoneText()), sz = ns.Safe(GetSubZoneText()), x = x, y = y, h = h,
    w = #with > 0 and with or nil,
    app = ns.Identity.Appearance(),
  }
end

-- place text of a photo: "Sub-zone, Zone (45, 62)"
function Scene.Place(ph)
  if not ph then return nil end
  local zone = ph.zn
  if ph.m and C_Map and C_Map.GetMapInfo then
    local info = C_Map.GetMapInfo(ph.m)
    if info and info.name then zone = info.name end
  end
  local s = zone or ""
  if ph.sz and ph.sz ~= "" and ph.sz ~= zone then s = ph.sz .. ", " .. s end
  if ph.x and ph.y then s = s .. string.format(" (%d, %d)", ph.x / 10, ph.y / 10) end
  return s ~= "" and s or nil
end

-- Explored parts of the maps ---------------------------------------------------------------------------
-- The base art of an old-world zone is almost blank: each area is drawn by its own overlay, shown once
-- explored. The game only tells which overlays the current character explored, so every one seen by
-- any character of the account is kept (TwittorcForeverGlobal.mapOverlays[mapID]["w:h:x:y"] = "id,id"),
-- and photos and banners draw them all.

-- every zone and continent of the world, by name (banner chooser, exploration scan)
local zoneCache
function Scene.Zones()
  if zoneCache then return zoneCache end
  local list, seen = {}, {}
  local T = Enum and Enum.UIMapType or {}
  if C_Map and C_Map.GetMapChildrenInfo then
    for _, root in ipairs({ 946, 947 }) do
      local ok, kids = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
      if ok and type(kids) == "table" then
        for _, info in ipairs(kids) do
          if info.mapID and info.name and info.name ~= "" and not seen[info.name]
              and (info.mapType == T.Zone or info.mapType == T.Continent) then
            seen[info.name] = true
            list[#list + 1] = { id = info.mapID, name = info.name }
          end
        end
      end
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  zoneCache = list
  return list
end

-- keeps what this character explored on one map
local function learnMap(mapID)
  if not (mapID and C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then return end
  local ok, list = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
  if not ok or type(list) ~= "table" or #list == 0 then return end
  local all = ns.global.mapOverlays
  local known = all[mapID] or {}
  for _, t in ipairs(list) do
    local ids = t.fileDataIDs
    if type(ids) == "table" and #ids > 0 and t.textureWidth and t.textureHeight then
      known[string.format("%d:%d:%d:%d", t.textureWidth, t.textureHeight, t.offsetX or 0, t.offsetY or 0)] = table.concat(ids, ",")
    end
  end
  all[mapID] = known
end

-- every map, a few per frame (at login and when something new is explored)
local scanning
function Scene.LearnExploration()
  if scanning or not ns.global then return end
  scanning = true
  local zones, i = Scene.Zones(), 0
  local ticker
  ticker = C_Timer.NewTicker(0.05, function()
    for _ = 1, 8 do
      i = i + 1
      local z = zones[i]
      if not z then ticker:Cancel(); scanning = false; return end
      learnMap(z.id)
    end
  end)
end

-- Sharing explored maps between players --------------------------------------------------------------
-- When a map is drawn, its explored areas are asked once in a while ("MQ": map, how many I know) on
-- the realm channel, the guild and the group. A player who knows more answers ("MA": every area they
-- know), after a short random wait, and stays quiet when someone else already sent as much. Every
-- player's maps fill up with what the others explored. Only map pieces travel: sizes, offsets and
-- texture ids, checked on arrival.
local MAX_KEYS = 250
local function countKeys(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end return n end
local function validKey(k)
  if type(k) ~= "string" then return false end
  local w, h, x, y = k:match("^(%d+):(%d+):(%d+):(%d+)$")
  w, h, x, y = tonumber(w), tonumber(h), tonumber(x), tonumber(y)
  return w ~= nil and w > 0 and w <= 2048 and h > 0 and h <= 2048 and x <= 4096 and y <= 4096
end
local function validFiles(v) return type(v) == "string" and #v <= 240 and v:match("^[%d,]+$") ~= nil end

Scene.mapsVersion = 0 -- goes up when maps learn new areas: the photos are drawn again
local asked, answering = {}, {}

local function shareDests()
  local d = {}
  if ns.global.publicChannel and ns.Net.ChannelId() then d[#d + 1] = { "CHANNEL" } end
  if IsInGuild() then d[#d + 1] = { "GUILD" } end
  local g = ns.Net.GroupDest()
  if g then d[#d + 1] = g end
  return d
end

function Scene.Want(mapID)
  if not mapID or not ns.global or not (ns.Sync and ns.Sync.Started()) then return end
  if asked[mapID] and GetTime() - asked[mapID] < 600 then return end
  asked[mapID] = GetTime()
  local d = shareDests()
  if #d > 0 then ns.Net.Send("MQ", { m = mapID, n = countKeys(ns.global.mapOverlays[mapID]) }, d, true) end
end

ns.Net.On("MQ", function(d, sender, channel)
  if type(d) ~= "table" or not ns.global then return end
  local m, n = tonumber(d.m), tonumber(d.n) or 0
  if not m then return end
  local known = ns.global.mapOverlays[m]
  local mine = countKeys(known)
  if mine <= n then return end
  answering[m] = mine
  local shared = channel == "CHANNEL" or channel == "GUILD" or channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT"
  local dest = shared and { channel } or { "WHISPER", sender }
  C_Timer.After(1 + math.random() * 4, function()
    if answering[m] ~= mine then return end -- someone sent as much already
    answering[m] = nil
    ns.Net.Send("MA", { m = m, o = known }, { dest }, true)
  end)
end)

ns.Net.On("MA", function(d)
  if type(d) ~= "table" or type(d.o) ~= "table" or not ns.global then return end
  local m = tonumber(d.m)
  if not m or m < 1 or m > 100000 then return end
  local got = countKeys(d.o)
  if answering[m] and got >= answering[m] then answering[m] = nil end
  local known = ns.global.mapOverlays[m] or {}
  local n, added = countKeys(known), 0
  for k, v in pairs(d.o) do
    if n >= MAX_KEYS then break end
    if validKey(k) and validFiles(v) and not known[k] then
      known[k] = v
      n, added = n + 1, added + 1
    end
  end
  if added > 0 then
    ns.global.mapOverlays[m] = known
    Scene.mapsVersion = Scene.mapsVersion + 1
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
  end
end)

-- draws the known overlays of a map on top of its base tiles
local function overlays(scene, mapID, tw, th, scale, ox, oy)
  local n = 0
  local known = ns.global and ns.global.mapOverlays[mapID]
  for key, files in pairs(known or {}) do
    local w, h, x, y = key:match("^(%d+):(%d+):(%d+):(%d+)$")
    w, h, x, y = tonumber(w), tonumber(h), tonumber(x), tonumber(y)
    if w and w > 0 and h > 0 then
      local ids = {}
      for id in files:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
      local wide, tall = math.ceil(w / tw), math.ceil(h / th)
      for j = 1, tall do
        local ph, fh = th, th
        if j == tall then
          ph = h % th; if ph == 0 then ph = th end
          fh = 16; while fh < ph do fh = fh * 2 end
        end
        for k = 1, wide do
          local pw, fw = tw, tw
          if k == wide then
            pw = w % tw; if pw == 0 then pw = tw end
            fw = 16; while fw < pw do fw = fw * 2 end
          end
          local id = ids[(j - 1) * wide + k]
          if id then
            n = n + 1
            local t = scene.ovl[n]
            if not t then
              t = scene.bgHolder:CreateTexture(nil, "BACKGROUND", nil, 2)
              scene.ovl[n] = t
            end
            t:SetTexture(id)
            t:SetTexCoord(0, pw / fw, 0, ph / fh)
            t:SetSize(pw * scale, ph * scale)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", scene.bgHolder, "TOPLEFT", ox + (x + tw * (k - 1)) * scale, -oy - (y + th * (j - 1)) * scale)
            t:Show()
          end
        end
      end
    end
  end
end

-- Rendering -------------------------------------------------------------------------------------------
local function mapTiles(scene, mapID)
  for _, t in ipairs(scene.tiles) do t:Hide() end
  for _, t in ipairs(scene.ovl) do t:Hide() end
  if not (mapID and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return false end
  local okL, layers = pcall(C_Map.GetMapArtLayers, mapID)
  local layer = okL and layers and layers[1]
  if not layer then return false end
  local okT, files = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  if not okT or not files or #files == 0 then return false end
  local W, H = scene:GetWidth(), scene:GetHeight()
  if W < 2 or H < 2 then return false end
  local lw, lh = layer.layerWidth, layer.layerHeight
  local tw, th = layer.tileWidth, layer.tileHeight
  local cols = math.ceil(lw / tw)
  local scale = math.max(W / lw, H / lh) * 1.15
  -- centered on the player's spot when known
  local fx, fy = (scene.ph and scene.ph.x or 500) / 1000, (scene.ph and scene.ph.y or 500) / 1000
  local ox = math.max(W - lw * scale, math.min(0, W / 2 - fx * lw * scale))
  local oy = math.max(H - lh * scale, math.min(0, H / 2 - fy * lh * scale))
  for i, file in ipairs(files) do
    local t = scene.tiles[i]
    if not t then
      t = scene.bgHolder:CreateTexture(nil, "BACKGROUND", nil, 1)
      scene.tiles[i] = t
    end
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    t:SetTexture(file)
    t:SetSize(tw * scale, th * scale)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", scene.bgHolder, "TOPLEFT", ox + col * tw * scale, -oy - row * th * scale)
    t:Show()
  end
  learnMap(mapID)
  Scene.Want(mapID) -- areas explored by other players
  overlays(scene, mapID, tw, th, scale, ox, oy)
  return true
end

-- outfit of a photo as item icons (hover: the item) ---------------------------------------------------
local function itemOf(v)
  if type(v) == "string" then return tonumber(v:match("item:(%d+)")) end
  if type(v) == "number" and C_TransmogCollection and C_TransmogCollection.GetSourceInfo then
    local ok, info = pcall(C_TransmogCollection.GetSourceInfo, v)
    if ok and type(info) == "table" then return info.itemID end
  end
end
local function iconOf(item)
  local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if fn then
    local ok, icon = pcall(fn, item)
    if ok then return icon end
  end
end
local ICON = 24
local function fillOutfit(scene, app)
  local row, n = scene.outfit, 0
  for _, v in ipairs(app and app.it or {}) do
    local item = itemOf(v)
    local icon = item and iconOf(item)
    if icon and n < 13 then
      n = n + 1
      local b = row.icons[n]
      if not b then
        b = CreateFrame("Button", nil, row)
        b:SetSize(ICON, ICON)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.edge = b:CreateTexture(nil, "OVERLAY")
        b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
        b.edge:SetTexture("Interface\\Common\\WhiteIconFrame")
        b.edge:SetVertexColor(0.85, 0.68, 0.25, 1)
        b:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_TOP")
          pcall(GameTooltip.SetItemByID, GameTooltip, self.item)
          GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.icons[n] = b
      end
      b.item = item
      b.tex:SetTexture(icon)
      b:ClearAllPoints()
      b:SetPoint("LEFT", (n - 1) * (ICON + 4), 0)
      b:Show()
    end
  end
  for i = n + 1, #row.icons do row.icons[i]:Hide() end
  row:SetWidth(math.max(1, n * (ICON + 4) - 4))
  scene.far:SetText(L["Shown in 3D when this player is near you (group, target)."])
end

local function setDesat(scene, on)
  scene.bg:SetDesaturated(on)
  for _, t in ipairs(scene.tiles) do t:SetDesaturated(on) end
  for _, t in ipairs(scene.ovl) do t:SetDesaturated(on) end
end

-- Bodies of players seen near us --------------------------------------------------------------------
-- A 3D model keeps the body it was given (SetUnit) after the player has gone: models set on a player
-- we saw are kept aside (two per player, 40 in all) and swapped into the photos of that player.
-- The game forgets them at /reload: the body comes back the next time the player is near.
local holder = CreateFrame("Frame", nil, UIParent)
holder:SetSize(64, 64)
holder:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -200, -200) -- off screen
local bodies, free = {}, {}
local PER_PLAYER, MAX_BODIES = 2, 40

local function newModel(parent)
  local m = table.remove(free)
  if m then m:SetParent(parent) return m end
  local ok
  ok, m = pcall(CreateFrame, "DressUpModel", nil, parent)
  if not ok then m = CreateFrame("PlayerModel", nil, parent) end
  if m.SetKeepModelOnHide then m:SetKeepModelOnHide(true) end
  return m
end

-- a model leaving a photo: kept if it holds someone's body, otherwise reused later
local function park(m)
  m:SetScript("OnModelLoaded", nil)
  m:SetScript("OnAnimFinished", nil)
  m:SetParent(holder)
  m:ClearAllPoints()
  m:SetAllPoints(holder)
  if m.body then
    bodies[#bodies + 1] = m
    while #bodies > MAX_BODIES do
      local old = table.remove(bodies, 1)
      old.body = nil
      if old.ClearModel then pcall(old.ClearModel, old) end
      free[#free + 1] = old
    end
  else
    free[#free + 1] = m
  end
end

local function hasBody(name)
  if not name then return false end
  for _, m in ipairs(bodies) do if m.body == name then return true end end
  return false
end

local function takeBody(name)
  for i, m in ipairs(bodies) do
    if m.body == name then return table.remove(bodies, i) end
  end
end

-- copies the body of a player near us; true when it is the first one we have of them
function Scene.CaptureBody(name, unit)
  local n = 0
  for _, m in ipairs(bodies) do if m.body == name then n = n + 1 end end
  if n >= PER_PLAYER then return false end
  local m = newModel(holder)
  m:ClearAllPoints()
  m:SetAllPoints(holder)
  m:Show()
  if not pcall(m.SetUnit, m, unit) then free[#free + 1] = m return false end
  m.body = name
  bodies[#bodies + 1] = m
  while #bodies > MAX_BODIES do
    local old = table.remove(bodies, 1)
    old.body = nil
    free[#free + 1] = old
  end
  return n == 0
end
Scene.HasBody = hasBody

local scenes = {} -- every photo frame made (to draw them again when a body arrives)

function Scene.Create(parent)
  local f = CreateFrame("Frame", nil, parent)
  scenes[#scenes + 1] = f
  f:SetClipsChildren(true)
  f.tiles = {}
  f.ovl = {} -- explored areas drawn on the map
  f.bgHolder = CreateFrame("Frame", nil, f)
  f.bgHolder:SetAllPoints()
  f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
  f.bg:SetAllPoints()
  -- soft dark vignette at the bottom (caption)
  f.shade = f:CreateTexture(nil, "BORDER")
  f.shade:SetPoint("BOTTOMLEFT"); f.shade:SetPoint("BOTTOMRIGHT")
  f.shade:SetHeight(34)
  f.shade:SetTexture(S.WHITE)
  -- dark at "from" (0..1 alpha), clear at the other end; VERTICAL starts at the bottom, HORIZONTAL at the left
  local function grad(tex, orient, aMin, aMax)
    tex:SetTexture(S.WHITE)
    local ok = false
    if tex.SetGradient and CreateColor then
      ok = pcall(tex.SetGradient, tex, orient, CreateColor(0, 0, 0, aMin), CreateColor(0, 0, 0, aMax))
    end
    if not ok then tex:SetVertexColor(0, 0, 0, math.max(aMin, aMax) * 0.5) end
  end
  grad(f.shade, "VERTICAL", 0.75, 0)
  -- vignette: the edges darken a little, the eye goes to the middle (depth on flat art too)
  f.vig = {}
  for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
    local t = f:CreateTexture(nil, "BORDER", nil, -1)
    if side == "TOP" or side == "BOTTOM" then
      t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT")
      t:SetHeight(40)
      grad(t, "VERTICAL", side == "BOTTOM" and 0.45 or 0, side == "TOP" and 0.45 or 0)
    else
      t:SetPoint("TOP" .. side); t:SetPoint("BOTTOM" .. side)
      t:SetWidth(60)
      grad(t, "HORIZONTAL", side == "LEFT" and 0.5 or 0, side == "RIGHT" and 0.5 or 0)
    end
    f.vig[side] = t
  end


  -- a distant player of another race can't be drawn in 3D on this client (no custom race): their
  -- portrait, the pieces of their outfit, and a word that the 3D comes when they are near
  f.postcard = S.Avatar(f, 90)
  f.postcard:SetPoint("CENTER", 0, 22)
  f.postcard:EnableMouse(false)
  f.postcard:Hide()
  f.outfit = CreateFrame("Frame", nil, f)
  f.outfit:SetSize(1, 26)
  f.outfit:SetPoint("TOP", f.postcard, "BOTTOM", 0, -10)
  f.outfit:SetFrameLevel(f:GetFrameLevel() + 5)
  f.outfit.icons = {}
  f.outfit:Hide()
  f.far = S.Text(f.outfit, "GameFontHighlightSmall", "muted")
  f.far:SetPoint("TOP", f.outfit, "BOTTOM", 0, -6)

  local over = CreateFrame("Frame", nil, f)
  over:SetAllPoints()
  over:SetFrameLevel(f:GetFrameLevel() + 4)
  f.tint = over:CreateTexture(nil, "OVERLAY", nil, 1)
  f.tint:SetAllPoints()
  f.tint:SetTexture(S.WHITE)
  f.tint:Hide()
  f.frameBorder = CreateFrame("Frame", nil, over, "BackdropTemplate")
  f.frameBorder:SetAllPoints()
  f.frameBorder:SetBackdrop({ edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 16 })
  f.place = S.Text(over, "GameFontHighlightSmall")
  f.place:SetPoint("BOTTOMLEFT", 10, 8)
  f.place:SetPoint("RIGHT", -60, 0)
  -- the Twittorc emblem in the corner of every photo
  f.mark = over:CreateTexture(nil, "OVERLAY", nil, 3)
  f.mark:SetSize(24, 24)
  f.mark:SetPoint("BOTTOMRIGHT", -6, 4)
  f.mark:SetTexture(ns.EMBLEM)
  f.mark:SetAlpha(0.9)
  f.hour = S.Text(over, "GameFontHighlightSmall", "muted")
  f.hour:SetPoint("RIGHT", f.mark, "LEFT", -4, 0)
  f.with = S.Text(over, "GameFontHighlightSmall", "gold")
  f.with:SetPoint("TOPLEFT", 10, -8)
  f.with:SetPoint("RIGHT", -10, 0)

  -- camera and pose of the photo on the model (again once the model has loaded: loading resets them)
  local function pose(m)
    local ph = f.ph
    if not ph then return end
    pcall(m.SetPortraitZoom, m, 0)
    pcall(m.SetCamDistanceScale, m, 1.6 - (ph.z or 30) / 100)
    pcall(m.SetPosition, m, 0, 0, -0.05)
    pcall(m.SetFacing, m, math.rad(ph.f or 0))
    pcall(m.SetAnimation, m, ph.a or 0)
  end
  f.ApplyPose = function() pose(f.model) end
  -- emotes (wave, dance, cheer...) play once: the photo plays them in a loop
  local function loop(m)
    if f.ph and m:IsVisible() then pcall(m.SetAnimation, m, f.ph.a or 0) end
  end
  -- the photo's model: a frame that can be swapped for one holding the body of a player seen earlier
  local function attach(m)
    m:SetParent(f)
    m:ClearAllPoints()
    m:SetAllPoints(f)
    m:SetFrameLevel(f:GetFrameLevel() + 2)
    m:SetScript("OnModelLoaded", pose)
    m:SetScript("OnAnimFinished", loop)
    f.model = m
  end
  attach(newModel(f))

  -- draws a photo; author: "Name-Realm" (to find the player near us); preview: own live model
  -- (the same photo again: nothing to redo, the model keeps playing; force: settings changed)
  function f:Render(ph, author, force)
    if not force and ph and self.ph == ph and self.author == author and self:IsShown()
        and self.mapsVersion == Scene.mapsVersion -- (new map areas arrived: drawn again)
        and not (self.mode == "card" and (ns.UnitOf(author) or hasBody(author))) then return end -- (card: unless now near)
    self.ph = ph
    self.mapsVersion = Scene.mapsVersion
    self.author = author
    if not ph then self:Hide() return end
    -- backdrop
    local useMap = (ph.bg or "map") == "map" and self:GetWidth() > 2 and mapTiles(self, ph.m)
    if not useMap then
      for _, t in ipairs(self.tiles) do t:Hide() end
      for _, t in ipairs(self.ovl) do t:Hide() end
      local art = artOf(ph.bg)
      if art then
        coverArt(self.bg, art, self:GetWidth(), self:GetHeight())
      else
        self.bg:SetTexture(BG_FILES[ph.bg] or BG_FILES.rock)
        self.bg:SetTexCoord(0, 1, 0, 1)
      end
      self.bg:Show()
    else
      self.bg:Hide()
    end
    -- character (a banner has none)
    local m = self.model
    local unit = not ph.banner and ns.UnitOf(author)
    local shown = false
    local app = ph.app
    -- the appearances the author wore, on whatever body the model has
    local function dress()
      if m.Undress then pcall(m.Undress, m) end
      for _, it in ipairs(app.it or {}) do pcall(m.TryOn, m, it) end
    end
    if ph.banner then
      shown = nil
    elseif unit then
      -- the author is near: the real character (and a copy of their body kept for later)
      shown = pcall(m.SetUnit, m, unit)
      m.body = shown and author or nil
      if shown then Scene.CaptureBody(author, unit) end
    elseif m.body == author then
      -- this model already shows their body (seen near earlier)
      shown = true
    elseif hasBody(author) then
      -- a body of theirs kept from when they were near: swapped in
      local keep = takeBody(author)
      park(m)
      attach(keep)
      m = keep
      shown = true
    elseif app and app.ri then
      m.body = nil -- (my own body is put on below)
      -- a character body (mine) turned into their race and sex, then their clothes
      local err
      if m.SetCustomRace then
        shown, err = pcall(function()
          m:SetUnit("player")
          m:SetCustomRace(app.ri, (app.s or 2) - 2)
          dress()
        end)
      else
        err = "no SetCustomRace"
      end
      Scene.lastTry = { ok = shown, err = err and tostring(err), ri = app.ri, s = app.s, items = #(app.it or {}) }
      if not shown then
        -- same race and sex as me: my body wearing their clothes is close enough (a bare body loaded
        -- from a model number comes out white, without skin)
        local _, _, myRace = UnitRace("player")
        if myRace == app.ri and UnitSex("player") == (app.s or 2) then
          shown = pcall(function()
            m:SetUnit("player")
            dress()
          end)
          Scene.lastTry.same = shown
        end
      end
    end
    if shown then
      m:Show()
      self.postcard:Hide()
      self.outfit:Hide()
      self.mode = "model"
      pose(m)
    elseif shown == nil then
      m:Hide()
      self.postcard:Hide()
      self.outfit:Hide()
      self.mode = nil
    else
      m:Hide()
      self.postcard:SetName(author)
      self.postcard:Show()
      fillOutfit(self, app)
      self.outfit:Show()
      self.mode = "card"
    end
    -- filter
    local tint = FILTER_TINT[ph.fl or "none"]
    if tint then
      self.tint:SetVertexColor(tint[1], tint[2], tint[3], tint[4])
      self.tint:SetBlendMode(tint[5])
      self.tint:Show()
      setDesat(self, tint[6] or false)
    else
      self.tint:Hide()
      setDesat(self, false)
    end
    self.frameBorder:SetShown(ph.fr and true or false)
    self.mark:SetShown(not ph.banner)
    -- captions
    local place = Scene.Place(ph)
    self.place:SetText(place or "")
    self.hour:SetText(ph.h and string.format("%02dh", ph.h) or "")
    if ph.w and #ph.w > 0 then
      local names = {}
      for _, n in ipairs(ph.w) do names[#names + 1] = ns.Short(n) end
      self.with:SetText(L["with"] .. " " .. table.concat(names, ", "))
    else
      self.with:SetText("")
    end
    self:Show()
  end

  -- live changes in the Photo studio
  function f:SetPose(a) self.ph.a = a; pcall(self.model.SetAnimation, self.model, a) end
  function f:SetFacingDeg(d) self.ph.f = d; pcall(self.model.SetFacing, self.model, math.rad(d)) end
  function f:SetZoom(z) self.ph.z = z; pcall(self.model.SetCamDistanceScale, self.model, 1.6 - z / 100) end

  f:SetScript("OnSizeChanged", function(self)
    if self.ph and (self.ph.bg or "map") == "map" then mapTiles(self, self.ph.m) end
  end)
  return f
end

-- Players near us (nameplate, mouse over, target, focus, group) who post on Twittorc: their body is
-- copied as soon as they show up, without a click, and their photos are drawn again in 3D
local refreshing
local function refreshSoon()
  if refreshing then return end
  refreshing = true
  C_Timer.After(0.5, function()
    refreshing = false
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
  end)
end
local function nameOf(u)
  if not UnitExists(u) or not UnitIsPlayer(u) or UnitIsUnit(u, "player") then return nil end
  local n, r = UnitName(u)
  if not n or ns.Secret(n, r) then return nil end
  return ns.Full(r and r ~= "" and (n .. "-" .. r:gsub("[%s%-]", "")) or n)
end
-- every photo frame shown as a card is drawn again as soon as its author's body is captured (feed,
-- profile, and the story viewer, which is not part of the main window)
local function redraw(name)
  for _, f in ipairs(scenes) do
    if f.mode == "card" and f.author == name and f.ph and f:IsVisible() then
      local ok, err = pcall(f.Render, f, f.ph, f.author)
      if not ok then geterrorhandler()(err) end
    end
  end
end
local function wanted(name)
  for _, f in ipairs(scenes) do
    if f.mode == "card" and f.author == name and f:IsVisible() then return true end
  end
  local authors = ns.Store and ns.Store.Authors and ns.Store.Authors()
  return authors and authors[name] and true or false
end
local function spotted(u)
  local ok, name = pcall(nameOf, u)
  if not ok or not name or not wanted(name) then return end
  if Scene.CaptureBody(name, u) then redraw(name) end
end
local function group()
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do spotted("raid" .. i) end
  elseif IsInGroup() then
    for i = 1, 4 do spotted("party" .. i) end
  end
  refreshSoon()
end
-- everyone near us that the game gives a unit for: target, focus, mouse over, group, nameplates
local function scanNear()
  for _, u in ipairs({ "target", "focus", "mouseover" }) do spotted(u) end
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do spotted("raid" .. i) end
  elseif IsInGroup() then
    for i = 1, 4 do spotted("party" .. i) end
  end
  for i = 1, 40 do
    local u = "nameplate" .. i
    if UnitExists(u) then spotted(u) end
  end
end
Scene.ScanNear = scanNear
-- after a /reload the bodies are gone: look around after login, then every 2 s while a photo waits
-- for its 3D (a card on screen)
ns.OnLogin(scanNear, 3)
C_Timer.NewTicker(2, function()
  for _, f in ipairs(scenes) do
    if f.mode == "card" and f:IsVisible() then pcall(scanNear) return end
  end
end)
ns.RegisterEvents({
  NAME_PLATE_UNIT_ADDED = function(_, u) spotted(u) end,
  UPDATE_MOUSEOVER_UNIT = function() spotted("mouseover") end,
  PLAYER_TARGET_CHANGED = function() spotted("target"); refreshSoon() end,
  PLAYER_FOCUS_CHANGED = function() spotted("focus") end,
  GROUP_ROSTER_UPDATE = group,
})

-- what this character explored joins the account's maps: at login, then each new area
ns.OnLogin(function() Scene.LearnExploration() end, 12)
ns.RegisterEvents({
  MAP_EXPLORATION_UPDATED = function()
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if m then learnMap(m) end
  end,
})
