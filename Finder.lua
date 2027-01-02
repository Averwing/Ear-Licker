-- The tracker: a compass that points to the mage, warlock, enchanter or rogue you asked, once they're in your group,
-- and a mage to the customer who asked them
local _, ns = ...
local hidden, wasGrouped = false, false
local HERE = 8 -- yards: close enough

local box = CreateFrame("Frame", "EarLickerFinder", UIParent)
box:SetSize(318, 134)
box:SetPoint("TOP", 0, -90)
ns.nine(box, "panel", 12)
box:SetMovable(true)
box:EnableMouse(true)
box:SetClampedToScreen(true)
box:RegisterForDrag("LeftButton")
box:SetScript("OnDragStart", box.StartMoving)
box:SetScript("OnDragStop", box.StopMovingOrSizing)
box:Hide()

local dial = ns.map(box:CreateTexture(nil, "ARTWORK"), "Dial")
dial:SetSize(104, 104)
dial:SetPoint("TOPLEFT", 14, -15)
local arrow = ns.map(box:CreateTexture(nil, "OVERLAY"), "Arrow")
arrow:SetSize(104, 104)
arrow:SetPoint("CENTER", dial)
local star = ns.put(box, "star_on", "OVERLAY", 46) -- takes the arrow's place on arrival
star:SetPoint("CENTER", dial)
local unknown = ns.text(box, 40, ns.GOLD, true)
unknown:SetPoint("CENTER", dial)
unknown:SetText("?")

local nameText = ns.text(box, 18, ns.GOLD)
nameText:SetPoint("TOPLEFT", 130, -17)
nameText:SetWidth(150)
nameText:SetJustifyH("LEFT")
if nameText.SetWordWrap then nameText:SetWordWrap(false) end
local pic = ns.put(box, "sq_water", "ARTWORK", 22)
pic:SetPoint("TOPLEFT", 130, -40)
local kindText = ns.text(box, 14, ns.CREAM)
kindText:SetPoint("LEFT", pic, "RIGHT", 6, 0)
local bigText = ns.text(box, 21, ns.CREAM)
bigText:SetPoint("TOPLEFT", 130, -66)
local smallText = ns.text(box, 13, { 0.85, 0.75, 0.56 })
smallText:SetPoint("TOPLEFT", 130, -90)
local BAR = 172 -- fills up on the way there
local barBack = box:CreateTexture(nil, "ARTWORK")
barBack:SetColorTexture(0.06, 0.04, 0.02, 0.9)
barBack:SetSize(BAR, 7)
barBack:SetPoint("TOPLEFT", 130, -111)
local bar = box:CreateTexture(nil, "OVERLAY")
bar:SetSize(1, 7)
bar:SetPoint("TOPLEFT", barBack)
ns.button(box, "X", 24, 22, 284, -10, function() hidden = true; box:Hide() end, "btn", 12)

-- enchanters and rogues get their own colours, Waypoint at his work, and their own mark
local LOOKS = {
  mage = { marker = 1, word = "star", who = "mage" },
  cust = { marker = 1, word = "star", who = "customer", label = "Your customer", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" },
  ench = { marker = 3, word = "diamond", who = "enchanter", tint = { 0.78, 0.45, 1 }, face = "Enchant",
    served = "enchServed", label = "Enchant", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3" },
  pick = { marker = 5, word = "moon", who = "rogue", tint = { 1, 0.76, 0.22 }, face = "Rogue",
    served = "pickServed", label = "Lockbox", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_5" },
}
local face = box:CreateTexture(nil, "OVERLAY", nil, 2)
face:SetSize(50, 50)
face:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 6, -16) -- peeking over the top corner
face:Hide()
local worn_look
local function dress(look)
  if worn_look == look then return end
  worn_look = look
  local c = look.tint
  local function colour(t)
    if t.SetDesaturated then t:SetDesaturated(c and true or false) end
    if c then t:SetVertexColor(c[1], c[2], c[3]) else t:SetVertexColor(1, 1, 1) end
  end
  for _, t in ipairs(box.skin.pieces) do colour(t) end
  colour(dial)
  if c then nameText:SetTextColor(math.min(1, c[1] + 0.2), math.min(1, c[2] + 0.35), math.min(1, c[3] + 0.3))
  else nameText:SetTextColor(unpack(ns.GOLD)) end
  if look.face then ns.map(face, look.face) end
  ns.outfit(face, look.face)
  face:SetShown(look.face and true or false)
end

-- anyone else I asked who is also here: click to follow them instead
local rows = {}
local target, pinAt = nil, 0
for i = 1, 3 do
  rows[i] = ns.button(box, "", 290, 24, 14, -124 - (i - 1) * 27, function(self) target, pinAt = self.unit, 0 end, "btn", 13)
end

local function secret(v) return issecretvalue and issecretvalue(v) end

-- "Mark with a star": the game's own marker over their head, which needs no nameplates. Addons may not place it
-- by themselves, only through a real click on a button like this one. The "insecure" kind of button works outside
-- of combat only, but leaves the compass free to open, close and move during a fight.
local mark
do
  local ok, b = pcall(CreateFrame, "Button", "EarLickerMarkButton", box, "InsecureActionButtonTemplate")
  if ok and b then
    mark = b
    ns.dress(b, "btn", 13)
    b:SetSize(290, 24)
    b:SetPoint("TOPLEFT", 14, -124)
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "raidtarget") -- the game's own action for this; "/tm" from an addon's button gets refused
    b:SetAttribute("marker", 1)
    b:SetAttribute("action", "toggle")
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      local look = self.look or LOOKS.mage
      GameTooltip:SetText((look.word:gsub("^%l", string.upper)) .. " above their head")
      GameTooltip:AddLine("Makes your " .. look.who .. " easy to spot. Everyone in your party sees it. Click again to take it off.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:HookScript("PostClick", function(self)
      local unit, had, look = self.unit, self.starred, self.look or LOOKS.mage
      C_Timer.After(1.5, function()
        local now = unit and UnitExists(unit) and GetRaidTargetIndex(unit)
        if unit and not secret(now) and not had and now ~= look.marker then
          print("Ear Licker Services: the game didn't place the " .. look.word .. ". You can right-click their portrait and pick a marker there.")
        end
      end)
    end)
  end
end
-- only for someone the addon found for me, not one I asked in a dungeon or raid group
local function showMark(unit, job, look)
  if not mark then return false end
  local on = job ~= nil and not job.grouped
  mark:SetShown(on)
  if not on then return false end
  if mark.unit ~= unit then
    mark.unit = unit
    mark:SetAttribute("unit", unit)
  end
  if mark.look ~= look then
    mark.look = look
    mark:SetAttribute("marker", look.marker)
  end
  local index = GetRaidTargetIndex(unit)
  mark.starred = not secret(index) and index == look.marker
  mark:SetText(mark.starred and ("Take off the " .. look.word) or ("Mark with a " .. look.word))
  mark:SetEnabled(not InCombatLockdown())
  mark:SetAlpha(InCombatLockdown() and 0.5 or 1)
  return true
end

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
local pinned, lastX, lastY, lastMap = false, nil, nil, nil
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
local KINDS = { Water = { "sq_water", "Water" }, Food = { "sq_food", "Food" }, ["Mage port"] = { "sq_port", "Portal" } }
-- who I asked in the last 30 minutes: name, the request, and which service (nil means nobody here)
local function helperName(unit)
  local db = EarLickerDB
  local first, full = UnitName(unit), GetUnitName(unit, true)
  if secret(first) or secret(full) or not (db and db.helpers and first and full) then return end
  full = Ambiguate(full, "none")
  local function is(name) return name == full or name:find(first .. " ", 1, true) == 1 end
  local found, job, kind, when = nil, nil, nil, 0
  for name, at in pairs(db.helpers) do
    if time() - at < 1800 and at > when and is(name) then
      local j = db.served and db.served[name]
      if not (j and (j.kind == "Warlock summon" or j.grouped)) then found, job, kind, when = name, j, LOOKS.mage, at end -- a summon brings me to them
    end
  end
  for _, look in ipairs({ LOOKS.ench, LOOKS.pick }) do
    for name, j in pairs(db[look.served] or {}) do -- whoever I asked last wins; done once the trade has happened
      if not j.done and time() - j.at < 1800 and j.at > when and is(name) then found, job, kind, when = name, j, look, j.at end
    end
  end
  if select(2, UnitClass("player")) == "MAGE" then -- my customer: a warlock's is far away until the summon
    for name, j in pairs(db.requested or {}) do
      if not j.done and not j.grouped and time() - j.at < 1800 and j.at > when and is(name) then found, job, kind, when = name, j, LOOKS.cust, j.at end
    end
  end
  return found, job, kind
end

local function color(yards) -- orange far away, gold on the way, green nearly there
  if yards > 150 then return 1, 0.55, 0.2 elseif yards > 40 then return 1, 0.84, 0.35 end
  return 0.45, 0.95, 0.4
end
local function away(yards)
  local speed = GetUnitSpeed and GetUnitSpeed("player")
  if not speed or secret(speed) or speed < 7 then speed = 7 end -- running
  local s = yards / speed
  if s >= 90 then return ("about %d minutes away"):format(math.floor(s / 60 + 0.5)) end
  return ("about %d seconds away"):format(math.max(5, math.floor(s / 5 + 0.5) * 5))
end
local function place(unit)
  local mapID = C_Map.GetBestMapForUnit(unit)
  local info = mapID and not secret(mapID) and C_Map.GetMapInfo(mapID)
  return info and info.name
end

-- A halo over the mage's head once they're near. Addons may not place the game's own raid markers,
-- so it hangs on the name above the player, and only shows for people who have friendly names switched on.
-- (v1.2.6 to v1.3.0 switched them on by themselves, but the game can only do that for everybody at once.)
local NEAR = 60 -- yards
local halo = CreateFrame("Frame", nil, UIParent)
halo:SetSize(84, 42)
halo:Hide()
local haloPic = ns.map(halo:CreateTexture(nil, "OVERLAY"), "Halo")
haloPic:SetSize(84, 42)
haloPic:SetPoint("CENTER")
halo:SetScript("OnUpdate", function()
  local t = GetTime()
  haloPic:SetPoint("CENTER", 0, 3 * math.sin(t * 2.5))
  haloPic:SetAlpha(0.85 + 0.15 * math.sin(t * 4))
end)
local worn
local function haloOff()
  if worn then worn = nil; halo:Hide(); halo:SetParent(UIParent); halo:ClearAllPoints() end
end

local setVar = (C_CVar and C_CVar.SetCVar) or SetCVar
local function namesBack() -- undo what an older version may have left switched on
  local db = EarLickerDB
  if not (db and db.names) or InCombatLockdown() then return end
  for name, old in pairs(db.names) do pcall(setVar, name, old) end
  db.names = nil
end

-- the game won't look up the nameplate of a party member, so go by the name on each nameplate in view
local function plateFrame(name)
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
    if not (plate.IsForbidden and plate:IsForbidden()) then
      local frame, unit = plate.UnitFrame, plate.namePlateUnitToken
      if frame and unit and not secret(unit) and not (frame.IsForbidden and frame:IsForbidden()) then
        local full = GetUnitName(unit, true)
        if full and not secret(full) and Ambiguate(full, "none") == name and UnitIsPlayer(unit) then return frame end
      end
    end
  end
end
local function wearHalo(name, yards)
  if not yards or yards > NEAR then haloOff() return end
  local ok, frame = pcall(plateFrame, name) -- a halo is only decoration: it must never stop the compass
  if not ok or not frame then haloOff() return end
  if worn == frame then return end
  worn = frame
  halo:SetParent(frame)
  if halo.SetIgnoreParentAlpha then halo:SetIgnoreParentAlpha(true) end
  halo:ClearAllPoints()
  halo:SetPoint("BOTTOM", frame, "TOP", 0, 6)
  halo:Show()
end
local function stopAll() clearPin() haloOff() ns.guideUnit = nil end -- guideUnit: who the minimap path leads to

local turn, wanted -- the arrow glides to where it should point
local followed, start = nil, 0
local function paint(unit, name, job, look)
  if followed ~= name then followed, start, turn = name, 0, nil end
  local kind = KINDS[job and job.kind] or KINDS["Mage port"]
  local label = kind[2]
  if job and (job.kind == "Water" or job.kind == "Food") and job.also and #job.also > 0 then label = "Food and water" end
  dress(look)
  if look.icon then
    pic:SetTexture(look.icon)
    pic:SetTexCoord(0, 1, 0, 1)
    label = job and job.kind or look.label
    if #label > 20 then label = label:gsub("^Enchant ", "") end
    if #label > 22 then label = label:sub(1, 20) .. ".." end
  else
    ns.art(pic, kind[1])
  end
  nameText:SetText(name)
  kindText:SetText(label)
  local online = UnitIsConnected(unit)
  local yards, angle
  if online then yards, angle = locate(unit) end
  if online then movePin(yards) else clearPin() end
  wearHalo(name, yards)
  local here = yards and yards <= HERE
  wanted = yards and not here and angle or nil
  arrow:SetShown(wanted ~= nil)
  star:SetShown(here and true or false)
  unknown:SetShown(not yards)
  barBack:SetShown(yards ~= nil)
  bar:SetShown(yards ~= nil)
  if not yards then
    bigText:SetText(online and "Too far to point" or "Offline")
    bigText:SetTextColor(unpack(ns.CREAM))
    local where = online and place(unit)
    smallText:SetText(online and (where and "They're in " .. where or "Location unknown") or "Waiting for them to come back")
    return
  end
  start = math.max(start, yards, 30)
  local r, g, b = color(yards)
  arrow:SetVertexColor(r, g, b)
  bar:SetColorTexture(r, g, b, 1)
  bar:SetWidth(math.max(1, BAR * (here and 1 or 1 - yards / start)))
  bigText:SetTextColor(r, g, b)
  if here then
    bigText:SetText("Right here!")
    smallText:SetText("Say hello to " .. name:match("^[^%s%-]+"))
  else
    bigText:SetText(math.floor(yards + 0.5) .. " yards")
    smallText:SetText(away(yards))
  end
end

box:SetScript("OnUpdate", function(_, elapsed)
  if wanted then
    turn = turn or wanted
    local diff = (wanted - turn + math.pi) % (2 * math.pi) - math.pi -- the short way round
    turn = turn + diff * math.min(1, elapsed * 12)
    arrow:SetRotation(turn)
  end
  star:SetAlpha(0.75 + 0.25 * math.sin(GetTime() * 5))
end)

local function refresh()
  namesBack()
  local grouped = IsInGroup() and not IsInRaid()
  if grouped and not wasGrouped then hidden = false end -- new party, show again
  wasGrouped = grouped
  if not grouped or hidden or IsInInstance() or (EarLickerDB and EarLickerDB.noTracker) then stopAll() box:Hide() return end
  local found = {}
  for i = 1, 4 do
    local unit = "party" .. i
    if UnitExists(unit) then
      local name, job, look = helperName(unit)
      if name then found[#found + 1] = { unit = unit, name = name, job = job, look = look } end
    end
  end
  if #found == 0 then stopAll() box:Hide() return end
  local main = found[1]
  for _, f in ipairs(found) do if f.unit == target then main = f end end
  target = main.unit
  ns.guideUnit = main.unit
  paint(main.unit, main.name, main.job, main.look)
  local room = showMark(main.unit, main.job, main.look) and 27 or 0 -- the button sits above the other names
  local n = 0
  for _, f in ipairs(found) do
    if f ~= main then
      n = n + 1
      local yards = UnitIsConnected(f.unit) and locate(f.unit)
      rows[n].unit = f.unit
      rows[n]:SetText(f.name .. (yards and (" - " .. math.floor(yards + 0.5) .. " yards") or ""))
      rows[n]:SetPoint("TOPLEFT", 14, -124 - room - (n - 1) * 27)
      rows[n]:Show()
    end
  end
  for i = n + 1, 3 do rows[i]:Hide() end
  box:SetHeight(134 + room + n * 27)
  box:Show()
end

C_Timer.NewTicker(0.1, refresh)
-- Water, food and the tip for a portal change hands in a trade, so open it once I'm standing with the mage I asked (they have to be in my group,
-- the game doesn't say where other people are). Only when nobody is busy, and at most twice, so closing it means closing it.
do
  local TRADE_YARDS, still, tried = 7, 0, nil
  local wait = CreateFrame("Frame")
  wait:RegisterEvent("TRADE_SHOW")
  wait:SetScript("OnEvent", function() -- any trade with them counts, also one they opened
    local with = EarLickerDB and UnitName("NPC")
    if not with or secret(with) then return end
    for name, job in pairs(EarLickerDB.served) do
      if name == with or name:find(with .. " ", 1, true) == 1 then job.opened = 2 end
    end
  end)
  local function casting(unit) -- making water, opening a portal... a hidden spell is still a spell
    local cast, channel = UnitCastingInfo and UnitCastingInfo(unit), UnitChannelInfo and UnitChannelInfo(unit)
    return secret(cast) or secret(channel) or cast ~= nil or channel ~= nil
  end
  local function wants(job) -- a portal only needs a trade for the tip I promised
    if job.done or (job.opened or 0) >= 2 then return false end
    return job.kind == "Water" or job.kind == "Food" or job.kind == "Mage port" and job.tip and not job.tipped
  end
  local function busy(unit)
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or UnitIsDeadOrGhost(unit) then return true end
    if TradeFrame and TradeFrame:IsShown() or MerchantFrame and MerchantFrame:IsShown() then return true end
    local speed = GetUnitSpeed("player")
    if secret(speed) or speed > 0 then return true end
    if casting("player") then return true end
    for i = 1, 4 do -- let the mage finish, and anyone else in my group who is close by
      local other = "party" .. i
      if UnitExists(other) and casting(other) then
        local yards = locate(other)
        if other == unit or not yards or yards <= 40 then return true end
      end
    end
  end
  C_Timer.NewTicker(0.5, function()
    local db = EarLickerDB
    if not db or not db.served or db.noTrade or not IsInGroup() or IsInRaid() or IsInInstance() then still = 0 return end
    for i = 1, 4 do
      local unit = "party" .. i
      local name, job = nil, nil
      if UnitExists(unit) then name, job = helperName(unit) end
      if job and wants(job) and GetTime() - (tried or -60) > 15 then
        local yards = UnitIsConnected(unit) and locate(unit)
        if yards and yards <= TRADE_YARDS and not busy(unit) then
          still = still + 1
          if still < 3 then return end -- standing together for a second
          still, tried, job.opened = 0, GetTime(), (job.opened or 0) + 1
          InitiateTrade(unit)
          return
        end
      end
    end
    still = 0
  end)
end

SLASH_EARLICKERFIND1 = "/elfind" -- bring the panel back after closing it
SlashCmdList.EARLICKERFIND = function() hidden = false; refresh() end
