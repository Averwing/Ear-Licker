local _, ns = ...
-- Ratings for enchanters. They work like the mage and warlock ratings, with their own lists, comments
-- and side of the Ratings page, so the two services never mix.

local ui = ns.rateUI
local function who(name) return Ambiguate(name, "none") end
local function cut(text, n) return #text > n and text:sub(1, n - 2) .. ".." or text end

local function score(name)
  local db, key = ui.db(), who(name)
  local mine = db.enchRatings[key]
  local total, n = mine and mine.stars or 0, mine and 1 or 0
  for _, stars in pairs(db.heardEnch[key] or {}) do total, n = total + stars, n + 1 end
  return n > 0 and math.floor(total / n + 0.5) or 0, n
end
function ns.enchantStars(name) -- short, to sit beside a name
  local avg, n = score(name)
  return n > 0 and ("  %s %d (%d)"):format(ns.icon("star_on", 13), avg, n) or ""
end
function ns.enchantRating(name)
  local avg, n = score(name)
  if n == 0 then return "No ratings yet" end
  return ("%s %d (%d rating%s)"):format(ns.icon("star_on", 14):rep(avg), avg, n, n == 1 and "" or "s")
end
function ns.enchantComments(name) return ui.notes("e", name) end

function ns.enchantAsked(name, enchant) -- I whispered them: a trade with them can now be rated
  ui.db().enchServed[who(name)] = { at = time(), raw = name, met = false, kind = enchant }
end

function ns.enchantDone(partner) -- an enchant went through the trade window
  local db = ui.db()
  for name, job in pairs(db.enchServed) do
    if time() - job.at < 3600 and (name == partner or name:find(partner .. " ", 1, true) == 1) then
      job.met = true
      if not job.done then
        job.done = true -- ask once per request
        ui.show(name, "enchant", job.raw)
      end
      return true
    end
  end
  return false
end

function ns.rateEnchanter(name, stars)
  local db, key = ui.db(), who(name)
  if stars <= 3 then ui.comment("e", key, stars) else ui.clearNote("e", key) end
  db.enchRatings[key] = { stars = stars, when = time() }
  db.taken.e[key] = nil
  local job = db.enchServed[name]
  if job and not job.counted then
    job.counted, job.done = true, true
    table.insert(db.enchHistory, 1, { name = key, kind = job.kind, when = time() })
    while #db.enchHistory > 50 do table.remove(db.enchHistory) end
  end
  if ns.chat then ns.chat("rated") end
end

-- the other way round: how I, the enchanter, found a customer
local function customerScore(name)
  local db, key = ui.db(), who(name)
  local mine = db.enchCust[key]
  local total, n = mine and mine.stars or 0, mine and 1 or 0
  for _, stars in pairs(db.heardEnchCust[key] or {}) do total, n = total + stars, n + 1 end
  return n > 0 and math.floor(total / n + 0.5) or 0, n
end

function ns.enchantedCustomer(partner) -- their item took my enchant in the trade window
  if not (ns.isEnchanter and ns.isEnchanter()) then return false end
  local db = ui.db()
  db.enchBuyers[partner] = { at = time(), met = true }
  ui.show(partner, "enchcust", partner)
  return true
end

function ns.rateEnchantCustomer(name, stars)
  local db, key = ui.db(), who(name)
  if stars <= 3 then ui.comment("k", key, stars) else ui.clearNote("k", key) end
  db.enchCust[key] = { stars = stars, when = time() }
  db.taken.k[key] = nil
  local job = db.enchBuyers[name]
  if job then job.rated = true end
  if ns.chat then ns.chat("rated") end
end

local told = {}
function ns.enchantAsker(sender)
  local key = who(sender)
  local avg, n = customerScore(key)
  if n == 0 or (told[key] and GetTime() - told[key] < 300) then return end
  told[key] = GetTime()
  print(("|cffffb84dEar Licker:|r %s wants an enchant. Customer rating: %s %d (%d)"):format(key, ns.icon("star_on", 13), avg, n))
  for _, c in ipairs(ui.notes("k", key)) do print("   " .. c) end
end

-- sharing: "E|name=stars;" about enchanters, "F|" about their customers. Messages of their own,
-- so older versions never read them as mage or warlock stars
local function payload(tag, ratings, taken, to)
  local them, list, out = who(to), {}, ""
  for target, at in pairs(taken) do list[#list + 1] = { target, 0, at } end
  for target, r in pairs(ratings) do list[#list + 1] = { target, r.stars, r.when } end
  if #list == 0 then return end
  table.sort(list, function(a, b)
    if (a[1] == them) ~= (b[1] == them) then return a[1] == them end
    return a[3] > b[3]
  end)
  for _, r in ipairs(list) do
    local part = (r[1] == them and "@" or r[1]) .. "=" .. r[2] .. ";"
    if #out + #part > 240 then break end
    out = out .. part
  end
  return tag .. "|" .. out
end
function ns.enchantPayloads(to)
  local db, out = ui.db(), {}
  out[#out + 1] = payload("E", db.enchRatings, db.taken.e, to)
  out[#out + 1] = payload("F", db.enchCust, db.taken.k, to)
  return out
end
function ns.heardEnchant(from, text)
  local db = ui.db()
  local customers = text:sub(1, 1) == "F"
  local heard, notes = customers and db.heardEnchCust or db.heardEnch, db.notes[customers and "k" or "e"]
  for name, n in text:sub(3):gmatch("([^=;]+)=([0-5]);") do
    if name ~= from then -- no rating yourself
      heard[name] = heard[name] or {}
      if n ~= "0" then heard[name][from] = tonumber(n)
      else -- taken back, and the comment with it
        heard[name][from] = nil
        if not next(heard[name]) then heard[name] = nil end
        if notes[name] then notes[name][from] = nil end
      end
    end
  end
end

-- the Ratings page: one side for mages and warlocks, one for enchanters
local showing = false
local stats, sheets = ui.stats, ui.sheets
local side = CreateFrame("Frame", nil, stats)
side:SetSize(864, 400)
side:SetPoint("TOPLEFT", 38, -90)
side:Hide()

local cards = {}
for i, info in ipairs({ { "sq_star", "Enchants rated" }, { "sq_star", "Enchanters rated" }, { "sq_star", "Rated me" } }) do
  local c = CreateFrame("Frame", nil, side)
  c:SetSize(280, 76)
  c:SetPoint("TOPLEFT", (i - 1) * 292, 0)
  ns.nine(c, "box", 8)
  ns.put(c, info[1]):SetPoint("LEFT", 14, 0)
  c.big = ns.text(c, 26, ns.GOLD); c.big:SetPoint("TOPLEFT", 74, -14)
  local t = ns.text(c, 14, { 0.9, 0.8, 0.6 }); t:SetPoint("TOPLEFT", 74, -46); t:SetText(info[2])
  cards[i] = c
end
local lists, frames = {}, {}
local function sheet(column)
  local f = CreateFrame("Frame", nil, side)
  f:SetSize(280, 294)
  f:SetPoint("TOPLEFT", (column - 1) * 292, -91)
  ns.nine(f, "sheet", 10)
  return f
end
lists[1] = ui.list(sheet(1), "Recent enchants", -16)
lists[2] = ui.list(sheet(2), "Enchanters I've rated", -16)
frames.plain, frames.seller = sheet(3), sheet(3)
lists[3] = ui.list(frames.plain, "Comments I left", -16)
local customerList = ui.list(frames.seller, "Customers I rated", -16)
local sellerNotes = ui.list(frames.seller, "Comments I left", -158)

local function takeBack(name)
  local db = ui.db()
  if not db.enchRatings[name] then return end
  db.enchRatings[name] = nil
  db.taken.e[name] = time()
  ui.clearNote("e", name)
  for i = #db.enchHistory, 1, -1 do
    if db.enchHistory[i].name == name then table.remove(db.enchHistory, i) break end
  end
  for key, job in pairs(db.enchServed) do
    if who(key) == name then job.counted, job.rated, job.done = true, true, true end
  end
  C_Timer.After(5, ui.tell)
  sheets.fill()
end

local function takeBackCustomer(name)
  local db = ui.db()
  if not db.enchCust[name] then return end
  db.enchCust[name] = nil
  db.taken.k[name] = time()
  ui.clearNote("k", name)
  C_Timer.After(5, ui.tell)
  sheets.fill()
end

local function fill()
  local db = ui.db()
  local recent, waiting = {}, {}
  for name, job in pairs(db.enchServed) do
    if job.met and not job.counted and not job.rated and time() - job.at < 86400 then
      waiting[#waiting + 1] = { name = name, job = job }
    end
  end
  table.sort(waiting, function(a, b) return a.job.at > b.job.at end)
  for i = 1, math.min(4, #waiting) do
    local name, job = waiting[i].name, waiting[i].job
    recent[i] = { cut(who(name), 24), rate = function() job.done = true; ui.show(name, "enchant", job.raw, true) end }
  end
  for i = 1, math.min(10 - #recent, #db.enchHistory) do
    local h = db.enchHistory[i]
    recent[#recent + 1] = { cut(h.name .. (h.kind and ", " .. h.kind or ""), 30), date("%b %d", h.when) }
  end
  if #recent == 0 then recent[1] = { "Nothing yet." } end
  lists[1](recent)

  local rated = {}
  for name, r in pairs(db.enchRatings) do rated[#rated + 1] = { name, r.stars, r.when or 0 } end
  table.sort(rated, function(a, b) return a[3] > b[3] end)
  local rows = {}
  for i = 1, math.min(10, #rated) do
    local name = rated[i][1]
    rows[i] = { cut(name, 17), stars = rated[i][2], take = function() takeBack(name) end }
  end
  if #rows == 0 then rows[1] = { "None yet." } end
  lists[2](rows)

  local seller = ns.isEnchanter and ns.isEnchanter()
  frames.plain:SetShown(not seller)
  frames.seller:SetShown(seller and true or false)
  local mine = {}
  for _, role in ipairs({ "e", "k" }) do
    for target, raters in pairs(db.notes[role]) do
      if raters.me then mine[#mine + 1] = { cut(target .. ': "' .. raters.me.text .. '"', 34), "", raters.me.at or 0 } end
    end
  end
  table.sort(mine, function(a, b) return a[3] > b[3] end)
  while #mine > (seller and 4 or 10) do table.remove(mine) end
  if #mine == 0 then mine[1] = { "None yet." } end
  if seller then sellerNotes(mine) else lists[3](mine) end

  if seller then
    local buyers = {}
    for name, job in pairs(db.enchBuyers) do -- not rated yet
      if not job.rated and time() - job.at < 86400 and #buyers < 2 then
        buyers[#buyers + 1] = { cut(name, 24), rate = function() ui.show(name, "enchcust", name, true) end }
      end
    end
    local list = {}
    for name, r in pairs(db.enchCust) do list[#list + 1] = { name, r.stars, r.when or 0 } end
    table.sort(list, function(a, b) return a[3] > b[3] end)
    for i = 1, math.min(4 - #buyers, #list) do
      local name = list[i][1]
      buyers[#buyers + 1] = { cut(name, 17), stars = list[i][2], take = function() takeBackCustomer(name) end }
    end
    if #buyers == 0 then buyers[1] = { "None yet." } end
    customerList(buyers)
  end

  local total, votes = 0, 0 -- as with mages: shown from 3 ratings up
  for _, tbl in ipairs({ db.heardEnch["@"] or {}, db.heardEnchCust["@"] or {} }) do
    for _, n in pairs(tbl) do total, votes = total + n, votes + 1 end
  end
  cards[1].big:SetText(#db.enchHistory)
  cards[2].big:SetText(#rated)
  cards[3].big:SetText(votes >= 3 and math.floor(total / votes + 0.5) or "-")
end

local tabs = {}
local function paintTabs()
  tabs[1]:SetText(showing and "Mages & Warlocks" or "> Mages & Warlocks <")
  tabs[2]:SetText(showing and "> Enchanters <" or "Enchanters")
end
for i = 1, 2 do
  tabs[i] = ns.button(stats, "", 210, 32, 253 + (i - 1) * 224, -46, function()
    showing = i == 2
    paintTabs()
    sheets.fill()
  end, i == 2 and "btn_p" or "btn", 15)
end
paintTabs()

function ns.enchantStats(helper)
  side:SetShown(showing)
  for _, c in ipairs(ui.cards) do c:SetShown(not showing) end
  for i = 1, 3 do sheets[i]:SetShown(not showing and (i < 3 or helper)) end
  if showing then
    ui.clearButton:SetShown(true) -- clears my comments, enchanting ones included
    fill()
  end
end
