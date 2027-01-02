local _, ns = ...
-- Summon shop: a warlock says where they're summoning to and for how much. While it's open, Ear Licker users in any
-- zone see it under "Summons ready now", also while the warlock is grouped with the people helping at the portal.
-- It can be posted in Trade (in a city), General or a yell. Nothing is posted until a button is pressed.
if select(2, UnitClass("player")) ~= "WARLOCK" then return end

local book = ns.book
local RITUAL = 698 -- Ritual of Summoning
local WAIT = { chat = 120, yell = 60 } -- seconds between two posts, so nobody gets flooded
local INVITES = 600 -- how long "invite" whispers work after a post
local CITY = { Orgrimmar = true, Undercity = true, ["Thunder Bluff"] = true, ["Stormwind City"] = true, Ironforge = true, Darnassus = true }
local MOUNTAIN = { ["Burning Steppes"] = true, ["Searing Gorge"] = true, ["Blackrock Mountain"] = true }

local open = false -- this session only: after logging out I'm probably not standing there any more
local spot -- { name, zone } picked on the map, or where I stood when I opened

local function shop()
  EarLickerCharDB = EarLickerCharDB or {}
  EarLickerCharDB.summon = EarLickerCharDB.summon or { at = {} }
  return EarLickerCharDB.summon
end
local function learned()
  if IsPlayerSpell and IsPlayerSpell(RITUAL) then return true end
  if IsSpellKnown and IsSpellKnown(RITUAL) then return true end
  return C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(RITUAL) or false
end
local function price() return shop().price or ns.summonPrice end

function ns.summonAsks() return price() end -- for the shift

local function here()
  local zone, sub = GetRealZoneText() or "", GetSubZoneText() or ""
  return { name = sub ~= "" and sub ~= zone and sub .. ", " .. zone or zone, zone = zone }
end
local function target() return spot or here() end
local function arrived() -- am I where the summon goes?
  local t, zone = target(), GetRealZoneText() or ""
  return zone ~= "" and (zone == t.zone or t.name == zone or (t.name == "Blackrock Mountain" and MOUNTAIN[zone] or false))
end
local function size() return IsInGroup() and GetNumGroupMembers() or 1 end
local function canInvite() return not IsInRaid() and size() < 5 and (not IsInGroup() or UnitIsGroupLeader("player")) end

-- listed for Ear Licker users right now? This also counts me as free while I'm grouped with my helpers
function ns.summonOpen()
  if not open or not learned() or not arrived() or not canInvite() or IsInInstance() then return false end
  local away = UnitIsAFK("player")
  return not ((issecretvalue and issecretvalue(away)) or away)
end
function ns.summonNote() -- silver, how many are in my group, where
  if not ns.summonOpen() then return "M|0|0|-" end
  return ("M|%d|%d|%s"):format(price(), size(), (target().name:sub(1, 60):gsub("|", "")))
end

local function inviteLeft()
  local ago = time() - math.max(shop().at.chat or 0, shop().at.yell or 0)
  return open and not shop().stopped and ago >= 0 and ago < INVITES and INVITES - ago or 0
end
function ns.selling() return inviteLeft() > 0 end -- for "invite" whispers

local function ad()
  return ("WTS summon to %s%s %s. Whisper me%s"):format(target().name, arrived() and "" or " soon,", ns.coins(price()),
    EarLickerDB and EarLickerDB.noInviteWord and "!" or ' "invite"!')
end

local function channel(word)
  local list = { GetChannelList() }
  for i = 1, #list, 3 do
    local id, name, disabled = list[i], list[i + 1], list[i + 2]
    if type(name) == "string" and name:find("^" .. word) and not disabled then return id end
  end
end
local function market() -- Trade in a city, General everywhere else
  local trade = CITY[GetRealZoneText() or ""] and channel("Trade")
  if trade then return trade, "Trade" end
  return channel("General"), "General"
end

-- the page: covers the buying side
local page = CreateFrame("Frame", "EarLickerSummonPage", book)
page:SetPoint("TOPLEFT", 552, -50)
page:SetSize(430, 448)
page:SetFrameLevel(book:GetFrameLevel() + 50)
page:EnableMouse(true)
ns.nine(page, "sheet", 10)
page:Hide()
local function words(fontSize, color, x, y, w, text)
  local t = ns.text(page, fontSize, color)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  if text then t:SetText(text) end
  return t
end

local paint
local said, saidUntil
local function tell(text) said, saidUntil = text, GetTime() + 8 end
local function setOpen(on)
  if on and not spot then spot = here() end
  open = on
  if on then ns.shiftStart() end
  if not on then shop().stopped = true end
  paint()
end

local title = ns.text(page, 26, ns.RED, true)
title:SetPoint("TOPLEFT", 18, -14)
title:SetText("Your summon shop")
local sub = words(14, ns.BROWN, 18, -46, 394)
words(13, ns.BROWN, 18, -84, 200, "Summoning to")
local where = words(18, ns.INK, 18, -102, 272)
if where.SetWordWrap then where:SetWordWrap(false) end
ns.button(page, "Use my spot", 116, 28, 298, -98, function() spot = open and here() or nil; paint() end, "lite", 14)
words(13, ns.BROWN, 18, -130, 394, "Somewhere else? Click it on the map.")
words(16, ns.INK, 18, -166, 260, "Price for each person")
local cost = words(16, ns.INK, 318, -166, 66)
cost:SetJustifyH("CENTER")
local function change(way)
  local p = math.max(50, math.min(9950, price() + way * 50))
  shop().price = p ~= ns.summonPrice and p or nil
  paint()
end
ns.button(page, "-", 28, 28, 288, -160, function() change(-1) end, "lite", 17)
ns.button(page, "+", 28, 28, 386, -160, function() change(1) end, "lite", 17)
words(13, ns.BROWN, 18, -204, 394, "What you'll post:")
local draft = words(14, ns.INK, 18, -222, 394)
draft:SetHeight(52)
draft:SetJustifyV("TOP")
local openButton = ns.button(page, "", 398, 40, 16, -282, function() setOpen(not open) end, "btn", 17)

local function left(kind)
  local ago = time() - (shop().at[kind] or 0)
  return ago >= 0 and ago < WAIT[kind] and WAIT[kind] - ago or 0
end
local function post(kind)
  if not learned() or left(kind) > 0 then return end
  if InCombatLockdown() then tell("Can't post during combat."); paint() return end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if kind == "yell" then
    send(ad(), "YELL")
    tell("Yelled it.")
  else
    local id, name = market()
    if not id then paint() return end
    send(ad(), "CHANNEL", nil, id)
    tell("Posted in " .. name .. ".")
  end
  shop().at[kind], shop().stopped = time(), nil
  setOpen(true)
end
local chatButton = ns.button(page, "", 222, 42, 16, -328, function() post("chat") end, "btn", 17)
local yellButton = ns.button(page, "", 168, 42, 246, -328, function() post("yell") end, "btn", 17)
local note = words(13, ns.BROWN, 18, -376, 394)

local selling = false
local to
local function show()
  page:SetShown(selling)
  to:SetShown(not selling)
  if selling then paint() end
end
ns.button(page, "Buy something", 130, 28, 284, -412, function() selling = false; show() end, "lite", 14)
to = ns.button(book, "My summon shop", 150, 28, 564, -42, function() selling = true; show() end, "lite", 14)

function ns.shopAway(name, zone) -- a place picked on the map: where I summon to, while my shop is up
  if not page:IsShown() then return end
  name = name:gsub("^the ", ""):gsub(" entrance$", "")
  spot = { name = name, zone = zone or name }
  paint()
end

function paint()
  local can, t, there = learned(), target(), arrived()
  sub:SetText(("Level %d warlock in %s."):format(UnitLevel("player") or 0, GetRealZoneText() or "")
    .. (can and "" or (UnitLevel("player") or 0) < 20 and " You learn to summon at level 20." or " You haven't learned Ritual of Summoning yet."))
  where:SetText((t.name:gsub("^%l", string.upper)))
  cost:SetText(ns.coins(price()))
  draft:SetText(ad())
  openButton:SetText(open and "Close my shop" or "Open for summons")
  openButton:SetEnabled(can)
  local id, name = market()
  local wait, yellWait = left("chat"), left("yell")
  chatButton:SetText("Post in " .. name .. (wait > 0 and " (" .. wait .. "s)" or ""))
  chatButton:SetEnabled(can and id ~= nil and wait == 0)
  yellButton:SetText("Yell" .. (yellWait > 0 and " (" .. yellWait .. "s)" or ""))
  yellButton:SetEnabled(can and yellWait == 0)
  local db = EarLickerDB or {}
  local text
  if said and GetTime() < saidUntil then text = said
  elseif not can then text = ""
  elseif not open then text = "Open your shop and Ear Licker users in every zone can see it."
  elseif db.outOfService then text = "You're not taking requests. Turn that on in Settings to be seen."
  elseif IsInRaid() or size() >= 5 then text = "Your group is full, so you're not listed right now."
  elseif not canInvite() then text = "Only the group leader can invite, so you're not listed right now."
  elseif not there then text = "You'll be listed once you're in " .. t.zone .. "."
  else text = "Listed for Ear Licker users in every zone." .. (size() < 3 and " You need two people with you to summon." or "") end
  local timer = inviteLeft()
  if open and timer > 0 and not db.noInviteWord and not db.autoInvite and not db.outOfService then
    text = text .. (' Inviting whoever whispers "invite" for %d:%02d.'):format(math.floor(timer / 60), timer % 60)
  end
  note:SetText(text)
end

book:HookScript("OnShow", function() selling = open; show() end) -- open for business: straight to my shop
local last, listed = "M|0|0|-", false
C_Timer.NewTicker(1, function()
  if page:IsVisible() then paint() end
  if not EarLickerDB then return end
  local now = ns.summonNote()
  if now == last then return end
  last = now
  if ns.summonOpen() ~= listed then listed = not listed; ns.tellState() end -- busy or free, for everyone I've met
  if ns.netTell then ns.netTell() end -- and for those who looked for a seller just now
end)
