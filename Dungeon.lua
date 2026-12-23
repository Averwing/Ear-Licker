local _, ns = ...
local core = ns.core -- shared with EarLicker.lua

-- In a dungeon with a mage in the group: offer water and food at the start, and a portal after the last boss.
-- Any of these names in the boss's name means the dungeon (or that wing) is finished.
local LAST = {
  "bazzalan", "edwin vancleef", "mutanus", "archmage arugal", "bazil thredd", "aku'mai", "thermaplugg", "bloodmage thalnos",
  "arcanist doan", "herod", "commander mograine", "inquisitor whitemane", "charlga razorflank", "princess theradras", "archaedas",
  "alzzin", "king gordok", "tortheldrin", "amnennar", "rivendare", "balnazzar", "ukorz sandscalp", "dagran thaurissan",
  "shade of eranikus", "darkmaster gandling", "overlord wyrmthalak", "general drakkisath",
  -- new in World of Warcraft: Forever
  "durgen dirgehammer", "rath'mael", "relic guardian", "shade of the archmage", "min'loth", "overlord mugg", "blazeroar",
  "varrox bleakhoof", "nanaya",
}
-- city, its zone name, mage level needed for the portal
local CITIES = {
  Alliance = { { "Stormwind", "Stormwind City", 40 }, { "Ironforge", "Ironforge", 40 }, { "Darnassus", "Darnassus", 50 } },
  Horde = { { "Orgrimmar", "Orgrimmar", 40 }, { "Undercity", "Undercity", 40 }, { "Thunder Bluff", "Thunder Bluff", 50 } },
}
local NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true, DEMONHUNTER = true }
local TIPS = { "", "1g", "3g", "5g" }

local function open(v) if not (issecretvalue and issecretvalue(v)) then return v end end -- nil when the game hides it
local function DB() return EarLickerDB end

local box = CreateFrame("Frame", "EarLickerDungeonBox", UIParent)
box:SetSize(372, 170)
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
local text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
text:SetPoint("TOP", 0, -18)
text:SetSpacing(4)
local choices, tip = {}, 1
for i = 1, 3 do
  choices[i] = ns.button(box, "", 104, 26, 0, 0, function(self) self.pick() end, "btn", 13)
end
local tipButton
tipButton = ns.button(box, "Tip: none", 104, 24, 20, -130, function()
  tip = tip % #TIPS + 1
  tipButton:SetText("Tip: " .. (TIPS[tip] == "" and "none" or TIPS[tip]))
end)
local closeButton = ns.button(box, "No thanks", 104, 24, 248, -130, function() box.answered() end)

local function show(mage, title, question, list, answered)
  local avg, n = core.score(mage.name)
  local line = mage.name
  if n > 0 then line = line .. "  " .. ns.icon("star_on", 14):rep(math.floor(avg + 0.5)) end
  text:SetText("|cffffb84d" .. title .. "|r\n" .. line .. "\n" .. question)
  local left = (372 - #list * 104 - (#list - 1) * 10) / 2
  for i, b in ipairs(choices) do
    local c = list[i]
    b:SetShown(c ~= nil)
    if c then
      b:SetText(c[1])
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", left + (i - 1) * 114, -88)
      b.pick = function() if c[2]() then answered() box:Hide() end end
    end
  end
  tip = 1
  tipButton:SetText("Tip: none")
  box.answered = function() answered() box:Hide() end
  box:Show()
end

-- mages in my group, best rated first
local function mages()
  local list = {}
  for i = 1, 4 do
    local unit = "party" .. i
    if UnitExists(unit) and UnitIsConnected(unit) then
      local _, class = UnitClass(unit)
      local name, level = open(GetUnitName(unit, true)), open(UnitLevel(unit))
      if open(class) == "MAGE" and name and level then
        name = core.who(name)
        if not DB().off[name] then list[#list + 1] = { name = name, level = level } end -- off: they aren't taking requests
      end
    end
  end
  table.sort(list, function(a, b)
    local ra, rb = core.score(a.name), core.score(b.name)
    if ra ~= rb then return ra > rb end
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
  end)
  return list
end

local function whisper(mage, ask)
  if InCombatLockdown() or (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) then
    print("|cffffb84dEar Licker Services:|r the game isn't letting add-ons whisper right now. Try again in a moment.")
    return
  end
  local msg = "Hey, could I get " .. ask .. "? We're in the same group."
  if TIPS[tip] ~= "" then msg = msg .. " I can tip " .. TIPS[tip] .. "." end
  -- the add-on's name has to stay in: the mage's add-on looks for it to spot a request
  if not DB().users[mage.name] then msg = msg .. " I'm using the Ear Licker Services addon, which also lets you turn these messages off once installed." end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  send(msg .. " Thanks :)", "WHISPER", nil, mage.name)
  core.noteAsked(mage.name, "me")
  return true
end

-- remember the request, so the rating window can follow
local function note(mage, kind, also, city)
  local db, old = DB(), DB().served[mage.name]
  also = also or {}
  if old and old.grouped and not old.counted and time() - old.at < 21600 then -- one rating covers the water and the portal
    also[#also + 1] = old.kind
    for _, k in ipairs(old.also or {}) do also[#also + 1] = k end
  end
  db.helpers[mage.name] = time()
  db.served[mage.name] = { at = time(), kind = kind, also = also, met = true, grouped = true, city = city }
  db.run.helper = mage.name
end

local function offerDrinks(mage)
  local water = not NO_MANA[select(2, UnitClass("player"))] and core.bestTier(1, mage.level)
  local food = core.bestTier(2, mage.level)
  local list = {}
  local function add(label, ask, kind, also)
    list[#list + 1] = { label, function()
      if whisper(mage, ask) then note(mage, kind, also) return true end
    end }
  end
  if water then add("Water", ("some level %d water"):format(water), "Water") end
  if food then add("Food", ("some level %d food"):format(food), "Food") end
  if water and food then
    add("Both", water == food and ("some level %d water and food"):format(water)
      or ("some level %d water and level %d food"):format(water, food), "Water", { "Food" })
  end
  if #list == 0 then return end
  local run = DB().run
  show(mage, "There's a mage in your group", "Need anything before you start?", list, function() run.asked[mage.name] = true end)
  return true
end

local outside -- the zone I was in before the dungeon: no need for a portal back to it
local function offerPortal()
  for _, mage in ipairs(mages()) do
    local list = {}
    for _, c in ipairs(CITIES[UnitFactionGroup("player")] or {}) do
      if mage.level >= c[3] and c[2] ~= outside then
        list[#list + 1] = { c[1], function()
          if not whisper(mage, "a portal to " .. c[1]) then return end
          DB().run = DB().run or { at = time(), asked = {} }
          note(mage, "Mage port", nil, c[2])
          core.checkGroup()
          return true
        end }
      end
    end
    if #list > 0 then
      show(mage, "Where to next?", "They can open a portal for you.", list, function() if DB().run then DB().run.portal = true end end)
      return true
    end
  end
end
ns.offerPortal = offerPortal -- /earlicker portal

local function isLast(name)
  name = open(name)
  if type(name) ~= "string" then return end
  name = name:lower()
  for _, boss in ipairs(LAST) do
    if name:find(boss, 1, true) then return true end
  end
end

local function inDungeon()
  local inside, kind = IsInInstance()
  return inside and kind == "party", inside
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
  if run and run.helper then -- no trade seen (a table, or it was missed): ask once the dungeon or the group is over
    local job = db.served[run.helper]
    local together = core.partyHas(run.helper)
    if job and job.grouped and not job.done and job.kind ~= "Mage port" and time() - job.at < 21600
      and (not together or (run.done and not inside)) then
      core.jobDone(run.helper)
    end
  end
  if not dungeon then
    if not inside then outside = GetRealZoneText() end
    if shownFor then box:Hide() shownFor = nil end
    if run and (run.done or not IsInGroup()) then db.run = nil end
    return
  end
  local key = open(GetInstanceInfo())
  if not key then return end
  if not run or run.key ~= key or time() - run.at > 21600 then
    run = { key = key, at = time(), asked = {} }
    db.run = run
    if shownFor then box:Hide() shownFor = nil end
  end
  if not run.done then -- in case the game sends no message for this boss
    for _, unit in ipairs({ "target", "party1target", "party2target", "party3target", "party4target" }) do
      if UnitExists(unit) and open(UnitIsDead(unit)) and not open(UnitIsPlayer(unit)) and isLast((UnitName(unit))) then finish() break end
    end
  end
  if db.noDungeon or select(2, UnitClass("player")) == "MAGE" or not IsInGroup() or IsInRaid() then
    if shownFor then box:Hide() shownFor = nil end
    return
  end
  if run.done then
    if shownFor == "drinks" then box:Hide() shownFor = nil end
    if not run.portal and not box:IsShown() and time() - run.doneAt >= 5 and time() - run.doneAt < 900 and offerPortal() then shownFor = "portal" end
  elseif not box:IsShown() then
    shownFor = nil
    for _, mage in ipairs(mages()) do
      if run.asked[mage.name] then break end -- one offer is enough, even with two mages
      if offerDrinks(mage) then shownFor = "drinks" break end
    end
  end
end
C_Timer.NewTicker(3, look)
