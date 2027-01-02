local _, ns = ... -- artwork and buttons, see Skin.lua
local db, pending, searchZone, searchService
local selected, lastSearch = 1, 0
local destName, mapID
local destZone, destCity
local services = {
  { name = "Water",  class = "MAGE",    ask = "could I buy some water in %s?" },
  { name = "Food",   class = "MAGE",    ask = "could I buy some food in %s?" },
  { name = "Port",   class = "MAGE",    ask = "could I get a portal to %s?"  },
  { name = "Summon", class = "WARLOCK", ask = "could I get a summon to %s?" },
}
local isRetail = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE

local function panel(f) ns.nine(f, "panel", 12) end
-- Main window: an open book (map and request) or a framed board (ratings and settings)
local win = CreateFrame("Frame", "EarLickerFrame", UIParent)
win:SetSize(1036, 700)
win:SetScale(0.85)
win:SetClampedToScreen(true)
win:SetPoint("CENTER")
win:SetFrameStrata("DIALOG")
win:SetMovable(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:Hide()
local book = CreateFrame("Frame", nil, win)
book:SetAllPoints()
ns.put(book, "Book", "BACKGROUND"):SetPoint("TOPLEFT")
-- Escape closes the window. Only that one key is borrowed, and only while the window is open, so every
-- other key stays with the game (and Blizzard's own close list is never touched).
do
  local close = CreateFrame("Button", "EarLickerCloseButton", UIParent)
  close:RegisterForClicks("AnyDown")
  close:SetScript("OnClick", function() if not InCombatLockdown() then win:Hide() end end)
  win:HookScript("OnShow", function()
    if not InCombatLockdown() then SetOverrideBindingClick(close, true, "ESCAPE", "EarLickerCloseButton") end
  end)
  win:HookScript("OnHide", function() if not InCombatLockdown() then ClearOverrideBindings(close) end end)
end
win:RegisterEvent("PLAYER_REGEN_DISABLED") -- close as combat starts

local function label(size, color, x, y, w)
  local f = ns.text(book, size, color)
  f:SetPoint("TOPLEFT", x, y)
  if w then f:SetWidth(w) end
  return f
end

-- small button for the pop-ups
local function button(parent, text, w, x, y, onClick) return ns.button(parent, text, w, 24, x, y, onClick) end

local function editBox(w, x, y)
  local e = CreateFrame("EditBox", nil, book)
  ns.nine(e, "input", 6)
  e:SetFontObject(ns.font(17, ns.INK))
  e:SetTextInsets(9, 6, 0, 0)
  e:SetSize(w, 42)
  e:SetPoint("TOPLEFT", x, y)
  e:SetAutoFocus(false)
  e:SetScript("OnEnterPressed", e.ClearFocus)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  -- a price box must not hold on to the movement keys: a letter, or a click anywhere else, lets go of it
  e:SetScript("OnKeyDown", function(self, key) if key:match("^%a$") or key == "SPACE" then self:ClearFocus() end end)
  e:RegisterEvent("GLOBAL_MOUSE_DOWN")
  e:SetScript("OnEvent", function(self) if self:HasFocus() and not self:IsMouseOver() then self:ClearFocus() end end)
  return e
end

do
  ns.button(book, "X", 40, 40, 884, -4, function() win:Hide() end, "btn", 17)
end

local clearRows

-- World map
local view = CreateFrame("Frame", nil, book)
view:SetPoint("TOPLEFT", 46, -90)
view:SetSize(424, 482)
view:SetClipsChildren(true)
local map = CreateFrame("Button", nil, view)
map:SetPoint("TOPLEFT")
map:SetSize(758, 503)
map.drawn = map:CreateTexture(nil, "ARTWORK") -- our own drawing; it covers part of the width of the real map
map.drawn:SetPoint("TOPLEFT", 115.6, 0)
map.drawn:SetSize(555, 503)
local tiles, dots, tabs = {}, {}, {}
local zoom, panX, panY, drag = 1, 0, 0, nil
local hover = ns.text(view, 17, ns.CREAM, false, "OUTLINE")

local cityZones = {
  ["Orgrimmar"] = "Orgrimmar", ["Undercity"] = "Undercity", ["Thunder Bluff"] = "Thunder Bluff",
  ["Stormwind"] = "Stormwind City", ["Stormwind City"] = "Stormwind City",
  ["Ironforge"] = "Ironforge", ["Darnassus"] = "Darnassus", ["Rut'theran Village"] = "Darnassus",
}

label(15, ns.BROWN, 564, -204):SetText("Destination")
local destText = label(27, ns.INK, 564, -222, 408)
local portButton, summonButton
local paintDots
local function setDest(name, zone)
  destCity = name and cityZones[name]
  if name == "Rut'theran Village" then name = "Darnassus" end
  destName, destZone = name, destCity or zone or name
  if portButton then
    portButton:Allow(destCity ~= nil)
    summonButton:Allow(true) -- without a place it still lists the summons that are ready
  end
  if portButton and name then
    if selected == 3 and not destCity then summonButton:Click() end
  end
  local shown = (name or "Pick a place on the map"):gsub("^%l", string.upper)
  local plain = not shown:find("[\128-\255]") -- the heading font only has western letters
  ns.setFont(destText, 27, plain)
  destText:SetText(shown)
  if #shown > 28 then ns.setFont(destText, 18, plain) end
  clearRows()
  paintDots()
  if portButton and name then portButton.auto() end
  if name and ns.shopAway then ns.shopAway(name, destZone) end
  if name and ns.chat then ns.chat(destCity and "city" or "place", shown) end
end

-- the chosen place gets a ring: blue for a mage port, purple for a warlock
function paintDots()
  for _, d in ipairs(dots) do
    local on = d.place and d.place == destName
    d.ring:SetShown(on)
    if on and destCity and selected ~= 4 then d.ring:SetVertexColor(0.1, 0.45, 0.85) else d.ring:SetVertexColor(0.52, 0.13, 0.78) end
  end
end

-- where I am: an arrow that turns with me, a pulsing ring and a sign, above every other marker
local you = CreateFrame("Frame", nil, map)
you:SetSize(16, 16)
you:SetFrameLevel(map:GetFrameLevel() + 12)
do
  local ring = ns.put(you, "mk_sel", "BACKGROUND", 40)
  ring:SetPoint("CENTER")
  ring:SetVertexColor(0.05, 0.75, 0.85)
  local arrow = ns.map(you:CreateTexture(nil, "OVERLAY"), "Arrow")
  arrow:SetSize(34, 34)
  arrow:SetPoint("CENTER")
  arrow:SetVertexColor(0.35, 0.95, 1)
  local sign = CreateFrame("Frame", nil, you)
  sign:SetSize(80, 18)
  ns.nine(sign, "btn", 6)
  local signText = ns.text(sign, 10, ns.CREAM)
  signText:SetPoint("CENTER")
  signText:SetText("You are here")
  function you.sign(left, top, city) -- my place in the view: the sign goes under the arrow near the top, and never over the side
    signText:SetText(city and "You're in " .. city or "You are here")
    local half = city and math.ceil(signText:GetStringWidth() / 2) + 11 or 40
    sign:SetWidth(half * 2)
    you.city = city
    arrow:SetSize(city and 28 or 34, city and 28 or 34)
    local dx = math.max(0, half + 3 - left) - math.max(0, left + half + 3 - view:GetWidth())
    if left < 0 or left > view:GetWidth() then dx = 0 end
    sign:ClearAllPoints()
    if top < 38 then sign:SetPoint("TOP", you, "CENTER", dx, -15) else sign:SetPoint("BOTTOM", you, "CENTER", dx, 15) end
  end
  you:SetScript("OnUpdate", function()
    local facing = GetPlayerFacing()
    if facing and not (issecretvalue and issecretvalue(facing)) then arrow:SetRotation(facing) end
    local pulse = math.sin(GetTime() * 4)
    local size = (you.city and 40 or 29) + 4 * pulse -- around a city's marker, not across it
    ring:SetSize(size, size)
    ring:SetAlpha(0.85 + 0.15 * pulse)
  end)
end

-- keeps markers the same size at every zoom level
local function place(frame, x, y)
  frame:SetScale(1 / zoom)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", map, "TOPLEFT", x * map:GetWidth() * zoom, -y * map:GetHeight() * zoom)
end

local function layout()
  panX = math.max(0, math.min(panX, map:GetWidth() - view:GetWidth() / zoom))
  panY = math.max(0, math.min(panY, map:GetHeight() - view:GetHeight() / zoom))
  map:SetScale(zoom)
  map:ClearAllPoints()
  map:SetPoint("TOPLEFT", view, "TOPLEFT", -panX, panY)
  for _, d in ipairs(dots) do
    if d.place then place(d, d.x, d.y) end
  end
  you.move()
end
function you.move()
  local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
  local x, y
  if pos then x, y = pos:GetXY() end
  if issecretvalue and issecretvalue(x) then x = nil end
  you:SetShown(x ~= nil)
  -- standing on a city's marker: the sign names the city, so its name underneath is put away
  local zone, city = x and GetRealZoneText and cityZones[GetRealZoneText() or ""], nil
  for _, d in ipairs(dots) do
    if d.city then
      local near = zone == d.city and ((d.x - x) * map:GetWidth() * zoom) ^ 2 + ((d.y - y) * map:GetHeight() * zoom) ^ 2 < 900
      d.text:SetShown(not near)
      if near then city = d.city end
    end
  end
  if not x then return end
  place(you, x, y)
  you.sign((x * map:GetWidth() - panX) * zoom, (y * map:GetHeight() - panY) * zoom, city)
end
C_Timer.NewTicker(0.25, function() if view:IsShown() and win:IsShown() then you.move() end end) -- follows me as I walk

local function dress(d, size, key)
  d:SetSize(size, size)
  ns.art(d.fill, key)
  d.fill:SetSize(size, size)
  d.ring:SetSize(size + 18, size + 18)
end

local function newDot()
  local d = CreateFrame("Button", nil, map)
  d.ring = ns.put(d, "mk_sel", "BACKGROUND")
  d.ring:SetPoint("CENTER")
  d.fill = ns.put(d, "mk_fly")
  d.fill:SetPoint("CENTER")
  d.text = ns.text(d, 11, ns.CREAM, false, "OUTLINE")
  d.text:SetPoint("TOP", d, "BOTTOM", 0, 1)
  d:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.place)
    if self.kind then GameTooltip:AddLine(self.kind, 1, 0.82, 0.1) end
    if self.zone then GameTooltip:AddLine(self.zone, 1, 1, 1) end
    GameTooltip:AddLine("Click to choose", 0.4, 1, 0.8)
    GameTooltip:Show()
  end)
  d:SetScript("OnLeave", function() GameTooltip:Hide() end)
  d:SetScript("OnClick", function(self) setDest(self.place, self.zone) end)
  return d
end

local entrances = {
  Alliance = {
    { "Warsong Gulch", "WSG", "Ashenvale", 0.616, 0.838 },
    { "Arathi Basin", "AB", "Arathi Highlands", 0.460, 0.456 },
    { "Alterac Valley", "AV", "Alterac Mountains", 0.396, 0.816 },
  },
  Horde = {
    { "Warsong Gulch", "WSG", "The Barrens", 0.467, 0.084 },
    { "Arathi Basin", "AB", "Arathi Highlands", 0.736, 0.298 },
    { "Alterac Valley", "AV", "Alterac Mountains", 0.628, 0.596 },
  },
}
-- name, zone, zone coordinates, faction (only where one side can reach it)
local dungeons = {
  { "Wailing Caverns", "The Barrens", 0.46, 0.36 },
  { "Deadmines", "Westfall", 0.42, 0.72 },
  { "Shadowfang Keep", "Silverpine Forest", 0.45, 0.68 },
  { "Blackfathom Deeps", "Ashenvale", 0.14, 0.14 },
  { "Gnomeregan", "Dun Morogh", 0.24, 0.40 },
  { "Razorfen Kraul", "The Barrens", 0.42, 0.90 },
  { "Razorfen Downs", "The Barrens", 0.49, 0.95 },
  { "Scarlet Monastery", "Tirisfal Glades", 0.83, 0.33 },
  { "Uldaman", "Badlands", 0.44, 0.12 },
  { "Zul'Farrak", "Tanaris", 0.39, 0.20 },
  { "Maraudon", "Desolace", 0.29, 0.63 },
  { "Sunken Temple", "Swamp of Sorrows", 0.70, 0.54 },
  { "Blackrock Mountain", "Burning Steppes", 0.29, 0.38 },
  { "Dire Maul", "Feralas", 0.59, 0.44 },
  { "Stratholme", "Eastern Plaguelands", 0.31, 0.15 },
  { "Scholomance", "Western Plaguelands", 0.70, 0.73 },
  { "Excavation Site", "Wetlands", 0.36, 0.48 },
  { "City of Dalaran", "Alterac Mountains", 0.18, 0.79 },
  { "Drowned City", "Stranglethorn Vale", 0.25, 0.47 },
  { "Krol'dok Stronghold", "Riverglades", 0.50, 0.50 },
  { "Alcaz Prison", "Dustwallow Marsh", 0.76, 0.18 },
  { "Blackmaw Hold", "Azshara", 0.387, 0.332 },
  { "Shaper's Terrace", "Un'Goro Crater", 0.50, 0.12 },
}
local raids = {
  { "Onyxia's Lair", "Dustwallow Marsh", 0.529, 0.782 },
  { "Hyjal Summit", "Mount Hyjal", 0.853, 0.330 },
  { "Barrow Deeps", "Mount Hyjal", 0.701, 0.620 },
  { "Barrow Deeps", "Winterspring", 0.495, 0.474 },
  { "Barrow Deeps", "Azshara", 0.387, 0.300 },
}
local function drawInstances(id, n, zones, list, kind, key)
  for _, e in ipairs(list) do
    local zone = zones[e[2]]
    if zone and (not e[5] or e[5] == UnitFactionGroup("player")) then
      local x1, x2, y1, y2 = C_Map.GetMapRectOnMap(zone, id)
      if x1 then
        n = n + 1
        local d = dots[n] or newDot()
        dots[n] = d
        d.place, d.zone, d.kind = "the " .. e[1] .. " entrance", e[2], kind
        d.x, d.y = x1 + e[3] * (x2 - x1), y1 + e[4] * (y2 - y1)
        dress(d, 20, key)
        d.text:SetText("") -- name shows on hover, to keep the map clean
        d:Show()
      end
    end
  end
  return n
end

local function drawEntrances(id, n)
  local zones = {}
  for _, z in ipairs(C_Map.GetMapChildrenInfo(id, Enum.UIMapType.Zone, true) or {}) do zones[z.name] = z.mapID end
  for _, e in ipairs(entrances[UnitFactionGroup("player")] or {}) do
    local zone = zones[e[3]]
    if zone then
      local x1, x2, y1, y2 = C_Map.GetMapRectOnMap(zone, id)
      if x1 then
        n = n + 1
        local d = dots[n] or newDot()
        dots[n] = d
        d.place, d.zone, d.bg = "the " .. e[1] .. " entrance", e[3], true
        d.x, d.y = x1 + e[4] * (x2 - x1), y1 + e[5] * (y2 - y1)
        dress(d, 20, "mk_bg")
        d.kind = "Battleground"
        d.text:SetText("")
        d:Show()
      end
    end
  end
  n = drawInstances(id, n, zones, dungeons, "Dungeon", "mk_dungeon")
  drawInstances(id, n, zones, raids, "Raid", "mk_raid")
end

local function drawDots(id)
  for _, d in ipairs(dots) do d:Hide(); d.place, d.bg, d.kind, d.city = nil, nil, nil, nil; d.text:Show() end
  local mine = UnitFactionGroup("player") == "Horde" and 1 or 2
  local n = 0
  for _, node in ipairs(C_TaxiMap.GetTaxiNodesForMap(id) or {}) do
    local x, y = node.position:GetXY()
    if (node.faction == 0 or node.faction == mine)
      and not node.name:find("Tower") and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
      n = n + 1
      local d = dots[n] or newDot()
      dots[n] = d
      local spot, zone = node.name:match("^(.-), (.+)$")
      spot = spot or node.name
      local city = cityZones[spot]
      d.place, d.zone, d.x, d.y = spot == "Rut'theran Village" and "Darnassus" or spot, zone, x, y
      dress(d, city and 26 or 17, city and "mk_city" or "mk_fly")
      d.text:SetText(city or "")
      d.city = city
      d:Show()
    end
  end
  drawEntrances(id, n)
  if n == 0 then print("|cffffb84dEar Licker Services:|r no flight paths returned for this map.") end
end

local function showMap(id)
  local layers = C_Map.GetMapArtLayers(id)
  local art = layers and layers[1]
  if not art then return end
  mapID, zoom, panX, panY = id, 1, 178, 0
  for _, t in ipairs(tiles) do t:Hide() end
  local scale = 758 / art.layerWidth
  map:SetScale(1)
  map:SetSize(art.layerWidth * scale, art.layerHeight * scale)
  -- our drawings match the continents of WoW Forever; anywhere else the game's own map is shown
  local toc = select(4, GetBuildInfo()) or 0
  local info = C_Map.GetMapInfo(id)
  local file = toc >= 16000 and toc < 17000 and (id == 1414 or (info and info.name == "Kalimdor")) and "Kalimdor"
    or toc >= 16000 and toc < 17000 and (id == 1415 or (info and info.name == "Eastern Kingdoms")) and "Eastern"
  map.drawn:SetShown(file and true or false)
  if file then ns.map(map.drawn, file) end
  if file then panX = file == "Eastern" and 194 or 262 end -- leaves room for the map key
  local cols = math.ceil(art.layerWidth / art.tileWidth)
  for i, file in ipairs(not file and C_Map.GetMapArtLayerTextures(id, 1) or {}) do
    local t = tiles[i] or map:CreateTexture(nil, "ARTWORK")
    tiles[i] = t
    local x = ((i - 1) % cols) * art.tileWidth
    local y = math.floor((i - 1) / cols) * art.tileHeight
    local w = math.min(art.tileWidth, art.layerWidth - x)
    local h = math.min(art.tileHeight, art.layerHeight - y)
    t:SetTexture(file)
    t:SetVertexColor(0.86, 0.76, 0.66) -- warm, slightly dimmed
    t:SetTexCoord(0, w / art.tileWidth, 0, h / art.tileHeight)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", x * scale, -y * scale)
    t:SetSize(w * scale, h * scale)
    t:Show()
  end
  drawDots(id)
  paintDots()
  layout()
  for _, tab in ipairs(tabs) do
    ns.choose(tab, tab.id == id)
  end
end

-- zoom (buttons or mouse wheel), keeping the middle of the view in place
local function setZoom(z)
  z = math.max(1, math.min(z, 3))
  local cx, cy = panX + view:GetWidth() / zoom / 2, panY + view:GetHeight() / zoom / 2
  zoom = z
  panX, panY = cx - view:GetWidth() / z / 2, cy - view:GetHeight() / z / 2
  layout()
end
view:EnableMouseWheel(true)
view:SetScript("OnMouseWheel", function(_, delta) setZoom(zoom + delta * 0.25) end)
do
  local plus = ns.button(view, "+", 40, 40, 380, -4, function() setZoom(zoom + 0.25) end, "lite", 20)
  local minus = ns.button(view, "-", 40, 40, 380, -48, function() setZoom(zoom - 0.25) end, "lite", 20)
  -- what the markers mean; click to fold it away
  local key = CreateFrame("Button", nil, view)
  key:SetSize(144, 198)
  key:SetPoint("BOTTOMRIGHT", -2, 78)
  ns.put(key, "key"):SetPoint("TOPLEFT")
  local small = ns.button(view, "Map key", 80, 32, 342, -372, nil, "lite", 14)
  local function fold(hide) if db then db.keyHidden = hide or nil end key:SetShown(not hide); small:SetShown(hide and true or false) end
  key:SetScript("OnClick", function() fold(true) end)
  small:SetScript("OnClick", function() fold(false) end)
  view:SetScript("OnShow", function() fold(db and db.keyHidden) end)
  for _, b in ipairs({ plus, minus, key, small }) do b:SetFrameLevel(map:GetFrameLevel() + 20) end
end
hover:SetPoint("BOTTOM", 0, 8)

local function cursor()
  local x, y = GetCursorPosition()
  local s = map:GetEffectiveScale()
  return x / s, y / s
end

local function underCursor()
  local x, y = cursor()
  local info = C_Map.GetMapInfoAtPosition(mapID, (x - map:GetLeft()) / map:GetWidth(), (map:GetTop() - y) / map:GetHeight())
  if info and info.mapID ~= mapID then return info end
end

map:RegisterForDrag("LeftButton")
map:SetScript("OnDragStart", function() drag = { cursor() } end)
map:SetScript("OnDragStop", function() drag = nil end)
map:SetScript("OnHide", function() drag = nil end)
map:SetScript("OnUpdate", function()
  if drag then
    local x, y = cursor()
    panX, panY = panX - (x - drag[1]), panY + (y - drag[2])
    layout()
    drag = { cursor() }
  end
  local info = view:IsMouseOver() and mapID and underCursor()
  hover:SetText(info and info.name or "")
end)
map:SetScript("OnClick", function()
  local info = underCursor()
  if info then setDest(info.name) end
end)

local function openWorld()
  local id = C_Map.GetBestMapForUnit("player") or 947
  local info = C_Map.GetMapInfo(id)
  while info and info.mapType > Enum.UIMapType.Continent and info.parentMapID > 0 do
    info = C_Map.GetMapInfo(info.parentMapID)
  end
  local onContinent = info and info.mapType == Enum.UIMapType.Continent
  local world = onContinent and info.parentMapID or 947
  local list = C_Map.GetMapChildrenInfo(world, Enum.UIMapType.Continent) or {}
  for _, tab in ipairs(tabs) do tab:Hide(); tab.id = nil end
  for i, c in ipairs(list) do
    if i > 2 then break end
    local tab = tabs[i] or ns.button(book, "", i == 1 and 90 or 150, 44, i == 1 and 58 or 150, -580, function(self) showMap(self.id) end, "lite", 15)
    tabs[i] = tab
    tab.id = c.mapID
    tab:SetText(c.name)
    tab:Show()
  end
  local start = onContinent and info.mapID or (list[1] and list[1].mapID)
  if start then showMap(start) end
end
do
  local find = ns.button(view, "Find me", 84, 34, 292, -7, function()
    openWorld() -- back to my own continent
    if not you:IsShown() then return end
    local x, y = C_Map.GetPlayerMapPosition(mapID, "player"):GetXY()
    zoom = 2
    panX, panY = x * map:GetWidth() - view:GetWidth() / zoom / 2, y * map:GetHeight() - view:GetHeight() / zoom / 2
    layout()
  end, "lite", 14)
  find:SetFrameLevel(map:GetFrameLevel() + 20)
end

label(16, ns.BROWN, 564, -341):SetText("Your own offer")
local gold = editBox(58, 792, -328)
gold:SetNumeric(true)
local silver = editBox(58, 886, -328)
silver:SetNumeric(true)
silver:SetMaxLetters(2)
ns.put(book, "coin_g"):SetPoint("TOPLEFT", 857, -339)
ns.put(book, "coin_s"):SetPoint("TOPLEFT", 951, -339)

local status = label(15, ns.INK, 564, -506, 408)

-- three priority levels; clicking one fills in its price, typing your own clears it
-- third value: usual price; fifth: price for a summon, where the warlock has to find extra people
local tiers3 = {
  { "Normal", "normal priority", 1, "No rush. You're happy to wait a few minutes for whoever is free. A small, fair tip.", 2 },
  { "High", "high priority", 3, "You'd like to be helped soon. A bigger tip so a busy mage or warlock puts you first.", 4 },
  { "Urgent", "urgent request", 5, "You need it right now, such as a group waiting on you. The best offer for the fastest help.", 6 },
}
local tierText = label(14, ns.BROWN, 564, -378, 408)
tierText:SetText("Hover a level to see what it means.")
local summonNote = label(14, ns.RED, 564, -414, 408)
summonNote:SetText("Summons start at 2g because the warlock has to find extra people to help.")
summonNote:Hide()
local currentTier
-- food and water cost less for lower levels: from this level, Normal, High and Urgent in silver for 4 stacks,
-- then what a vendor asks for one stack of 20 at that level: every offer stays under the vendor
local drinkPrices = { { 55, 100, 300, 500, 160 }, { 45, 75, 150, 300, 160 }, { 35, 50, 100, 200, 80 }, { 25, 25, 50, 100, 40 }, { 15, 10, 25, 50, 20 }, { 5, 3, 6, 12, 5 }, { 0, 1, 2, 3, 1 } }
-- silver for that many stacks of the best water (1) or food (2) for a level; i: Normal, High or Urgent
-- made: a mage's shop prices by their own level, but never over a vendor for the level of water or food they really make
function ns.fairPrice(level, stacks, service, i, made)
  local price, vendor = 100, nil
  for _, row in ipairs(drinkPrices) do
    if level >= row[1] then price, vendor = row[(i or 1) + 1], row[5] break end
  end
  price = math.floor(price * stacks / 4 + 0.5)
  if ns.perFive then vendor = ns.perFive(level, service) * 4 end -- a price seen at a vendor counts
  if vendor then price = math.min(price, math.ceil(vendor * stacks) - 1) end
  if made and made < level then
    for _, row in ipairs(drinkPrices) do
      if made >= row[1] then vendor = row[5] break end
    end
    if ns.perFive then vendor = ns.perFive(made, service) * 4 end
    price = math.min(price, math.ceil(vendor * stacks))
  end
  return math.max(1, price)
end
ns.portalPrice, ns.summonPrice = tiers3[1][3] * 100, tiers3[1][5] * 100
local function tierPrice(i) -- gold, silver, and how it reads on the button
  local price = tiers3[i][selected == 4 and 5 or 3] * 100
  if selected <= 2 then
    price = ns.fairPrice(UnitLevel("player") or 0, math.min(6, db and db.stacks or 4), selected, i)
  end
  local g, sv = math.floor(price / 100), price % 100
  local label = {}
  if g > 0 then label[1] = g .. " " .. ns.icon("coin_g", 16) end
  if sv > 0 then label[#label + 1] = sv .. " " .. ns.icon("coin_s", 16) end
  return g, sv, table.concat(label, " ")
end
function ns.coins(n) -- silver in words: 9g 20s
  local words = ((n >= 100 and math.floor(n / 100) .. "g " or "") .. (n % 100 > 0 and n % 100 .. "s" or "")):gsub(" $", "")
  return words == "" and "0s" or words
end
do -- how much a mage's and a vendor's drink or food give, read from the game's own item descriptions
  -- item numbers by the level needed to use them
  local mage = { { [1] = 5350, [5] = 2288, [15] = 2136, [25] = 3772, [35] = 8077, [45] = 8078, [55] = 8079 }, -- conjured water
    { [1] = 5349, [5] = 1113, [15] = 1114, [25] = 1487, [35] = 8075, [45] = 8076, [55] = 22895 } } -- conjured food
  ns.conjured = mage
  local shop = { { [1] = 159, [5] = 1179, [15] = 1205, [25] = 1708, [35] = 1645, [45] = 8766 }, -- vendor drinks
    { [1] = 4540, [5] = 4541, [15] = 4542, [25] = 4544, [35] = 4601, [45] = 8950 } } -- vendor bread and pie
  local known, waiting, asked, scan = {}, {}, {}, nil
  local function lines(id)
    local out = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
      local data = C_TooltipInfo.GetItemByID(id)
      for _, l in ipairs(data and data.lines or {}) do out[#out + 1] = l.leftText end
    else
      scan = scan or CreateFrame("GameTooltip", "EarLickerScan", nil, "GameTooltipTemplate")
      scan:SetOwner(UIParent, "ANCHOR_NONE")
      scan:ClearLines()
      scan:SetItemByID(id)
      for i = 1, scan:NumLines() do out[#out + 1] = _G["EarLickerScanTextLeft" .. i]:GetText() end
    end
    return out
  end
  local function read(id, level, word) -- nil when the game can't say (yet)
    if known[id] then return known[id] end
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not info then return end
    local name, _, _, _, needs = info(id)
    if name and math.max(1, needs or 1) == level then -- the level check guards against reading a different item
      for _, text in ipairs(lines(id)) do
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
          local number = text:match("Restores ([%d,%.]+) " .. word)
          if number then
            known[id] = tonumber((number:gsub("[,%.]", "")))
            if db and db.amounts then db.amounts[id] = known[id] end -- kept for next time
            return known[id]
          end
        end
      end
    end
    if not asked[id] then -- ask the game for it once, or an item it can't describe would be asked for forever
      asked[id], waiting[id] = true, true
      if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    end
  end
  local seeded = {} -- the items the book starts out knowing
  for _, set in ipairs({ mage, shop }) do
    for _, list in ipairs(set) do
      for _, id in pairs(list) do seeded[id] = true end
    end
  end
  local function number(text) return text and tonumber((text:gsub("[,%.]", ""))) end
  -- any other food or drink I come across: what it gives, the level for it, and whether a mage made it
  local function describe(id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not info then return end
    local name, _, _, _, needs = info(id)
    if not name then return end
    local found
    for _, text in ipairs(lines(id)) do
      if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
        if text == (ITEM_CONJURED or "Conjured Item") then found = found or {}; found.conjured = true end
        if text:find("seated", 1, true) then
          local h, m = text:match("Restores ([%d,%.]+) health and ([%d,%.]+) mana over")
          h = h or text:match("Restores ([%d,%.]+) health over")
          m = m or text:match("Restores ([%d,%.]+) mana over")
          if h or m then found = found or {}; found.health, found.mana = number(h), number(m) end
        end
      end
    end
    if found and (found.health or found.mana) then
      found.level = math.max(1, needs or 1)
      return found
    end
  end
  function ns.discover(id, price) -- price: copper for five, when a vendor sells it
    if seeded[id] or not (db and db.sources) then return end
    local found = describe(id)
    if not found or (not price and not found.conjured) then return end
    if not found.conjured then found.price = price end
    found.at, found.mine = time(), true
    db.sources[id] = found
    return true
  end
  -- the most a mage, or a vendor, can give me at this level; for a vendor, also what five cost
  local function best(level, word, conjured)
    local set, top = conjured and mage or shop, 1
    local list = set[word == "health" and 2 or 1]
    for need in pairs(list) do
      if level >= need then top = math.max(top, need) end
    end
    local id = list[top]
    local amount = read(id, top, word) or (db and db.amounts and db.amounts[id])
    local price
    for _, found in pairs(db and db.sources or {}) do
      if (found.conjured and true or false) == conjured and found[word] and found.level <= level
        and (conjured or found.price) and found[word] > (amount or 0) then
        amount, price = found[word], found.price
      end
    end
    return amount, price, id
  end
  function ns.gives(level) -- what one of the mage's and one of the vendor's give me, and the word for it
    local word = selected == 2 and "health" or "mana"
    local a, b = best(level, word, true), best(level, word, false)
    if a and b then return a, b, word end
  end
  local function each(fn)
    for _, set in ipairs({ mage, shop }) do
      for kind, list in ipairs(set) do
        for level, id in pairs(list) do fn(id, level, kind == 1 and "mana" or "health") end
      end
    end
  end
  -- passed around between players with the add-on: only what my own game told me, never second hand
  function ns.amounts()
    local out, ids = "", {}
    each(function(id, level, word) if read(id, level, word) then ids[#ids + 1] = id end end)
    table.sort(ids)
    for _, id in ipairs(ids) do
      local part = id .. ":" .. known[id] .. ";"
      if #out + #part <= 250 then out = out .. part end
    end
    if out ~= "" then return "A|" .. out end
  end
  function ns.heardAmounts(text)
    local ours = {}
    each(function(id) ours[id] = true end)
    for id, v in text:gmatch("(%d+):(%d+);") do
      id, v = tonumber(id), tonumber(v)
      if ours[id] and v >= 10 and v <= 100000 then db.amounts[id] = v end
    end
  end
  C_Timer.After(8, ns.amounts) -- ask the game for all of them soon after logging in

  -- vendor prices: the usual ones, until a vendor shows otherwise. Kept, and passed on
  local usual = { [1] = 25, [5] = 125, [15] = 500, [25] = 1000, [35] = 2000, [45] = 4000 } -- copper for five
  local sells = {} -- item number -> usual price
  for _, list in ipairs(shop) do
    for level, id in pairs(list) do sells[id] = usual[level] end
  end
  function ns.perFive(level, service) -- silver for five of the best a vendor sells me at this level
    local word = (service or selected) == 2 and "health" or "mana"
    local sold = 1
    for need in pairs(usual) do
      if level >= need then sold = math.max(sold, need) end
    end
    local _, price, id = best(level, word, false)
    local seen = db and db.prices and db.prices[id]
    return (price or (seen and seen.price) or usual[sold]) / 100
  end
  local function fullPrice(price, normal) -- take my reputation discount off again
    local rank = UnitReaction and UnitReaction("npc", "player") or 4
    if rank <= 4 then return price end
    for off = 0, normal and 20 or -1, 5 do
      if math.abs(price - normal * (100 - off) / 100) < 1 then return normal end
    end
    return math.floor(price / (1 - math.min(4, rank - 4) * 0.05) / 100 + 0.5) * 100
  end
  local function lookAtVendor()
    if not (db and db.prices and GetMerchantNumItems and GetMerchantItemID) then return end
    for i = 1, GetMerchantNumItems() do
      local id = GetMerchantItemID(i)
      if id then
        local price, count, special
        if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
          local item = C_MerchantFrame.GetItemInfo(i)
          price, count, special = item and item.price, item and item.stackCount, item and item.hasExtendedCost
        elseif GetMerchantItemInfo then
          local _, _, cost, stack, _, _, _, extended = GetMerchantItemInfo(i)
          price, count, special = cost, stack, extended
        end
        if price and count and price > 0 and count > 0 and not special then -- gold only, not tokens
          local five = fullPrice(math.floor(price * 5 / count + 0.5), sells[id])
          if sells[id] then db.prices[id] = { price = five, at = time(), mine = true }
          else ns.discover(id, five) end
        end
      end
    end
    if win:IsShown() and ns.repaint then ns.repaint() end
  end
  local looked = {}
  local bags = CreateFrame("Frame")
  bags:RegisterEvent("BAG_UPDATE_DELAYED")
  bags:SetScript("OnEvent", function()
    if not (C_Container and C_Container.GetContainerNumSlots) or InCombatLockdown() then return end
    for bag = 0, 4 do
      for slot = 1, C_Container.GetContainerNumSlots(bag) do
        local id = C_Container.GetContainerItemID(bag, slot)
        if id and not looked[id] then looked[id] = ns.discover(id) end
      end
    end
  end)
  -- what I found myself goes to others with the add-on
  function ns.finds()
    local out = ""
    for id, f in pairs(db.sources) do
      if f.mine then
        local part = table.concat({ id, f.mana or 0, f.health or 0, f.level, f.price or 0, f.conjured and 1 or 0, f.at }, ":") .. ";"
        if #out + #part <= 250 then out = out .. part end
      end
    end
    if out ~= "" then return "S|" .. out end
  end
  function ns.heardFinds(text)
    for part in text:sub(3):gmatch("([^;]+);") do
      local id, m, h, level, price, conjured, at = part:match("^(%d+):(%d+):(%d+):(%d+):(%d+):([01]):(%d+)$")
      id, m, h, level, price, at = tonumber(id), tonumber(m), tonumber(h), tonumber(level), tonumber(price), tonumber(at)
      local old = id and db.sources[id]
      if id and not seeded[id] and m <= 100000 and h <= 100000 and m + h >= 10 and level >= 1 and level <= 90
        and (conjured == "1" or (price >= 1 and price <= 1000000)) and at <= time() + 3600
        and (not old or (not old.mine and at > old.at)) then
        db.sources[id] = { mana = m > 0 and m or nil, health = h > 0 and h or nil, level = level,
          price = conjured == "0" and price or nil, conjured = conjured == "1" or nil, at = at }
      end
    end
  end
  local stall = CreateFrame("Frame")
  stall:RegisterEvent("MERCHANT_SHOW")
  stall:RegisterEvent("MERCHANT_UPDATE")
  stall:SetScript("OnEvent", lookAtVendor)
  function ns.prices() -- only what I saw myself
    local out = ""
    for id, seen in pairs(db.prices) do
      local part = seen.mine and sells[id] and (id .. ":" .. seen.price .. ":" .. seen.at .. ";")
      if part and #out + #part <= 250 then out = out .. part end
    end
    if out ~= "" then return "P|" .. out end
  end
  function ns.heardPrices(text)
    for id, price, at in text:gmatch("(%d+):(%d+):(%d+);") do
      id, price, at = tonumber(id), tonumber(price), tonumber(at)
      local normal, old = sells[id], db.prices[id]
      if normal and price >= normal / 4 and price <= normal * 4 and at <= time() + 3600 and (not old or at > old.at) then
        db.prices[id] = { price = price, at = at } -- the newest sighting wins
      end
    end
  end
  local watch = CreateFrame("Frame")
  watch:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  watch:SetScript("OnEvent", function(_, _, id)
    if not waiting[id] then return end
    waiting[id] = nil
    C_Timer.After(0.2, function() if win:IsShown() and ns.suggest then ns.suggest() end end)
  end)
end
function ns.vendor(n) -- what a vendor asks to match that many stacks from a mage: silver, words, and what each gives
  local cost, level = 0, UnitLevel("player") or 0
  local per = 0
  for _, row in ipairs(drinkPrices) do
    if level >= row[1] then per = row[5] break end
  end
  if ns.perFive then per = ns.perFive(level) * 4 end
  cost = math.ceil(per * n)
  local mine, theirs, word
  if selected <= 2 then mine, theirs, word = ns.gives(level) end
  -- a vendor sells five at a time, so count the fives that hold as much as the mage's stacks
  if mine then cost = math.ceil(math.ceil(n * 20 * mine / theirs / 5) * per / 4) end
  return cost, ns.coins(cost), mine, theirs, word
end
local tierButtons = {}
local function pickTier(i, silent)
  currentTier = i
  for n, b in ipairs(tierButtons) do
    ns.choose(b, n == i)
  end
  if i then
    local g, sv = tierPrice(i)
    gold:SetText(tostring(g))
    silver:SetText(tostring(sv))
  end
  tierText:SetText(i and tiers3[i][4] or "Pick a level for a ready-made offer, or type your own.")
  if db and not silent then db.tier = i end
  if ns.suggest then ns.suggest() end
end
for i, t in ipairs(tiers3) do
  tierButtons[i] = ns.button(book, select(3, tierPrice(i)) .. "\n" .. t[1], 130, 52, 564 + (i - 1) * 139, -266, function() pickTier(i) end, "lite", 15)
  tierButtons[i]:SetScript("OnEnter", function() tierText:SetText(t[4]) end)
  tierButtons[i]:SetScript("OnLeave", function()
    tierText:SetText(currentTier and tiers3[currentTier][4] or "Pick a level for a ready-made offer, or type your own.")
  end)
end
local function refreshTiers() -- after switching service: right prices on the buttons and in the offer
  for i, b in ipairs(tierButtons) do b:SetText(select(3, tierPrice(i)) .. "\n" .. tiers3[i][1]) end
  if currentTier then pickTier(currentTier, true) end
  summonNote:SetShown(selected == 4)
  if ns.suggest then ns.suggest() end
end
for _, box in ipairs({ gold, silver }) do
  box:SetScript("OnTextChanged", function(_, byHand)
    if byHand and currentTier then pickTier(nil) elseif byHand then ns.suggest() end
  end)
end
ns.repaint = refreshTiers
-- water and food: how many stacks I'm asking for. The Normal price is about 4, so paying less suggests fewer
do
  local pick, list
  local hint = label(13, ns.INK, 704, -415, 268) -- what I pay against a vendor
  local rows = {}
  local typed -- what a price I typed myself is about
  local function chosen() return math.min(6, db and db.stacks or 4) end -- the trade window takes 6
  local function count() return not currentTier and typed or chosen() end
  local function stacksText(n) return n .. (n == 1 and " stack" or " stacks") end
  local function paint() -- the button, the list and the level prices for that many
    pick:SetText("Stacks: " .. count() .. "  |TInterface\\Buttons\\Arrow-Down-Up:16:16:0:-3|t")
    for i, b in ipairs(tierButtons) do b:SetText(select(3, tierPrice(i)) .. "\n" .. tiers3[i][1]) end
  end
  local function open() -- each row says what that many would cost at the level picked
    local tier, keep, picked = currentTier or 1, db.stacks, count()
    for n, row in ipairs(rows) do
      db.stacks = n
      row:SetText(stacksText(n) .. "   " .. select(3, tierPrice(tier)) .. "   |cff2f6b22vendor " .. select(2, ns.vendor(n)) .. "|r")
      ns.choose(row, n == picked)
    end
    db.stacks = keep
    list:Show()
  end
  pick = ns.button(book, "", 130, 34, 564, -412, function()
    if list:IsShown() then list:Hide() else open() end
  end, "lite", 15)
  list = CreateFrame("Frame", nil, book)
  list:SetSize(300, 6 * 30 + 12)
  list:SetPoint("TOPLEFT", book, "TOPLEFT", 564, -448)
  list:SetFrameLevel(book:GetFrameLevel() + 40) -- over the Whisper button and Waypoint
  list:EnableMouse(true)
  ns.nine(list, "panel", 12)
  list:Hide()
  for n = 1, 6 do
    rows[n] = ns.button(list, "", 288, 28, 6, -6 - (n - 1) * 30, function()
      db.stacks, typed = n, nil
      list:Hide()
      pickTier(currentTier or 1) -- the price follows the number
    end, "lite", 14)
  end
  book:HookScript("OnHide", function() list:Hide() end)
  function ns.suggest()
    local drink = selected <= 2
    pick:SetShown(drink); hint:SetShown(drink); list:Hide()
    if not drink then return end
    if not currentTier then -- I typed a price: suggest how many stacks it's about
      local g, sv = tierPrice(1) -- the Normal price for the number I last picked
      local offer = (tonumber(gold:GetText()) or 0) * 100 + (tonumber(silver:GetText()) or 0)
      typed = math.max(1, math.min(6, math.floor(offer * chosen() / math.max(1, g * 100 + sv))))
    end
    paint()
    -- two lines: what I pay, and what a vendor takes to give the same
    local cost, asks, mine, theirs, word = ns.vendor(count())
    local offer = (tonumber(gold:GetText()) or 0) * 100 + (tonumber(silver:GetText()) or 0)
    local pay = ns.coins(offer)
    local function each(x) return (tostring(x):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
    local first = mine and "Mage: +" .. each(mine) .. " " .. word .. ". You pay " .. pay or "From a mage you pay " .. pay
    if offer < cost then first = "|cff2f6b22" .. first .. "|r" end
    hint:SetText(first .. "\n" .. (mine and "Vendor: +" .. each(theirs) .. " " .. word .. ". Costs " .. asks or "A vendor asks " .. asks .. " for these"))
  end
  function ns.stacks() return count() end
end

-- Star ratings: rate the person who helped you; only your own ratings are shared
local PREFIX = "EarLicker"
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
local function who(name) return Ambiguate(name, "none") end

local function score(name, role) -- role "c": how helpers rated a customer; otherwise how customers rated a helper
  name = who(name)
  local mine = role == "c" and db.custRatings or db.ratings
  local others = role == "c" and db.heardCust or db.heard
  local total, n = 0, 0
  if mine[name] then total, n = mine[name].stars, 1 end
  for _, stars in pairs(others[name] or {}) do total, n = total + stars, n + 1 end
  return n > 0 and total / n or 3, n -- unrated counts as average
end

local rateText = label(15, ns.INK, 564, -598)
local stars = {}
local rated, checkGroup
local function setRate(name)
  db.rate = name and who(name)
  local job = db.rate and db.served[db.rate]
  if job then db.rateKind, db.counted = job.kind, job.counted or false end
  local mine = db.rate and db.ratings[db.rate]
  rateText:SetText(db.rate and ("Stars for " .. db.rate .. ":") or "")
  for i, b in ipairs(stars) do
    b:SetShown(db.rate ~= nil)
    ns.art(b.pic, mine and mine.stars >= i and "star_on" or "star_off")
  end
end
local openComment, clearNote
local function saveRating(i)
  if not db.rate then return end
  if i <= 3 then openComment("h", db.rate, i) else clearNote("h", db.rate) end
  db.ratings[db.rate] = { stars = i, when = time() }
  db.taken.h[db.rate] = nil
  if db.rateKind and not db.counted then
    table.insert(db.history, 1, { name = db.rate, kind = db.rateKind, when = time() })
    db.counted = true
    local job = db.served[db.rate]
    if job then
      job.counted = true
      for _, kind in ipairs(job.also or {}) do table.insert(db.history, 2, { name = db.rate, kind = kind, when = time() }) end
    end
  end
  setRate(db.rate)
  if rated then rated(db.rate) end
  if ns.chat then ns.chat("rated") end
  local avg, n = score(db.rate)
  status:SetText(("Saved %d stars for %s. Their average: %d from %d rating(s)."):format(i, db.rate, math.floor(avg + 0.5), n))
end
for i = 1, 5 do
  stars[i] = CreateFrame("Button", nil, book)
  stars[i]:SetSize(28, 28)
  stars[i]:SetPoint("TOPLEFT", 830 + (i - 1) * 28, -592)
  stars[i].pic = ns.put(stars[i], "star_off", "ARTWORK", 24)
  stars[i].pic:SetPoint("CENTER")
  stars[i]:SetScript("OnClick", function() saveRating(i) end)
  stars[i]:Hide()
end

-- a job is done when a port or summon helper joins your group, or a water/food trade completes
local LOW = 3 -- 3 stars or lower lets the rater leave a comment
local saveCustomer
local ratePop = CreateFrame("Frame", nil, UIParent)
ratePop:SetSize(320, 116)
ratePop:SetPoint("CENTER", 0, 140)
panel(ratePop)
ratePop:SetFrameStrata("FULLSCREEN_DIALOG")
ratePop:SetMovable(true)
ratePop:EnableMouse(true)
ratePop:SetClampedToScreen(true)
ratePop:RegisterForDrag("LeftButton")
ratePop:SetScript("OnDragStart", ratePop.StartMoving)
ratePop:SetScript("OnDragStop", ratePop.StopMovingOrSizing)
ratePop:Hide()
local ratePopText = ratePop:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
ratePopText:SetPoint("TOP", 0, -17)
for n = 1, 5 do
  button(ratePop, n .. " " .. ns.icon("star_on", 13), 42, 34 + (n - 1) * 52, -50, function()
    if ratePop.mode == "enchant" then ns.rateEnchanter(ratePop.target, n)
    elseif ratePop.mode == "enchcust" then ns.rateEnchantCustomer(ratePop.target, n)
    elseif ratePop.mode == "pick" then ns.ratePicker(ratePop.target, n)
    elseif ratePop.mode == "pickcust" then ns.ratePickCustomer(ratePop.target, n)
    elseif ratePop.mode == "customer" then saveCustomer(ratePop.target, ratePop.raw, n)
    else setRate(ratePop.target) saveRating(n) end
    ratePop:Hide()
  end)
end
button(ratePop, "Skip", 60, 130, -80, function()
  local job = ratePop.byHand and ratePop.jobs(ratePop.mode)[ratePop.target]
  if job then job.rated = true end -- skipped from the list: take them off it
  ratePop:Hide()
end)
function ratePop.jobs(mode) -- who I'm rating: a customer, an enchanter, or a mage or warlock
  return mode == "customer" and db.requested or mode == "enchant" and db.enchServed or mode == "enchcust" and db.enchBuyers
    or mode == "pick" and db.pickServed or mode == "pickcust" and db.pickBuyers or db.served
end
-- once per service, the moment the rating window comes up, so it says nothing about the stars
function ratePop.thank(name, mode, raw, tries)
  local job = ratePop.jobs(mode)[name]
  if not job or job.thanked or time() - job.at > 7200 then return end -- too late to thank someone for yesterday
  if InCombatLockdown() or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
    if (tries or 0) < 24 then C_Timer.After(5, function() ratePop.thank(name, mode, raw, (tries or 0) + 1) end) end -- after the fight
    return
  end
  job.thanked = true
  if ns.silent[ns.tabKey(raw or name)] then ns.sending(raw or name) end -- this one isn't me writing by hand
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  -- must not name the service: the other side's addon would take it for a new request
  send((mode == "customer" or mode == "enchcust" or mode == "pickcust") and "Thank you, and safe travels! :)" or "Thank you so much for your help! :)", "WHISPER", nil, raw or name)
  if ns.chat then ns.chat("thanks") end
end

local function showRatePop(name, mode, raw, byHand)
  if mode == "customer" and db.requested[name] and db.requested[name].grouped then return end -- from my own dungeon group
  ratePop.mode, ratePop.target, ratePop.raw, ratePop.byHand = mode, name, raw, byHand
  if mode == "customer" or mode == "enchcust" or mode == "pickcust" then
    ratePopText:SetText("Job done! How was " .. who(name) .. " as a customer?\nShared anonymously with Ear Licker users.")
  elseif mode == "enchant" then
    ratePopText:SetText("Thanks for using Ear Licker!\nHow was " .. who(name) .. "'s enchanting?")
  elseif mode == "pick" then
    ratePopText:SetText("Thanks for using Ear Licker!\nHow was " .. who(name) .. "'s lockpicking?")
  else
    ratePopText:SetText("Thanks for using Ear Licker!\nHow was " .. who(name) .. "'s service?")
  end
  ratePop.thank(name, mode, raw)
  ratePop:Show()
end

local function jobDone(name) -- asks once per request; whispering them again starts a new one
  local job = db.served[name]
  if job then
    if job.done then return end
    job.done = true
    if job.grouped then return end -- asked inside my own dungeon or raid group: no rating
  end
  setRate(name)
  db.jobDone = true
  showRatePop(name, "helper")
  status:SetText("Job done! Rate " .. who(name) .. " with the stars below.")
end

-- port or summon: in a group with the helper, then done once you have really been moved (or they leave)
local pendingJob, lastX, lastY, lastInst
-- returns their party unit, or nil
local function partyHas(name)
  local first = name:match("^(%S+)")
  for i = 1, IsInRaid() and 40 or 4 do
    local unit = (IsInRaid() and "raid" or "party") .. i
    if UnitExists(unit) then
      local n = UnitName(unit)
      if n and not (issecretvalue and issecretvalue(n))
        and (n == name or n == first or name:find(n .. " ", 1, true) == 1) then
        return unit
      end
    end
  end
end
local serving = {}
function checkGroup()
  for _, list in ipairs({ db.served, db.requested }) do
    for name, job in pairs(list) do
      if job.met == false and not job.grouped and time() - job.at < 3600 and partyHas(name) then job.met = true end
    end
  end
  for name, info in pairs(db.requested) do -- people who whispered me for a port or summon
    if time() - info.at < 1800 then
      if partyHas(name) then
        serving[name] = true
      elseif serving[name] then
        serving[name] = nil
        if not info.done then showRatePop(name, "customer", info.raw) end
        info.done = true
      end
    end
  end
  if pendingJob then
    if not partyHas(pendingJob.name) then
      local job = pendingJob
      pendingJob = nil
      -- they stay on the Rate list either way: only I know whether the service happened
      -- they left without ever being close to me: nothing was done, so nothing to rate
      if job.met or not job.seen then jobDone(job.name) end
    end
    return
  end
  for name, info in pairs(db.served) do
    if (info.kind == "Mage port" or info.kind == "Warlock summon")
      and not info.done and not info.grouped and time() - info.at < 1800 and partyHas(name) then
      pendingJob = { name = name, at = GetTime(), summon = info.kind == "Warlock summon", met = info.near }
      lastX = nil
      status:SetText("Grouped with " .. who(name) .. ". You can rate them once you arrive.")
      return
    end
  end
end
-- Walking over a zone border is not a service. A portal is: near the mage, then a sudden jump somewhere else.
-- A summon is: a sudden jump that ends next to the warlock.
C_Timer.NewTicker(0.5, function()
  if not (db and pendingJob) then lastX = nil return end
  local job, NEAR = pendingJob, 60 -- yards
  if GetTime() - job.at > 1200 then pendingJob = nil return end
  local function spot(unit)
    if not unit then return end
    local y, x, _, inst = UnitPosition(unit)
    if issecretvalue and (issecretvalue(y) or issecretvalue(x) or issecretvalue(inst)) then return end
    if y and x then return y, x, inst end
  end
  local y, x, inst = spot("player")
  if not y then return end -- loading screen or a dungeon: keep the last known place
  if lastX and (inst ~= lastInst or (y - lastY) ^ 2 + (x - lastX) ^ 2 > 150 ^ 2) and not IsInInstance() then
    job.jumped = GetTime()
  end
  lastX, lastY, lastInst = x, y, inst
  local done = job.jumped and job.met and not job.summon
  local hy, hx, hinst = spot(partyHas(job.name))
  if hy then
    job.seen = true
    if hinst == inst and (hy - y) ^ 2 + (hx - x) ^ 2 <= NEAR ^ 2 then
      job.met = true
      if db.served[job.name] then db.served[job.name].near = true end -- remembered, in case of a reload
      if job.summon and job.jumped and GetTime() - job.jumped < 15 then done = true end
    end
  end
  if not done and not job.summon then job.jumped = nil end -- moved before meeting the mage: not their portal
  if done then
    pendingJob = nil
    jobDone(job.name)
  end
end)

do -- own block, to stay under Lua's limit of 200 locals per file
-- The game only reports "both accepted" when I accept last, so its "Trade complete." message is what counts.
-- That message can come just before or just after the window closes.
local tradeWith, tradeOK, closedAt, enchanted, enchantedThem, myBox, theirBox
local trade = CreateFrame("Frame")
local function isBox(name) -- something a rogue can unlock
  if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return false end
  for _, word in ipairs({ "Lockbox", "Junkbox", "Footlocker", "Strongbox", "Chest" }) do
    if name:find(word, 1, true) then return true end
  end
  return false
end
trade:RegisterEvent("TRADE_SHOW")
trade:RegisterEvent("TRADE_ACCEPT_UPDATE")
trade:RegisterEvent("TRADE_CLOSED")
trade:RegisterEvent("UI_INFO_MESSAGE")
trade:SetScript("OnEvent", function(_, event, mine, theirs)
  if not db then return end
  if event == "TRADE_SHOW" then
    tradeWith, tradeOK, closedAt = UnitName("NPC"), false, nil
    enchanted, enchantedThem, myBox, theirBox = nil, nil, nil, nil
    if issecretvalue and issecretvalue(tradeWith) then tradeWith = nil end
    return
  elseif event == "TRADE_ACCEPT_UPDATE" then
    local seventh = GetTradePlayerItemInfo and GetTradePlayerItemInfo(7) -- my item in the slot that isn't traded
    enchanted = not GetTradePlayerItemInfo or (seventh ~= nil and seventh ~= "")
    local their = GetTradeTargetItemInfo and GetTradeTargetItemInfo(7) -- theirs: I'm the one enchanting
    enchantedThem = their ~= nil and their ~= ""
    myBox, theirBox = isBox(seventh), isBox(their)
    if tradeOK ~= "complete" then tradeOK = mine == 1 and theirs == 1 end
    return
  elseif event == "UI_INFO_MESSAGE" then -- mine = message number, theirs = its text
    if issecretvalue and issecretvalue(theirs) then return end
    if not ERR_TRADE_COMPLETE or theirs ~= ERR_TRADE_COMPLETE then return end
    local newest -- if the game hides their name, it was most likely the last one asked for water or food
    for _, list in ipairs({ db.served, db.requested }) do
      for name, job in pairs(list) do
        if job.met == false and time() - job.at < 3600 then
          if tradeWith then
            if name == tradeWith or name:find(tradeWith .. " ", 1, true) == 1 then job.met = true end
          elseif (job.kind == nil or job.kind == "Water" or job.kind == "Food") and (not newest or job.at > newest.at) then
            newest = job
          end
        end
      end
    end
    if newest then newest.met = true end
    if not tradeWith then return end
    tradeOK = "complete"
  else
    closedAt = GetTime()
  end
  if closedAt and GetTime() - closedAt > 5 then tradeWith, tradeOK = nil, false end -- too late to be this trade
  if closedAt and tradeOK and tradeWith then
    if (theirBox and ns.pickedCustomer(tradeWith)) or (myBox and ns.pickDone(tradeWith)) then -- a lock was picked
      tradeWith, tradeOK = nil, false
      return
    end
    if enchantedThem and ns.enchantedCustomer(tradeWith) then -- I did the enchanting
      tradeWith, tradeOK = nil, false
      return
    end
    if enchanted and ns.enchantDone(tradeWith) then -- an enchant, not water or food
      tradeWith, tradeOK = nil, false
      return
    end
    do
      for name, at in pairs(db.helpers) do
        local job = db.served[name]
        if job and (job.kind == "Water" or job.kind == "Food") and time() - at < 1800 and (name == tradeWith or name:find(tradeWith .. " ", 1, true) == 1) then
          jobDone(name)
          break
        end
      end
    end
    for name, info in pairs(db.requested) do -- I was the one serving
      if time() - info.at < 1800 and (name == tradeWith or name:find(tradeWith .. " ", 1, true) == 1) then
        if not info.done then showRatePop(name, "customer", info.raw) end
        info.done = true
        break
      end
    end
    tradeWith, tradeOK = nil, false
  end
end)
end

-- walk-by ping: a player's nameplate appearing means they're near you
local sentTo, waiting = {}, {}

-- shared whisper count, so nobody gets flooded
local LIMIT, WINDOW = 1, 600 -- one whisper, then a 10 minute break
local asked, peers, notices = {}, {}, {}
-- a helper rates a customer (shared as reputation, never shown to that customer by name)
function saveCustomer(name, raw, n)
  db.custRatings[who(name)] = { stars = n, when = time() }
  db.taken.c[who(name)] = nil
  if db.requested[name] then db.requested[name].rated, db.requested[name].done = true, true end
  if n <= LOW then openComment("c", name, n) else clearNote("c", name) end
  if rated then rated(who(name)) end
  status:SetText("Rated " .. who(name) .. " " .. n .. " stars.")
  if ns.chat then ns.chat("rated") end
end

-- comments left with low ratings: db.notes[role][target][rater] = { stars, text, at }; "me" is my own
do -- own block, to stay under Lua's limit of 200 locals per file
local commentBox = CreateFrame("Frame", "EarLickerCommentBox", UIParent)
commentBox:SetSize(388, 138)
commentBox:SetPoint("CENTER", 0, 80)
panel(commentBox)
commentBox:SetFrameStrata("FULLSCREEN_DIALOG")
commentBox:SetMovable(true)
commentBox:EnableMouse(true)
commentBox:RegisterForDrag("LeftButton")
commentBox:SetScript("OnDragStart", commentBox.StartMoving)
commentBox:SetScript("OnDragStop", commentBox.StopMovingOrSizing)
commentBox:Hide()
local commentTitle = commentBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
commentTitle:SetPoint("TOPLEFT", 17, -17)
commentTitle:SetWidth(356)
commentTitle:SetJustifyH("LEFT")
local commentEdit = CreateFrame("EditBox", nil, commentBox)
ns.nine(commentEdit, "box", 6)
commentEdit:SetFontObject("GameFontHighlight")
commentEdit:SetTextInsets(6, 6, 0, 0)
commentEdit:SetSize(356, 26)
commentEdit:SetPoint("TOPLEFT", 16, -58)
commentEdit:SetAutoFocus(false)
commentEdit:SetMaxLetters(80)
commentEdit:SetScript("OnEscapePressed", commentEdit.ClearFocus)
button(commentBox, "Post comment", 120, 16, -98, function()
  local text = strtrim(commentEdit:GetText()):gsub("|", "/")
  local box = commentBox
  if text ~= "" and box.role and box.name then
    db.notes[box.role][box.name] = db.notes[box.role][box.name] or {}
    db.notes[box.role][box.name].me = { stars = box.stars, text = text:sub(1, 80), at = time() }
    status:SetText("Comment saved. Others who meet " .. box.name .. " will see it.")
    ns.chat("comment")
  end
  box:Hide()
end)
button(commentBox, "No comment", 100, 144, -98, function() commentBox:Hide() end)

function openComment(role, name, stars)
  commentBox.role, commentBox.name, commentBox.stars = role, who(name), stars
  commentTitle:SetText(("Want to leave a comment about %s? The next %s who meets them will see it. It is optional."):format(who(name),
    (role == "e" or role == "k" or role == "p" or role == "q") and "player" or "mage, warlock or player"))
  commentEdit:SetText("")
  commentBox:Show()
  commentEdit:SetFocus()
end
end

function clearNote(role, name)
  local t = db.notes[role][who(name)]
  if t then t.me = nil end
end

-- up to three comment lines about a player, newest first
local function commentsFor(role, name)
  local list = {}
  for _, c in pairs(db.notes[role][who(name)] or {}) do list[#list + 1] = c end
  table.sort(list, function(a, b) return a.at > b.at end)
  local lines = {}
  for i = 1, math.min(3, #list) do
    lines[i] = ('"%s"  (%d stars)'):format(list[i].text, list[i].stars)
  end
  return lines
end

-- my own comments, as messages for someone I meet (never comments about that person)
local function myNoteTexts(to)
  local out = {}
  for _, group in ipairs({ { "h", "c" }, { "e", "k" }, { "p", "q" } }) do -- each service keeps its own three
    local list = {}
    for _, role in ipairs(group) do
      for target, raters in pairs(db.notes[role]) do
        if raters.me and target ~= who(to) then list[#list + 1] = { role, target, raters.me } end
      end
    end
    table.sort(list, function(a, b) return a[3].at > b[3].at end)
    for i = 1, math.min(3, #list) do
      local r, target, c = list[i][1], list[i][2], list[i][3]
      out[#out + 1] = ("N|%s|%s|%d|%s"):format(r, target, c.stars, c.text)
    end
  end
  return out
end

-- what a mage or warlock sees when a customer asks for help
local reqPop = CreateFrame("Frame", "EarLickerRequestBox", UIParent)
reqPop:SetSize(338, 176)
reqPop:SetPoint("CENTER", 0, 160)
panel(reqPop)
reqPop:SetFrameStrata("FULLSCREEN_DIALOG")
reqPop:SetMovable(true)
reqPop:EnableMouse(true)
reqPop:SetClampedToScreen(true)
reqPop:RegisterForDrag("LeftButton")
reqPop:SetScript("OnDragStart", reqPop.StartMoving)
reqPop:SetScript("OnDragStop", reqPop.StopMovingOrSizing)
reqPop:Hide()
local reqText = reqPop:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
reqText:SetPoint("TOPLEFT", 17, -17)
reqText:SetWidth(306)
reqText:SetJustifyH("LEFT")
reqText:SetSpacing(4)
local reqRaw
button(reqPop, "OK", 90, 17, -136, function() reqPop:Hide() end)
button(reqPop, "Decline", 90, 115, -136, function()
  if reqRaw then notices[#notices + 1] = { to = reqRaw, text = "X" } end -- their addon moves on to the next helper
  reqPop:Hide()
end)
reqPop.invite = button(reqPop, "Invite", 90, 213, -136, function()
  if reqRaw then ns.inviteCustomer(reqRaw) end
  reqPop:Hide()
end)
local shownAt = {}
local function showRequest(name, raw)
  if shownAt[name] and GetTime() - shownAt[name] < 300 then return end
  shownAt[name] = GetTime()
  reqRaw = raw
  local avg, n = score(name, "c")
  local lines = { who(name) .. " is asking for your help" }
  if n == 0 then
    lines[2] = "No ratings yet"
  else
    local icons = ns.icon("star_on", 16):rep(math.floor(avg + 0.5))
    lines[2] = ("%s %d (%d rating%s)"):format(icons, math.floor(avg + 0.5), n, n == 1 and "" or "s")
  end
  for _, line in ipairs(commentsFor("c", name)) do lines[#lines + 1] = line end
  reqText:SetText(table.concat(lines, "\n"))
  reqPop.invite:SetShown(not UnitInParty(name) and not UnitInRaid(name))
  reqPop:Show()
end

local function timesAsked(name)
  local list, recent = asked[who(name)] or {}, {}
  for _, entry in ipairs(list) do
    if time() - entry.at < (entry.wait or WINDOW) then recent[#recent + 1] = entry end
  end
  asked[who(name)] = recent
  return #recent
end
local function noteAsked(name, by, wait) -- wait: a shorter break, for someone asked from the list of sellers
  timesAsked(name) -- drops old entries
  local list = asked[who(name)]
  for _, entry in ipairs(list) do
    if entry.by == by and time() - entry.at < 60 then return end
  end
  list[#list + 1] = { at = time(), by = by, wait = wait }
end
local function tellPeers(name, short) -- addon users seen in the last 10 minutes
  local word = "!" .. who(name) .. (short and ";5" or "")
  local n = 0
  for peer, seen in pairs(peers) do
    if n >= 20 then break end
    if GetTime() - seen < WINDOW and peer ~= who(name) then
      notices[#notices + 1] = { to = peer, text = word }
      n = n + 1
    end
  end
  -- and everyone in earshot, my group and my guild, ahead of anything else waiting to be sent
  for _, dist in ipairs({ "YELL", IsInGroup() and (IsInRaid() and "RAID" or "PARTY") or false, IsInGuild() and "GUILD" or false }) do
    if dist then table.insert(notices, 1, { dist = dist, text = word }) end
  end
end
function ns.askedLately(name) return timesAsked(name) >= LIMIT end -- for Buyers.lua
function ns.answered(name) noteAsked(name, "me"); tellPeers(name) end
local function ping(name)
  if name and db.users[who(name)] then peers[who(name)] = GetTime() end
  if not name or GetTime() - (sentTo[name] or -600) < 600 then return end
  sentTo[name] = GetTime()
  waiting[#waiting + 1] = name
end

function rated(name)
  sentTo[name] = nil
  ping(name)
end

local getMeta0 = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local myVersion = getMeta0 and getMeta0("EarLicker", "Version") or "0"
local function vnum(v)
  local a, b, c = tostring(v):match("(%d+)%.(%d+)%.?(%d*)")
  return (tonumber(a) or 0) * 1e6 + (tonumber(b) or 0) * 1e3 + (tonumber(c) or 0)
end
local announced
local heardVersion = 0 -- when someone last shared this version or a newer one with the guild or group
local function newVersion(v)
  if vnum(v) <= vnum(myVersion) then return end
  if not db.newer or vnum(v) > vnum(db.newer) then db.newer = v end
  if announced == v then return end
  announced = v
  print("|cffffb84dEar Licker Services:|r version " .. v .. " is out. You have " .. myVersion .. ". Update it on CurseForge.")
end

local function myState()
  if db.outOfService then return "out" end
  if UnitOnTaxi("player") then return "taxi" end
  if IsInGroup() and not (ns.summonOpen and ns.summonOpen()) then return "group" end -- a warlock needs helpers to summon
  return "on"
end

local function pairsText(tbl, them, cap, taken)
  local list, out = {}, ""
  for target, at in pairs(taken) do list[#list + 1] = { target, 0, at } end -- 0: I took my rating back
  for target, r in pairs(tbl) do list[#list + 1] = { target, r.stars, r.when } end
  table.sort(list, function(a, b)
    if (a[1] == them) ~= (b[1] == them) then return a[1] == them end
    return a[3] > b[3]
  end)
  for _, r in ipairs(list) do
    local part = (r[1] == them and "@" or r[1]) .. ":" .. r[2] .. ";"
    if #out + #part > cap then break end
    out = out .. part
  end
  return out
end

local function ratingPayload(to)
  local them = who(to)
  return "~" .. myState() .. ";v=" .. myVersion .. ";" .. pairsText(db.ratings, them, 100, db.taken.h)
    .. "C;" .. pairsText(db.custRatings, them, 100, db.taken.c)
end

local function groupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid() and "RAID" or IsInGroup() and "PARTY" or nil
end

C_Timer.NewTicker(1.5, function() -- paced so the game doesn't throttle us
  if not db or InCombatLockdown() or IsInInstance() then return end
  local note = table.remove(notices, 1)
  if note then
    if note.dist then
      -- a note can wait here through a fight or a dungeon, so look again: am I still in that guild or group?
      local still
      if note.dist == "YELL" then still = true
      elseif note.dist == "GUILD" then still = IsInGuild() else still = note.dist == groupChannel() end
      if still then C_ChatInfo.SendAddonMessage(PREFIX, note.text, note.dist) end
    else
      C_ChatInfo.SendAddonMessage(PREFIX, note.text, "WHISPER", note.to)
    end
    return
  end
  local name = table.remove(waiting, 1)
  if name then
    C_ChatInfo.SendAddonMessage(PREFIX, ratingPayload(name), "WHISPER", name)
    for _, ench in ipairs(ns.enchantPayloads(name)) do notices[#notices + 1] = { to = name, text = ench } end
    for _, t in ipairs(myNoteTexts(name)) do notices[#notices + 1] = { to = name, text = t } end
    local amounts, prices, finds = ns.amounts(), ns.prices(), ns.finds()
    if finds then notices[#notices + 1] = { to = name, text = finds } end
    if amounts then notices[#notices + 1] = { to = name, text = amounts } end
    if prices then notices[#notices + 1] = { to = name, text = prices } end
  end
end)

local busy, askerAt = {}, {}
local function blockedReason(name)
  local n = who(name)
  local o = db.off[n]
  if o == "out" then return "is out of service" end
  if o then return "has whispers turned off" end
  local b = busy[n]
  if b and GetTime() - b.at < 120 then
    return b.state == "taxi" and "is on a flight path" or "is already in a group"
  end
  if UnitInParty(n) or UnitInRaid(n) then return "is already in a group" end
end
local function askStatus(name) notices[#notices + 1] = { to = name, text = "?" } end
local recheckCard, onDeclined

-- tell the guild and group which version this is, so one person updating lets everyone know
local function shareVersion(dist)
  if not dist then return end
  notices[#notices + 1] = { dist = dist, text = "v=" .. myVersion .. ";" }
  local amounts, prices, finds = ns.amounts(), ns.prices(), ns.finds()
  if finds then notices[#notices + 1] = { dist = dist, text = finds } end
  if amounts then notices[#notices + 1] = { dist = dist, text = amounts } end
  if prices then notices[#notices + 1] = { dist = dist, text = prices } end
end
local shareGroup, answered = nil, {}
do
  local inGroup
  function shareGroup() -- once, when I join a group
    local now = groupChannel()
    if now and not inGroup then C_Timer.After(5, function() shareVersion(groupChannel()) end) end
    inGroup = now and true or nil
  end
end
local function heardShared(v, dist) -- someone behind? answer once, unless another player already did
  if vnum(v) >= vnum(myVersion) then heardVersion = GetTime() return end
  if GetTime() - (answered[dist] or -600) < 600 then return end
  answered[dist] = GetTime()
  local asked = GetTime()
  C_Timer.After(math.random(5, 25), function() if heardVersion < asked then shareVersion(dist) end end)
end

local share = CreateFrame("Frame")
share:RegisterEvent("NAME_PLATE_UNIT_ADDED")
share:RegisterEvent("CHAT_MSG_ADDON")
share:SetScript("OnEvent", function(_, event, arg1, text, dist, sender)
  if not db or InCombatLockdown() or IsInInstance() then return end
  if event == "CHAT_MSG_ADDON" then
    if issecretvalue and (issecretvalue(arg1) or issecretvalue(text) or issecretvalue(sender)) then return end
    if arg1 ~= PREFIX then return end
    local from, me = who(sender), UnitName("player")
    if from == me then return end
    db.users[from] = true
    peers[from] = GetTime()
    if text == "?" then -- "are you free?" gets an answer at most every 20 seconds
      if GetTime() - (askerAt[from] or -60) > 20 then
        askerAt[from] = GetTime()
        notices[#notices + 1] = { to = sender, text = ratingPayload(sender) }
        for _, ench in ipairs(ns.enchantPayloads(sender)) do notices[#notices + 1] = { to = sender, text = ench } end
        for _, t in ipairs(myNoteTexts(sender)) do notices[#notices + 1] = { to = sender, text = t } end
      end
      return
    end
    if text == "X" then -- a helper declined; move on to the next one
      if onDeclined then onDeclined(from) end
      return
    end
    if text:sub(1, 2) == "A|" then -- what drinks and food give
      ns.heardAmounts(text)
      return
    end
    if text:sub(1, 2) == "S|" then -- food or drink someone came across
      ns.heardFinds(text)
      return
    end
    if text:sub(1, 2) == "P|" then -- what a vendor asked
      ns.heardPrices(text)
      return
    end
    if text:find("^[EFGH]|") then -- enchanter and rogue ratings, kept apart from mages and warlocks
      ns.heardEnchant(from, text)
      return
    end
    local nr, nname, nstars, ntext = text:match("^N|(%a)|([^|]+)|([1-5])|(.*)$")
    if nr then -- a comment someone left with a low rating
      local tname = who(nname)
      if (nr == "h" or nr == "c" or nr == "e" or nr == "k" or nr == "p" or nr == "q") and tname ~= from and tname ~= me then
        db.notes[nr][tname] = db.notes[nr][tname] or {}
        db.notes[nr][tname][from] = { stars = tonumber(nstars), text = ntext:sub(1, 80), at = time() }
      end
      return
    end
    local target = text:match("^!(.+)$") -- someone just whispered this seller: leave them be for a while
    if target then
      local name = target:match("^(.-);5$")
      if #target <= 60 then noteAsked(name or target, from, name and 300 or nil) end
      return
    end
    local ver = text:match("v=([%d%.]+);")
    if ver then newVersion(ver) end
    if dist and dist ~= "WHISPER" then -- shared with the whole guild or group: only the version matters
      if ver then heardShared(ver, dist) end
      return
    end
    local token = text:match("^~(%a+);")
    if token then
      db.off[from], busy[from] = nil, nil
      if token == "off" or token == "out" then db.off[from] = token
      elseif token == "taxi" or token == "group" then busy[from] = { state = token, at = GetTime() } end
    end
    local cut = text:find(";C;", 1, true) -- helper ratings first, then customer ratings
    local helperPart = cut and text:sub(1, cut) or text
    local custPart = cut and text:sub(cut + 3) or ""
    local function take(part, heard, notes)
      for name, n in part:gmatch("([^:;]+):([0-5]);") do
        if name ~= from then -- no rating yourself
          heard[name] = heard[name] or {}
          if n ~= "0" then heard[name][from] = tonumber(n)
          else -- taken back, and the comment with it
            heard[name][from] = nil
            if not next(heard[name]) then heard[name] = nil end
            if notes[name] then notes[name][from] = nil end
          end
        end
      end
    end
    take(helperPart, db.heard, db.notes.h)
    take(custPart, db.heardCust, db.notes.c)
    ping(sender) -- answer with ours (at most once per 10 minutes)
    if recheckCard then recheckCard() end
  elseif UnitIsPlayer(arg1) and UnitIsFriend("player", arg1) and not UnitIsUnit(arg1, "player") then
    local name = GetUnitName(arg1, true)
    if issecretvalue and issecretvalue(name) then return end
    ping(name)
  end
end)

-- rating card: shows who's next so you can choose before anything is sent
local popup = CreateFrame("Frame", nil, UIParent)
popup:SetSize(300, 210)
popup:SetPoint("TOP", 0, -120)
popup:SetFrameStrata("FULLSCREEN_DIALOG")
panel(popup)
popup:EnableMouse(true)
popup:SetMovable(true)
popup:SetClampedToScreen(true)
popup:RegisterForDrag("LeftButton")
popup:SetScript("OnDragStart", popup.StartMoving)
popup:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local point, _, to, x, y = self:GetPoint()
  if point then db.cardPos = { point, to, x, y } end -- it comes back where I left it
end)
popup:Hide()
local popupText = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
popupText:SetPoint("TOP", 0, -18)
popupText:SetSpacing(4)
local onSend, onSkip
-- Whisper tabs nobody answered: the game opens a tab for each person, so sending the next whisper closes the last.
-- Closing goes through a real click on the tab (a macro on this button), so the game's chat stays untouched by the
-- addon. If that person answers after all, the game opens a new tab by itself.
ns.silent = {} -- name = "sending" or "waiting", for whispers from here without any answer yet
function ns.tabKey(name) return (Ambiguate(name, "none"):match("^[^%-]+") or name):lower() end -- the same person, however the game writes it
function ns.sending(name) ns.silent[ns.tabKey(name)] = "sending" end
-- calls each(tab name, person, why it stays open or nil) for every whisper tab
local function whisperTabs(each)
  for _, frameName in pairs(CHAT_FRAMES or {}) do
    local f, tab = _G[frameName], _G[frameName .. "Tab"]
    if f and tab and f.isTemporary and f.inUse and f.chatType == "WHISPER" and f.chatTarget then
      local target, why = f.chatTarget, nil
      if issecretvalue and issecretvalue(target) then target, why = "?", "the game hides the name"
      elseif not ns.silent[ns.tabKey(target)] then why = "they answered, you wrote to them yourself, or it isn't from this add-on"
      elseif UnitInParty(Ambiguate(target, "none")) then why = "in your group" end
      each(frameName .. "Tab", target, why)
    end
  end
end
local function silentTabs()
  local lines = {}
  whisperTabs(function(tab, _, why)
    if not why and #lines < 6 then lines[#lines + 1] = "/click " .. tab .. " MiddleButton" end
  end)
  return table.concat(lines, "\n")
end
function ns.tabReport() -- "/earlicker tabs"
  local n = 0
  print("|cffffb84dEar Licker Services:|r whisper tabs (" .. tostring(GetCVar and GetCVar("whisperMode")) .. "), closed by the last Send: " .. (ns.lastTabs or "none"))
  whisperTabs(function(tab, target, why)
    n = n + 1
    print("  " .. target .. ": " .. (why and "stays open, " .. why or "closes with your next whisper"))
  end)
  if n == 0 then print("  no whisper tabs open") end
end
do
  local ok, b = pcall(CreateFrame, "Button", "EarLickerSendButton", popup, "InsecureActionButtonTemplate")
  if not ok or not b then b = CreateFrame("Button", nil, popup) end
  ns.dress(b, "btn", 12)
  b:SetSize(120, 24)
  b:SetPoint("TOPLEFT", 20, -176)
  b:SetText("Send whisper")
  b:RegisterForClicks("LeftButtonUp")
  b:SetAttribute("type", "macro")
  b:SetAttribute("useOnKeyDown", false)
  b:SetScript("PreClick", function(self) 
    local clicks = silentTabs()
    local look = popup.about and ns.whoLine and ns.whoLine(popup.about) -- are they still there? asked by this click
    self:SetAttribute("macrotext", look and look .. "\n" .. clicks or clicks)
    ns.lastTabs = clicks ~= "" and clicks:gsub("/click ", ""):gsub(" MiddleButton", ""):gsub("\n", ", ") or nil
  end)
  b:SetScript("PostClick", function() onSend() end)
  popup.send = b
end
button(popup, "Skip", 90, 190, -176, function() onSkip() end)

local function showCard(name, level, what, send, skip)
  onSend, onSkip = send, skip
  local avg, n = score(name)
  local lines = { level > 0 and ("%s (level %d)"):format(who(name), level) or who(name) }
  if n == 0 then
    lines[2] = "No ratings yet"
  else
    local icons = ns.icon("star_on", 16):rep(math.floor(avg + 0.5))
    lines[2] = ("%s %d (%d rating%s)"):format(icons, math.floor(avg + 0.5), n, n == 1 and "" or "s")
    local mine = db.ratings[who(name)]
    if mine then lines[#lines + 1] = "You: " .. mine.stars .. " stars" end
  end
  table.insert(lines, 1, "|cffffb84d" .. what .. "|r")
  for _, line in ipairs(commentsFor("h", name)) do lines[#lines + 1] = line end
  popupText:SetText(table.concat(lines, "\n"))
  local at = db.cardPos
  if at then popup:ClearAllPoints(); popup:SetPoint(at[1], UIParent, at[2], at[3], at[4]) end
  popup:Show()
  -- give their addon a few seconds to answer: people who have it get a shorter whisper
  if popup.about == name then return end -- same card, only refreshed
  popup.about = name
  local tries = 0
  local function check()
    if popup.about ~= name then return end
    local wait = not db.users[who(name)] and tries < 8 and not IsInInstance()
    popup.send:SetEnabled(not wait)
    popup.send:SetText(wait and "One moment..." or "Send whisper")
    tries = tries + 1
    if wait then C_Timer.After(0.5, check) end
  end
  check()
end
popup:SetScript("OnHide", function() popup.about = nil end)
function ns.cardUp() return popup:IsShown() end

-- Whispering: one person at a time, a new one every 2 minutes.
-- Mages and warlocks each have their own lane, so a summon can be asked for while waiting on water
local kinds = { "Water", "Food", "Mage port", "Warlock summon" }
local tiers = { 1, 5, 15, 25, 35, 45, 55 } -- level needed to use each conjured rank
local tried = {}
-- service, dest and offer are fixed when you click Whisper
local lanes = { MAGE = { queue = {}, asked = {} }, WARLOCK = { queue = {}, asked = {} } }
local function laneFor(i) return lanes[services[i].class] end

-- mage level needed to conjure each rank in tiers
local learned = { Water = { 4, 10, 20, 30, 40, 50, 60 }, Food = { 6, 12, 22, 32, 42, 52, 60 } }
local function bestTier(service, mageLevel, buyerLevel) -- buyerLevel: me, unless someone else is asking
  local need = learned[services[service].name]
  for i = #tiers, 1, -1 do
    if tiers[i] <= (buyerLevel or UnitLevel("player")) and need[i] <= mageLevel then return tiers[i] end
  end
end

local function offerText()
  local g, sv = tonumber(gold:GetText()) or 0, tonumber(silver:GetText()) or 0
  local tip = {}
  if g > 0 then tip[#tip + 1] = g .. "g" end
  if sv > 0 then tip[#tip + 1] = sv .. "s" end
  return table.concat(tip, " ")
end

local function message(lane, tier, name, trade)
  local s = services[lane.service]
  local ask
  if lane.service <= 2 then
    local n = lane.stacks or 1
    ask = ("could I buy %d %s of level %d %s?"):format(n, n == 1 and "stack" or "stacks", tier, s.name:lower())
  else
    ask = s.ask:format(lane.dest)
  end
  ask = ask:gsub("^[Cc]ould I ", "Could I please ")
  if trade then ask = "I saw your trade message. " .. ask end
  local text = "Hi! " .. ask .. " I'm in " .. GetRealZoneText()
  if lane.offer ~= "" then text = text .. " and can pay " .. lane.offer end
  text = text .. "."
  -- keep the addon's name in here: the other side's addon looks for it to spot a request
  if not db.users[who(name)] then text = text .. " (Sent with the Ear Licker Services addon.)" end
  text = text .. " Thank you!"
  return text
end

local muted = {}
local function muteWho()
  for _, frame in ipairs({ GetFramesRegisteredForEvent("WHO_LIST_UPDATE") }) do
    if frame ~= win then
      frame:UnregisterEvent("WHO_LIST_UPDATE")
      muted[frame] = true
    end
  end
  C_FriendList.SetWhoToUi(true)
end

local function restoreWho()
  pending = false
  -- wait a moment so the reply being handled now can't reach the muted frames
  C_Timer.After(1, function()
    if pending then return end -- a newer search is running
    for frame in pairs(muted) do frame:RegisterEvent("WHO_LIST_UPDATE") end
    wipe(muted)
    C_FriendList.SetWhoToUi(false)
  end)
end

local waitDismissed, pendingLane, cardName, cardLane
local readyAt, whispered = {}, {} -- when Whisper can be used again: mages share one timer, warlocks have one for each destination
local function hideCard()
  cardName, cardLane = nil, nil
  popup:Hide()
end
local function stop(lane, why)
  if lane.ticker then lane.ticker:Cancel(); lane.ticker = nil end
  lane.queue, lane.nextAt, lane.service = {}, nil, nil
  if cardLane == lane then hideCard() end
  if pending and pendingLane == lane then restoreWho() end -- also cancel an unanswered search
  if why then status:SetText(why) end
end
local function stopAll(why)
  for _, lane in pairs(lanes) do stop(lane); lane.want = nil end
  for key, at in pairs(readyAt) do -- nothing sent yet: only a short wait. Once a whisper is out, the timer keeps going
    if not whispered[key] then readyAt[key] = math.min(at, GetTime() + 10) end
  end
  status:SetText(why)
end

local function dropCard() -- close the card and stop that search; nothing is sent
  local lane = cardLane
  if not lane then popup:Hide() return end
  stop(lane, "Stopped.")
  lane.want = nil
  if readyAt[lane.key] and not whispered[lane.key] then readyAt[lane.key] = math.min(readyAt[lane.key], GetTime() + 10) end
end
button(popup, "X", 24, 266, -10, dropCard)
win:HookScript("OnHide", function() -- closing the book closes the card too. Not when combat closes the book
  if not win:IsShown() and not ns.combatClose and popup:IsShown() then dropCard() end
end)

local function offerNext(lane)
  if popup:IsShown() and cardLane ~= lane then -- the other request is on screen; try again shortly
    lane.nextAt = nil
    lane.ticker = C_Timer.NewTimer(3, function() offerNext(lane) end)
    return
  end
  local queue = lane.queue
  local person = table.remove(queue, 1)
  while person and (timesAsked(person.name) >= LIMIT or blockedReason(person.name)) do
    if db.off[who(person.name)] then askStatus(person.name) end -- they may be back
    person = table.remove(queue, 1)
  end
  lane.nextAt = nil
  if not person then
    stop(lane, "No one left to try for " .. kinds[lane.service]:lower() .. ". Click Whisper to search again.")
    ns.chat("nobody")
    return
  end
  local name = person.name
  askStatus(name) -- ask for their current status before you decide
  ping(name)
  status:SetText("Choose Send whisper or Skip.")
  ns.chat("found")
  cardName, cardLane, lane.card = name, lane, person
  local sure
  showCard(name, person.level, (lane.stacks and lane.service <= 2 and (lane.stacks .. " x ") or "") .. kinds[lane.service] .. (lane.offer ~= "" and (" for " .. lane.offer) or "") .. (person.ad and "\nThey offered this in chat" or ""), function()
    if InCombatLockdown() then
      status:SetText("Can't send during combat. Try again after.")
      return
    end
    if timesAsked(name) >= LIMIT then
      offerNext(lane)
      status:SetText(who(name) .. " was just whispered. Skipped for 10 minutes.")
      return
    end
    local why = blockedReason(name)
    if why then
      offerNext(lane)
      status:SetText(who(name) .. " " .. why .. ". Skipped.")
      return
    end
    if not sure then -- still in the zone? a warlock has to be where I want the summon
      local function ready() popup.send:SetEnabled(true); popup.send:SetText("Send whisper") end
      popup.send:SetEnabled(false); popup.send:SetText("Checking...")
      ns.ifThere(name, lane.zone or GetRealZoneText(), function()
        ready()
        if cardName == name and cardLane == lane then sure = true; onSend() end
      end, function()
        ready()
        if cardName ~= name or cardLane ~= lane then return end
        local zone = lane.zone or GetRealZoneText()
        hideCard()
        offerNext(lane)
        status:SetText(who(name) .. " isn't in " .. zone .. " any more. Skipped.")
      end, popup.send)
      return
    end
    cardName, cardLane = nil, nil
    ns.sent(popup.send)
    onSkip = function() popup:Hide() end
    C_Timer.After(1.2, function() if not cardName then popup:Hide() end end)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    ns.sending(name)
    ns.askInvite(name, lane.service, lane.dest, lane.offer)
    send(message(lane, person.tier, name), "WHISPER", nil, name)
    noteAsked(name, "me")
    db.helpers[who(name)] = lane.service <= 3 and time() or nil
    db.served[who(name)] = { at = time(), kind = kinds[lane.service], met = false,
      tip = lane.offer ~= "" and lane.offer or nil } -- tip: for the reminder when we trade. met: we grouped up or finished a trade; a reply alone could be a "no"
    tellPeers(name)
    tried[name], lane.asked[name], lane.last, db.last = true, true, name, name
    db.jobDone = nil
    setRate(nil) -- no stars until the job is done
    status:SetText("Whispered " .. who(name) .. ". Next person shows in 2 minutes unless they reply.")
    ns.chat("sent")
    lane.nextAt, waitDismissed = GetTime() + 120, false
    readyAt[lane.key], whispered[lane.key] = lane.nextAt, true
    if lane.ticker then lane.ticker:Cancel() end
    lane.ticker = C_Timer.NewTimer(120, function() offerNext(lane) end)
  end, function()
    tried[name] = true
    offerNext(lane)
  end)
end

function clearRows() -- a new choice cancels only the request it replaces
  for _, lane in pairs(lanes) do
    if lane.service and ((lane.service >= 3 and lane.dest ~= destName)
      or (laneFor(selected) == lane and lane.service ~= selected)) then stop(lane) end
  end
  status:SetText(db and db.last and ("Last whispered: " .. db.last) or "")
end

-- /who search

local whisperButton
local function coolKey() return selected == 4 and "WARLOCK " .. (destName or "") or "MAGE" end
function ns.searching() return pending end
function ns.searchAge() return lastSearch > 0 and GetTime() - lastSearch or 99 end
local function coolLeft() -- the game also needs a few seconds between any two searches
  return math.ceil(math.max(readyAt[coolKey()] or 0, lastSearch > 0 and lastSearch + 6 or 0, ns.checkedAt and ns.checkedAt + 5 or 0) - GetTime())
end
local function paintWhisper()
  if not db or InCombatLockdown() then return end -- secure buttons can't be changed in combat
  local left = coolLeft()
  whisperButton:SetEnabled(left <= 0)
  whisperButton:SetText((selected == 4 and "Whisper a warlock" or "Whisper a mage") .. (left > 0 and " (" .. left .. "s)" or ""))
end
C_Timer.NewTicker(0.2, paintWhisper)

-- people offering in trade, general, say or yell go to the front of the queue
-- and while I'm already looking, Waypoint pops up to offer the ones near me straight away
do
  local ads = {} -- who -> what they offered, and where I heard it
  local seen = {} -- who -> when their nameplate last showed, so I know they're near me
  local words = { -- what's offered, by the service number: water, food, portal, summon
    { water = true }, { food = true, conjured = true }, { portal = true, portals = true, port = true, ports = true, porting = true },
    { summon = true, summons = true, summ = true, summs = true, summoning = true } }
  local SHORT = { Orgrimmar = "org", Undercity = "uc", ["Thunder Bluff"] = "tb", ["Stormwind City"] = "sw", Darnassus = "darn" }
  local function has(text, ...)
    for i = 1, select("#", ...) do
      if text:find(" " .. select(i, ...) .. " ", 1, true) then return true end
    end
  end
  function ns.offers(text) -- which services a chat line is offering (none for someone who is asking)
    text = " " .. text:lower():gsub("[^%w]+", " ") .. " "
    if has(text, "wtb", "buying", "paying") then return end
    if not has(text, "wts") and has(text, "lf", "lfm", "lf1m", "lf2m", "lf3m", "lf4m", "need", "needs", "needed", "looking", "any", "anyone", "anybody", "can") then return end
    if not has(text, "wts", "selling", "offering", "for sale") then
      if has(text, "pls", "plz", "please") then return end
      if not has(text, "free", "available", "avail", "open", "tips", "tip", "lfw", "pst", "whisper me", "w me") then return end
    end
    local found
    for service, list in ipairs(words) do
      for word in pairs(list) do
        if has(text, word) then found = found or {}; found[service] = true end
      end
    end
    return found
  end
  -- trade reaches every city, so it only counts as near when I've seen them close by or the line names where I am
  local function tradeNear(short, text)
    if seen[short] and GetTime() - seen[short] < 300 then return true end
    local low, zone = " " .. text:lower():gsub("[^%w']+", " ") .. " ", GetRealZoneText()
    for _, place in ipairs({ zone, GetSubZoneText() }) do
      if place and place ~= "" and low:find(" " .. place:lower() .. " ", 1, true) then return true end
    end
    return SHORT[zone] ~= nil and low:find(" " .. SHORT[zone] .. " ", 1, true) ~= nil
  end
  local function clean(text) -- no colours, links or icons in the list
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]+:", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|", "/"))
  end
  ns.plain = clean
  ns.levels = {} -- levels I've seen, from someone close by or a search
  -- any portal offer counts for every city, as long as the mage is high enough (unknown levels are given the benefit)
  function ns.canPort(name, dest)
    local zone, level = cityZones[dest or ""], ns.levels[who(name)]
    return not level or level >= ((zone == "Thunder Bluff" or zone == "Darnassus") and 50 or 40)
  end
  function ns.price(text) -- what their post says they charge, if it says
    local low = " " .. text:lower() .. " "
    local g = low:match("(%d+)%s*g%f[%A]") or low:match("(%d+)%s*gold%f[%A]")
    local sv
    for n, rest in low:gmatch("(%d+)%s*s%f[%A](%s*%a*)") do
      if not (rest:find("water") or rest:find("food")) then sv = n break end -- "55s water" is the level
    end
    sv = sv or low:match("(%d+)%s*silver%f[%A]")
    if g and sv and not low:find("%d%s*g%a*%s*%d+%s*s") then return end -- two things, two prices: leave it to their post
    if g or sv then
      local out = (g and g .. "g" or "") .. (g and sv and " " or "") .. (sv and sv .. "s" or "")
      local n = tonumber(low:match("(%d+)%s*stacks?%s+for%s")) -- "4 stacks for 10s"
      if n and n > 0 then
        if not low:find("portal", 1, true) then out = out .. " for " .. n .. (n == 1 and " stack" or " stacks") end
      elseif low:find("stack", 1, true) then out = out .. " a stack" end
      return "asks " .. out
    end
    if low:find("%f[%a]free%f[%A]") then return "free" end
    if low:find("%f[%a]tips?%f[%A]") then return "for tips" end
  end
  function ns.levelFrom(text) -- a mage level their post gives away, only when there's no doubt
    local low = " " .. text:lower():gsub("[^%w]+", " ") .. " "
    -- only a level 60 mage can make the top water and food
    for _, sign in ipairs({ " 55 water ", " 55 food ", " lvl55 water ", " lvl55 food ", " crystal water ", " cinnamon roll" }) do
      if low:find(sign, 1, true) then return 60 end
    end
    local n = tonumber(low:match(" (%d%d) mage ") or low:match(" lvl (%d%d) mage ") or low:match(" level (%d%d) mage ")
      or low:match(" mage lvl (%d%d) ") or low:match(" mage level (%d%d) ") or low:match(" lvl(%d%d) mage "))
    return n and n >= 1 and n <= 60 and n or nil
  end
  local MAKES = { [1] = 4, [5] = 10, [15] = 20, [25] = 30, [35] = 40, [45] = 50 }
  function ns.makerLevel(text) -- a linked item or "level 5 water" in a shop's post: about what level the mage is
    local id = tonumber(text:match("|Hitem:(%d+)"))
    for _, list in ipairs(ns.conjured) do
      for use, item in pairs(list) do if item == id then return MAKES[use] or 60 end end
    end
    local low = " " .. text:lower():gsub("[^%w]+", " ") .. " "
    return MAKES[tonumber(low:match(" level (%d+) water ") or low:match(" level (%d+) food "))]
  end
  local quick -- set further down: brings the list out
  -- a mage's shop, sent by their add-on: what they really sell right now, and for how much
  local function stocked(ad)
    if ad.shop then ad.offers = { ad.shop[1] and true, ad.shop[2] and true, ad.shop[3] and true } end
    return ad
  end
  function ns.netShop(name, text)
    local ad = ads[who(name)]
    if not ad or ad.class ~= "MAGE" then return end
    ad.shop, ad.pack = {}, nil
    for service, price in text:gmatch("([1-3])=(%d+);") do
      price = tonumber(price)
      if price >= 1 and price <= 9999 then ad.shop[tonumber(service)] = price end
    end
    local n = tonumber(text:match("[|;]4=([1-6]);")) -- they sell another number than 4 stacks: their real prices for it
    if n then ad.pack = { n = n, tonumber(text:match(";5=(%d+);")), tonumber(text:match(";6=(%d+);")) } end
    stocked(ad)
    if ad.near == GetRealZoneText() and quick then quick() end
  end
  local function asks(ad, service) -- silver (water and food: for 4 stacks, so it compares), and how it reads in the list
    if service == 4 and ad.summon then return ad.summon.price, "asks " .. ns.coins(ad.summon.price) end
    local price = ad.shop and ad.shop[service]
    if price then
      local pack = service <= 2 and ad.pack
      if pack and pack[service] then
        return pack[service] * 4 / pack.n, "asks " .. ns.coins(pack[service]) .. " for " .. pack.n .. (pack.n == 1 and " stack" or " stacks")
      end
      return price, "asks " .. ns.coins(price) .. (service <= 2 and " for 4 stacks" or "")
    end
    local per = tonumber((ad.price or ""):match(" for (%d+) stacks?$"))
    local g, sv = (ad.price or ""):match("(%d+)g"), (ad.price or ""):match("(%d+)s")
    if (g or sv) and (per or not ad.price:find("stack", 1, true)) then
      return ((tonumber(g) or 0) * 100 + (tonumber(sv) or 0)) * (per and 4 / per or 1), ad.price
    end
    return 99999, ad.price -- not known: after those who say
  end
  -- one order for everyone, with the add-on or without: most stars, then the lowest price, then the newest
  local function before(a, b, service)
    local ra, rb = score(a.name), score(b.name)
    if ra ~= rb then return ra > rb end
    local pa, pb = asks(a, service), asks(b, service)
    if pa ~= pb then return pa < pb end
    return a.at > b.at
  end
  function ns.myRank() -- my place by stars among the mages selling here, and how many we are
    local total, votes, zone = 0, 0, GetRealZoneText()
    for _, n in pairs(db.heard["@"] or {}) do total, votes = total + n, votes + 1 end
    local mine = votes >= 3 and total / votes or 3 -- under 3 ratings nobody is told theirs
    local place, count = 1, 1
    for short, ad in pairs(ads) do
      if ad.class == "MAGE" and ad.near == zone and GetTime() - ad.at < 600 then
        count = count + 1
        if score(short) > mine then place = place + 1 end
      end
    end
    return place, count
  end
  local function heard(event, text, sender, guid, channel)
    local found = ns.offers(text)
    if not found or not guid or not GetPlayerInfoByGUID then return end
    local _, class = GetPlayerInfoByGUID(guid)
    if class ~= "MAGE" and class ~= "WARLOCK" then return end
    local any
    for service in pairs(found) do
      if services[service].class == class then any = true else found[service] = nil end
    end
    if not any then return end
    -- every mage can make water and food, said or not ("the port" alone is usually the harbour, so it doesn't count)
    if class == "MAGE" and (found[1] or found[2] or has(" " .. text:lower():gsub("[^%w]+", " ") .. " ",
      "portal", "portals", "ports", "porting", "wts", "selling", "offering")) then found[1], found[2] = true, true end
    local short, where = who(sender), "Say"
    if event == "CHAT_MSG_YELL" then where = "Yell"
    elseif event == "CHAT_MSG_CHANNEL" then where = (channel or ""):find("Trade", 1, true) and "Trade" or (channel or ""):find("General", 1, true) and "General" or nil end
    -- say, yell and general chat only carry from nearby; trade only when tradeNear says so
    local near = (where == "Trade" and tradeNear(short, text) or (where and where ~= "Trade")) and GetRealZoneText() or nil
    local told = class == "MAGE" and ns.levelFrom(clean(text))
    if told then ns.levels[short] = told
    elseif class == "MAGE" and not ns.levels[short] then ns.levels[short] = ns.makerLevel(text) end
    local old = ads[short]
    ads[short] = stocked({ at = GetTime(), name = sender, class = class, offers = found, near = near, where = where or "Chat",
      text = clean(text), price = ns.price(clean(text)), shop = old and GetTime() - old.at < 600 and old.shop or nil, pack = old and old.pack })
    if near and quick then quick() end
  end
  local ear = CreateFrame("Frame")
  for _, event in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "NAME_PLATE_UNIT_ADDED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED" }) do ear:RegisterEvent(event) end
  local function learn(unit) -- note a player's level when I can see it
    if not UnitIsPlayer(unit) then return end
    local full, level = GetUnitName(unit, true), UnitLevel(unit)
    if not full or not level or (issecretvalue and (issecretvalue(full) or issecretvalue(level))) then return end
    if level > 0 then ns.levels[who(full)] = level end
  end
  ear:SetScript("OnEvent", function(_, event, text, sender, ...)
    if event == "UPDATE_MOUSEOVER_UNIT" then return learn("mouseover") end
    if event == "PLAYER_TARGET_CHANGED" then return learn("target") end
    if event == "NAME_PLATE_UNIT_ADDED" then -- someone close by: a trade ad of theirs counts as near
      local unit = text
      if not (UnitIsPlayer(unit) and not UnitIsUnit(unit, "player")) then return end
      local full = GetUnitName(unit, true)
      if not full or (issecretvalue and issecretvalue(full)) then return end
      local short = who(full)
      seen[short] = GetTime()
      learn(unit)
      local ad = ads[short]
      if ad and not ad.near and ad.where == "Trade" and GetTime() - ad.at < 600 then
        ad.near = GetRealZoneText()
        if quick then quick() end
      end
      return
    end
    local channel, guid = select(7, ...), select(10, ...) -- the event's 9th and 12th values
    if issecretvalue and (issecretvalue(text) or issecretvalue(sender) or issecretvalue(guid) or issecretvalue(channel)) then return end
    if not text or not sender or who(sender) == UnitName("player") then return end
    heard(event, text, sender, guid, channel)
  end)
  function ns.adFor(name, service) -- did they offer this in the last 10 minutes?
    local ad = ads[who(name)]
    return ad and GetTime() - ad.at < 600 and ad.offers[service] and ad or nil
  end
  -- put them first: anyone the search found, then those heard close by that it missed
  function ns.addAds(queue, service, zone, dest)
    local inList = {}
    for _, p in ipairs(queue) do inList[who(p.name)] = true; p.ad = ns.adFor(p.name, service) and score(p.name) >= 2.5 or nil end
    for short, ad in pairs(ads) do
      -- a summoner heard in chat could be anywhere; one whose add-on told me their zone can be placed
      if (service ~= 4 or ad.net) and not inList[short] and ns.adFor(short, service) and ad.near == zone and score(short) >= 2.5
        and short ~= db.last and not tried[ad.name] and not tried[short] and (service ~= 3 or ns.canPort(short, dest)) then
        local tier = service <= 2 and bestTier(service, ns.levels[short] or 60) or nil
        if service > 2 or (tier and tier == bestTier(service, 60)) then queue[#queue + 1] = { name = ad.name, level = 0, tier = tier, ad = true } end
      end
    end
  end

  -- What I'm looking for: set when I click Whisper, kept for 10 minutes or until it's settled.
  -- Water, food and portals from someone near me. With Summon picked on the book: warlocks who are ready, wherever they are.
  local function wants()
    local lane = lanes.MAGE
    local w = lane.want
    if w and not (GetTime() < w.untilAt and w.service <= 3) then lane.want, w = nil, nil end
    if win:IsShown() and selected == 4 then return { { lane = lanes.WARLOCK, want = { service = 4, dest = destName } } } end
    if win:IsShown() then -- what's picked on the book, even before Whisper
      w = { service = selected, dest = destName, offer = offerText(), stacks = selected <= 2 and ns.stacks() or nil }
    end
    return w and { { lane = lane, want = w } } or {}
  end
  -- sellers near me for what I want, best first
  local function nearby()
    local list, zone = {}, GetRealZoneText()
    for _, l in ipairs(wants()) do
      local w = l.want
      for short, ad in pairs(w.service == 4 and ads or {}) do -- one warlock can take several people, so others asking them is fine
        if ad.summon and ad.near and GetTime() - ad.summon.at < 420 and score(short) >= 2.5
          and not blockedReason(ad.name) and not l.lane.asked[ad.name] then
          list[#list + 1] = { ad = ad, short = short, lane = l.lane, want = w }
        end
      end
      for short, ad in pairs(w.service <= 3 and ads or {}) do
        if GetTime() - ad.at > 600 then ads[short] = nil
        elseif ad.near == zone and ad.offers[w.service] and score(short) >= 2.5 and timesAsked(ad.name) < LIMIT
          and not blockedReason(ad.name) and not l.lane.asked[ad.name]
          and (w.service ~= 3 or ns.canPort(short, w.dest)) and (w.service > 2 or bestTier(w.service, ns.levels[short] or 60) == bestTier(w.service, 60)) then
          list[#list + 1] = { ad = ad, short = short, lane = l.lane, want = w }
        end
      end
    end
    table.sort(list, function(a, b)
      if a.want.service == 4 then -- the place I picked first
        local pa, pb = a.ad.near == destZone, b.ad.near == destZone
        if pa ~= pb then return pa end
      end
      return before(a.ad, b.ad, a.want.service)
    end)
    return list
  end

  -- for Net.lua: an open mage or warlock with the add-on, on whatever layer
  function ns.netSeller(name, class, level, zone)
    local short = who(name)
    local old = ads[short]
    ns.levels[short] = level
    local offers = class == "MAGE" and { true, true, level >= 40 or nil } or { [4] = level >= 20 or nil }
    ads[short] = stocked({ at = GetTime(), name = name, class = class, offers = offers, near = zone, where = "Ear Licker", net = true,
      text = old and old.text or "Open for business in " .. zone, price = old and old.price, shop = old and old.shop, pack = old and old.pack, summon = old and old.summon })
    db.users[short] = true
    if zone == GetRealZoneText() and quick then quick() end
  end
  function ns.netSummon(name, price, size, place) -- a warlock's open summon shop; a price of 0 means it closed
    local ad = ads[who(name)]
    if not ad or ad.class ~= "WARLOCK" then return end
    if price > 0 then busy[who(name)], db.off[who(name)] = nil, nil end -- open, whatever they said before
    ad.summon = price > 0 and { at = GetTime(), price = price, size = size, place = place } or nil
    if quick then quick() end
  end
  function ns.free() return db ~= nil and myState() == "on" end
  function ns.looking() return db ~= nil and (win:IsShown() or #wants() > 0) end

  -- the list: a panel on the left side of the book, with a button to ask each seller now
  local SIDE_W = 272
  local side = CreateFrame("Frame", "EarLickerNearbyPanel", book)
  side:SetSize(SIDE_W, 150)
  side:SetPoint("TOPRIGHT", book, "TOPLEFT", 10, -96) -- tucked against the cover, under its top edge
  side:SetFrameLevel(book:GetFrameLevel() + 30)
  side:EnableMouse(true)
  panel(side)
  side:Hide()
  local face = ns.map(side:CreateTexture(nil, "OVERLAY"), "Mascots")
  face:SetSize(62, 62)
  ns.outfit(face, "cave") -- Waypoint
  face:SetPoint("TOPLEFT", 10, -6)
  local head = ns.text(side, 18, ns.GOLD, true)
  head:SetPoint("TOPLEFT", 76, -18)
  head:SetText("Selling near you")
  local sub = ns.text(side, 12, { 0.85, 0.75, 0.56 })
  sub:SetPoint("TOPLEFT", 76, -42)
  sub:SetWidth(SIDE_W - 96)
  local closed -- X pressed: stays shut until someone new turns up
  button(side, "X", 24, SIDE_W - 36, -10, function() closed = true; side:Hide() end)
  local line = side:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(1, 0.86, 0.5, 0.35)
  line:SetSize(SIDE_W - 32, 1)
  line:SetPoint("TOPLEFT", 16, -76)
  local empty = ns.text(side, 14, ns.CREAM)
  empty:SetPoint("TOPLEFT", 18, -88)
  empty:SetWidth(SIDE_W - 36)
  empty:SetText("Nobody near you is offering what you're looking for right now.")
  local rows, fill = {}, nil
  -- ask each seller's add-on to answer, so the whisper only names Ear Licker to those without it
  local pinged, waiting = {}, {}
  local function ping(name)
    local short = who(name)
    if db.users[short] or (pinged[short] and GetTime() - pinged[short] < 60) then return end
    pinged[short] = GetTime()
    table.insert(notices, 1, { to = name, text = "?" })
  end

  -- a complete /who of a class is in: anyone heard before it who wasn't listed has left
  function ns.gone(class, zone, here, since)
    for short, ad in pairs(ads) do
      if ad.class == class and ad.near == zone and ad.at < since and not here[short] then ad.near = nil end
    end
  end
  -- one click checks every mage on the list; those no longer in my zone drop off
  local function sweep()
    if selected == 4 then return end -- they're all over the world: each one is checked when I whisper
    local zone, at = GetRealZoneText(), GetTime()
    if #nearby() == 0 then return end
    ns.whoIsIn("MAGE", zone, function(here, complete)
      if complete then ns.gone("MAGE", zone, here, at) end
      if side:IsShown() and fill() == 0 and not side.manual then side:Hide() end
    end)
  end

  local function ask(e, btn)
    local ad, lane = e.ad, e.lane
    local now = wants()[1]
    local w = now and now.want or e.want -- the offer as it reads now
    local name = ad.name
    local summon = e.want.service == 4
    if summon then -- their place and their price
      if not ad.summon then status:SetText(who(name) .. " just closed their summon shop.") fill() return end
      w = { service = 4, dest = ad.summon.place, offer = ns.coins(ad.summon.price) }
    end
    if w.service == 3 and not w.dest then status:SetText("Click a place on the map first.") return end
    if InCombatLockdown() then status:SetText("Can't send during combat. Try again after.") return end
    if not summon and timesAsked(name) >= LIMIT then status:SetText(who(name) .. " was just whispered. Try again in a few minutes.") fill() return end
    local why = blockedReason(name)
    if why then status:SetText(who(name) .. " " .. why .. ".") fill() return end
    local tier = w.service <= 2 and bestTier(w.service, ns.levels[who(name)] or 60) or nil
    if w.service <= 2 and not tier then return end
    if not e.checked then -- are they still here? then whisper
      ns.ifThere(name, summon and ad.near or GetRealZoneText(), function() e.checked = true; side.held = nil; ask(e, btn); e.checked = nil end, function()
        if ads[e.short] then ads[e.short].near = nil end
        status:SetText(who(name) .. " isn't " .. (summon and "there" or "here") .. " any more, so I didn't whisper them.")
        side.held = nil
        fill()
      end, btn)
      if btn and btn:GetText() == "Checking..." then -- keep the list still while he looks
        side.held = GetTime() + 3
        sub:SetText("Checking if they're still available...")
      end
      return
    end
    ping(name)
    local at = pinged[who(name)]
    if not db.users[who(name)] and at and GetTime() - at < 1.9 then -- give their add-on a moment to answer
      if not waiting[name] then
        waiting[name] = true
        C_Timer.After(2 - (GetTime() - at), function() waiting[name] = nil; ask(e, btn) end)
      end
      status:SetText("One moment...")
      return
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    ns.sending(name)
    ns.askInvite(name, w.service, w.dest, w.offer)
    send(message(w, tier, name, ad.where == "Trade"), "WHISPER", nil, name)
    noteAsked(name, "me", 300)
    db.helpers[who(name)] = not summon and time() or nil
    db.served[who(name)] = { at = time(), kind = kinds[w.service], met = false, tip = w.offer ~= "" and w.offer or nil }
    if not summon then tellPeers(name, true) end
    tried[name], lane.asked[name], lane.last, db.last = true, true, name, name
    db.jobDone = nil
    setRate(nil)
    if lane.service then -- a search is running: wait on this seller, and the person after them comes in 2 minutes
      if cardLane == lane then
        if lane.card and lane.card.name ~= name then table.insert(lane.queue, 1, lane.card) end -- they come back first
        hideCard()
      end
      lane.nextAt, waitDismissed = GetTime() + 120, false
      readyAt[lane.key], whispered[lane.key] = lane.nextAt, true
      if lane.ticker then lane.ticker:Cancel() end
      lane.ticker = C_Timer.NewTimer(120, function() offerNext(lane) end)
    end
    status:SetText("Whispered " .. who(name) .. (summon and ", who has a summon ready." or ", who is selling near you."))
    ns.chat("sent")
    if btn then -- the row stays a moment, so "Sent!" is seen
      ns.sent(btn)
      sub:SetText("Sent! Fingers crossed.")
      side.held = GetTime() + 1.5
      C_Timer.After(1.5, function()
        side.held = nil
        if side:IsShown() and fill() == 0 and not side.manual then side:Hide() end
      end)
    end
    fill()
  end

  local ROW_H = 72
  for i = 1, 5 do
    local row = CreateFrame("Button", nil, side)
    row:SetSize(SIDE_W - 28, ROW_H - 6)
    row:SetPoint("TOPLEFT", 14, -84 - (i - 1) * ROW_H)
    ns.nine(row, "lite", 8)
    row.name = ns.text(row, 15, ns.INK)
    row.name:SetPoint("TOPLEFT", 10, -8)
    row.name:SetWidth(SIDE_W - 130)
    if row.name.SetWordWrap then row.name:SetWordWrap(false) end
    row.where = ns.text(row, 12, ns.BROWN)
    row.where:SetPoint("TOPLEFT", 10, -28)
    row.where:SetWidth(SIDE_W - 130)
    row.info = ns.text(row, 12, ns.INK) -- level, rating and price
    row.info:SetPoint("TOPLEFT", 10, -46)
    row.info:SetWidth(SIDE_W - 48)
    if row.info.SetWordWrap then row.info:SetWordWrap(false) end
    row.go = ns.whoClick(ns.button(row, "Whisper", 86, 30, SIDE_W - 120, -10, function(self) if row.e then ask(row.e, self) end end, "btn", 13))
    row:SetScript("OnClick", sweep)
    row:SetScript("OnEnter", function(self) -- their whole message on hover
      if not self.e then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(self.e.short)
      GameTooltip:AddLine(self.e.ad.text or "", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.go:HookScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    row.go:HookScript("OnLeave", function() GameTooltip:Hide() end)
    row:Hide()
    rows[i] = row
  end
  side:EnableMouse(true)
  side:SetScript("OnMouseDown", sweep)
  function fill()
    if side.held and GetTime() < side.held then return side.count or 0 end
    local list = nearby()
    for i, row in ipairs(rows) do
      local e = list[i]
      row.e = e
      if e then
        ping(e.ad.name)
        local mins = math.floor((GetTime() - e.ad.at) / 60)
        row.name:SetText(e.short:match("^[^%-]+") or e.short)
        local seenNow = ns.spotText(e.ad.name)
        row.where:SetText(e.want.service == 4 and e.ad.summon.place or e.ad.where .. ", " .. (seenNow or (mins < 1 and "just now" or mins .. " min ago")))
        local level, avg, n = ns.levels[e.short], score(e.short)
        local _, asked = asks(e.ad, e.want.service)
        row.info:SetText((level and "Level " .. level or "Level not seen") .. ", "
          .. (n > 0 and ("%.1f stars"):format(avg) or "no rating yet") .. (asked and ", " .. asked or ""))
        if e.want.service == 4 then
          row.info:SetText("Asks " .. ns.coins(e.ad.summon.price) .. ", " .. e.ad.summon.size .. " in group, " .. (n > 0 and ("%.1f stars"):format(avg) or "no rating yet"))
        end
        row:Show()
      else
        row:Hide()
      end
    end
    local n = math.min(#list, #rows)
    sub:SetText(n > 1 and "Hey, I found these people near you." or n == 1 and "Hey, I found this person near you."
      or "Pick water, food or a portal and press Whisper.")
    local summons = selected == 4
    head:SetText(summons and "Summons ready now" or "Selling near you")
    if summons then sub:SetText(n > 0 and "These warlocks are open, whatever zone you're in." or "Pick a place and press Whisper.") end
    empty:SetText(summons and "No warlock has a summon open right now." or "Nobody near you is offering what you're looking for right now.")
    empty:SetShown(n == 0)
    side:SetHeight(n == 0 and 140 or 94 + n * ROW_H)
    side.count = n
    return n
  end
  -- keep the panel on screen with the book: the window's clamp grows to take it in
  side:SetScript("OnShow", function(self)
    win:SetClampRectInsets(-(SIDE_W - 10), 0, 0, 0)
    self:SetAlpha(0)
    self.fade = 0
  end)
  side:SetScript("OnHide", function(self) self.manual = nil; win:SetClampRectInsets(0, 0, 0, 0) end)
  side:SetScript("OnUpdate", function(self, elapsed) -- a quick fade in
    if self.fade and self.fade < 1 then
      self.fade = math.min(1, self.fade + elapsed * 5)
      self:SetAlpha(self.fade)
    end
  end)
  local function showList() -- open the book on the map page, with the panel out
    if popup:IsShown() then status:SetText("Choose Send whisper or Skip first.") return end
    closed, side.manual = nil, true
    if not win:IsShown() then
      if InCombatLockdown() then return end
      ns.open(1)
    end
    fill()
    side:Show()
    sweep()
  end
  ns.showNearby = showList
  -- the list follows what's picked, folds away when nobody is left, and is never up together with the whisper card
  local function update(fresh)
    if popup:IsShown() then side:Hide() return end
    if fresh then closed = nil end
    if not db or closed or not win:IsShown() then return end
    if fill() > 0 then side:Show() elseif not side.manual then side:Hide() end
  end
  function ns.picked() update(true) end
  popup:HookScript("OnShow", function() side:Hide() end)
  popup:HookScript("OnHide", function() C_Timer.After(0, function() update() end) end)
  win:HookScript("OnShow", function() C_Timer.After(0, function() update() end) end)
  C_Timer.NewTicker(2, function() if book:IsVisible() then update() end end)

  local told = {} -- he speaks up once for each seller, every 10 minutes
  function quick()
    if not db or popup:IsShown() then return end
    local new
    for _, e in ipairs(nearby()) do
      if not told[e.short] or GetTime() - told[e.short] > 600 then told[e.short], new = GetTime(), true end
    end
    if side:IsShown() then fill() end
    if not new then return end
    if win:IsShown() and book:IsShown() then -- book open: the panel comes out, and says it there
      closed = nil
      fill()
      side:Show()
      return
    end
  end
  ns.quickCheck = function() C_Timer.After(0.5, quick) end -- after Whisper: someone may have offered before I clicked
end

local started
local function search(self)
  started = false
  if InCombatLockdown() then return end
  self:SetAttribute("macrotext", "")
  if coolLeft() > 0 then return end
  if selected == 4 and (tonumber(gold:GetText()) or 0) < tiers3[1][5] then
    status:SetText("Summons start at " .. tiers3[1][5] .. "g. Pick a level or raise your offer.")
    return
  end
  if not destName and selected >= 3 then
    status:SetText("Click a place on the map first.")
    return
  end
  local lane = laneFor(selected)
  stop(lane)
  lane.service, lane.dest, lane.offer = selected, destName, offerText()
  lane.stacks = selected <= 2 and ns.stacks() or nil
  -- what I'm after, so Waypoint can offer sellers near me while I wait
  lane.want = { service = selected, dest = destName, offer = lane.offer, stacks = lane.stacks, untilAt = GetTime() + 600 }
  if ns.quickCheck then ns.quickCheck() end
  pendingLane = lane
  lastSearch, started = GetTime(), true
  lane.key = coolKey()
  readyAt[lane.key], whispered[lane.key] = GetTime() + 120, nil
  gold:ClearFocus()
  silver:ClearFocus()
  -- only a summon looks in the chosen zone; water, food and ports need someone near you
  searchZone, searchService = (selected == 4 and destZone) or GetRealZoneText(), selected
  local s = services[selected]
  local query = ('z-"%s" c-"%s"'):format(searchZone, LOCALIZED_CLASS_NAMES_MALE[s.class])
  if not isRetail then
    local low = 1
    if selected == 3 then low = 40
    elseif selected == 4 then low = 21 end
    query = query .. " " .. low .. "-90"
  end
  local mine = lastSearch
  pending = mine
  lane.zone, lane.askedAt = searchZone, mine
  muteWho()
  status:SetText("Searching " .. searchZone .. "...")
  ns.chat("search")
  self:SetAttribute("macrotext", "/who " .. query)
  C_Timer.After(5, function()
    if pending == mine then
      stop(lane, "No reply from the server. Try again.")
    end
  end)
end

local function showResults()
  restoreWho()
  local lane, service = pendingLane, searchService
  if lane.service ~= service then return end
  local wanted, me = services[service].class, UnitName("player")
  local queue = {}
  lane.queue = queue
  for i = 1, C_FriendList.GetNumWhoResults() do
    local info = C_FriendList.GetWhoInfo(i)
    if info and info.fullName and info.level and info.level > 0 then ns.levels[who(info.fullName)] = info.level end
    if info and info.filename == wanted and info.area == searchZone and Ambiguate(info.fullName, "short") ~= me
      and info.fullName ~= db.last and not tried[info.fullName] then
      local tier = service <= 2 and bestTier(service, info.level)
      local minLevel = (service == 4 and 21) or (service == 3 and 40) or 1
      if info.level >= minLevel and (service > 2 or tier) and (service ~= 3 or ns.canPort(info.fullName, lane.dest))
        and (service > 2 or tier == bestTier(service, 60)) then -- only mages who can make my best water or food
        queue[#queue + 1] = { name = info.fullName, level = info.level, tier = tier }
      end
    end
  end
  local found, total = C_FriendList.GetNumWhoResults()
  if service <= 2 and (total or found) <= found and found < 50 and lane.askedAt then
    local here = {}
    for i = 1, found do
      local info = C_FriendList.GetWhoInfo(i)
      if info and info.fullName and info.area == searchZone then here[who(info.fullName)] = true end
    end
    ns.gone("MAGE", searchZone, here, lane.askedAt)
  end
  ns.addAds(queue, service, searchZone, lane.dest)
  table.sort(queue, function(a, b) -- people offering in chat first, then my water/food rank, then best rated, then people who have the addon too
    if (a.ad and 1 or 0) ~= (b.ad and 1 or 0) then return a.ad and true or false end
    if service <= 2 and a.tier ~= b.tier then return a.tier > b.tier end
    local ra, rb = score(a.name), score(b.name)
    if ra ~= rb then return ra > rb end
    local ua, ub = db.users[who(a.name)] and 1 or 0, db.users[who(b.name)] and 1 or 0
    if ua ~= ub then return ua > ub end -- they get a proper request window, so they can answer with one click
    return a.level > b.level
  end)
  if #queue == 0 then
    stop(lane, "Nobody new found in " .. searchZone
      .. (service <= 2 and " who can make level " .. (bestTier(service, 60) or 1) .. " " .. services[service].name:lower() or "") .. ".")
    ns.chat("nobody")
    return
  end
  offerNext(lane)
end

function onDeclined(from)
  for _, lane in pairs(lanes) do
    if lane.nextAt and lane.last and who(lane.last) == from then
      lane.ticker:Cancel()
      offerNext(lane)
      if cardLane == lane then status:SetText(from .. " declined. Here is the next person."); ns.chat("declined") end
    end
  end
end

function recheckCard()
  local why = cardName and popup:IsShown() and blockedReason(cardName)
  if why then
    local n, lane = cardName, cardLane
    hideCard()
    offerNext(lane)
    status:SetText(who(n) .. " " .. why .. ". Skipped.")
  end
end

-- small window that stays up between whispers while the main window is closed
do -- kept in its own block: Lua allows 200 locals per file
local wait = CreateFrame("Frame", "EarLickerWaitBox", UIParent)
wait:SetSize(318, 114)
wait:SetPoint("BOTTOM", 0, 220)
panel(wait)
wait:SetFrameStrata("HIGH")
wait:SetMovable(true)
wait:EnableMouse(true)
wait:SetClampedToScreen(true)
wait:RegisterForDrag("LeftButton")
wait:SetScript("OnDragStart", wait.StartMoving)
wait:SetScript("OnDragStop", wait.StopMovingOrSizing)
wait:Hide()
local waitTitle = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
waitTitle:SetPoint("TOPLEFT", 17, -16)
waitTitle:SetText("|cffffb84dEar Licker: waiting|r")
local waitLast = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
waitLast:SetPoint("TOPLEFT", 17, -36)
local waitNext = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
waitNext:SetPoint("TOPLEFT", 17, -53)
button(wait, "X", 24, 280, -12, function() waitDismissed = true; wait:Hide() end)
button(wait, "Open", 70, 16, -76, function() if not win:IsShown() and not InCombatLockdown() then win:Show() end end)
button(wait, "Stop", 70, 92, -76, function() stopAll("Stopped.") end)
local bars = {}
for i, class in ipairs({ "MAGE", "WARLOCK" }) do
  local b = CreateFrame("Frame", nil, book)
  b:SetSize(196, 36)
  b:SetPoint("TOPLEFT", 564 + (i - 1) * 212, -548)
  b.name = ns.text(b, 15, ns.INK); b.name:SetPoint("TOPLEFT")
  b.time = ns.text(b, 15, ns.INK); b.time:SetPoint("TOPRIGHT")
  local tray = CreateFrame("Frame", nil, b)
  tray:SetSize(196, 14)
  tray:SetPoint("TOPLEFT", 0, -20)
  ns.nine(tray, "bar", 6)
  b.fill = tray:CreateTexture(nil, "ARTWORK")
  b.fill:SetPoint("TOPLEFT", 3, -3)
  b.fill:SetHeight(8)
  if i == 1 then b.fill:SetColorTexture(0.11, 0.37, 0.62) else b.fill:SetColorTexture(0.48, 0.12, 0.75) end
  b:Hide()
  bars[class] = b
end
C_Timer.NewTicker(0.5, function()
  local lines = {}
  for _, class in ipairs({ "MAGE", "WARLOCK" }) do
    local lane = lanes[class]
    local left = lane.nextAt and lane.nextAt - GetTime()
    if left and left > 0 then
      local clock = ("%d:%02d"):format(math.floor(left / 60), math.floor(left % 60))
      lines[#lines + 1] = kinds[lane.service] .. ": " .. who(lane.last) .. ", next in " .. clock
      bars[class].name:SetText(kinds[lane.service])
      bars[class].time:SetText(clock)
      bars[class].fill:SetWidth(math.max(1, 190 * left / 120))
    end
    bars[class]:SetShown(left and left > 0 or false)
  end
  if #lines == 0 or waitDismissed or win:IsShown() then wait:Hide() return end
  waitLast:SetText(lines[1])
  waitNext:SetText(lines[2] or "")
  wait:Show()
end)
end

local kindButtons = {}
local function choose(i)
  selected = i
  refreshTiers()
  for n, b in ipairs(kindButtons) do
    b.ring:SetShown(n == i)
  end
  clearRows()
  paintDots()
  if ns.picked then ns.picked() end
end
for i, info in ipairs({ { "water", "Water" }, { "food", "Food" }, { "port", "Portal" }, { "summon", "Summon" } }) do
  local b = CreateFrame("Button", nil, book)
  b:SetSize(94, 104)
  b:SetPoint("TOPLEFT", 566 + (i - 1) * 103, -74)
  ns.put(b, "med_" .. info[1]):SetPoint("TOP")
  b.ring = ns.put(b, "med_ring", "OVERLAY")
  b.ring:SetPoint("TOP", 0, 4)
  if i == 4 then b.ring:SetVertexColor(0.5, 0.12, 0.75) else b.ring:SetVertexColor(0.1, 0.45, 0.85) end
  b.ring:SetShown(i == 1)
  local t = ns.text(b, 17, ns.INK)
  t:SetPoint("TOP", 0, -80)
  t:SetText(info[2])
  function b:Allow(on) self:SetEnabled(on); self:SetAlpha(on and 1 or 0.4) end
  b:SetScript("OnClick", function() choose(i); ns.chat(info[1]) end)
  kindButtons[i] = b
end
portButton, summonButton = kindButtons[3], kindButtons[4]
-- picking a place means I want to go there: a mage port for a city, a warlock summon for the rest
-- (for a summon to a city, click Summon after picking it)
function portButton.auto()
  if selected == (destCity and 3 or 4) then return end
  if not destCity then choose(4)
  elseif (lanes.MAGE.service or 3) == 3 then choose(3)
  else -- a port would cancel the water or food I'm still waiting for
    status:SetText("Still waiting on a mage for " .. kinds[lanes.MAGE.service]:lower() .. ". Click Portal if you want to go to " .. destName .. " instead.")
  end
end

-- Sleeping Bag quest chain: pick a step and ask a warlock for a summon there
do -- kept in its own block: Lua allows 200 locals per file
local picker = CreateFrame("Frame", nil, book)
picker:SetPoint("TOPLEFT", 44, -94)
picker:SetSize(428, 480)
ns.nine(picker, "sheet", 10)
picker:SetFrameLevel(book:GetFrameLevel() + 60)
picker:EnableMouse(true)
picker:Hide()
win:HookScript("OnHide", function() picker:Hide() end)
local head = ns.text(picker, 26, ns.RED, true)
head:SetPoint("TOPLEFT", 20, -18)
head:SetText("Sleeping Bag summons")
local sub = ns.text(picker, 15, ns.INK)
sub:SetPoint("TOPLEFT", 20, -52)
sub:SetWidth(388)
sub:SetText("Where do you want to be summoned? The quest chain starts at level 14.")
local bagSteps = {
  { "Westfall", "Alexston Farmstead", "start", "Alliance" },
  { "The Barrens", "the burnt tower south of Camp Taurajo", "start", "Horde" },
  { "Stonetalon Mountains", "the abandoned camp", "Pocket Litter" },
  { "Stonetalon Mountains", "the mound of dirt north of the camp", "Scramble" },
  { "Loch Modan", "Stonewrought Dam", "Wet Job" },
  { "Hillsbrad Foothills", "Thoradin's Wall", "final step" },
}
local bagBuilt
picker:SetScript("OnShow", function() -- built on first open, when your faction is known
  if bagBuilt then return end
  bagBuilt = true
  local other = ({ Alliance = "Horde", Horde = "Alliance" })[UnitFactionGroup("player")]
  local n = 0
  for _, step in ipairs(bagSteps) do
    if not step[4] or step[4] ~= other then -- skip the other faction's start
      n = n + 1
      ns.button(picker, ("%d.  %s (%s)\n%s"):format(n, step[1], step[3], step[2]), 388, 54, 20, -98 - (n - 1) * 60, function()
        setDest("the Sleeping Bag spot at " .. step[2], step[1])
        choose(4)
        picker:Hide()
        status:SetText("Chosen: " .. step[2] .. ". Click Whisper to ask a warlock for a summon.")
      end, "lite", 15)
    end
  end
  ns.button(picker, "Back to map", 160, 42, 20, -106 - n * 60, function() picker:Hide() end, "btn", 16)
end)
ns.button(book, ns.icon("bag", 28) .. " Sleeping Bag", 154, 44, 304, -580, function() picker:SetShown(not picker:IsShown()) end, "lite", 15)
end

-- a reload or logging out doesn't reset anything: the whisper timer, the 10 minute breaks and the request go on
function ns.saveTimers()
  local now, t = GetTime(), { at = time(), me = UnitName("player"), ready = {}, asked = {}, lanes = {}, silent = {} }
  for name in pairs(ns.silent) do t.silent[name] = "waiting" end -- so a reload doesn't leave their tabs open
  for key, at in pairs(readyAt) do
    local left = at - now
    -- nothing sent and nobody on screen: only a short wait
    if not whispered[key] and not (cardLane and cardLane.key == key) then left = math.min(left, 10) end
    if left > 0 then t.ready[key] = { at = t.at + left, sent = whispered[key] } end
  end
  for name in pairs(asked) do
    if timesAsked(name) > 0 then t.asked[name] = asked[name] end
  end
  for class, lane in pairs(lanes) do
    local onCard = cardLane == lane
    if lane.service and (lane.nextAt or onCard or lane.ticker) then
      if onCard then table.insert(lane.queue, 1, lane.card) end -- the person on screen comes back first
      t.lanes[class] = { service = lane.service, zone = lane.zone, dest = lane.dest, offer = lane.offer, stacks = lane.stacks, key = lane.key, last = lane.last,
        asked = lane.asked, queue = lane.queue, at = t.at + (lane.nextAt and lane.nextAt - now or 0), choosing = not lane.nextAt or nil }
      t.selected, t.dest, t.zone = selected, destName, destZone
    end
  end
  db.timers = t
end
function ns.loadTimers()
  local t = db.timers
  db.timers = nil
  if not t then return end
  local now = GetTime()
  if time() - t.at < 600 and t.me == UnitName("player") then
    for name, state in pairs(t.silent or {}) do ns.silent[name] = state end
  end
  for key, r in pairs(t.ready) do
    local left = math.min(r.at - time(), 120) -- in case the computer's clock was changed
    if left > 0 then readyAt[key], whispered[key] = now + left, r.sent end
  end
  for name, list in pairs(t.asked) do
    for _, entry in ipairs(list) do entry.at = math.min(entry.at, time()) end
    asked[name] = list
  end
  if t.me ~= UnitName("player") or not next(t.lanes) then return end -- another character starts its own request
  local live
  for _, saved in pairs(t.lanes) do if saved.at - time() > -60 then live = true end end
  if not live then return end -- away for longer: that request is over
  if t.dest then setDest(t.dest, t.zone) end
  if t.selected then choose(t.selected) end
  for class, saved in pairs(t.lanes) do
    local left = math.min(saved.at - time(), 120)
    if left > -60 then
      local lane = lanes[class]
      for _, k in ipairs({ "service", "dest", "offer", "key", "last", "asked", "queue", "zone" }) do lane[k] = saved[k] end
      for name in pairs(lane.asked) do tried[name] = true end
      left = saved.choosing and 2 or math.max(left, 5) -- choosing: their card was open, so show it again
      lane.ticker = C_Timer.NewTimer(left, function() offerNext(lane) end)
      if not saved.choosing then
        lane.nextAt = now + left
        status:SetText("Whispered " .. who(lane.last) .. ". Next person shows when the timer runs out, unless they reply.")
      end
    end
  end
end

whisperButton = CreateFrame("Button", "EarLickerWhisperButton", book, "SecureActionButtonTemplate")
ns.dress(whisperButton, "btn", 20)
whisperButton:SetSize(314, 46)
whisperButton:SetPoint("TOPLEFT", 564, -452)
whisperButton:SetText("Whisper")
whisperButton:RegisterForClicks("LeftButtonUp")
whisperButton:SetAttribute("type", "macro")
whisperButton:SetAttribute("useOnKeyDown", false)
whisperButton:SetScript("PreClick", search)
whisperButton:SetScript("PostClick", function() if started then started = false; paintWhisper() end end)
ns.button(book, "Stop", 84, 46, 888, -452, function() stopAll("Stopped.") end, "btn", 18)

-- Waypoint the fox helps with portals: he chats about what I'm doing. Clicking him does nothing
do
  local fox = CreateFrame("Button", nil, book)
  fox:SetSize(76, 76)
  fox:SetFrameLevel(book:GetFrameLevel() + 20)
  local pet = ns.map(fox:CreateTexture(nil, "OVERLAY"), "Mascots")
  pet:SetAllPoints()
  ns.outfit(pet, "cave")
  -- what he says is written straight onto the page, beside him
  local words = ns.text(fox, 16, ns.BROWN)
  words:Hide()

  -- he stands at the foot of the right page, under whichever of water, food, portal or summon is picked
  -- while the rating stars are up he steps aside, above them, so they're never covered
  local x, shown = 571, nil
  local function stand(at, hop)
    fox:ClearAllPoints()
    fox:SetPoint("TOPLEFT", book, "TOPLEFT", at, (stars[1]:IsShown() and -515 or -572) + (hop or 0))
  end
  local function write(column) -- on whichever side of him has more room
    words:ClearAllPoints()
    if stars[1]:IsShown() then
      words:SetPoint("LEFT", book, "TOPLEFT", 564, -567)
      words:SetWidth(306)
      words:SetJustifyH("RIGHT")
      return
    end
    local left = column <= 2 and 571 + (column - 1) * 103 + 82 or 564
    local right = column <= 2 and 972 or 571 + (column - 1) * 103 - 6
    words:SetPoint("LEFT", book, "TOPLEFT", left, -610)
    words:SetWidth(right - left)
    words:SetJustifyH(column <= 2 and "LEFT" or "RIGHT")
  end
  stand(x)
  write(1)
  CreateFrame("Frame", nil, book):SetScript("OnUpdate", function(_, elapsed)
    local rating = stars[1]:IsShown()
    fox:SetShown(not (rating and (lanes.MAGE.nextAt or lanes.WARLOCK.nextAt))) -- no room beside stars and timers both
    local goal = rating and 884 or 571 + (selected - 1) * 103
    local place = rating and 0 or selected
    if shown ~= place then shown = place; write(selected); stand(x) end
    if x == goal then return end
    local step = (elapsed or 1) * 700
    x = goal > x and math.min(goal, x + step) or math.max(goal, x - step)
    stand(x, x ~= goal and math.abs(math.sin(x / 33)) * 14 or 0)
  end)

  local lines = {
    morning = { "Good morning, %s! Where to?", "Rise and shine, %s! Portal time?", "Morning, %s! I saved you a shortcut." },
    afternoon = { "Good afternoon, %s! Where to?", "Hi %s! Let's skip the long walk.", "%s! Ready when you are." },
    evening = { "Good evening, %s! Where to?", "Evening, %s! Let's get you there.", "Welcome back, %s! Need a lift?" },
    night = { "Good to see you, %s! Where to?", "Late one, %s? I'll light the way.", "The stars are out, %s. Where to?" },
    water = { "Thirsty? A mage can fix that.", "Water run! Stay hydrated." },
    food = { "Snack time! Let's find a mage.", "Fresh bread sounds good to me." },
    port = { "A portal! Pick a city on the map.", "Portals are my favourite." },
    summon = { "A summon! Pick a spot on the map.", "Why walk? A warlock can pull you there." },
    city = { "%s it is! A mage can open the way.", "Off to %s. Mind the portal!" },
    place = { "%s? A warlock can summon you there.", "Off to %s. I'll light the way." },
    search = { "Sniffing around for someone...", "Hang on, I'm looking!", "Let me shine my lantern around..." },
    found = { "Found someone! Want to ask them?", "Got one! Have a look." },
    sent = { "Sent! Fingers crossed. Paws, too.", "Whisper's on its way!" },
    nobody = { "No one around right now. Try again soon.", "I looked everywhere. Nobody yet!" },
    rated = { "Rating sent! Thanks for helping out.", "Sent your stars. That helps everyone!" },
    comment = { "Comment saved and sent. Thank you!", "Noted! Others will see your comment." },
    thanks = { "Thank-you sent. Good manners!", "I passed along your thanks." },
    declined = { "They passed. Let's try the next one.", "No luck there. On to the next!" },
    checking = { "Checking if they're still available...", "One sec, let me sniff them out!" },
    left = { "Aw, they're not available any more.", "Oh! They've scampered off." },
    stats = { "Your stars help everyone!", "Look at all those trips!", "Good reviews make good neighbours." },
    shop = { "Open for business!", "Fresh water, warm bread, step right up!" },
    posted = { "The word is out!", "That ought to bring them in." },
    yell = { "Help is on the way, I hope!", "I shouted for clickers. Fingers crossed!" },
  }
  local magic = { -- his own lines on the enchanting page
    sparkle = { "Looking for some sparkle, %s?", "Ooh, magic! Who'll enchant you, %s?", "%s, let's make your gear glow!",
      "I smell arcane dust. Enchant time!" },
    list = { "So many enchants! Pick one.", "Ooh, that's a fine spellbook.", "Which glow suits you?" },
    open = { "Your enchanting table is open!", "Sparkles at the ready!" },
    sent = { "Sent! May your weapon glow soon.", "Your wish is on its way. Sparkle!" },
    checking = { "Checking if they're still available...", "Let me peek in my crystal ball!" },
    left = { "Poof! They're not available any more.", "Aw, that one vanished." },
    rated = { "Stars for the enchanter. Magical!", "Your review is sealed with a spell." },
    comment = { "Written in glowing ink. Thank you!", "Noted in the spellbook!" },
    thanks = { "Thanks sent with a little sparkle.", "Good manners are their own magic." },
  }
  local locks = { -- and on the lockpicking page
    sneak = { "Stuck box, %s? Let's find a rogue.", "Ooh, what's inside, %s?", "%s, I've been practising. Click!",
      "Locks don't stand a chance today." },
    box = { "That one? Easy does it.", "Let's see who can crack it.", "I can hear the tumblers already." },
    open = { "Picks at the ready!", "Your lock shop is open!" },
    sent = { "Sent! Keep that box handy.", "Your message slipped through." },
    checking = { "Checking if they're still available...", "Shh, I'm sneaking a peek!" },
    left = { "Aw, they've slipped away.", "Not available any more. Sneaky!" },
    rated = { "Stars for the rogue. Smooth!", "Review locked in." },
    comment = { "Noted. My lips are locked. Others can read it!", "Written down, safe and sound." },
    thanks = { "Thanks sent. Click!", "Good manners open any door." },
  }
  local last = {}
  -- say one of the lines for this moment, not the same one twice in a row
  function ns.chat(what, name)
    for _, other in ipairs({ ns.enchantFox, ns.pickFox, ns.statsFox }) do -- he's on another page: say it there
      if other and other:IsVisible() then
        local set
        if other == ns.enchantFox then set = magic[what] elseif other == ns.pickFox then set = locks[what] else set = lines[what] end
        if set and ns.holiday() and (what == "sparkle" or what == "sneak" or what == "stats") and math.random(2) == 1 then
          other:SetText(ns.holidayLine(name or UnitName("player"))) return
        end
        if set then other:SetText(set[math.random(#set)]:format(name or UnitName("player"))) return end
      end -- nothing to say there (the page is just closing): try the next one
    end
    if ns.pickFox and ns.pickFox:IsVisible() and not fox:IsVisible() then return end
    if not fox:IsVisible() or not lines[what] then -- rated or thanked from a pop-up, with the book shut: he says it in chat
      if what == "rated" or what == "thanks" then print("|cffffcc66Waypoint:|r " .. lines[what][math.random(#lines[what])]) end
      return
    end
    local set = lines[what]
    local i = math.random(#set)
    if i == last[what] then i = i % #set + 1 end
    last[what] = i
    write(selected)
    words:SetText(set[i]:format(name or ""))
    words:Show()
  end
  -- greet on the first frame the book page is really on screen, once each time the window is opened
  local greeted
  win:HookScript("OnHide", function() greeted = nil; words:Hide() end)
  CreateFrame("Frame", nil, book):SetScript("OnUpdate", function()
    if greeted or not fox:IsVisible() then return end
    greeted = true
    if ns.holiday() then -- a holiday wish instead of the time of day
      write(selected)
      words:SetText(ns.holidayLine((UnitName("player"))))
      words:Show()
      return
    end
    local hour = tonumber(date("%H"))
    local part = (hour < 5 or hour >= 22) and "night" or hour < 12 and "morning" or hour < 17 and "afternoon" or "evening"
    ns.chat(part, (UnitName("player")))
  end)

  fox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Waypoint")
    GameTooltip:Show()
  end)
  fox:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Minimap button
local mini = CreateFrame("Button", "EarLickerMinimapButton", Minimap)
mini:SetSize(32, 32)
mini:SetFrameStrata("MEDIUM")
mini:SetFrameLevel(8)
ns.put(mini, "mini", "ARTWORK", 34):SetPoint("CENTER")
mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local function place()
  local a, r = math.rad(db.angle), Minimap:GetWidth() / 2 + 6
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local stats = CreateFrame("Frame", nil, win)
stats:SetSize(940, 704)
stats:SetPoint("CENTER")
stats:SetFrameLevel(win:GetFrameLevel() + 50)
stats:EnableMouse(true)
stats:RegisterForDrag("LeftButton")
stats:SetScript("OnDragStart", function() win:StartMoving() end)
stats:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
stats:Hide()
ns.put(stats, "Frame", "BACKGROUND"):SetPoint("TOPLEFT")
do
  ns.button(stats, "X", 40, 40, 854, -38, function() win:Hide() end, "btn", 17)
end
do -- Waypoint keeps an eye on this page too
  local face = ns.map(stats:CreateTexture(nil, "OVERLAY"), "Mascots")
  face:SetSize(72, 72)
  ns.outfit(face, "cave")
  face:SetPoint("TOPLEFT", 36, -12)
  local words = ns.text(stats, 12, ns.GOLD)
  words:SetPoint("LEFT", face, "RIGHT", 4, -2)
  words:SetWidth(138)
  ns.statsFox = words
end
do -- the stats page, settings, bookmarks and slash commands: their own block, so the file stays under Lua's 200-local limit
local cards = {}
for i, info in ipairs({ { "sq_port", "Rides taken" }, { "sq_water", "Water" }, { "sq_food", "Food" }, { "sq_star", "Rated me" } }) do
  local c = CreateFrame("Frame", nil, stats)
  c:SetSize(207, 76)
  c:SetPoint("TOPLEFT", 38 + (i - 1) * 219, -90)
  ns.nine(c, "box", 8)
  ns.put(c, info[1]):SetPoint("LEFT", 14, 0)
  c.big = ns.text(c, 26, ns.GOLD); c.big:SetPoint("TOPLEFT", 74, -14)
  local t = ns.text(c, 14, { 0.9, 0.8, 0.6 }); t:SetPoint("TOPLEFT", 74, -46); t:SetText(info[2])
  cards[i] = c
end
-- three sheets of parchment; each holds a heading and lines with something on the left and right
local sheets = {}
local function sheetList(f, title, y)
  local h = ns.text(f, 21, ns.RED, true); h:SetPoint("TOPLEFT", 18, y); h:SetText(title)
  local rule = f:CreateTexture(nil, "ARTWORK")
  rule:SetColorTexture(0.54, 0.4, 0.19); rule:SetHeight(1)
  rule:SetPoint("TOPLEFT", 18, y - 26); rule:SetPoint("TOPRIGHT", -18, y - 26)
  local lines = {}
  return function(rows) -- row = { left text, right text }, { left text, stars = n, take = function } or { left text, rate = function }
    for i = 1, math.max(#rows, #lines) do
      local line, row = lines[i], rows[i]
      if not line then
        line = CreateFrame("Frame", nil, f)
        line:SetHeight(22)
        line:SetPoint("TOPLEFT", 18, y - 32 - (i - 1) * 22)
        line:SetPoint("TOPRIGHT", -18, y - 32 - (i - 1) * 22)
        line.l = ns.text(line, 14, ns.INK); line.l:SetPoint("LEFT")
        line.r = ns.text(line, 14, ns.BROWN); line.r:SetPoint("RIGHT")
        line.stars = {}
        for n = 1, 5 do
          line.stars[n] = ns.put(line, "star_off", "ARTWORK", 14)
          line.stars[n]:SetPoint("RIGHT", (n - 5) * 15 - 24, 0)
        end
        line.take = ns.button(line, "X", 21, 21, 0, 0, function(self)
          if self.sure then line.onTake() return end
          self.sure = true -- a second click, so a slip of the mouse doesn't lose a real rating
          self:SetText("Sure?")
          self:SetWidth(60)
          for _, star in ipairs(line.stars) do star:Hide() end
        end, "btn", 12)
        line.take:ClearAllPoints()
        line.take:SetPoint("RIGHT", 2, 0)
        line.take:SetScript("OnEnter", function(self)
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetText("Take back this rating")
          GameTooltip:AddLine("Removes your stars and your comment, and takes the service off your count.", 1, 1, 1, true)
          GameTooltip:Show()
        end)
        line.take:SetScript("OnLeave", function(self) -- changed my mind
          GameTooltip:Hide()
          if not self.sure then return end
          self.sure = nil
          self:SetText("X")
          self:SetWidth(21)
          for _, star in ipairs(line.stars) do star:Show() end
        end)
        line.rate = ns.button(line, "Rate", 54, 21, 0, 0, function() line.onRate() end, "btn", 13)
        line.rate:ClearAllPoints()
        line.rate:SetPoint("RIGHT", 2, 0)
        lines[i] = line
      end
      line:SetShown(row ~= nil)
      if row then
        line.l:SetText(row[1]); line.r:SetText(row[2] or "")
        line.onRate = row.rate
        line.rate:SetShown(row.rate ~= nil)
        line.onTake, line.take.sure = row.take, nil
        line.take:SetText("X")
        line.take:SetWidth(21)
        line.take:SetShown(row.take ~= nil)
        for n, star in ipairs(line.stars) do
          star:SetShown(row.stars ~= nil)
          if row.stars then ns.art(star, n <= row.stars and "star_on" or "star_off") end
        end
      end
    end
  end
end
for i = 1, 3 do
  sheets[i] = CreateFrame("Frame", nil, stats)
  ns.nine(sheets[i], "sheet", 10)
end
sheets.recent = sheetList(sheets[1], "Recent services", -16)
sheets.rated = sheetList(sheets[2], "People I've rated", -16)
sheets.customers = sheetList(sheets[3], "Customers I rated", -16)
sheets.comments = sheetList(sheets[3], "Comments I left", -158)
sheets.from, sheets.pages = { h = 0, c = 0 }, {} -- mouse wheel: how far down each list of ratings is
for role, info in pairs({ h = { 2, -20 }, c = { 3, -20 } }) do
  local t = ns.text(sheets[info[1]], 12, ns.BROWN)
  t:SetPoint("TOPRIGHT", -18, info[2])
  sheets.pages[role] = t
  sheets[info[1]]:EnableMouseWheel(true)
  sheets[info[1]]:SetScript("OnMouseWheel", function(_, delta)
    sheets.from[role] = math.max(0, sheets.from[role] - delta)
    sheets.fill()
  end)
end

local fillStats
local settings = CreateFrame("Frame", nil, stats)
settings:SetSize(864, 170)
settings:SetPoint("TOPLEFT", 38, -490)
ns.nine(settings, "box", 8)
do
  local t = ns.text(settings, 22, ns.GOLD, true); t:SetPoint("TOPLEFT", 18, -12); t:SetText("Settings")
end
local function tellState() -- so the next ping to anyone carries the new status
  wipe(sentTo)
  for peer, seen in pairs(peers) do
    if GetTime() - seen < WINDOW then ping(peer) end
  end
end
ns.tellState = tellState
-- one switch: off means no requests and no whispers from Ear Licker users
local serviceButton = ns.check(settings, "Taking requests", "Off means nobody can whisper you through the addon.", 18, -46, function(self)
  db.outOfService = not db.outOfService or nil
  self:Tick(not db.outOfService)
  tellState()
end)
local trackButton = ns.check(settings, "Tracker", "An arrow to who you're meeting.", 18, -96, function(self)
  db.noTracker = not db.noTracker or nil
  self:Tick(not db.noTracker)
end)
ns.tradeButton = ns.check(settings, "Open trade for me", "When you reach the mage you asked.", 450, -46, function(self)
  db.noTrade = not db.noTrade or nil
  self:Tick(not db.noTrade)
end)
ns.pathButton = ns.button(settings, "", 128, 28, 300, -102, function(self)
  db.noPath = not db.noPath or nil
  self:SetText(db.noPath and "Path: OFF" or "Path: ON")
end, "btn", 14)
ns.tradeButton:SetWidth(370)
serviceButton:SetWidth(410); trackButton:SetWidth(275) -- stop short of the right-hand column
local dungeonButton = ns.check(settings, "Dungeon pop-ups", "Food, water, portals and summons from your group.", 450, -100, function(self)
  db.noDungeon = not db.noDungeon or nil
  self:Tick(not db.noDungeon)
end)
ns.button(settings, "Auto Invite", 196, 32, 242, -8, function() ns.invitePanel() end, "btn", 15)
-- mages and warlocks only
local clearButton = ns.button(settings, "Clear my comments", 196, 32, 650, -8, function()
  for _, targets in pairs(db.notes) do
    for _, raters in pairs(targets) do raters.me = nil end
  end
  fillStats()
end, "btn", 15)
local helpButton -- warlocks only
local function helpCooldown(left)
  helpButton:SetEnabled(left <= 0)
  helpButton:SetText(left > 0 and ("Called (" .. left .. "s)") or "Call for portal help")
  if left > 0 then C_Timer.After(1, function() helpCooldown(left - 1) end) end
end
helpButton = ns.button(settings, "Call for portal help", 196, 32, 446, -8, function()
  local spot, zone = GetSubZoneText(), GetRealZoneText()
  local place = (spot and spot ~= "" and spot ~= zone) and (spot .. ", " .. zone) or zone
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  send("Hey, could anyone nearby help me click a summoning portal? I'm at " .. place .. ". Whisper me for an invite. Thanks :)", "YELL")
  if ns.chat then ns.chat("yell") end
  helpCooldown(60)
end, "btn", 15)
helpButton:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText("Call for portal help")
  GameTooltip:AddLine("Yells to players nearby, asking for people to click your summoning portal.", 1, 1, 1, true)
  GameTooltip:Show()
end)
helpButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- a rating given by accident: gone here, off the count, and other players' addons are told to drop it
function sheets.takeBack(role, name)
  local mine = role == "c" and db.custRatings or db.ratings
  if not mine[name] then return end
  mine[name] = nil
  db.taken[role][name] = time()
  clearNote(role, name)
  local job = (role == "c" and db.requested or db.served)[name]
  if job then job.rated, job.done = true, true end -- don't ask about it again
  if role == "h" then
    local when
    for i = #db.history, 1, -1 do -- newest first in the list; one rating can cover water and a portal
      if db.history[i].name == name and (not when or db.history[i].when > when) then when = db.history[i].when end
    end
    for i = #db.history, 1, -1 do
      if db.history[i].name == name and db.history[i].when == when then table.remove(db.history, i) end
    end
    if db.rate == name then db.jobDone = nil setRate(nil) end
  end
  sheets.telling = (sheets.telling or 0) + 1
  local turn = sheets.telling
  C_Timer.After(5, function() if turn == sheets.telling then tellState() end end) -- once, after the last one
  sheets.fill()
end

local function cut(text, n) return #text > n and text:sub(1, n - 2) .. ".." or text end
function fillStats()
  serviceButton:Tick(not db.outOfService)
  trackButton:Tick(not db.noTracker)
  ns.tradeButton:Tick(not db.noTrade)
  ns.pathButton:SetText(db.noPath and "Path: OFF" or "Path: ON")
  local _, class = UnitClass("player")
  local helper = class == "MAGE" or class == "WARLOCK"
  serviceButton:SetShown(helper)
  clearButton:SetShown(helper)
  helpButton:SetShown(class == "WARLOCK")
  dungeonButton:Tick(not db.noDungeon)
  -- two columns of switches; the mage and warlock buttons sit up beside the heading
  serviceButton:SetPoint("TOPLEFT", 18, -52)
  trackButton:SetPoint("TOPLEFT", 18, helper and -106 or -52)
  ns.tradeButton:SetPoint("TOPLEFT", 450, -52)
  dungeonButton:SetPoint("TOPLEFT", 450, -106)
  sheets[3]:SetShown(helper)
  for i = 1, 3 do
    sheets[i]:SetSize(helper and 280 or 426, 294)
    sheets[i]:SetPoint("TOPLEFT", 38 + (i - 1) * (helper and 292 or 438), -181)
  end
  local count = {}
  for _, h in ipairs(db.history) do count[h.kind] = (count[h.kind] or 0) + 1 end
  local total, votes = 0, 0 -- shown from 3 ratings up, so a single person's rating never stands out
  for _, tbl in ipairs({ db.heard["@"] or {}, db.heardCust["@"] or {} }) do
    for _, n in pairs(tbl) do total, votes = total + n, votes + 1 end
  end
  cards[1].big:SetText((count["Mage port"] or 0) + (count["Warlock summon"] or 0))
  cards[2].big:SetText(count.Water or 0)
  cards[3].big:SetText(count.Food or 0)
  cards[4].big:SetText(votes >= 3 and math.floor(total / votes + 0.5) or "-")
  local short = { ["Mage port"] = "Portal", ["Warlock summon"] = "Summon" }
  -- the last day's services without stars yet, newest first, so a missed pop-up can be made up for
  local function unrated(list, most, line)
    local found, out = {}, {}
    for name, job in pairs(list) do
      if (job.met or job.done) and not job.grouped and not job.counted and not job.rated and time() - job.at < 86400 then
        found[#found + 1] = { name = name, job = job }
      end
    end
    table.sort(found, function(a, b)
      if a.job.at ~= b.job.at then return a.job.at > b.job.at end
      return a.name < b.name
    end)
    for i = 1, math.min(most, #found) do out[i] = line(found[i].name, found[i].job) end
    return out
  end
  local rows = unrated(db.served, 4, function(name, job)
    return { cut((short[job.kind] or job.kind) .. ", " .. name, helper and 24 or 40), rate = function()
      job.done = true -- so the pop-up doesn't ask a second time
      setRate(name)
      showRatePop(name, "helper", nil, true)
    end }
  end)
  for i = 1, math.min(10 - #rows, #db.history) do
    local h = db.history[i]
    rows[#rows + 1] = { cut((short[h.kind] or h.kind) .. ", " .. h.name, helper and 26 or 44), date("%b %d", h.when) }
  end
  if #rows == 0 then rows[1] = { "Nothing yet." } end
  sheets.recent(rows)
  local function byDate(ratings, most, role) -- newest first
    local list, out = {}, {}
    for name, r in pairs(ratings) do list[#list + 1] = { name, r.stars, r.when or 0 } end
    table.sort(list, function(a, b)
      if a[3] ~= b[3] then return a[3] > b[3] end
      return a[1] < b[1]
    end)
    local from = math.max(0, math.min(sheets.from[role], #list - most))
    sheets.from[role] = from
    for i = 1, math.min(most, #list) do
      local name = list[from + i][1]
      out[i] = { cut(name, helper and 17 or 34), stars = list[from + i][2], take = function() sheets.takeBack(role, name) end }
    end
    sheets.pages[role]:SetText(#list > most and ("%d-%d of %d"):format(from + 1, from + most, #list) or "")
    if #out == 0 then out[1] = { "None yet." } end
    return out
  end
  sheets.rated(byDate(db.ratings, 10, "h"))
  for name, job in pairs(db.requested) do -- rated before the add-on kept track of it here
    local r = db.custRatings[name]
    if r and (r.when or 0) >= job.at then job.rated = true end
  end
  local buyers = unrated(helper and db.requested or {}, 2, function(name, job)
    return { cut(name, 24), rate = function()
      job.done = true
      showRatePop(name, "customer", job.raw, true)
    end }
  end)
  for _, row in ipairs(byDate(db.custRatings, 4 - #buyers, "c")) do
    if row.stars or #buyers == 0 then buyers[#buyers + 1] = row end
  end
  sheets.customers(buyers)
  local mine = {}
  for _, role in ipairs({ "h", "c" }) do
    for target, raters in pairs(db.notes[role]) do
      if raters.me then mine[#mine + 1] = { cut(target .. ': "' .. raters.me.text .. '"', 34), "", raters.me.at or 0 } end
    end
  end
  table.sort(mine, function(a, b) return a[3] > b[3] end)
  while #mine > 4 do table.remove(mine) end
  if #mine == 0 then mine[1] = { "None yet." } end
  sheets.comments(mine)
  ns.enchantStats(helper) -- swaps the page over if the Enchanters side is showing
end

sheets.fill = fillStats
ns.rateUI = { db = function() return db end, stats = stats, cards = cards, sheets = sheets, list = sheetList, ratePop = ratePop,
  show = showRatePop, comment = openComment, clearNote = clearNote, notes = commentsFor, tell = tellState,
  clearButton = clearButton, helpButton = helpButton }
ratePop:SetScript("OnHide", function() if stats:IsShown() then fillStats() end end)

local function showPage(i)
  book:SetShown(i == 1)
  stats:SetShown(i == 2)
  if ns.enchantPage then ns.enchantPage(i) end
  if ns.pickPage then ns.pickPage(i) end
  if i == 2 then fillStats() end
end
do -- bookmarks on the book, tabs on the right side of the board
  local function mark(parent, text, on, w, h, x, y, page, isTab)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b:SetPoint("TOPLEFT", x, y)
    local hue, state = (page == 3 or page == 4) and "_p" or "", on and "_on" or "_off" -- enchanting is purple
    if isTab then
      ns.nine(b, "tab" .. hue .. state, 10):Set("tab" .. hue .. state, true)
      if page == 4 then ns.brass(b) elseif page == 2 then ns.brass(b, 0.45, 0.9, 0.42) elseif page == 5 then ns.brass(b, 0.4, 0.68, 1) end
    else
      local t = ns.art(b:CreateTexture(nil, "BACKGROUND"), "rib" .. hue .. state)
      t:SetAllPoints()
      if page == 4 then ns.tint(t) elseif page == 2 then ns.tint(t, 0.45, 0.9, 0.42) elseif page == 5 then ns.tint(t, 0.4, 0.68, 1) end -- lockpicking is brass, ratings green, shifts blue
    end
    local f = ns.text(b, isTab and 16 or 15, on and ns.GOLD or ns.CREAM)
    f:SetPoint("CENTER", isTab and 2 or -6, 0)
    f:SetJustifyH("CENTER")
    f:SetText(text)
    b:SetScript("OnClick", function()
      if page == 5 then ns.shiftToggle() return end -- a card of its own, over whichever page is open
      showPage(page)
      local look = page == 3 and ns.lookUpEnchant or page == 4 and ns.lookUpPick
      if look then look() end
    end)
    if page == 3 or page == 4 then ns.whoClick(b) end -- opening those pages looks one person up
    return b
  end
  ns.mark, ns.win, ns.book, ns.stats = mark, win, book, stats -- for Enchant.lua
  mark(book, "Map", true, 84, 50, 996, -124, 1)
  mark(book, "Ratings/\nSettings", false, 84, 60, 996, -336, 2)
  mark(stats, "Map", false, 104, 50, 932, -126, 1, true)
  mark(stats, "Ratings/\nSettings", true, 104, 60, 932, -338, 2, true)
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local version = "v" .. (getMeta and getMeta("EarLicker", "Version") or "?")
  local v = ns.text(book, 13, ns.BROWN); v:SetPoint("TOPLEFT", 62, -630); v:SetText(version)
  v = ns.text(stats, 13, { 0.85, 0.75, 0.56 }); v:SetPoint("BOTTOMRIGHT", -46, 28); v:SetText(version)
end

ns.showPage = showPage
function ns.open(page) win:Show(); refreshTiers(); openWorld(); showPage(page); ns.welcome(win) end -- prices follow my level
local function toggle()
  if InCombatLockdown() then print("Ear Licker Services: can't open or close during combat.") return end
  if win:IsShown() then win:Hide() else ns.open(1) end
end
mini:SetScript("OnClick", toggle)
mini:RegisterForDrag("LeftButton")
mini:SetScript("OnDragStart", function(self)
  self:SetScript("OnUpdate", function()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    db.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    place()
  end)
end)
mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

SLASH_EARLICKER1 = "/earlicker"
SlashCmdList.EARLICKER = function(text)
  text = strtrim(text or ""):lower()
  if text == "welcome" and not InCombatLockdown() then
    db.welcomed = nil
    if win:IsShown() then ns.welcome(win) else toggle() end
    return
  end
  if text == "tabs" then return ns.tabReport() end
  if text == "summon" then return ns.summonReport() end
  if text == "nearby" then return ns.showNearby() end
  if text == "invite" then return ns.invitePanel() end
  if text ~= "portal" then return toggle() end
  if not ns.offerPortal() then print("|cffffb84dEar Licker Services:|r there's no mage in your group who can open a city portal.") end
end
end -- stats page block

-- for Dungeon.lua
ns.core = {
  who = who, score = score, partyHas = partyHas, noteAsked = noteAsked, bestTier = bestTier, jobDone = jobDone,
  checkGroup = function() checkGroup() end, entrances = { dungeons, raids },
}

win:RegisterEvent("ADDON_LOADED")
win:RegisterEvent("WHO_LIST_UPDATE")
win:RegisterEvent("PLAYER_LOGOUT")
win:RegisterEvent("PLAYER_ENTERING_WORLD")
win:RegisterEvent("CHAT_MSG_WHISPER")
win:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
win:RegisterEvent("GROUP_ROSTER_UPDATE")
win:SetScript("OnEvent", function(_, event, name, sender)
  if event == "PLAYER_REGEN_DISABLED" then
    ns.combatClose = true
    win:Hide()
    ns.combatClose = nil
  elseif event == "ADDON_LOADED" and name == "EarLicker" then
    EarLickerDB = EarLickerDB or {}
    db = EarLickerDB
    db.ratings, db.heard, db.users = db.ratings or {}, db.heard or {}, db.users or {}
    db.history, db.off = db.history or {}, db.off or {}
    db.helpers, db.served = db.helpers or {}, db.served or {}
    db.requested, db.custRatings = db.requested or {}, db.custRatings or {}
    db.heardCust, db.notes = db.heardCust or {}, db.notes or {}
    db.amounts, db.prices, db.sources = db.amounts or {}, db.prices or {}, db.sources or {}
    db.taken = db.taken or { h = {}, c = {} } -- ratings I took back, so others drop them when we meet
    db.taken.e, db.taken.k = db.taken.e or {}, db.taken.k or {}
    db.enchCust, db.heardEnchCust, db.enchBuyers = db.enchCust or {}, db.heardEnchCust or {}, db.enchBuyers or {}
    db.enchRatings, db.heardEnch = db.enchRatings or {}, db.heardEnch or {} -- enchanters: all kept apart
    db.enchServed, db.enchHistory = db.enchServed or {}, db.enchHistory or {}
    db.taken.p, db.taken.q = db.taken.p or {}, db.taken.q or {}
    db.pickCust, db.heardPickCust, db.pickBuyers = db.pickCust or {}, db.heardPickCust or {}, db.pickBuyers or {}
    db.pickRatings, db.heardPick = db.pickRatings or {}, db.heardPick or {} -- rogues: all kept apart too
    db.pickServed, db.pickHistory = db.pickServed or {}, db.pickHistory or {}
    for _, list in pairs(db.taken) do
      for name, at in pairs(list) do if time() - at > 60 * 86400 then list[name] = nil end end
    end
    if db.last or next(db.served) or next(db.ratings) then db.welcomed = true end -- not new here: no introduction needed
    if not db.metFixed then -- before 1.2.7 any reply put someone on the Rate list, so start that list clean
      for _, list in ipairs({ db.served, db.requested }) do
        for _, job in pairs(list) do
          job.met = false
          if job.done and not job.counted then job.rated = true end
        end
      end
      db.metFixed = true
    end
    db.notes.h, db.notes.c = db.notes.h or {}, db.notes.c or {}
    db.notes.e, db.notes.k = db.notes.e or {}, db.notes.k or {}
    db.notes.p, db.notes.q = db.notes.p or {}, db.notes.q or {}
    db.fromHelpers, db.lowRatings, db.replies = nil, nil, nil -- removed in 1.0.9
    if db.optOut then db.outOfService, db.optOut = true, nil end -- the two switches became one in 1.1.2
    if db.rate and db.served[db.rate] and db.served[db.rate].counted == nil then db.served[db.rate].counted = db.counted end
    setRate(db.jobDone and db.rate or nil)
    db.angle = db.angle or 200
    setDest(nil)
    gold:SetText(db.gold or "1")
    silver:SetText(db.silver or "0")
    if db.tier then pickTier(db.tier, true) end
    ns.loadTimers()
    waitDismissed, db.waitDismissed = db.waitDismissed, nil -- the small waiting window stays closed if I closed it
    place()
    C_Timer.After(12, function() if IsInGuild() then shareVersion("GUILD") end end)
    C_Timer.After(8, function() -- remind at login if a newer version was seen before
      if db.newer and vnum(db.newer) > vnum(myVersion) then
        print("|cffffb84dEar Licker Services:|r version " .. db.newer .. " is out. You have " .. myVersion .. ". Update it on CurseForge.")
      else
        db.newer = nil
      end
    end)
  elseif event == "PLAYER_ENTERING_WORLD" and db then
    local page = sender and db.wasOpen -- sender: true after a reload; a fresh login starts with the window closed
    db.wasOpen = nil
    if page then
      C_Timer.After(0.5, function() if not win:IsShown() and not InCombatLockdown() then ns.open(page) end end)
    end
  elseif event == "WHO_LIST_UPDATE" and pending then
    showResults()
  elseif event == "CHAT_MSG_WHISPER_INFORM" then -- I wrote to someone
    if issecretvalue and issecretvalue(sender) then return end
    local to = ns.tabKey(sender)
    ns.silent[to] = ns.silent[to] == "sending" and "waiting" or nil -- I added something by hand: keep that tab
  elseif event == "CHAT_MSG_WHISPER" then
    if issecretvalue and (issecretvalue(sender) or issecretvalue(name)) then
      wipe(ns.silent) -- the game won't say who answered, so close nobody
      return
    end
    ns.silent[ns.tabKey(sender)] = nil
    -- someone asked me through the addon (their whisper carries its name, or I know them as a user)
    local _, class = UnitClass("player")
    local low = name:lower()
    local looksLikeRequest = low:find("portal", 1, true) or low:find("summon", 1, true)
      or low:find("water", 1, true) or low:find("food", 1, true)
    local fromGroup = low:find("please?", 1, true) -- the group pop-ups' own words, which don't name the add-on
      and (low:find("could i get", 1, true) or low:find("could you open a portal", 1, true))
      and (UnitInParty(Ambiguate(sender, "none")) or UnitInRaid(Ambiguate(sender, "none")))
    if (class == "MAGE" or class == "WARLOCK") and looksLikeRequest
      and (fromGroup or name:find("Ear Licker", 1, true) or db.users[Ambiguate(sender, "none")]) then
      db.requested[Ambiguate(sender, "none")] = { at = time(), raw = sender, met = false,
        grouped = low:find("please?", 1, true) and true or nil } -- only requests from my own group say please like that
      if not db.outOfService then showRequest(Ambiguate(sender, "none"), sender) end
    end
    for _, lane in pairs(lanes) do
      for who in pairs(lane.asked) do
        if lane.ticker and Ambiguate(who, "none") == Ambiguate(sender, "none") then
          stop(lane, Ambiguate(who, "short") .. " replied. Stopped whispering for " .. kinds[lane.service]:lower() .. ".")
          lane.want = nil
          break
        end
      end
    end
  elseif event == "GROUP_ROSTER_UPDATE" then
    for _, lane in pairs(lanes) do
      for who in pairs(lane.asked) do
        if lane.ticker and UnitInParty(Ambiguate(who, "none")) then
          stop(lane, "You're grouped. Stopped whispering for " .. kinds[lane.service]:lower() .. ".")
          lane.want = nil
          break
        end
      end
    end
    checkGroup()
    shareGroup()
  elseif event == "PLAYER_LOGOUT" and db then
    db.gold, db.silver = gold:GetText(), silver:GetText()
    ns.saveTimers()
    db.wasOpen = win:IsShown() and (stats:IsShown() and 2 or 1) or nil -- which page, so a reload can bring it back
    db.waitDismissed = waitDismissed or nil
  end
end)
