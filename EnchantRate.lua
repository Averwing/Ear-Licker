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

-- sharing: "E|name=stars;". Its own message, so older versions never read it as mage or warlock stars
function ns.enchantPayload(to)
  local db, them, list, out = ui.db(), who(to), {}, ""
  for target, at in pairs(db.taken.e) do list[#list + 1] = { target, 0, at } end
  for target, r in pairs(db.enchRatings) do list[#list + 1] = { target, r.stars, r.when } end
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
  return "E|" .. out
end
function ns.heardEnchant(from, text)
  local db = ui.db()
  for name, n in text:sub(3):gmatch("([^=;]+)=([0-5]);") do
    if name ~= from then -- no rating yourself
      db.heardEnch[name] = db.heardEnch[name] or {}
      if n ~= "0" then db.heardEnch[name][from] = tonumber(n)
      else -- taken back, and the comment with it
        db.heardEnch[name][from] = nil
        if not next(db.heardEnch[name]) then db.heardEnch[name] = nil end
        if db.notes.e[name] then db.notes.e[name][from] = nil end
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
local lists = {}
for i, title in ipairs({ "Recent enchants", "Enchanters I've rated", "Comments I left" }) do
  local f = CreateFrame("Frame", nil, side)
  f:SetSize(280, 294)
  f:SetPoint("TOPLEFT", (i - 1) * 292, -91)
  ns.nine(f, "sheet", 10)
  lists[i] = ui.list(f, title, -16)
end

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

  local mine = {}
  for target, raters in pairs(db.notes.e) do
    if raters.me then mine[#mine + 1] = { cut(target .. ': "' .. raters.me.text .. '"', 34), "", raters.me.at or 0 } end
  end
  table.sort(mine, function(a, b) return a[3] > b[3] end)
  while #mine > 10 do table.remove(mine) end
  if #mine == 0 then mine[1] = { "None yet." } end
  lists[3](mine)

  local total, votes = 0, 0 -- as with mages: shown from 3 ratings up
  for _, n in pairs(db.heardEnch["@"] or {}) do total, votes = total + n, votes + 1 end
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
