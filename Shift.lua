local _, ns = ...
-- Shifts: what a mage, warlock, enchanter or rogue earned while open for business. A shift starts by itself when you
-- post or open your shop, counts customers whose trade went through, and ends 20 minutes after the last payment or when
-- you press End shift, with a card of how it went.
-- Only money handed over in a trade is counted. It stays on this computer; nothing about it is sent to anyone.
local IDLE = 1200 -- seconds after the last payment (or the start) until a shift ends by itself
local KEEP, ROWS = 60, 5 -- shifts remembered, and how many the card lists
local BOXES = { "Lockbox", "Junkbox", "Footlocker", "Strongbox", "Chest" }
local KINDS = { goods = { "water and food", "water and food" }, portal = { "portal", "portals" }, summon = { "summon", "summons" },
  enchant = { "enchant", "enchants" }, lock = { "lock", "locks" } }
local ORDER = { "goods", "portal", "summon", "enchant", "lock" }

local function secret(v) return issecretvalue and issecretvalue(v) end
local function me() return (select(2, UnitClass("player"))) end
local function say(text) print("|cffffb84dEar Licker Services:|r " .. text) end
local function char() EarLickerCharDB = EarLickerCharDB or {} return EarLickerCharDB end
local function money(copper)
  copper = math.floor(copper + 0.5)
  if copper < 100 then return copper .. "c" end
  return ns.coins(math.floor(copper / 100))
end
local function clock(seconds)
  local m = math.floor(seconds / 60)
  return m < 60 and m .. " min" or ("%dh %02dm"):format(math.floor(m / 60), m % 60)
end

local bar, card, paint
function ns.shiftStart() -- posting or opening a shop calls this
  if EarLickerDB.noShift or char().shift or IsInInstance() then return end
  char().shift = { at = time(), seen = time(), tick = time(), open = 0, earned = 0, tips = 0, customers = 0, people = {}, hours = {}, kinds = {} }
  say("your shift has started. It ends 20 minutes after your last payment, or press End shift on the small bar.")
  paint()
end

local function finish(quiet)
  local c = char()
  local s = c.shift
  if not s then return end
  c.shift = nil
  s.people = nil
  if s.customers == 0 then
    if not quiet then say("shift ended. No customers this time.") end
    if card then card:Hide() end
    paint()
    return
  end
  s.first, s.record = not c.bestShift, c.bestShift ~= nil and s.earned > c.bestShift
  c.bestShift = math.max(c.bestShift or 0, s.earned)
  c.lastShift = s
  c.shifts = c.shifts or {}
  table.insert(c.shifts, 1, { at = s.at, earned = s.earned, customers = s.customers, open = s.open })
  c.shifts[KEEP + 1] = nil
  paint()
  if quiet then
    say(("your last shift: %s from %d customer%s. Type /earlicker shift to see it."):format(money(s.earned), s.customers, s.customers == 1 and "" or "s"))
  else
    ns.shiftCard()
  end
end

-- what I'd have asked for this, so anything above it is a tip (copper, or nil when there's no set price)
local function asked(t)
  if t.kind == "goods" and ns.shopPrices then
    local p, sum = ns.shopPrices(), 0
    for service, count in pairs(t.goods) do
      if not p[service] then return end
      sum = sum + p[service] * count / 20 / p.stacks
    end
    return sum * 100
  end
  if t.kind == "portal" and ns.shopPrices then return ns.shopPrices()[3] and ns.shopPrices()[3] * 100 end
  if t.kind == "summon" and ns.summonAsks then return ns.summonAsks() * 100 end
end

local function openNow() -- still taking customers, though the last shift may have ended by itself
  return char().enchantOpen and #(char().enchants or {}) > 0 or char().pickOpen and me() == "ROGUE"
    or ns.selling and ns.selling() or ns.summonOpen and ns.summonOpen() or false
end
local function count(t)
  if not t.kind or t.paid <= 0 or IsInInstance() then return end -- my own dungeon or raid group isn't business
  if not char().shift and openNow() then ns.shiftStart() end
  local s = char().shift
  if not s then return end
  local before = { customers = s.customers, earned = s.earned }
  local name = t.with
  if not name or not s.people[name] then
    s.customers = s.customers + 1
    if name then s.people[name] = true end
  end
  s.earned, s.seen, s.openSeen = s.earned + t.paid, time(), s.open
  s.kinds[t.kind] = (s.kinds[t.kind] or 0) + 1
  local price = asked(t)
  if price then s.priced = true; s.tips = s.tips + math.max(0, math.floor(t.paid - price + 0.5)) end
  local hour = date("%m-%d %H")
  s.hours[hour] = (s.hours[hour] or 0) + t.paid
  ns.shiftCheer(s, before)
  paint()
end

-- the trade, as it stood when somebody last pressed accept: afterwards the game has already cleared it
local trade
local function isBox(name)
  for _, word in ipairs(BOXES) do if name:find(word, 1, true) then return true end end
end
local function look()
  if not trade then return end
  local theirs, mine = GetTargetTradeMoney and GetTargetTradeMoney(), GetPlayerTradeMoney and GetPlayerTradeMoney()
  if secret(theirs) or secret(mine) then trade.paid = 0 return end
  trade.paid, trade.kind, trade.goods = (tonumber(theirs) or 0) - (tonumber(mine) or 0), nil, {}
  local worked = GetTradeTargetItemInfo and GetTradeTargetItemInfo(7) -- their item that only gets something done to it
  if type(worked) == "string" and not secret(worked) and worked ~= "" then
    if isBox(worked) then
      if me() == "ROGUE" then trade.kind = "lock" return end
    elseif char().enchants and #char().enchants > 0 then trade.kind = "enchant" return end
  end
  if me() == "MAGE" and GetTradePlayerItemLink then
    for slot = 1, 6 do
      local link = GetTradePlayerItemLink(slot)
      local id = type(link) == "string" and not secret(link) and tonumber(link:match("item:(%d+)"))
      local _, _, n = GetTradePlayerItemInfo(slot)
      for service, list in ipairs(ns.conjured) do
        for _, item in pairs(list) do
          if item == id then
            trade.kind = "goods"
            trade.goods[service] = (trade.goods[service] or 0) + (not secret(n) and tonumber(n) or 20)
          end
        end
      end
    end
    if trade.kind then return end
  end
  -- a portal or summon leaves nothing in the trade but the money: count it from my group or someone who asked me
  if me() == "MAGE" or me() == "WARLOCK" then
    local name, known = trade.with, false
    if name then
      known = ns.core.partyHas(name) and true or false
      for who, job in pairs(EarLickerDB.requested or {}) do
        if (who == name or who:find(name .. " ", 1, true) == 1) and time() - job.at < 1800 then known = true end
      end
    end
    if known then trade.kind = me() == "MAGE" and "portal" or "summon" end
  end
end

local ear = CreateFrame("Frame")
for _, event in ipairs({ "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE", "PLAYER_LOGIN" }) do ear:RegisterEvent(event) end
ear:SetScript("OnEvent", function(_, event, _, text)
  if event == "TRADE_SHOW" then
    local with = UnitName("NPC")
    trade = { with = not secret(with) and with or nil, paid = 0, goods = {} }
  elseif event == "TRADE_ACCEPT_UPDATE" then look()
  elseif event == "UI_INFO_MESSAGE" then
    if trade and ERR_TRADE_COMPLETE and not secret(text) and text == ERR_TRADE_COMPLETE then
      local t = trade
      trade = nil
      count(t)
    end
  else C_Timer.After(6, paint) end
end)

-- the card ----------------------------------------------------------------------------------------------------

local function bestHour(s)
  local hour, most
  for h, earned in pairs(s.hours) do if not most or earned > most then hour, most = h, earned end end
  if hour then return tonumber(hour:match("(%d+)$")), most end
end
local function oclock(h) return (h % 12 == 0 and 12 or h % 12) .. (h < 12 and " AM" or " PM") end

local function movable(f)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
end

local function buildCard()
  card = CreateFrame("Frame", "EarLickerShiftCard", UIParent)
  card:SetSize(390, 524)
  card:SetPoint("CENTER", 0, 60)
  card:SetFrameStrata("FULLSCREEN_DIALOG")
  ns.nine(card, "panel", 12)
  movable(card)
  card:Hide()
  local fox = ns.map(card:CreateTexture(nil, "ARTWORK"), "Mascots")
  fox:SetSize(74, 74)
  fox:SetPoint("TOPLEFT", 16, -14)
  ns.outfit(fox, "cave") -- Waypoint
  card.title = ns.text(card, 22, ns.GOLD, true)
  card.title:SetPoint("TOPLEFT", 100, -18)
  card.total = ns.text(card, 24, ns.CREAM)
  card.total:SetPoint("TOPLEFT", 100, -46)
  card.rate = ns.text(card, 13, { 0.85, 0.75, 0.56 })
  card.rate:SetPoint("TOPLEFT", 100, -76)
  card.words = ns.text(card, 14, ns.CREAM) -- what Waypoint makes of it
  card.words:SetPoint("TOPLEFT", 22, -98)
  card.words:SetWidth(346)
  ns.button(card, "X", 24, 24, 350, -14, function() card:Hide() end)
  card.boxes = {}
  for i = 1, 4 do
    local b = CreateFrame("Frame", nil, card)
    b:SetSize(174, 74)
    b:SetPoint("TOPLEFT", 16 + (i - 1) % 2 * 184, -140 - math.floor((i - 1) / 2) * 82)
    ns.nine(b, "lite", 8)
    b.name = ns.text(b, 13, ns.BROWN)
    b.name:SetPoint("TOPLEFT", 12, -9)
    b.value = ns.text(b, 19, ns.INK)
    b.value:SetPoint("TOPLEFT", 12, -26)
    b.note = ns.text(b, 12, ns.BROWN)
    b.note:SetPoint("TOPLEFT", 12, -51)
    b.note:SetWidth(156)
    if b.note.SetWordWrap then b.note:SetWordWrap(false) end
    card.boxes[i] = b
  end
  card.cheer = ns.text(card, 15, ns.GOLD)
  card.cheer:SetPoint("TOPLEFT", 20, -322)
  card.cheer:SetWidth(220)
  card.past = ns.text(card, 15, ns.GOLD)
  card.past:SetPoint("TOPLEFT", 20, -364)
  card.week = ns.text(card, 13, { 0.85, 0.75, 0.56 })
  card.week:SetPoint("TOPRIGHT", -20, -366)
  card.rows = {}
  for i = 1, ROWS do
    local row = {}
    for n, x in ipairs({ 20, 110, 210, 305 }) do
      row[n] = ns.text(card, 13, ns.CREAM)
      row[n]:SetPoint("TOPLEFT", x, -388 - (i - 1) * 23)
    end
    card.rows[i] = row
  end
  card.go = ns.button(card, "", 118, 32, 256, -318, function()
    if char().shift then finish() else card:Hide(); EarLickerDB.noShift = nil; ns.shiftStart() end
  end, "btn", 15)
end

-- what Waypoint says: first the thing that stands out most, then a word about the work
local SAYS = {
  none = { "No shifts yet? I'll mind the counter. You bring the magic!", "My notebook is sharpened and my pencil is open. Wait..." },
  waiting = { "Shop's open! I'll keep an ear out for customers.", "All set! First customer gets a wag of the tail.", "I've swept the floor twice. We're ready!" },
  going = { "We're rolling! Keep them coming.", "Look at us, a proper little business!", "I'm counting every coin. Twice." },
  busy = { "My paws can't keep up with the counting!", "There's a queue! I love queues!", "Is everyone in the zone coming to see us?" },
  ahead = { "This is already our best shift! Don't stop now!", "We just beat our record and we're still open!" },
  record = { "Our best shift ever! I'm framing this one.", "A new record! Extra snacks for the fox, please.", "I've never written a number that big. Well done!" },
  first = { "Our first shift together! Here's to many more.", "First one in the book. I saved you the page." },
  tips = { "Look at those tips! They really like you.", "Big tippers today. It must be my smile.", "People paid extra. You earned it!" },
  crowd = { "So many customers! My paws need a rest.", "I lost count, then counted again. What a crowd!" },
  quick = { "Short and sweet. That's good money for the time!", "In, out, paid. Smooth work!" },
  long = { "That was a long one. Go stretch your legs!", "What a marathon! Water and a nap, that's my advice." },
  quiet = { "A quiet one. Quiet shifts need foxes too.", "Slow night, but every coin counts.", "Not many today. Try a busier zone next time?" },
  steady = { "Nice, steady work. I'm proud of us.", "Good shift! Same time tomorrow?", "All counted and tidied away. Good job!" },
}
local function mood(s, live)
  if not s then return "none" end
  local hours = s.open / 3600
  if live then
    local best = char().bestShift
    return s.customers == 0 and "waiting" or best and s.earned > best and "ahead" or s.customers >= 10 and "busy" or "going"
  end
  return s.record and "record" or s.first and "first" or s.priced and s.tips >= 2000 and s.tips >= s.earned * 0.2 and "tips"
    or s.customers >= 20 and "crowd" or hours >= 4 and "long" or s.customers <= 2 and "quiet"
    or hours > 0 and hours <= 0.5 and "quick" or "steady"
end
local told = {} -- the line stays the same while the card is up, until something changes
local function words(s, live)
  local now = mood(s, live)
  if told.shift ~= s or told.mood ~= now then
    local set = SAYS[now]
    local i = math.random(#set)
    if set[i] == told.line then i = i % #set + 1 end
    told.shift, told.mood, told.line = s, now, set[i]
  end
  return told.line
end
local MARKS = { [5] = "Five customers already! We're getting popular.", [10] = "Ten customers! I'm putting up a sign.",
  [25] = "Twenty-five customers! I need a bigger notebook.", [50] = "Fifty customers! Fifty! I'm telling everyone.",
  [100] = "One hundred customers! They'll write songs about us." }
function ns.shiftCheer(s, before) -- after a payment: a line in chat at a milestone, never for every customer
  local best = char().bestShift
  local line = s.customers ~= before.customers and MARKS[s.customers]
  if best and before.earned <= best and s.earned > best then line = "We just beat our best shift! It was " .. money(best) .. "." end
  if line then print("|cffffcc66Waypoint:|r " .. line) end
end

local function history()
  local list = char().shifts or {}
  local week = 0
  for _, s in ipairs(list) do if time() - s.at < 7 * 86400 then week = week + s.earned end end
  card.past:SetText("Recent shifts")
  card.week:SetText(#list > 0 and "Last 7 days: " .. money(week) or "")
  for i, row in ipairs(card.rows) do
    local s = list[i]
    row[1]:SetText(s and date("%b %d", s.at) or i == 1 and "Finished shifts show here." or "")
    row[2]:SetText(s and money(s.earned) or "")
    row[3]:SetText(s and s.customers .. (s.customers == 1 and " customer" or " customers") or "")
    row[4]:SetText(s and clock(s.open) or "")
  end
end
local function fill()
  history()
  local live = char().shift
  local s = live or char().lastShift
  card.words:SetText('"' .. words(s, live) .. '"')
  card.title:SetText(live and "Your shift so far" or s and "That's a wrap!" or "No shifts yet")
  card.go:SetText(live and "End shift" or "Start shift")
  card.total:SetText(s and money(s.earned) or "")
  local hours = s and s.open / 3600 or 0
  card.rate:SetText(not s and "Post or open your shop to start one." or hours >= 1 / 6 and "about " .. money(s.earned / hours) .. " an hour" or "earned this shift")
  for _, b in ipairs(card.boxes) do b:SetShown(s ~= nil) end
  card.cheer:SetText("")
  if not s then return end
  local function put(i, name, value, note)
    local b = card.boxes[i]
    b.name:SetText(name); b.value:SetText(value); b.note:SetText(note or "")
  end
  local did = {}
  for _, k in ipairs(ORDER) do
    if s.kinds[k] then did[#did + 1] = (k == "goods" and "%d x %s" or "%d %s"):format(s.kinds[k], KINDS[k][s.kinds[k] == 1 and 1 or 2]) end
  end
  put(1, "Customers", s.customers, table.concat(did, ", "))
  if s.priced then put(2, "Tips", money(s.tips), "above your prices")
  else put(2, "Each customer", s.customers > 0 and money(s.earned / s.customers) or "-", "on average") end -- enchants and locks have no set price
  local hour, most = bestHour(s)
  put(3, "Best hour", hour and oclock(hour) or "-", most and money(most) or "")
  put(4, "Open for", clock(s.open), "")
  if live then
    local best = char().bestShift
    card.cheer:SetText(best and (s.earned > best and "New best already!" or "Best so far: " .. money(best)) or "")
  else
    card.cheer:SetText(s.record and "New best shift!" or s.first and "Your first shift!" or "Best: " .. money(char().bestShift or 0))
  end
end
function ns.shiftCard()
  if not card then buildCard() end
  fill()
  card:Show()
end

function ns.shiftToggle()
  if card and card:IsShown() then card:Hide() else ns.shiftCard() end
end

-- a blue "My Shifts" tab on every page of the book, for anyone with something to sell
local tabs = {}
local function offers()
  local class = me()
  return class == "MAGE" or class == "WARLOCK" or class == "ROGUE" or #(char().enchants or {}) > 0 or char().lastShift ~= nil
end
for _, page in ipairs({ { ns.book, 84, 50, 996, -400 }, { ns.stats, 104, 50, 932, -402, true }, { ns.enchantBoard, 84, 50, 996, -400 },
  { ns.pickBoard, 84, 50, 996, -400 } }) do
  local tab = ns.mark(page[1], "My\nShifts", false, page[2], page[3], page[4], page[5], 5, page[6])
  page[1]:HookScript("OnShow", function() tab:SetShown(offers()) end)
  tabs[#tabs + 1] = tab
end

-- the small bar while a shift is on -----------------------------------------------------------------------------

local tucked -- X pressed: hidden until the next shift, or /earlicker shift
local function buildBar()
  bar = CreateFrame("Button", "EarLickerShiftBar", UIParent)
  bar:SetSize(318, 40)
  bar:SetPoint("TOP", 0, -30)
  bar:SetFrameStrata("MEDIUM")
  ns.nine(bar, "panel", 12)
  movable(bar)
  bar.text = ns.text(bar, 14, ns.CREAM)
  bar.text:SetPoint("LEFT", 16, 0)
  ns.button(bar, "End shift", 82, 24, 198, -8, function() finish() end, "btn", 12)
  ns.button(bar, "X", 22, 22, 284, -9, function() tucked = true; bar:Hide() end, "btn", 12)
  bar:SetScript("OnClick", ns.shiftCard)
end
function paint()
  local s = char().shift
  if not s then
    tucked = nil
    if bar then bar:Hide() end
  else
    if not bar then buildBar() end
    bar.text:SetText(money(s.earned) .. "  |  " .. s.customers .. "  |  " .. clock(s.open))
    bar:SetShown(not tucked and not IsInInstance())
  end
  if card and card:IsShown() and s then fill() end
end

C_Timer.NewTicker(5, function() -- time open: only while I'm logged in
  local s = EarLickerDB and char().shift
  if not s then return end
  local now = time()
  local gone = now - (s.tick or now)
  if now - s.seen >= IDLE then -- nobody has paid for a while: it ended with the last customer, so the wait doesn't count
    s.open = s.openSeen or s.open
    finish(gone > 15 or InCombatLockdown() or IsInInstance()) -- just logged in or busy: a line in chat, no card
    return
  end
  if gone <= 15 and not IsInInstance() then s.open = s.open + gone end
  s.tick = now
  paint()
end)

-- "/earlicker shift" shows this shift or the last one; "shift off" stops them starting by themselves
local rest = SlashCmdList.EARLICKER
SlashCmdList.EARLICKER = function(text)
  local want = (text or ""):lower():match("^%s*shift%s*(%a*)%s*$")
  if not want then return rest(text) end
  if want == "off" then
    EarLickerDB.noShift = true
    finish()
    return say("shifts are off. Type /earlicker shift on to use them again.")
  elseif want == "on" then
    EarLickerDB.noShift = nil
    return say("shifts are on. One starts when you post or open your shop.")
  end
  tucked = nil
  ns.shiftCard()
  paint()
end
