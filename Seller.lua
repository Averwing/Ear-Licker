local _, ns = ...
-- Mage shop: on a mage, the right page sells instead of buys. It lists what this character can really make,
-- with one fair price each, and posts it in Trade (in a city), General (out in the world) or a yell.
-- Nothing is posted until a button is pressed.
if select(2, UnitClass("player")) ~= "MAGE" then return end

local book, core = ns.book, ns.core
local MOST = 6 -- stacks of 20 that fit in the trade window
local WAIT = { chat = 120, yell = 60 } -- seconds between two posts, so nobody gets flooded

-- the spells for each rank, lowest first; the customer level for each is 1, 5, 15, 25, 35, 45, 55
local DRINK = {
  { name = "water", spells = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 }, from = 4, icon = "med_water" },
  { name = "food", spells = { 587, 597, 990, 6129, 10144, 10145, 28612 }, from = 6, icon = "med_food" },
}
local USE = { 1, 5, 15, 25, 35, 45, 55 }
local PORTALS = {
  Horde = { { "Orgrimmar", 11417 }, { "Undercity", 11418 }, { "Thunder Bluff", 11420 } },
  Alliance = { { "Stormwind", 10059 }, { "Ironforge", 11416 }, { "Darnassus", 11419 } },
}
local CITY = { Orgrimmar = true, Undercity = true, ["Thunder Bluff"] = true, ["Stormwind City"] = true, Ironforge = true, Darnassus = true }

local function has(id) -- have I learned this spell?
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if IsSpellKnown and IsSpellKnown(id) then return true end
  return C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id) or false
end

local function shop() -- my own prices and what I left out, for this character
  EarLickerCharDB = EarLickerCharDB or {}
  EarLickerCharDB.shop = EarLickerCharDB.shop or { price = {}, off = {}, at = {} }
  return EarLickerCharDB.shop
end
local function stacks() return math.max(1, math.min(MOST, shop().stacks or 4)) end -- how many my price is for
local function made(service, use) -- full stacks of it in my bags
  local count = C_Item and C_Item.GetItemCount or GetItemCount
  return math.floor((count and count(ns.conjured[service][use]) or 0) / 20)
end
local function stacksText(n) return n .. (n == 1 and " stack" or " stacks") end

-- everything on sale: { key, name, price } or { key, why } when I can't do it yet
local function stock(n)
  n = n or stacks()
  local out = {}
  for i, d in ipairs(DRINK) do
    local use
    for rank = #d.spells, 1, -1 do
      if has(d.spells[rank]) then use = USE[rank] break end
    end
    if use then
      local key = d.name .. use .. (n == 4 and "" or "x" .. n) -- each rank and number of stacks has its own price
      out[i] = { key = key, off = d.name, use = use, name = "Level " .. use .. " " .. d.name, fair = ns.fairPrice(UnitLevel("player") or 0, n, i, 1, use) }
    else
      out[i] = { name = d.name:gsub("^%l", string.upper), why = (UnitLevel("player") or 0) < d.from and "You learn this at level " .. d.from or "Visit your mage trainer" }
    end
  end
  local cities, all, here = {}, true, GetRealZoneText() or ""
  for _, p in ipairs(PORTALS[UnitFactionGroup("player")] or {}) do
    if not has(p[2]) then all = false
    elseif here:find(p[1], 1, true) ~= 1 then cities[#cities + 1] = p[1] end -- nobody needs a portal to where we are
  end
  if #cities > 0 then
    out[3] = { key = "portal", off = "portal", name = "Portals", cities = cities, all = all, fair = ns.portalPrice }
  else
    out[3] = { name = "Portals", why = (UnitLevel("player") or 0) < 40 and "You learn these at level 40" or "None to sell here yet" }
  end
  for _, item in ipairs(out) do
    if item.key then item.price = shop().price[item.key] or item.fair end
  end
  return out
end

-- the game's own link for the water or food I make, so people can click it in chat to see it
local function link(service, use)
  local id = ns.conjured[service][use]
  local info = C_Item and C_Item.GetItemInfo or GetItemInfo
  local found = id and info and select(2, info(id)) -- nothing the first time: the game is still loading it
  return found
end

-- the post itself. "WTS", the goods and the prices are worded so other Ear Licker users' lists can read them
local function write(links) -- links: how many of water and food may have one
  local items, parts = stock(), {}
  local water, food, portal = items[1], items[2], items[3]
  local function on(item) return item.key and not shop().off[item.off] end
  if on(portal) then
    local list = table.concat(portal.cities, ", "):gsub(", ([^,]+)$", " and %1")
    parts[1] = "portals to " .. (portal.all and #portal.cities > 1 and "every " .. UnitFactionGroup("player") .. " city" or list) .. " " .. ns.coins(portal.price)
  end
  local function goods(service, item) -- the link says it all; without one, the level and what it is
    return links >= service and link(service, item.use) or "level " .. item.use .. " " .. item.off
  end
  local function cost(item) return " " .. stacksText(stacks()) .. " for " .. ns.coins(item.price) end
  if on(water) and on(food) and water.use == food.use and water.price == food.price then
    parts[#parts + 1] = goods(1, water) .. " or " .. goods(2, food) .. cost(water)
  else
    if on(water) then parts[#parts + 1] = goods(1, water) .. cost(water) end
    if on(food) then parts[#parts + 1] = goods(2, food) .. cost(food) end
  end
  if #parts == 0 then return end
  local zone = GetRealZoneText() or "" -- Trade reaches every city, so there it has to say which one I'm in
  return "WTS " .. table.concat(parts, ", ") .. (CITY[zone] and " in " .. zone or "") .. ". Whisper me" .. (EarLickerDB and EarLickerDB.noInviteWord and "!" or ' "invite"!')
end
function ns.shopAd() -- a chat message holds 255 characters, and a link uses a lot of them
  for links = 2, 1, -1 do
    local text = write(links)
    if not text or #text <= 255 then return text end
  end
  return write(0)
end

-- the same for Ear Licker users near me, as an unseen message: service=silver. Water (1) and food (2) go out as the price
-- for 4 stacks, which is what older versions read; then 4=how many stacks I sell, 5 and 6=my real water and food price
function ns.shopPrices() -- for the shift: water, food and portal in silver, and how many stacks the first two are for
  local out = { stacks = stacks() }
  for i, item in ipairs(stock()) do out[i] = item.key and item.price or nil end
  return out
end
function ns.shopNote()
  local out, real, n = "S|", "", stacks()
  for i, item in ipairs(stock()) do
    if item.key and not shop().off[item.off] then
      local drink = i <= 2 and n ~= 4
      out = out .. i .. "=" .. (drink and math.min(9999, math.ceil(item.price * 4 / n)) or item.price) .. ";"
      if drink then real = real .. (i + 4) .. "=" .. item.price .. ";" end
    end
  end
  return out .. (real ~= "" and "4=" .. n .. ";" .. real or "")
end

local function channel(word) -- the number of Trade or General, if I'm in it and it works here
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
local page = CreateFrame("Frame", "EarLickerShopPage", book)
page:SetPoint("TOPLEFT", 552, -50)
page:SetSize(430, 448)
page:SetFrameLevel(book:GetFrameLevel() + 50)
page:EnableMouse(true)
ns.nine(page, "sheet", 10)
page:Hide()

local function words(size, color, x, y, w)
  local t = ns.text(page, size, color)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  return t
end
local title = ns.text(page, 26, ns.RED, true)
title:SetPoint("TOPLEFT", 18, -14)
title:SetText("Your mage shop")
local sub = words(14, ns.BROWN, 18, -46, 394)

local paint
local rows = {}
for i, icon in ipairs({ "med_water", "med_food", "med_port" }) do
  local y = -84 - (i - 1) * 58
  local row = { }
  row.tick = CreateFrame("Button", nil, page)
  row.tick:SetSize(270, 56)
  row.tick:SetPoint("TOPLEFT", 14, y)
  row.box = ns.put(row.tick, "check_on", "ARTWORK", 24)
  row.box:SetPoint("LEFT", 2, 0)
  row.icon = ns.put(row.tick, icon, "ARTWORK", 44)
  row.icon:SetPoint("LEFT", 32, 0)
  row.name = ns.text(row.tick, 17, ns.INK)
  row.name:SetPoint("TOPLEFT", 84, -10)
  row.note = ns.text(row.tick, 13, ns.BROWN)
  row.note:SetPoint("TOPLEFT", 84, -32)
  row.tick:SetScript("OnClick", function()
    local off = row.item and row.item.off
    if off then shop().off[off] = not shop().off[off] or nil; paint() end
  end)
  row.price = ns.text(page, 16, ns.INK)
  row.price:SetPoint("TOPLEFT", 318, y - 20)
  row.price:SetWidth(66)
  row.price:SetJustifyH("CENTER")
  local function change(way)
    local item = row.item
    if not (item and item.key) then return end
    local p = item.price
    local base = way < 0 and p - 1 or p -- going down from 10s takes the small steps
    local step = base < 10 and 1 or base < 100 and 5 or 25
    shop().price[item.key] = math.max(1, math.min(9999, p + way * step))
    if shop().price[item.key] == item.fair then shop().price[item.key] = nil end
    paint()
  end
  row.less = ns.button(page, "-", 28, 28, 288, y - 14, function() change(-1) end, "lite", 17)
  row.more = ns.button(page, "+", 28, 28, 386, y - 14, function() change(1) end, "lite", 17)
  rows[i] = row
end

-- how many stacks my price is for, like the customer's side: picking a number fills in the going price for it
local list = CreateFrame("Frame", nil, page)
list:SetSize(240, MOST * 30 + 12)
list:SetPoint("TOPRIGHT", page, "TOPRIGHT", -14, -48)
list:SetFrameLevel(page:GetFrameLevel() + 30)
list:EnableMouse(true)
ns.nine(list, "panel", 12)
list:Hide()
page:HookScript("OnHide", function() list:Hide() end)
local picks = {}
for n = 1, MOST do
  picks[n] = ns.button(list, "", 228, 28, 6, -6 - (n - 1) * 30, function()
    shop().stacks = n
    list:Hide()
    paint()
  end, "lite", 14)
end
local stackButton = ns.button(page, "", 130, 30, 286, -12, function()
  if list:IsShown() then list:Hide() return end
  for n, b in ipairs(picks) do
    local items = stock(n)
    local water, food = items[1].key and items[1], items[2].key and items[2]
    local price = ""
    if water and food and water.price ~= food.price then
      price = "   " .. ns.coins(water.price) .. " / " .. ns.coins(food.price)
    elseif water or food then
      price = "   " .. ns.coins((water or food).price)
    end
    b:SetText(stacksText(n) .. price)
    ns.choose(b, n == stacks())
  end
  list:Show()
end, "lite", 15)

words(13, ns.BROWN, 18, -262, 394):SetText("What you'll post:")
local draft = words(14, ns.INK, 18, -280, 394)
draft:SetHeight(70)
draft:SetJustifyV("TOP")
local note = words(13, ns.BROWN, 18, -404, 394)

local function left(kind)
  local ago = time() - (shop().at[kind] or 0)
  return ago >= 0 and ago < WAIT[kind] and WAIT[kind] - ago or 0
end
local function inviteLeft() -- seconds left of the 10 minutes after my last post, unless I stopped them
  local ago = time() - math.max(shop().at.chat or 0, shop().at.yell or 0)
  return not shop().stopped and ago >= 0 and ago < 600 and 600 - ago or 0
end
function ns.selling() return inviteLeft() > 0 end
local function timing() -- does the timer decide anything? With Auto Invite on, "invite" always works
  local db = EarLickerDB
  return db and not db.noInviteWord and not db.autoInvite and not db.outOfService and inviteLeft() > 0
end
local said, saidUntil
local function tell(text) said, saidUntil = text, GetTime() + 8 end

local function post(kind)
  local text = ns.shopAd()
  if not text or left(kind) > 0 then return end
  if InCombatLockdown() then tell("Can't post during combat."); paint() return end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local where
  if kind == "yell" then
    where = "Yelled it."
    send(text, "YELL")
  else
    local id, name = market()
    if not id then paint() return end
    where = "Posted in " .. name .. "."
    send(text, "CHANNEL", nil, id)
  end
  shop().at[kind], shop().stopped = time(), nil
  ns.shiftStart()
  tell(where)
  ns.chat("posted")
  paint()
end
local chatButton = ns.button(page, "", 222, 42, 16, -352, function() post("chat") end, "btn", 17)
local yellButton = ns.button(page, "", 168, 42, 246, -352, function() post("yell") end, "btn", 17)

local stopButton = ns.button(page, "Stop inviting", 112, 28, 302, -402, function()
  shop().stopped = true
  tell("Stopped. Nobody else is invited until you post again.")
  paint()
end, "lite", 13)

-- buying is still there for a summon or a portal: picking a place on the map opens it
local buying = false
local back
local function show()
  page:SetShown(not buying)
  back:SetShown(buying)
  if not buying then paint() end
end
back = ns.button(book, "Back to my shop", 150, 28, 564, -42, function() buying = false; show(); ns.chat("shop") end, "lite", 14)
function ns.shopAway() buying = true; show() end -- picking a place on the map means I want to go there
ns.win:HookScript("OnHide", function() buying = false; said = nil end)

function paint()
  local place, count = ns.myRank()
  sub:SetText(("Level %d mage in %s. "):format(UnitLevel("player") or 0, GetRealZoneText() or "")
    .. (count > 1 and ("By stars, you're %d of %d mages selling here."):format(place, count) or "No other mages selling here yet."))
  local items = stock()
  stackButton:SetShown(items[1].key ~= nil or items[2].key ~= nil)
  stackButton:SetText("Stacks: " .. stacks() .. "  |TInterface\\Buttons\\Arrow-Down-Up:16:16:0:-3|t")
  for i, item in ipairs(items) do
    local row = rows[i]
    row.item = item
    local can = item.key ~= nil
    ns.art(row.box, can and not shop().off[item.off] and "check_on" or "check_off")
    row.tick:SetAlpha(can and 1 or 0.5)
    row.name:SetText(item.name)
    row.note:SetText(item.why or item.cities and table.concat(item.cities, ", "):gsub("Thunder Bluff", "TB")
      or made(i, item.use) .. " of " .. stacksText(stacks()) .. " made" .. (item.price == item.fair and "" or ", usually " .. ns.coins(item.fair)))
    row.price:SetText(can and ns.coins(item.price) or "")
    row.less:SetShown(can)
    row.more:SetShown(can)
  end
  local text = ns.shopAd()
  draft:SetText(text and ns.plain(text) or "Nothing to sell yet. Tick something above, or come back when you've learned Conjure Water.")
  local id, name = market()
  local wait, yellWait = left("chat"), left("yell")
  chatButton:SetText("Post in " .. name .. (wait > 0 and " (" .. wait .. "s)" or ""))
  chatButton:SetEnabled(text ~= nil and id ~= nil and wait == 0)
  yellButton:SetText("Yell" .. (yellWait > 0 and " (" .. yellWait .. "s)" or ""))
  yellButton:SetEnabled(text ~= nil and yellWait == 0)
  local timer = timing()
  stopButton:SetShown(timer and true or false)
  note:SetWidth(timer and 276 or 394)
  note:SetText(said and GetTime() < saidUntil and said
    or timer and ('Inviting whoever whispers "invite" for %d:%02d'):format(math.floor(inviteLeft() / 60), inviteLeft() % 60)
    or not id and "You're not in " .. name .. " chat here. Type /join " .. name
    or EarLickerDB and EarLickerDB.outOfService and "Service is off in Settings, so request cards won't show."
    or "Need a summon or portal yourself? Click a place on the map.")
end

book:HookScript("OnShow", show)
local wasTiming
C_Timer.NewTicker(1, function()
  if page:IsVisible() then paint() end
  local on = timing()
  if wasTiming and not on and inviteLeft() == 0 and not shop().stopped then
    print("|cffffb84dEar Licker Services:|r your shop post is 10 minutes old, so \"invite\" whispers no longer invite people. Post again to start over.")
  end
  wasTiming = on
end) -- timers, a new level, another zone
