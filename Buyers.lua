local _, ns = ...
-- Buyer alerts: an open mage or warlock hears someone asking in chat, and Waypoint offers to answer them.
-- Nothing is sent until "Send whisper" is pressed. The buyer doesn't need the add-on.

local GAP, AGAIN, STAYS = 30, 600, 30 -- between pop-ups, before the same person again, and how long one stays up

local function secret(v) return issecretvalue and issecretvalue(v) end
local function has(text, list)
  for _, word in ipairs(list) do
    if text:find(" " .. word .. " ", 1, true) then return true end
  end
end

local ASK = { "wtb", "buying", "lf", "looking for", "need", "needs", "anyone", "any", "can someone", "can anyone",
  "could someone", "can somebody", "can i get", "can i buy", "can i have", "can a mage", "can a lock", "can a warlock" }
-- sellers, group recruiting and questions that only mention the thing
local NOT = { "wts", "selling", "offering", "for sale", "for tips", "anyone need", "anyone needs", "anybody need",
  "who needs", "who need", "need any", "lfm", "lf1m", "lf2m", "lf3m", "lf4m", "lfg", "tank", "healer", "heals", "dps",
  "quest", "where", "vendor", "the port", "lfw" }
local WORDS = { { "water" }, { "food" }, { "portal", "portals", "port" }, { "summon", "summons", "summ" } }
local NAMES = { "water", "food", "a portal", "a summon" }

-- which service a chat line is asking for (by number: water, food, portal, summon), or nil
function ns.wantsIn(line)
  local text = " " .. line:lower():gsub("[^%w]+", " ") .. " "
  if has(text, { "wts" }) or not has(text, ASK) then return end
  if not has(text, { "wtb" }) and has(text, NOT) then return end
  local found = {}
  for service, list in ipairs(WORDS) do
    if has(text, list) then found[#found + 1] = service end
  end
  return #found > 0 and found or nil
end

-- the level they typed ("level 25 water", "lvl 12 here"), or their own if the game or the add-on knows it
local function buyerLevel(line, short, guid)
  local text = " " .. line:lower():gsub("[^%w]+", " ") .. " "
  for _, word in ipairs({ "level", "lvl", "lv" }) do
    local n = tonumber(text:match(" " .. word .. " ?(%d+) "))
    if n and n >= 1 and n <= 60 then return n end
  end
  if not secret(guid) and guid and UnitTokenFromGUID then -- only works for someone close by
    local unit = UnitTokenFromGUID(guid)
    local n = not secret(unit) and unit and UnitLevel(unit)
    if not secret(n) and n and n > 0 then return n end
  end
  return ns.levels and ns.levels[short]
end

-- a city named in the line, and the level a mage learns to teleport there
local CITIES = {
  { zone = "Orgrimmar", side = "Horde", level = 20, names = { "org", "orgri", "orgrimmar", "og" } },
  { zone = "Undercity", side = "Horde", level = 20, names = { "uc", "undercity" } },
  { zone = "Thunder Bluff", side = "Horde", level = 30, names = { "tb", "thunder bluff", "thunderbluff" } },
  { zone = "Stormwind City", side = "Alliance", level = 20, names = { "sw", "stormwind" } },
  { zone = "Ironforge", side = "Alliance", level = 20, names = { "ironforge", "in if", "at if" } },
  { zone = "Darnassus", side = "Alliance", level = 30, names = { "darn", "darna", "darnassus" } },
}
-- water and food are handed over in person: am I in the city they named, or can I get myself there?
local function canReach(text)
  local zone, side, level, named = GetRealZoneText(), UnitFactionGroup("player"), UnitLevel("player"), false
  for _, city in ipairs(CITIES) do
    if has(text, city.names) then
      named = true
      if zone == city.zone or (side == city.side and level >= city.level) then return true end
    end
  end
  return not named
end

local UNKNOWN = 20 -- with no idea of their level, only mages from here up hear about water and food

-- can this character do it?
local function canDo(service, line, buyer)
  local _, class = UnitClass("player")
  local level, text = UnitLevel("player"), " " .. line:lower():gsub("[^%w]+", " ") .. " "
  if service == 4 then return class == "WARLOCK" and level >= 20 end
  if class ~= "MAGE" then return false end
  if service == 3 then return level >= (has(text, { "tb", "thunder bluff", "darn", "darnassus" }) and 50 or 40) end
  if not has(text, WORDS[3]) and not canReach(text) then return false end -- with a portal, the city is where they're going
  if level < 60 and has(text, { "55", "60" }) then return false end -- only a level 60 mage makes the top water and food
  if not buyer then return level >= UNKNOWN end
  local best = ns.core.bestTier(service, level, buyer)
  return best ~= nil and best == ns.core.bestTier(service, 60, buyer) -- the best they can use, or it's no help to them
end

local pop = CreateFrame("Frame", "EarLickerBuyerBox", UIParent)
pop:SetSize(430, 210)
pop:SetPoint("TOP", 0, -150)
ns.nine(pop, "panel", 12)
pop:SetFrameStrata("FULLSCREEN_DIALOG")
pop:SetMovable(true)
pop:EnableMouse(true)
pop:SetClampedToScreen(true)
pop:RegisterForDrag("LeftButton")
pop:SetScript("OnDragStart", pop.StartMoving)
pop:SetScript("OnDragStop", pop.StopMovingOrSizing)
pop:Hide()
local badge = ns.map(pop:CreateTexture(nil, "ARTWORK"), "Mascots")
badge:SetTexCoord(0.75, 1, 0.75, 1)
badge:SetSize(100, 100)
badge:SetPoint("TOPLEFT", 14, -18)
local pet = ns.map(pop:CreateTexture(nil, "OVERLAY"), "Mascots")
pet:SetSize(92, 92)
ns.outfit(pet, "cave") -- Waypoint
pet:SetPoint("CENTER", badge, 0, 4)
local tag = ns.text(pop, 15, ns.GOLD, true)
tag:SetPoint("TOP", badge, "BOTTOM", 0, -4)
tag:SetText("Waypoint")
local function words(size, color, y, height)
  local t = ns.text(pop, size, color)
  t:SetPoint("TOPLEFT", 128, y)
  t:SetWidth(284)
  t:SetHeight(height)
  t:SetJustifyH("LEFT")
  return t
end
local head = words(16, ns.GOLD, -20, 36)
local said = words(12, { 0.85, 0.75, 0.56 }, -60, 30) -- what they typed
local draft = words(13, ns.CREAM, -96, 62) -- what I'd send
local off = words(11, { 0.85, 0.75, 0.56 }, -188, 14)
off:SetText("Turn these off with /earlicker buyers")

local current -- { name, text }
local lastShown, shown = -GAP, {}

ns.button(pop, "Send whisper", 130, 26, 128, -158, function()
  local c = current
  if not c then pop:Hide() return end
  if InCombatLockdown() then said:SetText("Can't send during combat. Try again after.") return end
  pop:Hide()
  if ns.askedLately(c.name) then
    print("|cffffb84dEar Licker:|r someone already answered " .. Ambiguate(c.name, "none") .. ".")
    return
  end
  ns.sending(c.name)
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  send(c.text, "WHISPER", nil, c.name)
  ns.answered(c.name)
end, "btn", 14)
ns.button(pop, "No thanks", 100, 26, 268, -158, function() pop:Hide() end, "btn", 14)
pop:SetScript("OnHide", function() current = nil end)

local function freeToShow()
  if not EarLickerDB or EarLickerDB.buyersOff or pop:IsShown() then return false end
  if InCombatLockdown() or IsInInstance() or not (ns.free and ns.free()) then return false end
  if ns.cardUp() or (EarLickerNearbyBox and EarLickerNearbyBox:IsShown()) then return false end
  return GetTime() - lastShown >= GAP
end

local function alert(line, sender, where, guid)
  local found = ns.wantsIn(line)
  if not found then return end
  local want, buyer = {}, buyerLevel(line, Ambiguate(sender, "none"), guid)
  for _, service in ipairs(found) do
    if canDo(service, line, buyer) then want[#want + 1] = NAMES[service] end
  end
  if #want == 0 or not freeToShow() then return end
  local short = Ambiguate(sender, "none")
  if short == UnitName("player") or (shown[short] and GetTime() - shown[short] < AGAIN) then return end
  if ns.askedLately(sender) or UnitInParty(short) or UnitInRaid(short) then return end
  if C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(short) then return end
  shown[short], lastShown = GetTime(), GetTime()
  local _, class = UnitClass("player")
  -- no "water", "portal" or the add-on's name in here: their add-on would take it for a request to them
  local text = ("Hi! I saw your message. I'm a %s in %s and can help with that. Interested?")
    :format(class == "MAGE" and "mage" or "warlock", GetRealZoneText())
  current = { name = sender, text = text }
  head:SetText((short:match("^[^%-]+") or short) .. " is asking for " .. table.concat(want, " and ") .. ".")
  local clean = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|", "/")
  if #clean > 60 then clean = clean:sub(1, 57):gsub("[\128-\255]+$", "") .. "..." end
  said:SetText(where .. ': "' .. clean .. '"')
  draft:SetText("You'd send: " .. text)
  pop:Show()
  if SOUNDKIT and SOUNDKIT.TELL_MESSAGE then PlaySound(SOUNDKIT.TELL_MESSAGE) end
  local this = current
  C_Timer.After(STAYS, function() if current == this then pop:Hide() end end)
end

local ear = CreateFrame("Frame")
for _, event in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "PLAYER_REGEN_DISABLED" }) do
  ear:RegisterEvent(event)
end
ear:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_REGEN_DISABLED" then pop:Hide() return end
  local text, sender = ...
  local channel, guid = select(9, ...), select(12, ...)
  if secret(text) or secret(sender) or secret(channel) or not text or not sender then return end
  local where = event == "CHAT_MSG_SAY" and "Say" or event == "CHAT_MSG_YELL" and "Yell" or nil
  if event == "CHAT_MSG_CHANNEL" then
    where = (channel or ""):find("Trade", 1, true) and "Trade (may be another city)"
      or (channel or ""):find("General", 1, true) and "General" or nil
  end
  if where then alert(text, sender, where, guid) end
end)

-- "/earlicker buyers" turns the alerts off and on
local rest = SlashCmdList.EARLICKER
SlashCmdList.EARLICKER = function(text)
  if (text or ""):lower():match("^%s*buyers%s*$") then
    EarLickerDB.buyersOff = not EarLickerDB.buyersOff or nil
    if EarLickerDB.buyersOff then pop:Hide() end
    print("|cffffb84dEar Licker:|r buyer alerts " .. (EarLickerDB.buyersOff and "off." or "on."))
    return
  end
  return rest(text)
end
