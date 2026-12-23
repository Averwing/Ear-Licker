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

local WHITE = "Interface\\Buttons\\WHITE8X8"
local function panel(f, r, g, b, a)
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  f:SetBackdropColor(r, g, b, a or 1)
  f:SetBackdropBorderColor(1, 0.48, 0.12, 0.6)
end
-- Main window
local win = CreateFrame("Frame", "EarLickerFrame", UIParent, "BackdropTemplate")
win:SetSize(624, 690)
win:SetClampedToScreen(true)
win:SetPoint("CENTER")
panel(win, 0.055, 0.045, 0.042, 0.97)
win:SetFrameStrata("DIALOG")
win:SetMovable(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:Hide()
-- Escape closes the window (done here so Blizzard's own close list is never touched)
win:EnableKeyboard(true)
win:SetPropagateKeyboardInput(true)
win:SetScript("OnKeyDown", function(self, key)
  if key == "ESCAPE" and not InCombatLockdown() then
    self:SetPropagateKeyboardInput(false)
    self:Hide()
  elseif not InCombatLockdown() then
    self:SetPropagateKeyboardInput(true)
  end
end)
win:RegisterEvent("PLAYER_REGEN_DISABLED") -- close as combat starts

local function style(b)
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.13, 0.095, 0.075, 1)
  local edge = b:CreateTexture(nil, "BORDER")
  edge:SetPoint("BOTTOMLEFT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetHeight(2)
  edge:SetColorTexture(1, 0.48, 0.12, 0.85)
  b:SetHighlightTexture(WHITE)
  b:GetHighlightTexture():SetVertexColor(1, 0.48, 0.12, 0.35)
  b:SetNormalFontObject("GameFontHighlight")
  b:SetDisabledFontObject("GameFontDisable")
end

local function label(text, x, y)
  local f = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f:SetPoint("TOPLEFT", x, y)
  f:SetText(text)
  return f
end

local function button(parent, text, w, x, y, onClick)
  local b = CreateFrame("Button", nil, parent)
  style(b)
  b:SetSize(w, 22)
  b:SetPoint("TOPLEFT", x, y)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function editBox(w, x, y)
  local e = CreateFrame("EditBox", nil, win, "BackdropTemplate")
  panel(e, 0.11, 0.085, 0.07)
  e:SetFontObject("GameFontHighlight")
  e:SetTextInsets(6, 6, 0, 0)
  e:SetSize(w, 20)
  e:SetPoint("TOPLEFT", x, y)
  e:SetAutoFocus(false)
  e:SetScript("OnEnterPressed", e.ClearFocus)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  return e
end

label("Ear Licker Services", 278, -16)
button(win, "X", 24, 592, -12, function() win:Hide() end)

local clearRows

local function ember(x1, y1, w, h, point, a)
  local t = win:CreateTexture(nil, "OVERLAY")
  t:SetColorTexture(1, 0.48, 0.12, a or 1)
  t:SetPoint(point, x1, y1)
  t:SetSize(w, h)
end
for _, c in ipairs({ { "TOPLEFT", -1, 1 }, { "TOPRIGHT", 1, 1 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOMRIGHT", 1, -1 } }) do
  ember(c[2] * 4, c[3] * 4, 36, 3, c[1])
  ember(c[2] * 4, c[3] * 4, 3, 36, c[1])
end
ember(12, -37, 600, 1, "TOPLEFT", 0.45)

-- World map
local view = CreateFrame("Frame", nil, win)
view:SetPoint("TOPLEFT", 12, -40)
view:SetSize(600, 400)
view:SetClipsChildren(true)
local map = CreateFrame("Button", nil, view)
map:SetPoint("TOPLEFT")
map:SetSize(600, 400)
local tiles, dots, tabs = {}, {}, {}
local zoom, panX, panY, drag = 1, 0, 0, nil
local hover = view:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")

local cityZones = {
  ["Orgrimmar"] = "Orgrimmar", ["Undercity"] = "Undercity", ["Thunder Bluff"] = "Thunder Bluff",
  ["Stormwind"] = "Stormwind City", ["Stormwind City"] = "Stormwind City",
  ["Ironforge"] = "Ironforge", ["Darnassus"] = "Darnassus", ["Rut'theran Village"] = "Darnassus",
}

local destText = label("", 14, -450)
local portButton, summonButton
local paintDots
local function setDest(name, zone)
  destCity = name and cityZones[name]
  if name == "Rut'theran Village" then name = "Darnassus" end
  destName, destZone = name, destCity or zone or name
  if portButton then
    portButton:SetEnabled(destCity ~= nil)
    summonButton:SetEnabled(name ~= nil)
  end
  if portButton and name then
    if selected == 3 and not destCity then summonButton:Click() end
  end
  destText:SetText("Destination: " .. (name or "click a stop or a zone"))
  clearRows()
  paintDots()
end

-- gray = not chosen, blue = mage (city), purple = warlock
function paintDots()
  for _, d in ipairs(dots) do
    local r, g, b
    if d.place and d.place == destName then
      if destCity and selected ~= 4 then r, g, b = 0.45, 0.75, 1 else r, g, b = 0.75, 0.5, 1 end
    end
    if d.icon then
      d.fill:SetVertexColor(1, 1, 1)
      if r then d.ring:SetVertexColor(r, g, b)
      elseif d.bg then d.ring:SetVertexColor(0.9, 0.15, 0.1)
      elseif d.kind == "Raid" then d.ring:SetVertexColor(1, 0.82, 0.1)
      elseif d.kind then d.ring:SetVertexColor(0.35, 0.9, 0.3)
      else d.ring:SetVertexColor(1, 0.48, 0.12) end
    else
      d.ring:SetVertexColor(0.08, 0.05, 0.03)
      d.fill:SetVertexColor(r or 1, g or 0.88, b or 0.68)
    end
  end
end

local you = CreateFrame("Frame", nil, map)
you:SetSize(20, 20)
you:SetFrameLevel(map:GetFrameLevel() + 5)
local arrow = you:CreateTexture(nil, "OVERLAY")
arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
arrow:SetAllPoints()
local youText = you:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
youText:SetPoint("TOP", you, "BOTTOM")
youText:SetText("You")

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
  local pos = C_Map.GetPlayerMapPosition(mapID, "player")
  you:SetShown(pos ~= nil)
  if pos then place(you, pos:GetXY()) end
end

local cityIcons = {
  ["Orgrimmar"] = "Orgrimmar", ["Undercity"] = "UnderCity", ["Thunder Bluff"] = "ThunderBluff",
  ["Stormwind City"] = "StormWind", ["Ironforge"] = "IronForge", ["Darnassus"] = "Darnassus",
}
local function square(frame, layer)
  local t = frame:CreateTexture(nil, layer)
  t:SetPoint("CENTER")
  return t
end
-- with an icon: a framed picture; without: a small diamond
local function dress(d, size, icon)
  d:SetSize(size, size)
  d.icon = icon
  local turn = icon and 0 or math.pi / 4
  local outer = icon and size or size * 0.72
  d.ring:SetSize(outer, outer)
  d.fill:SetSize(outer - (icon and 3 or 3.5), outer - (icon and 3 or 3.5))
  d.fill:SetTexture(icon or "Interface\\Buttons\\WHITE8X8")
  if icon then d.fill:SetTexCoord(0.08, 0.92, 0.08, 0.92) else d.fill:SetTexCoord(0, 1, 0, 1) end
  d.ring:SetRotation(turn)
  d.fill:SetRotation(turn)
end

local function newDot()
  local d = CreateFrame("Button", nil, map)
  d.ring = square(d, "BACKGROUND")
  d.ring:SetTexture("Interface\\Buttons\\WHITE8X8")
  d.fill = square(d, "ARTWORK")
  d.text = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  d.text:SetPoint("TOP", d, "BOTTOM")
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
local function drawInstances(id, n, zones, list, kind, icon)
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
        dress(d, kind == "Raid" and 16 or 13, "Interface\\Icons\\" .. icon)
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
        dress(d, 16, "Interface\\Icons\\INV_BannerPVP_0" .. (UnitFactionGroup("player") == "Horde" and 1 or 2))
        d.text:SetText(e[2])
        d:Show()
      end
    end
  end
  n = drawInstances(id, n, zones, dungeons, "Dungeon", "INV_Misc_Bone_HumanSkull_01")
  drawInstances(id, n, zones, raids, "Raid", "INV_Misc_Head_Dragon_01")
end

local function drawDots(id)
  for _, d in ipairs(dots) do d:Hide(); d.place, d.bg, d.kind = nil, nil, nil end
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
      dress(d, city and 18 or 11, city and "Interface\\Icons\\Spell_Arcane_Teleport" .. (cityIcons[city] or "Orgrimmar"))
      d.text:SetText(city or "")
      d:Show()
    end
  end
  drawEntrances(id, n)
  if n == 0 then print("|cffff7a1fEar Licker Services:|r no flight paths returned for this map.") end
end

local function showMap(id)
  local layers = C_Map.GetMapArtLayers(id)
  local art = layers and layers[1]
  if not art then return end
  mapID, zoom, panX, panY = id, 1, 0, 0
  for _, t in ipairs(tiles) do t:Hide() end
  local scale = math.min(600 / art.layerWidth, 400 / art.layerHeight)
  map:SetScale(1)
  map:SetSize(art.layerWidth * scale, art.layerHeight * scale)
  view:SetSize(map:GetWidth(), map:GetHeight())
  local cols = math.ceil(art.layerWidth / art.tileWidth)
  for i, file in ipairs(C_Map.GetMapArtLayerTextures(id, 1)) do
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
    if tab.id == id then tab:LockHighlight() else tab:UnlockHighlight() end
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
local plus = button(view, "+", 24, 0, 0, function() setZoom(zoom + 0.25) end)
local minus = button(view, "-", 24, 0, 0, function() setZoom(zoom - 0.25) end)
plus:ClearAllPoints(); plus:SetPoint("TOPRIGHT", -6, -6)
minus:ClearAllPoints(); minus:SetPoint("RIGHT", plus, "LEFT", -4, 0)
plus:SetFrameLevel(map:GetFrameLevel() + 10)
minus:SetFrameLevel(map:GetFrameLevel() + 10)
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
    local tab = tabs[i] or button(win, "", 122, 14 + (i - 1) * 126, -12, function(self) showMap(self.id) end)
    tabs[i] = tab
    tab.id = c.mapID
    tab:SetText(c.name)
    tab:Show()
  end
  local start = onContinent and info.mapID or (list[1] and list[1].mapID)
  if start then showMap(start) end
end

label("Offer", 418, -478)
local gold = editBox(46, 466, -474)
gold:SetNumeric(true)
label("g", 516, -478)
local silver = editBox(36, 540, -474)
silver:SetNumeric(true)
silver:SetMaxLetters(2)
label("s", 580, -478)

local status = label("", 18, -506)
status:SetWidth(590)

-- three priority levels; clicking one fills in its price, typing your own clears it
-- third value: usual price; fifth: price for a summon, where the warlock has to find extra people
local tiers3 = {
  { "Normal", "normal priority", 1, "No rush. You're happy to wait a few minutes for whoever is free. A small, fair tip.", 2 },
  { "High", "high priority", 3, "You'd like to be helped soon. A bigger tip so a busy mage or warlock puts you first.", 4 },
  { "Urgent", "urgent request", 5, "You need it right now, such as a group waiting on you. The best offer for the fastest help.", 6 },
}
local tierText = label("Hover a level to see what it means.", 18, -556)
tierText:SetWidth(590)
tierText:SetTextColor(0.85, 0.78, 0.68)
local summonNote = label("Summons start at 2g because the warlock has to find extra people to help.", 18, -576)
summonNote:SetTextColor(1, 0.6, 0.2)
summonNote:Hide()
local currentTier
local function tierPrice(i) return tiers3[i][selected == 4 and 5 or 3] end
local tierButtons = {}
local function pickTier(i, silent)
  currentTier = i
  for n, b in ipairs(tierButtons) do
    if n == i then b:LockHighlight() else b:UnlockHighlight() end
  end
  if i then
    gold:SetText(tostring(tierPrice(i)))
    silver:SetText("0")
  end
  tierText:SetText(i and tiers3[i][4] or "Pick a level for a ready-made offer, or type your own below.")
  if db and not silent then db.tier = i end
end
for i, t in ipairs(tiers3) do
  tierButtons[i] = button(win, ("%s  %dg"):format(t[1], tierPrice(i)), 140, 14 + (i - 1) * 146, -530, function() pickTier(i) end)
  tierButtons[i]:SetScript("OnEnter", function() tierText:SetText(t[4]) end)
  tierButtons[i]:SetScript("OnLeave", function()
    tierText:SetText(currentTier and tiers3[currentTier][4] or "Pick a level for a ready-made offer, or type your own below.")
  end)
end
local function refreshTiers() -- after switching service: right prices on the buttons and in the offer
  for i, b in ipairs(tierButtons) do b:SetText(("%s  %dg"):format(tiers3[i][1], tierPrice(i))) end
  if currentTier then pickTier(currentTier, true) end
  summonNote:SetShown(selected == 4)
end
label("or type your own offer", 452, -534)
for _, box in ipairs({ gold, silver }) do
  box:SetScript("OnTextChanged", function(_, byHand) if byHand and currentTier then pickTier(nil) end end)
end

status:SetJustifyH("LEFT")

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

local rateText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
rateText:SetPoint("TOPLEFT", 18, -640)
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
    if mine and mine.stars == i then b:LockHighlight() else b:UnlockHighlight() end
  end
end
local openComment, clearNote
local function saveRating(i)
  if not db.rate then return end
  if i <= 3 then openComment("h", db.rate, i) else clearNote("h", db.rate) end
  db.ratings[db.rate] = { stars = i, when = time() }
  if db.rateKind and not db.counted then
    table.insert(db.history, 1, { name = db.rate, kind = db.rateKind, when = time() })
    db.counted = true
    if db.served[db.rate] then db.served[db.rate].counted = true end
  end
  setRate(db.rate)
  if rated then rated(db.rate) end
  local avg, n = score(db.rate)
  status:SetText(("Saved %d stars for %s. Their average: %d from %d rating(s)."):format(i, db.rate, math.floor(avg + 0.5), n))
end
for i = 1, 5 do
  stars[i] = button(win, tostring(i), 30, 400 + (i - 1) * 34, -636, function() saveRating(i) end)
  stars[i]:Hide()
end

-- a job is done when a port or summon helper joins your group, or a water/food trade completes
local LOW = 3 -- 3 stars or lower lets the rater leave a comment
local saveCustomer
local ratePop = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
ratePop:SetSize(320, 104)
ratePop:SetPoint("CENTER", 0, 140)
panel(ratePop, 0.055, 0.045, 0.042, 0.97)
ratePop:SetFrameStrata("FULLSCREEN_DIALOG")
ratePop:SetMovable(true)
ratePop:EnableMouse(true)
ratePop:SetClampedToScreen(true)
ratePop:RegisterForDrag("LeftButton")
ratePop:SetScript("OnDragStart", ratePop.StartMoving)
ratePop:SetScript("OnDragStop", ratePop.StopMovingOrSizing)
ratePop:Hide()
local ratePopText = ratePop:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
ratePopText:SetPoint("TOP", 0, -14)
for n = 1, 5 do
  button(ratePop, tostring(n), 40, 28 + (n - 1) * 50, -44, function()
    if ratePop.mode == "customer" then saveCustomer(ratePop.target, ratePop.raw, n)
    else setRate(ratePop.target) saveRating(n) end
    ratePop:Hide()
  end)
end
button(ratePop, "Skip", 60, 130, -74, function() ratePop:Hide() end)

local function showRatePop(name, mode, raw)
  ratePop.mode, ratePop.target, ratePop.raw = mode, name, raw
  if mode == "customer" then
    ratePopText:SetText("Job done! How was " .. who(name) .. " as a customer?\nShared anonymously with Ear Licker users.")
  else
    ratePopText:SetText("Thanks for using Ear Licker!\nHow was " .. who(name) .. "'s service?")
  end
  ratePop:Show()
end

local function jobDone(name) -- asks once per request; whispering them again starts a new one
  local job = db.served[name]
  if job then
    if job.done then return end
    job.done = true
  end
  setRate(name)
  db.jobDone = true
  showRatePop(name, "helper")
  status:SetText("Job done! Rate " .. who(name) .. " with the stars below.")
end

-- port or summon: in a group with the helper, then done once you arrive (or they leave)
local pendingJob, lastX, lastY, lastInst
local function partyHas(name)
  local first = name:match("^(%S+)")
  for i = 1, 4 do
    local unit = "party" .. i
    if UnitExists(unit) then
      local n = UnitName(unit)
      if n and not (issecretvalue and issecretvalue(n))
        and (n == name or n == first or name:find(n .. " ", 1, true) == 1) then
        return true
      end
    end
  end
end
local serving = {}
function checkGroup()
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
      local n = pendingJob.name
      pendingJob = nil
      jobDone(n)
    end
    return
  end
  for name, info in pairs(db.served) do
    if (info.kind == "Mage port" or info.kind == "Warlock summon")
      and not info.done and time() - info.at < 1800 and partyHas(name) then
      pendingJob = { name = name, at = GetTime() }
      status:SetText("Grouped with " .. who(name) .. ". You can rate them once you arrive.")
      return
    end
  end
end
local function arrived()
  if pendingJob and GetTime() - pendingJob.at > 3 then
    local n = pendingJob.name
    pendingJob = nil
    jobDone(n)
  end
end
local landing = CreateFrame("Frame")
landing:RegisterEvent("ZONE_CHANGED_NEW_AREA")
landing:RegisterEvent("PLAYER_ENTERING_WORLD")
landing:SetScript("OnEvent", function() if db then arrived() end end)
C_Timer.NewTicker(0.5, function() -- a big sudden jump in position means a portal or summon
  if not (db and pendingJob) then lastX = nil return end
  if GetTime() - pendingJob.at > 1200 then pendingJob = nil return end
  local y, x, _, inst = UnitPosition("player")
  if not (y and x) or (issecretvalue and (issecretvalue(y) or issecretvalue(x))) then lastX = nil return end
  if lastX and inst == lastInst and (y - lastY) ^ 2 + (x - lastX) ^ 2 > 150 ^ 2 then arrived() end
  lastX, lastY, lastInst = x, y, inst
end)

do -- own block, to stay under Lua's limit of 200 locals per file
local tradeWith, tradeOK
local trade = CreateFrame("Frame")
trade:RegisterEvent("TRADE_SHOW")
trade:RegisterEvent("TRADE_ACCEPT_UPDATE")
trade:RegisterEvent("TRADE_CLOSED")
trade:SetScript("OnEvent", function(_, event, mine, theirs)
  if not db then return end
  if event == "TRADE_SHOW" then
    tradeWith, tradeOK = UnitName("NPC"), false
  elseif event == "TRADE_ACCEPT_UPDATE" then
    if mine == 1 and theirs == 1 then tradeOK = true end
  elseif tradeOK and tradeWith then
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
  if n <= LOW then openComment("c", name, n) else clearNote("c", name) end
  if rated then rated(who(name)) end
  status:SetText("Rated " .. who(name) .. " " .. n .. " stars.")
end

-- comments left with low ratings: db.notes[role][target][rater] = { stars, text, at }; "me" is my own
do -- own block, to stay under Lua's limit of 200 locals per file
local commentBox = CreateFrame("Frame", "EarLickerCommentBox", UIParent, "BackdropTemplate")
commentBox:SetSize(380, 130)
commentBox:SetPoint("CENTER", 0, 80)
panel(commentBox, 0.055, 0.045, 0.042, 0.98)
commentBox:SetFrameStrata("FULLSCREEN_DIALOG")
commentBox:SetMovable(true)
commentBox:EnableMouse(true)
commentBox:RegisterForDrag("LeftButton")
commentBox:SetScript("OnDragStart", commentBox.StartMoving)
commentBox:SetScript("OnDragStop", commentBox.StopMovingOrSizing)
commentBox:Hide()
local commentTitle = commentBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
commentTitle:SetPoint("TOPLEFT", 12, -12)
commentTitle:SetWidth(356)
commentTitle:SetJustifyH("LEFT")
local commentEdit = CreateFrame("EditBox", nil, commentBox, "BackdropTemplate")
panel(commentEdit, 0.11, 0.085, 0.07)
commentEdit:SetFontObject("GameFontHighlight")
commentEdit:SetTextInsets(6, 6, 0, 0)
commentEdit:SetSize(356, 26)
commentEdit:SetPoint("TOPLEFT", 12, -54)
commentEdit:SetAutoFocus(false)
commentEdit:SetMaxLetters(80)
commentEdit:SetScript("OnEscapePressed", commentEdit.ClearFocus)
button(commentBox, "Post comment", 120, 12, -94, function()
  local text = strtrim(commentEdit:GetText()):gsub("|", "/")
  local box = commentBox
  if text ~= "" and box.role and box.name then
    db.notes[box.role][box.name] = db.notes[box.role][box.name] or {}
    db.notes[box.role][box.name].me = { stars = box.stars, text = text:sub(1, 80), at = time() }
    status:SetText("Comment saved. Others who meet " .. box.name .. " will see it.")
  end
  box:Hide()
end)
button(commentBox, "No comment", 100, 140, -94, function() commentBox:Hide() end)

function openComment(role, name, stars)
  commentBox.role, commentBox.name, commentBox.stars = role, who(name), stars
  commentTitle:SetText(("Want to leave a comment about %s? The next mage, warlock or player who meets them will see it. It is optional."):format(who(name)))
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
  local list = {}
  for role, targets in pairs(db.notes) do
    for target, raters in pairs(targets) do
      if raters.me and target ~= who(to) then list[#list + 1] = { role, target, raters.me } end
    end
  end
  table.sort(list, function(a, b) return a[3].at > b[3].at end)
  local out = {}
  for i = 1, math.min(3, #list) do
    local r, target, c = list[i][1], list[i][2], list[i][3]
    out[i] = ("N|%s|%s|%d|%s"):format(r, target, c.stars, c.text)
  end
  return out
end

-- what a mage or warlock sees when a customer asks for help
local reqPop = CreateFrame("Frame", "EarLickerRequestBox", UIParent, "BackdropTemplate")
reqPop:SetSize(330, 170)
reqPop:SetPoint("CENTER", 0, 160)
panel(reqPop, 0.055, 0.045, 0.042, 0.98)
reqPop:SetFrameStrata("FULLSCREEN_DIALOG")
reqPop:SetMovable(true)
reqPop:EnableMouse(true)
reqPop:SetClampedToScreen(true)
reqPop:RegisterForDrag("LeftButton")
reqPop:SetScript("OnDragStart", reqPop.StartMoving)
reqPop:SetScript("OnDragStop", reqPop.StopMovingOrSizing)
reqPop:Hide()
local reqText = reqPop:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
reqText:SetPoint("TOPLEFT", 12, -12)
reqText:SetWidth(306)
reqText:SetJustifyH("LEFT")
reqText:SetSpacing(4)
local reqRaw
button(reqPop, "OK", 90, 12, -136, function() reqPop:Hide() end)
button(reqPop, "Decline", 90, 110, -136, function()
  if reqRaw then notices[#notices + 1] = { to = reqRaw, text = "X" } end -- their addon moves on to the next helper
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
    local icons = ("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:16|t"):rep(math.floor(avg + 0.5))
    lines[2] = ("%s %d (%d ratings)"):format(icons, math.floor(avg + 0.5), n)
  end
  for _, line in ipairs(commentsFor("c", name)) do lines[#lines + 1] = line end
  reqText:SetText(table.concat(lines, "\n"))
  reqPop:Show()
end

local function timesAsked(name)
  local list, recent = asked[who(name)] or {}, {}
  for _, entry in ipairs(list) do
    if time() - entry.at < WINDOW then recent[#recent + 1] = entry end
  end
  asked[who(name)] = recent
  return #recent
end
local function noteAsked(name, by)
  timesAsked(name) -- drops old entries
  local list = asked[who(name)]
  for _, entry in ipairs(list) do
    if entry.by == by and time() - entry.at < 60 then return end
  end
  list[#list + 1] = { at = time(), by = by }
end
local function tellPeers(name) -- addon users seen in the last 10 minutes
  local n = 0
  for peer, seen in pairs(peers) do
    if n >= 20 then break end
    if GetTime() - seen < WINDOW and peer ~= who(name) then
      notices[#notices + 1] = { to = peer, text = "!" .. who(name) }
      n = n + 1
    end
  end
end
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
local function newVersion(v)
  if vnum(v) <= vnum(myVersion) then return end
  if not db.newer or vnum(v) > vnum(db.newer) then db.newer = v end
  if announced == v then return end
  announced = v
  print("|cffff7a1fEar Licker Services:|r version " .. v .. " is out. You have " .. myVersion .. ". Update it on CurseForge.")
end

local function myState()
  if db.outOfService then return "out" end
  if UnitOnTaxi("player") then return "taxi" end
  if IsInGroup() then return "group" end
  return "on"
end

local function pairsText(tbl, them, cap)
  local list, out = {}, ""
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
  return "~" .. myState() .. ";v=" .. myVersion .. ";" .. pairsText(db.ratings, them, 100)
    .. "C;" .. pairsText(db.custRatings, them, 100)
end

C_Timer.NewTicker(1.5, function() -- paced so the game doesn't throttle us
  if not db or InCombatLockdown() or IsInInstance() then return end
  local note = table.remove(notices, 1)
  if note then
    C_ChatInfo.SendAddonMessage(PREFIX, note.text, "WHISPER", note.to)
    return
  end
  local name = table.remove(waiting, 1)
  if name then
    C_ChatInfo.SendAddonMessage(PREFIX, ratingPayload(name), "WHISPER", name)
    for _, t in ipairs(myNoteTexts(name)) do notices[#notices + 1] = { to = name, text = t } end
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

local share = CreateFrame("Frame")
share:RegisterEvent("NAME_PLATE_UNIT_ADDED")
share:RegisterEvent("CHAT_MSG_ADDON")
share:SetScript("OnEvent", function(_, event, arg1, text, _, sender)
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
        for _, t in ipairs(myNoteTexts(sender)) do notices[#notices + 1] = { to = sender, text = t } end
      end
      return
    end
    if text == "X" then -- a helper declined; move on to the next one
      if onDeclined then onDeclined(from) end
      return
    end
    local nr, nname, nstars, ntext = text:match("^N|(%a)|([^|]+)|([1-5])|(.*)$")
    if nr then -- a comment someone left with a low rating
      local tname = who(nname)
      if (nr == "h" or nr == "c") and tname ~= from and tname ~= me then
        db.notes[nr][tname] = db.notes[nr][tname] or {}
        db.notes[nr][tname][from] = { stars = tonumber(nstars), text = ntext:sub(1, 80), at = time() }
      end
      return
    end
    local ver = text:match("v=([%d%.]+);")
    if ver then newVersion(ver) end
    local token = text:match("^~(%a+);")
    if token then
      db.off[from], busy[from] = nil, nil
      if token == "off" or token == "out" then db.off[from] = token
      elseif token == "taxi" or token == "group" then busy[from] = { state = token, at = GetTime() } end
    end
    local target = text:match("^!(.+)$")
    if target then noteAsked(target, from) end
    local cut = text:find(";C;", 1, true) -- helper ratings first, then customer ratings
    local helperPart = cut and text:sub(1, cut) or text
    local custPart = cut and text:sub(cut + 3) or ""
    for name, n in helperPart:gmatch("([^:;]+):([1-5]);") do
      if name ~= from then -- no rating yourself
        db.heard[name] = db.heard[name] or {}
        db.heard[name][from] = tonumber(n)
      end
    end
    for name, n in custPart:gmatch("([^:;]+):([1-5]);") do
      if name ~= from then
        db.heardCust[name] = db.heardCust[name] or {}
        db.heardCust[name][from] = tonumber(n)
      end
    end
    ping(sender) -- answer with ours (at most once per 10 minutes)
    if recheckCard then recheckCard() end
  elseif UnitIsPlayer(arg1) and UnitIsFriend("player", arg1) and not UnitIsUnit(arg1, "player") then
    local name = GetUnitName(arg1, true)
    if issecretvalue and issecretvalue(name) then return end
    ping(name)
  end
end)

-- rating card: shows who's next so you can choose before anything is sent
local popup = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
popup:SetSize(300, 210)
popup:SetPoint("TOP", 0, -120)
popup:SetFrameStrata("FULLSCREEN_DIALOG")
panel(popup, 0.055, 0.045, 0.042, 0.98)
popup:EnableMouse(true)
popup:Hide()
local popupText = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
popupText:SetPoint("TOP", 0, -14)
popupText:SetSpacing(4)
local onSend, onSkip
button(popup, "Send whisper", 120, 20, -176, function() onSend() end)
button(popup, "Skip", 90, 190, -176, function() onSkip() end)

local function showCard(name, level, what, send, skip)
  onSend, onSkip = send, skip
  local avg, n = score(name)
  local lines = { ("%s (level %d)"):format(who(name), level) }
  if n == 0 then
    lines[2] = "No ratings yet"
  else
    local icons = ("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:16|t"):rep(math.floor(avg + 0.5))
    lines[2] = ("%s %d (%d ratings)"):format(icons, math.floor(avg + 0.5), n)
    local mine = db.ratings[who(name)]
    if mine then lines[#lines + 1] = "You: " .. mine.stars .. " stars" end
  end
  table.insert(lines, 1, "|cffff7a1f" .. what .. "|r")
  for _, line in ipairs(commentsFor("h", name)) do lines[#lines + 1] = line end
  popupText:SetText(table.concat(lines, "\n"))
  popup:Show()
end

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
local function bestTier(service, mageLevel)
  local need = learned[services[service].name]
  for i = #tiers, 1, -1 do
    if tiers[i] <= UnitLevel("player") and need[i] <= mageLevel then return tiers[i] end
  end
end

local function offerText()
  local g, sv = tonumber(gold:GetText()) or 0, tonumber(silver:GetText()) or 0
  local tip = {}
  if g > 0 then tip[#tip + 1] = g .. "g" end
  if sv > 0 then tip[#tip + 1] = sv .. "s" end
  return table.concat(tip, " ")
end

local function message(lane, tier, name)
  local s = services[lane.service]
  local ask
  if lane.service <= 2 then
    ask = ("could I buy some level %d %s?"):format(tier, s.name:lower())
  else
    ask = s.ask:format(lane.dest)
  end
  local text = "Hey, " .. ask .. " I'm in " .. GetRealZoneText()
  if lane.offer ~= "" then text = text .. " and can pay " .. lane.offer end
  text = text .. "."
  -- keep the addon's name in here: the other side's addon looks for it to spot a request
  if not db.users[who(name)] then text = text .. " I'm using the Ear Licker Services addon, which also lets you turn these messages off once installed." end
  text = text .. " Thanks :)"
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
  for _, lane in pairs(lanes) do stop(lane) end
  for key, at in pairs(readyAt) do -- nothing sent yet: only a short wait. Once a whisper is out, the timer keeps going
    if not whispered[key] then readyAt[key] = math.min(at, GetTime() + 10) end
  end
  status:SetText(why)
end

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
    return
  end
  local name = person.name
  askStatus(name) -- ask for their current status before you decide
  ping(name)
  status:SetText("Choose Send whisper or Skip.")
  cardName, cardLane = name, lane
  showCard(name, person.level, kinds[lane.service] .. (lane.offer ~= "" and (" for " .. lane.offer) or ""), function()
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
    hideCard()
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    send(message(lane, person.tier, name), "WHISPER", nil, name)
    noteAsked(name, "me")
    db.helpers[who(name)] = lane.service <= 3 and time() or nil
    db.served[who(name)] = { at = time(), kind = kinds[lane.service] }
    tellPeers(name)
    tried[name], lane.asked[name], lane.last, db.last = true, true, name, name
    db.jobDone = nil
    setRate(nil) -- no stars until the job is done
    status:SetText("Whispered " .. who(name) .. ". Next person shows in 2 minutes unless they reply.")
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
local function coolLeft() -- the game also needs a few seconds between any two searches
  return math.ceil(math.max(readyAt[coolKey()] or 0, lastSearch > 0 and lastSearch + 6 or 0) - GetTime())
end
local function paintWhisper()
  if not db or InCombatLockdown() then return end -- secure buttons can't be changed in combat
  local left = coolLeft()
  whisperButton:SetEnabled(left <= 0)
  whisperButton:SetText(left > 0 and ("Whisper (" .. left .. "s)") or "Whisper")
end
C_Timer.NewTicker(0.2, paintWhisper)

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
  muteWho()
  status:SetText("Searching " .. searchZone .. "...")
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
    if info and info.filename == wanted and info.area == searchZone and Ambiguate(info.fullName, "short") ~= me
      and info.fullName ~= db.last and not tried[info.fullName] then
      local tier = service <= 2 and bestTier(service, info.level)
      local minLevel = (service == 4 and 21) or (service == 3 and 40) or 1
      if info.level >= minLevel and (service > 2 or tier) then
        queue[#queue + 1] = { name = info.fullName, level = info.level, tier = tier }
      end
    end
  end
  table.sort(queue, function(a, b) -- my water/food rank first, then best rated
    if service <= 2 and a.tier ~= b.tier then return a.tier > b.tier end
    local ra, rb = score(a.name), score(b.name)
    if ra ~= rb then return ra > rb end
    return a.level > b.level
  end)
  if #queue == 0 then
    stop(lane, "Nobody new found in " .. searchZone .. ".")
    return
  end
  offerNext(lane)
end

function onDeclined(from)
  for _, lane in pairs(lanes) do
    if lane.nextAt and lane.last and who(lane.last) == from then
      lane.ticker:Cancel()
      offerNext(lane)
      if cardLane == lane then status:SetText(from .. " declined. Here is the next person.") end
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
local wait = CreateFrame("Frame", "EarLickerWaitBox", UIParent, "BackdropTemplate")
wait:SetSize(310, 92)
wait:SetPoint("BOTTOM", 0, 220)
panel(wait, 0.055, 0.045, 0.042, 0.95)
wait:SetFrameStrata("HIGH")
wait:SetMovable(true)
wait:EnableMouse(true)
wait:SetClampedToScreen(true)
wait:RegisterForDrag("LeftButton")
wait:SetScript("OnDragStart", wait.StartMoving)
wait:SetScript("OnDragStop", wait.StopMovingOrSizing)
wait:Hide()
local waitTitle = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
waitTitle:SetPoint("TOPLEFT", 10, -8)
waitTitle:SetText("|cffff7a1fEar Licker: waiting|r")
local waitLast = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
waitLast:SetPoint("TOPLEFT", 10, -28)
local waitNext = wait:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
waitNext:SetPoint("TOPLEFT", 10, -46)
button(wait, "X", 20, 284, -4, function() waitDismissed = true; wait:Hide() end)
button(wait, "Open", 70, 10, -66, function() if not win:IsShown() and not InCombatLockdown() then win:Show() end end)
button(wait, "Stop", 70, 86, -66, function() stopAll("Stopped.") end)
local waitMain = label("", 18, -666)
C_Timer.NewTicker(0.5, function()
  local lines, short = {}, {}
  for _, class in ipairs({ "MAGE", "WARLOCK" }) do
    local lane = lanes[class]
    local left = lane.nextAt and lane.nextAt - GetTime()
    if left and left > 0 then
      local clock = ("%d:%02d"):format(math.floor(left / 60), math.floor(left % 60))
      lines[#lines + 1] = kinds[lane.service] .. ": " .. who(lane.last) .. ", next in " .. clock
      short[#short + 1] = kinds[lane.service] .. " " .. clock
    end
  end
  waitMain:SetText(#short > 0 and ("Waiting: " .. table.concat(short, ", ")) or "")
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
    if n == i then b:LockHighlight() else b:UnlockHighlight() end
  end
  clearRows()
  paintDots()
end
kindButtons[3] = button(win, kinds[3], 100, 14, -474, function() choose(3) end)
kindButtons[4] = button(win, kinds[4], 120, 118, -474, function() choose(4) end)
kindButtons[1] = button(win, kinds[1], 70, 242, -474, function() choose(1) end)
kindButtons[2] = button(win, kinds[2], 70, 316, -474, function() choose(2) end)
portButton, summonButton = kindButtons[3], kindButtons[4]
kindButtons[1]:LockHighlight()

-- Sleeping Bag quest chain: pick a step and ask a warlock for a summon there
do -- kept in its own block: Lua allows 200 locals per file
local picker = CreateFrame("Frame", nil, win, "BackdropTemplate")
picker:SetPoint("TOPLEFT", 12, -40)
picker:SetSize(600, 400)
panel(picker, 0.075, 0.058, 0.05, 0.98)
picker:SetFrameLevel(win:GetFrameLevel() + 40)
picker:EnableMouse(true)
picker:Hide()
win:HookScript("OnHide", function() picker:Hide() end)
local head = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
head:SetPoint("TOPLEFT", 18, -16)
head:SetText("|cffff7a1fSLEEPING BAG SUMMONS|r")
local sub = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
sub:SetPoint("TOPLEFT", 18, -46)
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
      button(picker, ("%d.  %s: %s  (%s)"):format(n, step[1], step[2], step[3]), 564, 18, -80 - (n - 1) * 38, function()
        setDest("the Sleeping Bag spot at " .. step[2], step[1])
        choose(4)
        picker:Hide()
        status:SetText("Chosen: " .. step[2] .. ". Click Whisper to ask a warlock for a summon.")
      end):SetHeight(30)
    end
  end
  button(picker, "Back to map", 140, 18, -92 - n * 38, function() picker:Hide() end)
end)
button(win, "Sleeping Bag", 130, 482, -444, function() picker:SetShown(not picker:IsShown()) end)
end

whisperButton = CreateFrame("Button", "EarLickerWhisperButton", win, "SecureActionButtonTemplate")
style(whisperButton)
whisperButton:SetSize(160, 22)
whisperButton:SetPoint("TOPLEFT", 160, -602)
whisperButton:SetText("Whisper")
whisperButton:RegisterForClicks("LeftButtonUp")
whisperButton:SetAttribute("type", "macro")
whisperButton:SetAttribute("useOnKeyDown", false)
whisperButton:SetScript("PreClick", search)
whisperButton:SetScript("PostClick", function() if started then started = false; paintWhisper() end end)
button(win, "Stop", 80, 330, -602, function() stopAll("Stopped.") end)

-- Minimap button
local mini = CreateFrame("Button", "EarLickerMinimapButton", Minimap)
mini:SetSize(32, 32)
mini:SetFrameStrata("MEDIUM")
mini:SetFrameLevel(8)
local icon = mini:CreateTexture(nil, "BACKGROUND")
icon:SetTexture("Interface\\Icons\\Spell_Arcane_PortalOrgrimmar")
icon:SetSize(20, 20)
icon:SetPoint("CENTER")
local ring = mini:CreateTexture(nil, "OVERLAY")
ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
ring:SetSize(54, 54)
ring:SetPoint("TOPLEFT")
mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local function place()
  local a, r = math.rad(db.angle), Minimap:GetWidth() / 2 + 6
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local stats = CreateFrame("Frame", nil, win, "BackdropTemplate")
stats:SetPoint("TOPLEFT", 8, -44)
stats:SetPoint("BOTTOMRIGHT", -8, 8)
panel(stats, 0.075, 0.058, 0.05)
stats:SetFrameLevel(win:GetFrameLevel() + 50)
stats:EnableMouse(true)
stats:EnableMouseWheel(true)
stats:SetScript("OnMouseWheel", function() end)
stats:Hide()
local function text(parent, font, point, x, y)
  local f = parent:CreateFontString(nil, "OVERLAY", font)
  f:SetPoint(point, x, y)
  f:SetJustifyH("LEFT")
  f:SetSpacing(5)
  return f
end
local heading = text(stats, "GameFontHighlightLarge", "TOPLEFT", 18, -16)
heading:SetText("|cffff7a1fMY STATUS|r")
local cards = {}
for i, title in ipairs({ "RIDES TAKEN", "WATER", "FOOD", "RATED ME" }) do
  local c = CreateFrame("Frame", nil, stats, "BackdropTemplate")
  c:SetSize(140, 86)
  c:SetPoint("TOPLEFT", 14 + (i - 1) * 146, -50)
  panel(c, 0.12, 0.085, 0.065)
  c.big = text(c, "GameFontHighlightHuge", "TOP", 0, -14)
  text(c, "GameFontHighlightSmall", "BOTTOM", 0, 10):SetText("|cffff7a1f" .. title .. "|r")
  cards[i] = c
end
local recent = text(stats, "GameFontHighlight", "TOPLEFT", 18, -160)
local reviews = text(stats, "GameFontHighlight", "TOPLEFT", 360, -160)

local fillStats
local serviceButton -- one switch: off means no requests and no whispers from Ear Licker users
local function paintService()
  serviceButton:SetText(db.outOfService and "Service: OFF (no requests to me)" or "Service: ON (taking requests)")
end
serviceButton = button(stats, "", 280, 18, -540, function()
  db.outOfService = not db.outOfService or nil
  paintService()
  wipe(sentTo) -- so the next ping to anyone carries the new status
  for peer, seen in pairs(peers) do
    if GetTime() - seen < WINDOW then ping(peer) end
  end
end)

-- mages and warlocks only
local clearButton = button(stats, "Clear my comments", 200, 320, -540, function()
  for _, targets in pairs(db.notes) do
    for _, raters in pairs(targets) do raters.me = nil end
  end
  fillStats()
end)

local trackButton
local function paintTrack()
  trackButton:SetText(db.noTracker and "Helper tracker: OFF" or "Helper tracker: ON")
end
trackButton = button(stats, "", 280, 18, -575, function()
  db.noTracker = not db.noTracker or nil
  paintTrack()
end)
local helpButton -- warlocks only
local function helpCooldown(left)
  helpButton:SetEnabled(left <= 0)
  helpButton:SetText(left > 0 and ("Called (" .. left .. "s)") or "Call for portal help")
  if left > 0 then C_Timer.After(1, function() helpCooldown(left - 1) end) end
end
helpButton = button(stats, "Call for portal help", 200, 320, -575, function()
  local spot, zone = GetSubZoneText(), GetRealZoneText()
  local place = (spot and spot ~= "" and spot ~= zone) and (spot .. ", " .. zone) or zone
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  send("Hey, could anyone nearby help me click a summoning portal? I'm at " .. place .. ". Whisper me for an invite. Thanks :)", "YELL")
  helpCooldown(60)
end)
helpButton:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText("Call for portal help")
  GameTooltip:AddLine("Yells to players nearby, asking for people to click your summoning portal.", 1, 1, 1, true)
  GameTooltip:Show()
end)
helpButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function lineList(heading, rows)
  local out = { heading }
  for _, row in ipairs(rows) do out[#out + 1] = row end
  return table.concat(out, "\n")
end
local custText = text(stats, "GameFontHighlight", "TOPLEFT", 18, -345)
local noteText = text(stats, "GameFontHighlight", "TOPLEFT", 360, -345)
function fillStats()
  paintService()
  paintTrack()
  local _, class = UnitClass("player")
  local helper = class == "MAGE" or class == "WARLOCK"
  serviceButton:SetShown(helper)
  custText:SetShown(helper)
  noteText:SetShown(helper)
  clearButton:SetShown(helper)
  helpButton:SetShown(class == "WARLOCK")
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
  local lines = { "|cffff7a1fRECENT SERVICES|r" }
  for i = 1, math.min(10, #db.history) do
    local h = db.history[i]
    lines[#lines + 1] = ("%s  %s, %s"):format(date("%b %d", h.when), h.kind, h.name)
  end
  if #lines == 1 then lines[2] = "Nothing yet. Rate a service to count it." end
  recent:SetText(table.concat(lines, "\n"))
  -- the mages and warlocks I rated, newest first
  lines = { "|cffff7a1fPEOPLE I'VE RATED|r" }
  local list = {}
  for name, r in pairs(db.ratings) do list[#list + 1] = { name, r.stars, r.when or 0 } end
  table.sort(list, function(a, b)
    if a[3] ~= b[3] then return a[3] > b[3] end
    return a[1] < b[1]
  end)
  for i = 1, math.min(10, #list) do
    lines[#lines + 1] = ("%s  %d / 5"):format(list[i][1], list[i][2])
  end
  if #list == 0 then lines[2] = "None yet" end
  reviews:SetText(table.concat(lines, "\n"))

  local rated = {}
  for name, r in pairs(db.custRatings) do rated[#rated + 1] = name .. "  " .. r.stars .. " / 5" end
  table.sort(rated)
  while #rated > 6 do table.remove(rated) end
  if #rated == 0 then rated[1] = "None yet" end
  custText:SetText(lineList("|cffff7a1fCUSTOMERS I RATED|r", rated))
  local mine = {}
  for _, targets in pairs(db.notes) do
    for target, raters in pairs(targets) do
      if raters.me then mine[#mine + 1] = target .. ': "' .. raters.me.text:sub(1, 34) .. '"' end
    end
  end
  table.sort(mine)
  while #mine > 6 do table.remove(mine) end
  if #mine == 0 then mine[1] = "None yet" end
  noteText:SetText(lineList("|cffff7a1fCOMMENTS I LEFT|r", mine))
end

local showPage
local pages = {}
function showPage(i)
  stats:SetShown(i == 2)
  for n, b in ipairs(pages) do
    b.bar:SetShown(n == i)
    b:SetAlpha(n == i and 1 or 0.65)
  end
  for _, tab in ipairs(tabs) do tab:SetShown(i == 1 and tab.id ~= nil) end
  if i == 2 then fillStats() end
end
for i, info in ipairs({ { "Map", "INV_Misc_Map_01" }, { "Status", "INV_Misc_Note_01" } }) do
  local b = button(win, "", 64, 0, 0, function() showPage(i) end)
  b:SetSize(64, 66)
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", win, "TOPRIGHT", 3, -44 - (i - 1) * 72)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\Icons\\" .. info[2])
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  icon:SetSize(34, 34)
  icon:SetPoint("TOP", 0, -8)
  text(b, "GameFontHighlightSmall", "BOTTOM", 0, 7):SetText(info[1])
  b.bar = b:CreateTexture(nil, "OVERLAY")
  b.bar:SetColorTexture(1, 0.48, 0.12, 1)
  b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(4)
  pages[i] = b
end

do -- kept in its own block: Lua allows 200 locals per file
local ver = CreateFrame("Frame", nil, win)
ver:SetAllPoints()
ver:SetFrameLevel(win:GetFrameLevel() + 60)
local verText = ver:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
verText:SetPoint("BOTTOMRIGHT", -16, 14)
local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
verText:SetText("v" .. (getMeta and getMeta("EarLicker", "Version") or "?"))
end

local function toggle()
  if InCombatLockdown() then print("Ear Licker Services: can't open or close during combat.") return end
  if win:IsShown() then win:Hide() else win:Show(); openWorld(); showPage(1) end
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
SlashCmdList.EARLICKER = toggle

win:RegisterEvent("ADDON_LOADED")
win:RegisterEvent("WHO_LIST_UPDATE")
win:RegisterEvent("PLAYER_LOGOUT")
win:RegisterEvent("CHAT_MSG_WHISPER")
win:RegisterEvent("GROUP_ROSTER_UPDATE")
win:SetScript("OnEvent", function(_, event, name, sender)
  if event == "PLAYER_REGEN_DISABLED" then
    win:Hide()
  elseif event == "ADDON_LOADED" and name == "EarLicker" then
    EarLickerDB = EarLickerDB or {}
    db = EarLickerDB
    db.ratings, db.heard, db.users = db.ratings or {}, db.heard or {}, db.users or {}
    db.history, db.off = db.history or {}, db.off or {}
    db.helpers, db.served = db.helpers or {}, db.served or {}
    db.requested, db.custRatings = db.requested or {}, db.custRatings or {}
    db.heardCust, db.notes = db.heardCust or {}, db.notes or {}
    db.notes.h, db.notes.c = db.notes.h or {}, db.notes.c or {}
    db.fromHelpers, db.lowRatings, db.replies = nil, nil, nil -- removed in 1.0.9
    if db.optOut then db.outOfService, db.optOut = true, nil end -- the two switches became one in 1.1.2
    if db.rate and db.served[db.rate] and db.served[db.rate].counted == nil then db.served[db.rate].counted = db.counted end
    setRate(db.jobDone and db.rate or nil)
    db.angle = db.angle or 200
    setDest(nil)
    gold:SetText(db.gold or "1")
    silver:SetText(db.silver or "0")
    if db.tier then pickTier(db.tier, true) end
    place()
    C_Timer.After(8, function() -- remind at login if a newer version was seen before
      if db.newer and vnum(db.newer) > vnum(myVersion) then
        print("|cffff7a1fEar Licker Services:|r version " .. db.newer .. " is out. You have " .. myVersion .. ". Update it on CurseForge.")
      else
        db.newer = nil
      end
    end)
  elseif event == "WHO_LIST_UPDATE" and pending then
    showResults()
  elseif event == "CHAT_MSG_WHISPER" then
    if issecretvalue and (issecretvalue(sender) or issecretvalue(name)) then return end
    -- someone asked me through the addon (their whisper carries its name, or I know them as a user)
    local _, class = UnitClass("player")
    local low = name:lower()
    local looksLikeRequest = low:find("portal", 1, true) or low:find("summon", 1, true)
      or low:find("water", 1, true) or low:find("food", 1, true)
    if (class == "MAGE" or class == "WARLOCK") and looksLikeRequest
      and (name:find("Ear Licker", 1, true) or db.users[Ambiguate(sender, "none")]) then
      db.requested[Ambiguate(sender, "none")] = { at = time(), raw = sender }
      if not db.outOfService then showRequest(Ambiguate(sender, "none"), sender) end
    end
    for _, lane in pairs(lanes) do
      for who in pairs(lane.asked) do
        if lane.ticker and Ambiguate(who, "none") == Ambiguate(sender, "none") then
          stop(lane, Ambiguate(who, "short") .. " replied. Stopped whispering for " .. kinds[lane.service]:lower() .. ".")
          break
        end
      end
    end
  elseif event == "GROUP_ROSTER_UPDATE" then
    for _, lane in pairs(lanes) do
      for who in pairs(lane.asked) do
        if lane.ticker and UnitInParty(Ambiguate(who, "none")) then
          stop(lane, "You're grouped. Stopped whispering for " .. kinds[lane.service]:lower() .. ".")
          break
        end
      end
    end
    checkGroup()
  elseif event == "PLAYER_LOGOUT" and db then
    db.gold, db.silver = gold:GetText(), silver:GetText()
  end
end)
