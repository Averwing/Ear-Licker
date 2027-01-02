local _, ns = ...
-- A dotted path on the minimap to whoever the compass points at: my helper, or my customer.
-- It follows ground that other add-ons know how to walk, when one of them has a way: Long Overdue, Pack Rat or
-- Shortest Path Forever. Otherwise it goes straight there. Long Overdue, Pack Rat and Pay Dirt put their own minimap
-- path away while this one shows (they ask EarLickerAPI.Guiding), and carry on afterwards.
local DOT = "Interface\\AddOns\\EarLicker\\Textures\\Dot"
local COLOR = { 0.3, 0.92, 1 } -- light blue, so it isn't mistaken for anyone else's path
local GAP, SIZE, EDGE, MOST = 9, 6, 0.92, 60 -- dots: pixels apart, size, how far out on the minimap, how many
local NEAR, FAR = 8, 2000 -- yards: no path closer than this or farther away
local MOVED, LOST, AGAIN = 20, 35, 3 -- look for a new way: they moved this far, I strayed this far, seconds between

local frame, dots, shown = nil, {}, 0
local way -- { land, goal = { north, west }, line = { { north, west }, ... } or nil, at }
local asked -- the request Shortest Path is working on

local function secret(v) return issecretvalue and issecretvalue(v) end
local function where(unit)
  local north, west, _, land = UnitPosition(unit)
  if secret(north) or secret(west) or secret(land) or not north or not west then return end
  return north, west, land
end
local function apart(n1, w1, n2, w2) return math.sqrt((n1 - n2) ^ 2 + (w1 - w2) ^ 2) end

-- Long Overdue's and Pack Rat's learned ways: a list of points, { land, north, west } or { north, west }
local function learned(land, n1, w1, n2, w2)
  for _, api in ipairs({ rawget(_G, "LongOverdueAPI") or false, rawget(_G, "PackRatAPI") or false }) do
    if type(api) == "table" and type(api.WalkPath) == "function" then
      local ok, list = pcall(api.WalkPath, land, n1, w1, n2, w2) -- a mistake over there must not stop the compass
      if ok and type(list) == "table" and #list > 1 then
        local line = {}
        for _, p in ipairs(list) do
          local north, west = p[1], p[2]
          if p[3] then north, west = p[2], p[3] end
          if type(north) ~= "number" or type(west) ~= "number" then return end
          line[#line + 1] = { north, west }
        end
        return line
      end
    end
  end
end

local function onMap(land, north, west)
  if not (C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
  local ok, map, at = pcall(C_Map.GetMapPosFromWorldPos, land, CreateVector2D(north, west))
  if not ok or not map or not at then return end
  local x, y = at:GetXY()
  if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return { map = map, x = x, y = y } end
end
-- Shortest Path Forever works it out a little at a time and answers later. My own journey there is left alone.
local function ask(mine, land, n1, w1, n2, w2)
  local theirs = rawget(_G, "ShortestPathForever")
  local api = type(theirs) == "table" and theirs.API
  if type(api) ~= "table" or type(api.WalkPath) ~= "function" then return end
  local from, to = onMap(land, n1, w1), onMap(land, n2, w2)
  if not from or not to then return end
  asked = mine
  pcall(api.WalkPath, "EarLicker", from, to, function(path)
    if asked ~= mine then return end
    asked = nil
    local line = {}
    for _, p in ipairs(path and path.waypoints or {}) do
      local ok, continent, at = pcall(C_Map.GetWorldPosFromMapPos, p.map, CreateVector2D(p.x, p.y))
      if ok and at and continent == land then
        local north, west = at:GetXY()
        line[#line + 1] = { north, west }
      end
    end
    if #line > 1 then mine.line = line end
  end)
end

-- the part still ahead of me: from the nearest spot on the line to its end. Also how far off it I am
local function ahead(line, north, west)
  local best, from, bn, bw = math.huge, nil, nil, nil
  for i = 1, #line - 1 do
    local a, b = line[i], line[i + 1]
    local dn, dw = b[1] - a[1], b[2] - a[2]
    local long = dn * dn + dw * dw
    local t = long > 0 and math.max(0, math.min(1, ((north - a[1]) * dn + (west - a[2]) * dw) / long)) or 0
    local n, w = a[1] + dn * t, a[2] + dw * t
    local off = apart(n, w, north, west)
    if off <= best then best, from, bn, bw = off, i + 1, n, w end
  end
  if not from then return nil, best end
  local rest = { { north, west }, { bn, bw } }
  for i = from, #line do rest[#rest + 1] = line[i] end
  return rest, best
end

-- the points from me to them right now
local function route(north, west, land, tn, tw)
  local now, far = GetTime(), apart(north, west, tn, tw)
  local rest, off
  if way and way.land == land and way.line then rest, off = ahead(way.line, north, west) end
  local stale = not way or way.land ~= land or apart(way.goal[1], way.goal[2], tn, tw) > MOVED or (off and off > LOST)
  if stale and far > 40 and (not way or now - way.at > AGAIN) then
    way = { land = land, goal = { tn, tw }, at = now }
    way.line = learned(land, north, west, tn, tw)
    if not way.line then ask(way, land, north, west, tn, tw) end
    rest, off = nil, nil
    if way.line then rest, off = ahead(way.line, north, west) end
  end
  if far <= 40 or not rest or off > LOST then return { { north, west }, { tn, tw } } end
  rest[#rest + 1] = { tn, tw } -- they may have moved a few steps since
  return rest
end

local function hide(from)
  for i = from, #dots do dots[i]:Hide() end
end
local function clear()
  if shown > 0 then hide(1) end
  shown = 0
end

local function draw()
  local unit = ns.guideUnit -- set by the compass
  if not unit or not UnitExists(unit) or not UnitIsConnected(unit) then way = nil; clear() return end
  local north, west, land = where("player")
  local tn, tw, theirs = where(unit)
  local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
  if not north or not tn or land ~= theirs or not radius or secret(radius) or radius <= 0 then clear() return end
  local far = apart(north, west, tn, tw)
  if far <= NEAR or far > FAR then clear() return end
  local cos, sin = 1, 0
  if GetCVarBool and GetCVarBool("rotateMinimap") then
    local facing = GetPlayerFacing()
    if not facing or secret(facing) then clear() return end
    cos, sin = math.cos(facing), math.sin(facing)
  end
  if not frame then
    frame = CreateFrame("Frame", nil, Minimap)
    frame:SetAllPoints()
    frame:SetFrameLevel(Minimap:GetFrameLevel() + 2)
  end
  local list = route(north, west, land, tn, tw)
  local half = Minimap:GetWidth() / 2
  local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
  local function spot(p) -- 0,0 is me, 1 is the edge
    local up, right = p[1] - north, west - p[2]
    return (right * cos + up * sin) / radius, (up * cos - right * sin) / radius
  end
  -- Counted from their end, not mine: the dots stay put on the ground while I walk, instead of crawling along
  local used, carry = 0, 0
  local x1, y1 = spot(list[#list])
  for i = #list - 1, 1, -1 do
    local x2, y2 = spot(list[i])
    local long = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) * half
    local d = carry
    while d < long and used < MOST do
      local x, y = x1 + (x2 - x1) * d / long, y1 + (y2 - y1) * d / long
      local inside
      if square then inside = math.abs(x) < EDGE and math.abs(y) < EDGE else inside = x * x + y * y < EDGE * EDGE end
      if inside and (x * x + y * y) * half * half > 36 then -- not on top of my own arrow
        used = used + 1
        local dot = dots[used]
        if not dot then
          dot = frame:CreateTexture(nil, "OVERLAY")
          dot:SetTexture(DOT)
          dot:SetVertexColor(COLOR[1], COLOR[2], COLOR[3])
          dot:SetSize(SIZE, SIZE)
          dots[used] = dot
        end
        dot:SetPoint("CENTER", Minimap, "CENTER", x * half, y * half)
        dot:Show()
      end
      d = d + GAP
    end
    carry = d - long
    x1, y1 = x2, y2
  end
  hide(used + 1)
  shown = used
end

CreateFrame("Frame"):SetScript("OnUpdate", function()
  if not EarLickerDB then return end
  if EarLickerDB.noPath then if shown > 0 then clear() end return end
  if ns.guideUnit or shown > 0 then draw() end
end)

-- For other add-ons: is Ear Licker leading the way on the minimap right now?
EarLickerAPI = EarLickerAPI or {}
function EarLickerAPI.Guiding() return shown > 0 end
