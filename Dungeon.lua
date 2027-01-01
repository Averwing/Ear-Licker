local _, ns = ...
local core = ns.core -- shared with EarLicker.lua

-- In a dungeon or raid with a mage in the group, a little mascot offers water and food at the start,
-- and a portal after the last boss. When a warlock got there first and I am far away, it offers to ask for a summon. Always free: they are your group.
-- Any of these names in the boss's name means the dungeon (or that wing) is finished.
local LAST = {
  "bazzalan", "edwin vancleef", "mutanus", "archmage arugal", "bazil thredd", "aku'mai", "thermaplugg", "bloodmage thalnos",
  "arcanist doan", "herod", "commander mograine", "inquisitor whitemane", "charlga razorflank", "princess theradras", "archaedas",
  "alzzin", "king gordok", "tortheldrin", "amnennar", "rivendare", "balnazzar", "ukorz sandscalp", "dagran thaurissan",
  "shade of eranikus", "darkmaster gandling", "overlord wyrmthalak", "general drakkisath",
  -- new in World of Warcraft: Forever
  "durgen dirgehammer", "rath'mael", "relic guardian", "shade of the archmage", "min'loth", "overlord mugg", "blazeroar",
  "varrox bleakhoof", "nanaya",
  -- raids
  "onyxia", "ragnaros", "nefarian", "ossirian", "c'thun", "kel'thuzad", "wild king", "valdrus blackthorne", "sonya darkhallow",
}
local EXACT = { ["hakkar"] = true } -- the Sunken Temple has an Avatar of Hakkar
-- mascots, in the order they are drawn in Textures/Mascots.tga (8 in a row)
local ORDER = { "cave", "banner", "ragefire", "wailing", "deadmines", "shadowfang", "blackfathom", "stockade", "gnomeregan", "kraul", "downs", "scarlet", "uldaman", "farrak", "maraudon", "sunken", "depths", "spire", "diremaul", "scholo", "stratholme", "onyxia", "molten", "blackwing", "gurub", "ruins", "ahnqiraj", "naxx", "thanes", "lordaeron", "excavation", "dalaran", "drowned", "krolok", "alcaz", "blackmaw", "shaper", "barrow", "hyjal" }
local NAMES = {
  cave = "Waypoint", banner = "Captain Mane", ragefire = "Cinder", wailing = "Snoozle", deadmines = "Patches",
  shadowfang = "Howie", blackfathom = "Bubbles", stockade = "Bandit", gnomeregan = "Sprocket", kraul = "Bramble",
  downs = "Rattles", scarlet = "Rosie", uldaman = "Pebble", farrak = "Dusty", maraudon = "Gemma",
  sunken = "Dozer", depths = "Digsby", spire = "Smokey", diremaul = "Paige", scholo = "Professor Flap",
  stratholme = "Wick", onyxia = "Shelly", molten = "Bloop", blackwing = "Prism", gurub = "Stripes",
  ruins = "Goldie", ahnqiraj = "Blinky", naxx = "Frostina", thanes = "Grumbeard", lordaeron = "King Caw",
  excavation = "Hopsworth", dalaran = "Whiskerwand", drowned = "Inky", krolok = "Meatball", alcaz = "Pinchy",
  blackmaw = "Bumble", shaper = "Chomper", barrow = "Luna", hyjal = "Clover",
}
local MASCOT = {} -- by the game's number for the place, so it works in every language
for id, key in pairs({ [389] = "ragefire", [43] = "wailing", [36] = "deadmines", [33] = "shadowfang", [48] = "blackfathom",
  [34] = "stockade", [90] = "gnomeregan", [47] = "kraul", [129] = "downs", [189] = "scarlet", [1001] = "scarlet", [1004] = "scarlet",
  [70] = "uldaman", [209] = "farrak", [349] = "maraudon", [109] = "sunken", [230] = "depths", [229] = "spire", [429] = "diremaul",
  [289] = "scholo", [1007] = "scholo", [329] = "stratholme", [249] = "onyxia", [409] = "molten", [469] = "blackwing",
  [309] = "gurub", [509] = "ruins", [531] = "ahnqiraj", [533] = "naxx" }) do MASCOT[id] = key end
local BY_NAME = { -- the new places, and a second way to find the old ones
  { "ragefire" }, { "wailing" }, { "deadmines" }, { "shadowfang" }, { "blackfathom" }, { "stockade" }, { "gnomeregan" },
  { "razorfen kraul", "kraul" }, { "razorfen downs", "downs" }, { "scarlet" }, { "uldaman" }, { "zul'farrak", "farrak" },
  { "maraudon" }, { "sunken" }, { "atal'hakkar", "sunken" }, { "blackrock depths", "depths" }, { "blackrock spire", "spire" },
  { "dire maul", "diremaul" }, { "scholomance", "scholo" }, { "stratholme" }, { "onyxia" }, { "molten" }, { "blackwing" },
  { "gurub" }, { "ruins of ahn", "ruins" }, { "ahn'qiraj", "ahnqiraj" }, { "naxxramas", "naxx" }, { "thanes" }, { "lordaeron" },
  { "excavation" }, { "dalaran" }, { "drowned" }, { "krol'dok", "krolok" }, { "alcaz" }, { "blackmaw" }, { "shaper", "shaper" },
  { "barrow" }, { "hyjal summit", "hyjal" },
}
-- city, its zone name, mage level needed for the portal
local CITIES = {
  Alliance = { { "Stormwind", "Stormwind City", 40 }, { "Ironforge", "Ironforge", 40 }, { "Darnassus", "Darnassus", 50 } },
  Horde = { { "Orgrimmar", "Orgrimmar", 40 }, { "Undercity", "Undercity", 40 }, { "Thunder Bluff", "Thunder Bluff", 50 } },
}
local NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true, DEMONHUNTER = true }

local function open(v) if not (issecretvalue and issecretvalue(v)) then return v end end -- nil when the game hides it
local function DB() return EarLickerDB end

local box = CreateFrame("Frame", "EarLickerDungeonBox", UIParent)
box:SetSize(476, 222)
box:SetPoint("CENTER", 0, -40)
ns.nine(box, "panel", 12)
box:SetFrameStrata("FULLSCREEN_DIALOG")
box:SetMovable(true)
box:EnableMouse(true)
box:SetClampedToScreen(true)
box:RegisterForDrag("LeftButton")
box:SetScript("OnDragStart", box.StartMoving)
box:SetScript("OnDragStop", box.StopMovingOrSizing)
box:Hide()
local badge = ns.map(box:CreateTexture(nil, "ARTWORK"), "Mascots")
badge:SetTexCoord(0.75, 1, 0.75, 1)
badge:SetSize(112, 112)
badge:SetPoint("TOPLEFT", 14, -38)
local pet = ns.map(box:CreateTexture(nil, "OVERLAY"), "Mascots")
pet:SetSize(104, 104)
pet:SetPoint("CENTER", badge, 0, 4)
local tag = ns.text(box, 16, ns.GOLD, true)
tag:SetPoint("TOP", badge, "BOTTOM", 0, -8)
local title = ns.text(box, 19, ns.GOLD)
title:SetPoint("TOPLEFT", 138, -20)
title:SetWidth(320)
title:SetJustifyH("LEFT")
local text = ns.text(box, 15, ns.CREAM)
text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
text:SetWidth(320)
text:SetJustifyH("LEFT")
text:SetSpacing(3)

local cities, ticks = {}, {} -- the last page and the first page
for i = 1, 3 do
  cities[i] = ns.button(box, "", 102, 28, 138 + (i - 1) * 108, -146, function(self) self.pick() end, "btn", 13)
end
local askButton
local function paintTicks()
  local any
  for _, b in ipairs(ticks) do
    b:SetText(ns.icon(b.on and "check_on" or "check_off", 18) .. " " .. b.name)
    any = any or b.on
  end
  askButton:SetEnabled(any and true or false)
end
for i, name in ipairs({ "Water", "Food" }) do
  ticks[i] = ns.button(box, name, 102, 28, 138, -146, function(self) self.on = not self.on; paintTicks() end, "btn", 14)
  ticks[i].name = name
end
askButton = ns.button(box, "Ask my mage", 150, 26, 138, -182, function() box.ask() end, "btn", 14)
ns.button(box, "No thanks", 102, 26, 354, -182, function() box.answered() end, "btn", 14)

local function petFor(name)
  for _, e in ipairs(BY_NAME) do
    if name:lower():find(e[1], 1, true) then return e[2] or e[1] end
  end
end
local place = {} -- name and mascot of the dungeon or raid I'm in
local function look4place()
  local name, kind, _, _, _, _, _, id = GetInstanceInfo()
  name, id = open(name), open(id)
  if not name or not IsInInstance() then return "cave" end
  if place.name ~= name then
    place.name, place.pet = name, MASCOT[id]
    place.pet = place.pet or petFor(name) or (kind == "raid" and "banner" or "cave")
  end
  return place.pet, name
end
local THE = { "^Deadmines", "^Stockade", "^Drowned", "^Barrow", "^Ruins of", "^Temple of", "^City of", "^Hall of", "^Excavation" }
local function nice(name) -- "The Stockade" and "Stockade" both read as "the Stockade"
  name = name:gsub("^The ", "the ")
  for _, start in ipairs(THE) do if name:find(start) then return "the " .. name end end
  return name
end
local function show(key, heading, body, answered)
  for i, k in ipairs(ORDER) do
    if k == key then
      local x, y = (i - 1) % 8 / 8, math.floor((i - 1) / 8) / 8
      ns.map(pet, "Mascots")
      pet:SetTexCoord(x, x + 0.125, y, y + 0.125)
      ns.outfit(pet, key)
    end
  end
  tag:SetText(NAMES[key])
  title:SetText(heading)
  local party = ns.holiday()
  if party then -- "Happy Halloween! I'm Cinder!"
    local n
    body, n = body:gsub("^Hi, my name is ", party.hello .. "! I'm ")
    if n == 0 then body = party.hello .. "! " .. body end
  end
  text:SetText(body)
  box.answered = function() answered() box:Hide() end
  box:Show()
end

-- mages (or warlocks) in my group, best rated first; in a raid everyone gets one by turn, so nobody gets all the whispers
local function helpers(wanted, test)
  local list, raid = {}, IsInRaid()
  for i = 1, raid and 40 or 4 do
    local unit = (raid and "raid" or "party") .. i
    if UnitExists(unit) and UnitIsConnected(unit) and not open(UnitIsUnit(unit, "player")) then -- never myself (a raid lists me too)
      local _, class = UnitClass(unit)
      local name, level = open(GetUnitName(unit, true)), open(UnitLevel(unit))
      if open(class) == wanted and name and level and (not test or test(unit, level)) then
        name = core.who(name)
        if not DB().off[name] then list[#list + 1] = { name = name, level = level, unit = unit } end -- off: they aren't taking requests
      end
    end
  end
  table.sort(list, function(a, b)
    if not raid then
      local ra, rb = core.score(a.name), core.score(b.name)
      if ra ~= rb then return ra > rb end
    end
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
  end)
  if raid and #list > 1 then
    for _ = 1, (UnitInRaid("player") or 0) % #list do table.insert(list, table.remove(list, 1)) end
  end
  return list
end

local function say(text, channel, name)
  if InCombatLockdown() or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
    print("|cffffb84dEar Licker Services:|r the game isn't letting add-ons talk right now. Try again in a moment.")
    return
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  send(text, channel, nil, name)
  return true
end
-- everyone here is in my group, so no message mentions the add-on
-- food and water are just for me, so that is a whisper
local function whisper(mage, ask)
  local msg = "Hey, could I get " .. ask .. ", please? :)"
  ns.sending(mage.name)
  if say(msg, "WHISPER", mage.name) then
    core.noteAsked(mage.name, "me")
    return true
  end
  ns.silent[ns.tabKey(mage.name)] = nil -- it wasn't sent after all
end

-- a thank-you once what I asked for is in my bags
local function thankLater(name, want)
  want.at = time()
  DB().thanks = DB().thanks or {}
  DB().thanks[name] = want
end

-- remember the request. "grouped": asked inside my own dungeon or raid group, so there is no rating and no compass
local function note(mage, kind)
  DB().helpers[mage.name] = time()
  DB().served[mage.name] = { at = time(), kind = kind, met = false, grouped = true }
end

-- conjured food and water: item number = level needed to use it
local WATER = { [5350] = 1, [2288] = 5, [2136] = 15, [3772] = 25, [8077] = 35, [8078] = 45, [8079] = 55 }
local FOOD = { [5349] = 1, [1113] = 5, [1114] = 15, [1487] = 25, [8075] = 35, [8076] = 45, [22895] = 55 }
local ENOUGH = 5
local function carrying(items, best) -- enough in my bags already? Anything more than one rank too old doesn't count
  local count, n = (C_Item and C_Item.GetItemCount) or GetItemCount, 0
  for id, level in pairs(items) do
    if level >= best - 10 then n = n + (open(count(id)) or 0) end
  end
  return n >= ENOUGH
end
local function needs(mage) -- the water and food this mage can make that I don't have yet
  local water = not NO_MANA[select(2, UnitClass("player"))] and core.bestTier(1, mage.level)
  local food = core.bestTier(2, mage.level)
  return water and not carrying(WATER, water) and water or nil, food and not carrying(FOOD, food) and food or nil
end
local offeredMage, offeredNeeds -- who and what the open window is about
local function wants(mage) -- what I'm short of, leaving out what I've asked for and am still waiting on
  local water, food = needs(mage)
  local waiting = DB().run and DB().run.drinkAsked or {}
  local function late(one) return not one or time() - one.at >= 300 end
  return late(waiting.water) and water or nil, late(waiting.food) and food or nil
end
local function offerDrinks(mage)
  local water, food = wants(mage)
  if not (water or food) then return end
  offeredMage, offeredNeeds = mage, (water and "w" or "") .. (food and "f" or "")
  local run = DB().run
  local x = 138
  for i, can in ipairs({ water or false, food or false }) do
    local b = ticks[i]
    b.on = can and true or false
    b:SetShown(water and food and true or false) -- with only one thing to ask for, the Ask button is enough
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", x, -146)
    if b.on then x = x + 108 end
  end
  for _, b in ipairs(cities) do b:Hide() end
  askButton:Show()
  paintTicks()
  box.ask = function() -- one whisper for everything that's ticked
    local w, f = ticks[1].on and water, ticks[2].on and food
    local ask
    if w and f then
      ask = w == f and ("some level %d water and food"):format(w) or ("some level %d water and level %d food"):format(w, f)
    elseif w then ask = ("some level %d water"):format(w)
    elseif f then ask = ("some level %d food"):format(f) end
    if ask and whisper(mage, ask) then
      thankLater(mage.name, { water = w or nil, food = f or nil })
      note(mage, w and "Water" or "Food")
      run.drinkAsked = run.drinkAsked or {}
      if w then run.drinkAsked.water = { at = time(), level = w } end
      if f then run.drinkAsked.food = { at = time(), level = f } end
      run.had = true
      box:Hide() -- not a "no": once I have it and run low again, offer again
    end
  end
  local key, name = look4place()
  askButton:SetText("Ask " .. mage.name:match("^[^%s%-]+"))
  show(key, run.had and "Running low?" or "Welcome to " .. nice(name or "the dungeon") .. "!", "Hi, my name is " .. NAMES[key] .. "! I've noticed that you have a mage friend with you. Would you like me to ask for some "
    .. (water and food and "food or water" or water and "water" or "food") .. "?", function() run.noWater = true end) -- no means no, for every mage, all run
  return true
end

-- a warlock's healthstone (a "cookie"): every rank, with and without the talent that improves it
local STONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }
local function hasStone()
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  for _, id in ipairs(STONES) do if (open(count(id)) or 0) > 0 then return true end end
end
local function offerCookie(run)
  if select(2, UnitClass("player")) == "WARLOCK" or hasStone() then return end
  if run.stoneAsked and time() - run.stoneAsked < 300 then return end -- still waiting for the one I asked for
  local lock
  for _, w in ipairs(helpers("WARLOCK")) do
    if w.level >= 10 then lock = w break end -- too low to know the spell
  end
  if not lock then return end
  for _, b in ipairs(cities) do b:Hide() end
  for _, b in ipairs(ticks) do b:Hide() end
  askButton:SetText("Ask " .. lock.name:match("^[^%s%-]+"))
  askButton:SetEnabled(true)
  askButton:Show()
  box.ask = function()
    if whisper(lock, "a cookie (healthstone)") then
      thankLater(lock.name, { cookie = true })
      run.stoneAsked = time()
      box:Hide() -- not a "no": once I have it and use it, offer again
    end
  end
  local key = look4place()
  show(key, "Need a cookie?", "Hi, my name is " .. NAMES[key] .. "! I've noticed that you have a warlock friend with you and no healthstone in your bags. Would you like me to ask for one?",
    function() run.noStone = true end)
  return true
end

local function sendThanks()
  for name, want in pairs(DB().thanks or {}) do
    local got, all = false, true
    for _, one in ipairs({ { want.cookie, hasStone }, { want.water, function() return carrying(WATER, want.water) end },
      { want.food, function() return carrying(FOOD, want.food) end } }) do
      if one[1] then
        if one[2]() then got = true else all = false end
      end
    end
    if got then want.got = want.got or time() end
    if time() - want.at > 900 or not IsInGroup() then
      DB().thanks[name] = nil
    elseif got and (all or time() - want.got >= 45) then -- water and food can come in two trades
      if ns.silent[ns.tabKey(name)] then ns.sending(name) end
      if say("Thank you! :)", "WHISPER", name) then DB().thanks[name] = nil end
    end
  end
end

local outside -- the zone I was in before the dungeon: no need for a portal back to it
local function offerPortal()
  for _, mage in ipairs(helpers("MAGE")) do
    local list = {}
    for _, c in ipairs(CITIES[UnitFactionGroup("player")] or {}) do
      if mage.level >= c[3] and c[2] ~= outside then list[#list + 1] = c end
    end
    if #list > 0 then
      for i, b in ipairs(cities) do
        local c = list[i]
        b:SetShown(c ~= nil)
        if c then
          b:SetText(c[1])
          b.pick = function() -- a portal is for the whole group, so ask where everyone can see it; a raid is too big for that
            if not IsInGroup() then box:Hide() return end -- left the group while the window was open
            local ask, sent = "could you open a portal to " .. c[1] .. ", please?", nil
            if IsInRaid() then
              sent = say("Thanks for the run! " .. ask:gsub("^%l", string.upper) .. " :)", "WHISPER", mage.name)
            else
              local instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
              sent = say("Thanks for the run! " .. mage.name:match("^[^%s%-]+") .. ", " .. ask .. " :)", instance and "INSTANCE_CHAT" or "PARTY")
            end
            if not sent then return end
            DB().run = DB().run or { at = time(), asked = {} }
            note(mage, "Mage port")
            core.checkGroup()
            box.answered()
          end
        end
      end
      for _, b in ipairs(ticks) do b:Hide() end
      askButton:Hide()
      show((look4place()), "Congratulations!", "I hope you had a fun time. Would you like to ask your mage for a destination?",
        function() if DB().run then DB().run.portal = true end end)
      return true
    end
  end
end
ns.offerPortal = offerPortal -- /earlicker portal

-- a warlock is already at the dungeon or raid, and I'm not
local FAR = 500 -- yards
local IN_ZONE = { -- places whose entrance isn't on my map: being in that zone is close enough
  ragefire = { "Orgrimmar" }, stockade = { "Stormwind City" }, thanes = { "Ironforge" }, lordaeron = { "Undercity" },
  depths = { "Burning Steppes", "Searing Gorge", "Blackrock Mountain" }, spire = { "Burning Steppes", "Searing Gorge", "Blackrock Mountain" },
  molten = { "Burning Steppes", "Searing Gorge", "Blackrock Mountain" }, blackwing = { "Burning Steppes", "Searing Gorge", "Blackrock Mountain" },
  gurub = { "Stranglethorn Vale" }, ruins = { "Silithus" }, ahnqiraj = { "Silithus" }, naxx = { "Eastern Plaguelands" },
}
local function spot(unit) -- world position: only given outdoors
  local y, x, _, inst = UnitPosition(unit)
  y, x, inst = open(y), open(x), open(inst)
  return y, x, inst
end
local function onMap(unit) -- zone name, position on its map, and the size of that map in yards
  local map = open(C_Map.GetBestMapForUnit(unit))
  local info = map and C_Map.GetMapInfo(map)
  if not info then return end
  local pos = C_Map.GetPlayerMapPosition(map, unit)
  local x, y
  if pos then x, y = pos:GetXY() end
  local w, h
  if C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(map) end
  if not (w and w > 0) then w, h = 4500, 3000 end
  return info.name, open(x), open(y), w, h
end
local function toEntrance(unit, key) -- yards to the nearest entrance in the zone they're in, and its name
  local zone, x, y, w, h = onMap(unit)
  local best, name
  if not (zone and x and y) then return end
  for _, list in ipairs(core.entrances) do
    for _, e in ipairs(list) do
      if e[2] == zone and (not key or petFor(e[1]) == key or (e[1] == "Blackrock Mountain" and IN_ZONE[key] and IN_ZONE[key][3] == e[1])) then
        local d = math.sqrt(((e[3] - x) * w) ^ 2 + ((e[4] - y) * h) ^ 2)
        if not best or d < best then best, name = d, e[1] end
      end
    end
  end
  return best, name
end
local function firstName(n) return n and n:match("^[^%s%-]+") end
local function rosterZone(unit) -- where the group list says they are
  local full = open(GetUnitName(unit, true))
  if not full then return end
  local loose, matches = nil, 0
  for i = 1, GetRaidRosterInfo and GetNumGroupMembers() or 0 do
    local name, _, _, _, _, _, where = GetRaidRosterInfo(i)
    name = open(name)
    if name == full then return open(where) end
    -- the list can write a two-part name differently: go by the first name, if only one person has it
    if name and firstName(name) == firstName(full) then loose, matches = open(where), matches + 1 end
  end
  if matches == 1 then return loose end
end
local MOUNTAIN = { depths = true, spire = true, molten = true, blackwing = true } -- all behind the one door
local function inMountain() -- whoever in my group is already inside says which it is; otherwise guess by the group's size
  local size = GetRaidRosterInfo and GetNumGroupMembers() or 0
  for i = 1, size do
    local where = open((select(7, GetRaidRosterInfo(i))))
    local key = where and petFor(where)
    if key and MOUNTAIN[key] then return key, where end
  end
  return size > 10 and "molten" or "spire", "Blackrock Mountain"
end
local function groupInMountain() -- someone in my group is already inside Blackrock Mountain
  for i = 1, GetRaidRosterInfo and GetNumGroupMembers() or 0 do
    local where = open((select(7, GetRaidRosterInfo(i))))
    if where == "Blackrock Mountain" or (where and MOUNTAIN[petFor(where) or ""]) then return true end
  end
end
local function askKey(key) return MOUNTAIN[key] and "blackrock" or key end -- one "no thanks" covers the place, whichever warlock
local DOOR = 300 -- yards: some entrances are a long walk in from the mark on the map
local function dungeonOf(unit) -- mascot and name of the dungeon they're in, or standing at the door of
  local zone = rosterZone(unit)
  local _, _, inst = spot(unit)
  local map = onMap(unit)
  if MASCOT[inst] then return MASCOT[inst], zone or map end
  if zone and petFor(zone) then return petFor(zone), zone end
  if map and petFor(map) then return petFor(map), map end
  if zone == "Blackrock Mountain" or map == "Blackrock Mountain" then return inMountain() end -- anywhere inside counts
  local yards, name = toEntrance(unit)
  if yards and yards < DOOR then
    if name == "Blackrock Mountain" then return inMountain() end
    return petFor(name) or "cave", name
  end
  -- the two zones around the mountain are a short ride from its door: count a warlock there,
  -- but only when the group is plainly heading in (someone is already inside)
  local area = zone or map
  if (area == "Burning Steppes" or area == "Searing Gorge") and groupInMountain() then return inMountain() end
end
local function amFar(unit, key)
  if MOUNTAIN[key] and GetRealZoneText() == "Blackrock Mountain" then return false end -- already inside: walk
  local y, x, inst = spot("player")
  local hy, hx, hinst = spot(unit)
  if y and hy and (inst == 0 or inst == 1) and (hinst == 0 or hinst == 1) then
    return inst ~= hinst or (y - hy) ^ 2 + (x - hx) ^ 2 > FAR ^ 2
  end
  local yards = toEntrance("player", key) -- they're inside: how far am I from the door?
  if yards then return yards > FAR end
  for _, zone in ipairs(IN_ZONE[key] or {}) do if zone == GetRealZoneText() then return false end end
  return true
end
local function summoner() -- the warlock to ask, with the place
  if select(2, UnitClass("player")) == "WARLOCK" then return end -- summons are my own job
  local key, name
  local list = helpers("WARLOCK", function(unit, level)
    if level < 20 then return end -- too low to know the spell
    local k, n = dungeonOf(unit)
    if not (k and n and amFar(unit, k)) then return end
    key, name = k, n
    return true
  end)
  if #list == 0 then return end
  key, name = dungeonOf(list[1].unit)
  return list[1], key, name
end

local function offerSummon(lock, key, name)
  for _, b in ipairs(cities) do b:Hide() end
  for _, b in ipairs(ticks) do b:Hide() end
  askButton:SetText("Ask " .. lock.name:match("^[^%s%-]+"))
  askButton:SetEnabled(true)
  askButton:Show()
  box.ask = function()
    if whisper(lock, "a summon to " .. nice(name)) then
      note(lock, "Warlock summon")
      core.checkGroup()
      box.answered()
    end
  end
  show(key, "Need a summon?", "Hi, my name is " .. NAMES[key] .. "! I've noticed that your warlock friend is already at " .. nice(name)
    .. ", and you're still far away. Would you like me to ask for a summon?", function() DB().summons[askKey(key)] = time() end)
end

-- "/earlicker summon": says why the summon window is or isn't there, and opens it if it can
function ns.summonReport()
  local db = DB()
  local function out(t) print("|cffffb84dEar Licker Services:|r " .. t) end
  if select(2, UnitClass("player")) == "WARLOCK" then return out("you're the warlock, so there is no one to ask.") end
  if not IsInGroup() then return out("you aren't in a group.") end
  if IsInInstance() then return out("you're already inside a dungeon or raid.") end
  if db.noDungeon then return out("the dungeon pop-ups are switched off in the settings.") end
  if InCombatLockdown() then return out("try again after combat.") end
  local found, warlocks = nil, 0
  for i = 1, IsInRaid() and 40 or 4 do
    local unit = (IsInRaid() and "raid" or "party") .. i
    if UnitExists(unit) and open(select(2, UnitClass(unit))) == "WARLOCK" then
      warlocks = warlocks + 1
      local name, level = open(GetUnitName(unit, true)) or "?", open(UnitLevel(unit)) or 0
      local key, place = dungeonOf(unit)
      local _, _, inst = spot(unit)
      local map = onMap(unit)
      local yards, door = toEntrance(unit)
      local why
      if not UnitIsConnected(unit) then why = "they're offline"
      elseif level < 20 then why = "they're too low to summon"
      elseif db.off[core.who(name)] then why = "they aren't taking requests"
      elseif not (key and place) then why = "I can't tell that they're at a dungeon"
      elseif not amFar(unit, key) then why = "you're close enough to walk"
      else
        why = "opening the window"
        found = found or { lock = { name = core.who(name), level = level, unit = unit }, key = key, place = place }
      end
      out(("%s (level %d): %s."):format(name, level, why))
      print(("   list zone: %s, map: %s, area: %s, door: %s %s"):format(tostring((rosterZone(unit))), tostring(map), tostring(inst),
        tostring(door), yards and (math.floor(yards) .. " yd") or ""))
    end
  end
  if warlocks == 0 then return out("there's no warlock in your group.") end
  if found then
    db.summons = db.summons or {}
    db.summons[askKey(found.key)], db.summons.done = nil, nil -- I'm asking to see it again
    ns.showSummon(found.lock, found.key, found.place)
  end
end

local function isLast(name)
  name = open(name)
  if type(name) ~= "string" then return end
  name = name:lower()
  if EXACT[name] then return true end
  for _, boss in ipairs(LAST) do
    if name:find(boss, 1, true) then return true end
  end
end

local function inDungeon()
  local inside, kind = IsInInstance()
  return inside and (kind == "party" or kind == "raid"), inside
end

local function finish()
  local run = DB() and DB().run
  if run and not run.done and inDungeon() then run.done, run.doneAt = true, time() end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "ENCOUNTER_END", "BOSS_KILL", "LFG_COMPLETION_REWARD" }) do pcall(events.RegisterEvent, events, e) end
events:SetScript("OnEvent", function(_, event, _, name, _, _, success)
  if event == "LFG_COMPLETION_REWARD" then finish()
  elseif isLast(name) and (event == "BOSS_KILL" or open(success) == 1) then finish() end
end)

local shownFor
local lostAt -- when the warlock stopped looking summonable: one odd reading must not snatch the window away
function ns.showSummon(lock, key, name) offerSummon(lock, key, name) shownFor = "summon" end
local function look()
  local db = DB()
  if not (db and db.served) then return end
  local dungeon, inside = inDungeon()
  local busy = InCombatLockdown() or UnitIsDeadOrGhost("player")
  local run = db.run
  if busy then
    if shownFor and box:IsShown() then box:Hide() shownFor = nil end -- comes back after the fight
    return
  end
  sendThanks()
  if run and run.stoneAsked and hasStone() then run.stoneAsked = nil end -- it arrived
  local waiting = run and run.drinkAsked
  if waiting then
    if waiting.water and carrying(WATER, waiting.water.level) then waiting.water = nil end
    if waiting.food and carrying(FOOD, waiting.food.level) then waiting.food = nil end
  end
  if not dungeon then
    if not inside then outside = GetRealZoneText() end
    if shownFor and shownFor ~= "summon" then box:Hide() shownFor = nil end
    db.summons = db.summons or {}
    if run and run.done then db.summons.done, db.summons.doneAt = run.pet or "", time() end
    local lock, key, name
    if not inside and not db.noDungeon and IsInGroup() and not UnitOnTaxi("player") then lock, key, name = summoner() end
    local asked = lock and db.summons[askKey(key)]
    if lock then lostAt = nil end
    if not lock then -- give it half a minute before closing, unless it can't apply any more
      if shownFor == "summon" then
        lostAt = lostAt or time()
        if inside or db.noDungeon or not IsInGroup() or UnitOnTaxi("player") or time() - lostAt >= 30 then
          box:Hide() shownFor, lostAt = nil, nil
        end
      end
    elseif (asked and time() - asked < 7200)
      or (db.summons.done == key and time() - db.summons.doneAt < 3600) then -- I just finished it myself
      if shownFor == "summon" then box:Hide() shownFor = nil end
    elseif not box:IsShown() then
      offerSummon(lock, key, name)
      shownFor = "summon"
    end
    if run and (run.done or not IsInGroup()) then db.run = nil end
    return
  end
  if shownFor == "summon" then box:Hide() shownFor = nil end
  local key = open(GetInstanceInfo())
  if not key then return end
  if not run or run.key ~= key or time() - run.at > 21600 then
    run = { key = key, at = time(), asked = {}, pet = (look4place()) }
    db.run = run
    if shownFor then box:Hide() shownFor = nil end
  end
  if not run.done then -- in case the game sends no message for this boss
    for _, unit in ipairs({ "target", "party1target", "party2target", "party3target", "party4target" }) do
      if UnitExists(unit) and open(UnitIsDead(unit)) and not open(UnitIsPlayer(unit)) and isLast((UnitName(unit))) then finish() break end
    end
  end
  local iAmMage = select(2, UnitClass("player")) == "MAGE" -- no water or portals for mages, but cookies are for everyone
  if db.noDungeon or not IsInGroup() then
    if shownFor then box:Hide() shownFor = nil end
    return
  end
  if run.done then
    if shownFor == "drinks" or shownFor == "cookie" then box:Hide() shownFor = nil end
    if not iAmMage and not run.portal and not box:IsShown() and time() - run.doneAt >= 5 and time() - run.doneAt < 900 and offerPortal() then shownFor = "portal" end
  elseif shownFor == "cookie" and box:IsShown() then
    if hasStone() then box:Hide() shownFor = nil end -- handed one in the meantime
  elseif shownFor == "drinks" and box:IsShown() then
    local water, food = wants(offeredMage) -- traded in the meantime?
    if not (water or food) then
      box:Hide()
      shownFor, run.had = nil, true
    elseif (water and "w" or "") .. (food and "f" or "") ~= offeredNeeds then
      offerDrinks(offeredMage)
    end
  elseif not box:IsShown() then
    shownFor = nil
    for _, mage in ipairs((run.noWater or iAmMage) and {} or helpers("MAGE")) do
      if offerDrinks(mage) then shownFor = "drinks" break end
      local water, food = core.bestTier(1, mage.level), core.bestTier(2, mage.level)
      if water or food then run.had = true end -- I came with enough: a later offer is for running low
    end
    if not shownFor and not run.noStone and offerCookie(run) then shownFor = "cookie" end -- after the water, one window at a time
  end
end
C_Timer.NewTicker(3, look)

-- The first time someone opens the book, a mascot explains it in three steps ("/earlicker welcome" shows it again)
do
  local f
  local function build(book)
    f = CreateFrame("Frame", nil, book)
    f:SetSize(560, 300)
    f:SetPoint("CENTER", 0, 10)
    f:SetFrameLevel(book:GetFrameLevel() + 80)
    f:EnableMouse(true)
    ns.nine(f, "panel", 12)
    local back = ns.map(f:CreateTexture(nil, "ARTWORK"), "Mascots")
    back:SetTexCoord(0.75, 1, 0.75, 1)
    back:SetSize(130, 130)
    back:SetPoint("TOPLEFT", 18, -58)
    local lou = ns.map(f:CreateTexture(nil, "OVERLAY"), "Mascots") -- the first mascot in the picture
    lou:SetSize(120, 120)
    ns.outfit(lou, "cave")
    lou:SetPoint("CENTER", back, 0, 4)
    local name = ns.text(f, 17, ns.GOLD, true)
    name:SetPoint("TOP", back, "BOTTOM", 0, -8)
    name:SetText(NAMES.cave)
    local head = ns.text(f, 20, ns.GOLD)
    head:SetPoint("TOPLEFT", 166, -20)
    head:SetText("Welcome to Ear Licker Services!")
    local above = ns.text(f, 15, ns.CREAM)
    above:SetPoint("TOPLEFT", 166, -50)
    above:SetWidth(370)
    above:SetText("Hi, my name is " .. NAMES.cave .. "! Getting help is easy:")
    for i, step in ipairs({
      "Pick what you need: water, food, a portal or a summon.",
      "Going somewhere? Click the place on the map.",
      "Press the red Whisper button. I'll find someone, and nothing is sent until you press Send whisper.",
    }) do
      local y = -80 - (i - 1) * 48
      local n = ns.text(f, 24, ns.GOLD, true)
      n:SetPoint("TOPLEFT", 168, y)
      n:SetText(i)
      local line = ns.text(f, 15, ns.CREAM)
      line:SetPoint("TOPLEFT", 194, y - 4)
      line:SetWidth(342)
      line:SetSpacing(2)
      line:SetText(step)
    end
    ns.button(f, "Got it!", 130, 30, 406, -252, function() DB().welcomed = true f:Hide() end, "btn", 15)
  end
  function ns.welcome(book)
    if DB().welcomed then return end
    if not f then build(book) end
    f:Show()
    DB().welcomed = true -- only ever once by itself, however it gets closed
  end
end

-- "You offered 1g": a reminder on the trade window, for someone I promised a tip
do
  local f = CreateFrame("Frame", "EarLickerTipBox", UIParent)
  f:SetSize(300, 62)
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  ns.nine(f, "panel", 12)
  f:Hide()
  local icon = ns.put(f, "coin_g", "ARTWORK", 32)
  icon:SetPoint("LEFT", 16, 0)
  local line = ns.text(f, 17, ns.GOLD)
  line:SetPoint("TOPLEFT", 60, -12)
  local small = ns.text(f, 13, ns.CREAM)
  small:SetPoint("TOPLEFT", 60, -35)
  small:SetWidth(226)
  local job, name, paid
  local WHAT = { Water = "the water", Food = "the food", ["Mage port"] = "the portal", ["Warlock summon"] = "the summon" }
  local function copper(tip) return (tonumber(tip:match("(%d+)g")) or 0) * 10000 + (tonumber(tip:match("(%d+)s")) or 0) * 100 end
  local function paint()
    local put = GetPlayerTradeMoney and open(GetPlayerTradeMoney()) or 0
    paid = put >= copper(job.tip)
    ns.art(icon, paid and "check_on" or job.tip:find("g") and "coin_g" or "coin_s")
    line:SetText(paid and "Tip added: " .. job.tip or "You offered " .. job.tip)
    small:SetText(paid and "Thanks for keeping your word!" or "To " .. name:match("^%S+") .. ", for " .. (WHAT[job.kind] or "the help"))
  end
  local function find(with) -- the newest promise to the person I'm trading with, from the last hour
    local best
    for n, j in pairs(DB().served) do
      if j.tip and not j.tipped and time() - j.at < 3600 and (n == with or n:find(with .. " ", 1, true) == 1)
        and (not best or j.at > best.at) then best, name = j, n end
    end
    return best
  end
  for _, e in ipairs({ "TRADE_SHOW", "PLAYER_TRADE_MONEY", "TRADE_CLOSED", "UI_INFO_MESSAGE" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, _, text)
    if event == "TRADE_SHOW" then
      local with = open(UnitName("NPC"))
      job, paid = with and DB() and find(with) or nil, false
      if not job then f:Hide() return end
      f:ClearAllPoints()
      if TradeFrame then f:SetPoint("BOTTOM", TradeFrame, "TOP", 0, 6) else f:SetPoint("TOP", UIParent, "TOP", 0, -80) end
      paint()
      f:Show()
    elseif not job then return
    elseif event == "PLAYER_TRADE_MONEY" then if f:IsShown() then paint() end
    elseif event == "TRADE_CLOSED" then f:Hide() -- the "complete" message can still follow
    elseif paid and ERR_TRADE_COMPLETE and open(text) == ERR_TRADE_COMPLETE then
      job.tipped, job = true, nil -- kept my word: no more reminders
    end
  end)
end
