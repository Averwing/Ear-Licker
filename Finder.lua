-- Party finder (warlocks only): an arrow and distance for each party member
local WHITE = "Interface\\Buttons\\WHITE8X8"
local hidden, wasGrouped = false, false

local box = CreateFrame("Frame", "EarLickerFinder", UIParent, "BackdropTemplate")
box:SetSize(250, 60)
box:SetPoint("TOP", 0, -90)
box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
box:SetBackdropColor(0.055, 0.045, 0.042, 0.92)
box:SetBackdropBorderColor(1, 0.48, 0.12, 0.8)
box:SetMovable(true)
box:EnableMouse(true)
box:SetClampedToScreen(true)
box:RegisterForDrag("LeftButton")
box:SetScript("OnDragStart", box.StartMoving)
box:SetScript("OnDragStop", box.StopMovingOrSizing)
box:Hide()

local title = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
title:SetPoint("TOPLEFT", 10, -8)
title:SetText("|cffff7a1fFind your helper|r")
local close = CreateFrame("Button", nil, box)
close:SetSize(20, 20)
close:SetPoint("TOPRIGHT", -4, -4)
close:SetNormalFontObject("GameFontHighlight")
close:SetText("X")
close:SetScript("OnClick", function() hidden = true; box:Hide() end)

local rows = {}
for i = 1, 4 do
  local row = CreateFrame("Frame", nil, box)
  row:SetSize(236, 30)
  row:SetPoint("TOPLEFT", 8, -28 - (i - 1) * 32)
  row.arrow = row:CreateTexture(nil, "ARTWORK")
  row.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
  row.arrow:SetSize(30, 30)
  row.arrow:SetPoint("LEFT")
  row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.text:SetPoint("LEFT", 36, 0)
  rows[i] = row
end

local function secret(v) return issecretvalue and issecretvalue(v) end

-- returns yards and arrow angle, or nil if the game won't say
local function locate(unit)
  local y1, x1, _, map1 = UnitPosition("player")
  local y2, x2, _, map2 = UnitPosition(unit)
  local facing = GetPlayerFacing()
  if secret(y1) or secret(y2) or secret(facing) then return end
  if not (y1 and y2 and facing) or map1 ~= map2 then return end
  local north, west = y2 - y1, x2 - x1
  return math.sqrt(north * north + west * west), math.atan2(west, north) - facing
end

-- the game's own on-screen pin, moved along with the chosen party member
local target, pinned, lastX, lastY, lastMap, pinAt = nil, false, nil, nil, nil, 0
local function clearPin()
  if pinned then C_Map.ClearUserWaypoint() end -- only remove a pin we placed
  pinned, lastX, lastY, lastMap = false, nil, nil, nil
end
local function movePin(yards)
  if not (C_Map.SetUserWaypoint and C_SuperTrack and UiMapPoint) then return end
  if yards and yards <= 8 then clearPin() return end
  if GetTime() - pinAt < 1 then return end
  pinAt = GetTime()
  local mapID = C_Map.GetBestMapForUnit(target)
  local pos = mapID and C_Map.GetPlayerMapPosition(mapID, target)
  if not pos or not C_Map.CanSetUserWaypointOnMap(mapID) then clearPin() return end
  local x, y = pos:GetXY()
  if secret(x) or secret(y) then return end
  if pinned and mapID == lastMap and math.abs(x - lastX) + math.abs(y - lastY) < 0.002 then return end
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x, y))
  C_SuperTrack.SetSuperTrackedUserWaypoint(true)
  pinned, lastX, lastY, lastMap = true, x, y, mapID
end
for _, row in ipairs(rows) do
  row:EnableMouse(true)
  row:SetScript("OnMouseUp", function(self)
    target, pinAt = self.unit, 0 -- click a name to move the marker to them
  end)
end

-- true only for someone I asked for a port, water or food in the last 30 minutes
local function isHelper(unit)
  local helpers = EarLickerDB and EarLickerDB.helpers
  local first, full = UnitName(unit), GetUnitName(unit, true)
  if not (helpers and first and full) or secret(first) or secret(full) then return false end
  full = Ambiguate(full, "none")
  for name, at in pairs(helpers) do
    if time() - at < 1800 and (name == full or name:find(first .. " ", 1, true) == 1) then return true end
  end
  return false
end

local function isWarlock() return select(2, UnitClass("player")) == "WARLOCK" end

local function refresh()
  local grouped = IsInGroup() and not IsInRaid()
  if grouped and not wasGrouped then hidden = false end -- new party, show again
  wasGrouped = grouped
  if not grouped or not isWarlock() or hidden or IsInInstance() or (EarLickerDB and EarLickerDB.noTracker) then clearPin() box:Hide() return end
  if not (target and UnitExists(target) and isHelper(target)) then target = nil end
  local n = 0
  for i = 1, 4 do
    local unit = "party" .. i
    if UnitExists(unit) and isHelper(unit) then
      target = target or unit
      n = n + 1
      local row, name = rows[n], UnitName(unit)
      local yards, angle = locate(unit)
      row.unit = unit
      if unit == target then
        if UnitIsConnected(unit) then movePin(yards) else clearPin() end
        name = "> " .. name
      end
      row.arrow:SetShown(yards ~= nil and yards > 8)
      if not UnitIsConnected(unit) then
        row.text:SetText(name .. ": offline")
      elseif not yards then
        local mapID = C_Map.GetBestMapForUnit(unit)
        local info = mapID and C_Map.GetMapInfo(mapID)
        row.text:SetText(name .. ": " .. (info and info.name or "location unknown"))
      elseif yards <= 8 then
        row.text:SetText("|cff55ff55" .. name .. ": right here|r")
      else
        row.arrow:SetRotation(angle)
        row.text:SetText(("%s: %d yards"):format(name, yards))
      end
      row:Show()
    end
  end
  if n == 0 then clearPin() end
  for i = n + 1, 4 do rows[i]:Hide() end
  box:SetHeight(32 + n * 32)
  box:SetShown(n > 0)
end

C_Timer.NewTicker(0.1, refresh)

SLASH_EARLICKERFIND1 = "/elfind" -- bring the panel back after closing it
SlashCmdList.EARLICKERFIND = function() hidden = false; refresh() end
