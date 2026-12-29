local _, ns = ...
-- Ratings for enchanters and for lockpickers. They work like the mage and warlock ratings, each with its
-- own lists, comments and side of the Ratings page, so the services never mix.

local ui = ns.rateUI
local function who(name) return Ambiguate(name, "none") end
local function cut(text, n) return #text > n and text:sub(1, n - 2) .. ".." or text end
local sides = {}

local stats, sheets = ui.stats, ui.sheets

local function service(c)
local function score(name)
  local db, key = ui.db(), who(name)
  local mine = db[c.ratings][key]
  local total, n = mine and mine.stars or 0, mine and 1 or 0
  for _, stars in pairs(db[c.heard][key] or {}) do total, n = total + stars, n + 1 end
  return n > 0 and math.floor(total / n + 0.5) or 0, n
end
local function stars_(name) -- short, to sit beside a name
  local avg, n = score(name)
  return n > 0 and ("  %s %d (%d)"):format(ns.icon("star_on", 13), avg, n) or ""
end
local function rating(name)
  local avg, n = score(name)
  if n == 0 then return "No ratings yet" end
  return ("%s %d (%d rating%s)"):format(ns.icon("star_on", 14):rep(avg), avg, n, n == 1 and "" or "s")
end
local function comments(name) return ui.notes(c.n, name) end

local function asked(name, what) -- I whispered them: a trade with them can now be rated
  ui.db()[c.served][who(name)] = { at = time(), raw = name, met = false, kind = what }
end

local function done(partner) -- an enchant went through the trade window
  local db = ui.db()
  for name, job in pairs(db[c.served]) do
    if time() - job.at < 3600 and (name == partner or name:find(partner .. " ", 1, true) == 1) then
      job.met = true
      if not job.done then
        job.done = true -- ask once per request
        ui.show(name, c.mode, job.raw)
      end
      return true
    end
  end
  return false
end

local function rate(name, stars)
  local db, key = ui.db(), who(name)
  if stars <= 3 then ui.comment(c.n, key, stars) else ui.clearNote(c.n, key) end
  db[c.ratings][key] = { stars = stars, when = time() }
  db.taken[c.n][key] = nil
  local job = db[c.served][name]
  if job and not job.counted then
    job.counted, job.done = true, true
    table.insert(db[c.history], 1, { name = key, kind = job.kind, when = time() })
    while #db[c.history] > 50 do table.remove(db[c.history]) end
  end
  if ns.chat then ns.chat("rated") end
end

-- the other way round: how I, the enchanter, found a customer
local function customerScore(name)
  local db, key = ui.db(), who(name)
  local mine = db[c.cust][key]
  local total, n = mine and mine.stars or 0, mine and 1 or 0
  for _, stars in pairs(db[c.heardCust][key] or {}) do total, n = total + stars, n + 1 end
  return n > 0 and math.floor(total / n + 0.5) or 0, n
end

local function customer(partner) -- their item took my enchant in the trade window
  if not (ns[c.mine] and ns[c.mine]()) then return false end
  local db = ui.db()
  db[c.buyers][partner] = { at = time(), met = true }
  ui.show(partner, c.custMode, partner)
  return true
end

local function rateCust(name, stars)
  local db, key = ui.db(), who(name)
  if stars <= 3 then ui.comment(c.k, key, stars) else ui.clearNote(c.k, key) end
  db[c.cust][key] = { stars = stars, when = time() }
  db.taken[c.k][key] = nil
  local job = db[c.buyers][name]
  if job then job.rated = true end
  if ns.chat then ns.chat("rated") end
end

local told = {}
local function asker(sender)
  local key = who(sender)
  local avg, n = customerScore(key)
  if n == 0 or (told[key] and GetTime() - told[key] < 300) then return end
  told[key] = GetTime()
  print(("|cffffb84dEar Licker:|r %s wants " .. c.want .. ". Customer rating: %s %d (%d)"):format(key, ns.icon("star_on", 13), avg, n))
  for _, c in ipairs(ui.notes(c.k, key)) do print("   " .. c) end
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
local function payloads(to)
  local db, out = ui.db(), {}
  out[#out + 1] = payload(c.tag, db[c.ratings], db.taken[c.n], to)
  out[#out + 1] = payload(c.tagCust, db[c.cust], db.taken[c.k], to)
  return out
end
local function heard_(from, text)
  local db = ui.db()
  local customers = text:sub(1, 1) == c.tagCust
  local heard, notes = customers and db[c.heardCust] or db[c.heard], db.notes[customers and c.k or c.n]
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

local side = CreateFrame("Frame", nil, stats)
side:SetSize(864, 400)
side:SetPoint("TOPLEFT", 38, -90)
side:Hide()

local cards = {}
for i, info in ipairs({ { "sq_star", c.cards[1] }, { "sq_star", c.cards[2] }, { "sq_star", "Rated me" } }) do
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
lists[1] = ui.list(sheet(1), c.titles[1], -16)
lists[2] = ui.list(sheet(2), c.titles[2], -16)
frames.plain, frames.seller = sheet(3), sheet(3)
lists[3] = ui.list(frames.plain, "Comments I left", -16)
local customerList = ui.list(frames.seller, "Customers I rated", -16)
local sellerNotes = ui.list(frames.seller, "Comments I left", -158)

local function takeBack(name)
  local db = ui.db()
  if not db[c.ratings][name] then return end
  db[c.ratings][name] = nil
  db.taken[c.n][name] = time()
  ui.clearNote(c.n, name)
  for i = #db[c.history], 1, -1 do
    if db[c.history][i].name == name then table.remove(db[c.history], i) break end
  end
  for key, job in pairs(db[c.served]) do
    if who(key) == name then job.counted, job.rated, job.done = true, true, true end
  end
  C_Timer.After(5, ui.tell)
  sheets.fill()
end

local function takeBackCustomer(name)
  local db = ui.db()
  if not db[c.cust][name] then return end
  db[c.cust][name] = nil
  db.taken[c.k][name] = time()
  ui.clearNote(c.k, name)
  C_Timer.After(5, ui.tell)
  sheets.fill()
end

local function fill()
  local db = ui.db()
  local recent, waiting = {}, {}
  for name, job in pairs(db[c.served]) do
    if job.met and not job.counted and not job.rated and time() - job.at < 86400 then
      waiting[#waiting + 1] = { name = name, job = job }
    end
  end
  table.sort(waiting, function(a, b) return a.job.at > b.job.at end)
  for i = 1, math.min(4, #waiting) do
    local name, job = waiting[i].name, waiting[i].job
    recent[i] = { cut(who(name), 24), rate = function() job.done = true; ui.show(name, c.mode, job.raw, true) end }
  end
  for i = 1, math.min(10 - #recent, #db[c.history]) do
    local h = db[c.history][i]
    recent[#recent + 1] = { cut(h.name .. (h.kind and ", " .. h.kind or ""), 30), date("%b %d", h.when) }
  end
  if #recent == 0 then recent[1] = { "Nothing yet." } end
  lists[1](recent)

  local rated = {}
  for name, r in pairs(db[c.ratings]) do rated[#rated + 1] = { name, r.stars, r.when or 0 } end
  table.sort(rated, function(a, b) return a[3] > b[3] end)
  local rows = {}
  for i = 1, math.min(10, #rated) do
    local name = rated[i][1]
    rows[i] = { cut(name, 17), stars = rated[i][2], take = function() takeBack(name) end }
  end
  if #rows == 0 then rows[1] = { "None yet." } end
  lists[2](rows)

  local seller = ns[c.mine] and ns[c.mine]()
  frames.plain:SetShown(not seller)
  frames.seller:SetShown(seller and true or false)
  local mine = {}
  for _, role in ipairs({ c.n, c.k }) do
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
    for name, job in pairs(db[c.buyers]) do -- not rated yet
      if not job.rated and time() - job.at < 86400 and #buyers < 2 then
        buyers[#buyers + 1] = { cut(name, 24), rate = function() ui.show(name, c.custMode, name, true) end }
      end
    end
    local list = {}
    for name, r in pairs(db[c.cust]) do list[#list + 1] = { name, r.stars, r.when or 0 } end
    table.sort(list, function(a, b) return a[3] > b[3] end)
    for i = 1, math.min(4 - #buyers, #list) do
      local name = list[i][1]
      buyers[#buyers + 1] = { cut(name, 17), stars = list[i][2], take = function() takeBackCustomer(name) end }
    end
    if #buyers == 0 then buyers[1] = { "None yet." } end
    customerList(buyers)
  end

  local total, votes = 0, 0 -- as with mages: shown from 3 ratings up
  for _, tbl in ipairs({ db[c.heard]["@"] or {}, db[c.heardCust]["@"] or {} }) do
    for _, n in pairs(tbl) do total, votes = total + n, votes + 1 end
  end
  cards[1].big:SetText(#db[c.history])
  cards[2].big:SetText(#rated)
  cards[3].big:SetText(votes >= 3 and math.floor(total / votes + 0.5) or "-")
end


return { stars = stars_, rating = rating, comments = comments, asked = asked, done = done, rate = rate,
  customer = customer, rateCust = rateCust, asker = asker, payloads = payloads, heard = heard_, side = side, fill = fill }
end

local ench = service({ n = "e", k = "k", ratings = "enchRatings", heard = "heardEnch", served = "enchServed", history = "enchHistory",
  buyers = "enchBuyers", cust = "enchCust", heardCust = "heardEnchCust", tag = "E", tagCust = "F", mode = "enchant", custMode = "enchcust",
  mine = "isEnchanter", want = "an enchant", cards = { "Enchants rated", "Enchanters rated" },
  titles = { "Recent enchants", "Enchanters I've rated" } })
local pick = service({ n = "p", k = "q", ratings = "pickRatings", heard = "heardPick", served = "pickServed", history = "pickHistory",
  buyers = "pickBuyers", cust = "pickCust", heardCust = "heardPickCust", tag = "G", tagCust = "H", mode = "pick", custMode = "pickcust",
  mine = "isPicker", want = "a lock picked", cards = { "Boxes rated", "Rogues rated" },
  titles = { "Recent lockboxes", "Rogues I've rated" } })
sides[1], sides[2] = ench, pick

ns.enchantStars, ns.enchantRating, ns.enchantComments = ench.stars, ench.rating, ench.comments
ns.enchantAsked, ns.enchantDone, ns.rateEnchanter = ench.asked, ench.done, ench.rate
ns.enchantedCustomer, ns.rateEnchantCustomer, ns.enchantAsker = ench.customer, ench.rateCust, ench.asker
ns.pickStars, ns.pickRating, ns.pickComments = pick.stars, pick.rating, pick.comments
ns.pickAsked, ns.pickDone, ns.ratePicker = pick.asked, pick.done, pick.rate
ns.pickedCustomer, ns.ratePickCustomer, ns.pickAsker = pick.customer, pick.rateCust, pick.asker

function ns.enchantPayloads(to) -- both services' stars, ready to share
  local out = ench.payloads(to)
  for _, text in pairs(pick.payloads(to)) do out[#out + 1] = text end
  return out
end
function ns.heardEnchant(from, text)
  local tag = text:sub(1, 1)
  if tag == "G" or tag == "H" then pick.heard(from, text) else ench.heard(from, text) end
end

-- the Ratings page: mages and warlocks, enchanters or rogues, one at a time
local showing = 1
local tabs, names = {}, { "Mages & Warlocks", "Enchanters", "Rogues" }
local function paintTabs()
  for i = 1, 3 do tabs[i]:SetText(showing == i and "> " .. names[i] .. " <" or names[i]) end
end
for i = 1, 3 do
  tabs[i] = ns.button(stats, "", 170, 32, 256 + (i - 1) * 174, -46, function()
    showing = i
    paintTabs()
    sheets.fill()
  end, i == 2 and "btn_p" or "btn", 13)
end
ns.brass(tabs[3])
paintTabs()

function ns.enchantStats(helper)
  for i, s in ipairs(sides) do s.side:SetShown(showing == i + 1) end
  local other = showing > 1
  for _, card in ipairs(ui.cards) do card:SetShown(not other) end
  for i = 1, 3 do sheets[i]:SetShown(not other and (i < 3 or helper)) end
  if other then
    ui.clearButton:SetShown(true) -- clears my comments, these included
    sides[showing - 1].fill()
  end
end
