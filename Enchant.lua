local _, ns = ...
-- Enchanting (Beta): enchanters who advertise in chat, a Whisper button for each, and the full list of
-- enchants for those who have the add-on. Lists travel by hidden add-on whisper, only when asked for.

local PREFIX, KEEP, ROWS, LINES = "EarLickerEnch", 900, 5, 11

local function secret(v) return issecretvalue and issecretvalue(v) end
local function short(name) return Ambiguate(name, "none") end
local function has(text, list)
  for _, word in ipairs(list) do
    if text:find(" " .. word .. " ", 1, true) then return true end
  end
end
local function clean(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|", "/"))
end

local ABOUT = { "enchant", "enchants", "enchanting", "enchanter", "ench", "enchanters" }
local WORK = { "lfw", "lf work", "looking for work" }
local BUYER = { "wtb", "buying", "lf", "looking", "need", "needs", "anyone", "any", "can someone", "can anyone", "could someone",
  "can i get", "who can", "where", "lfm", "lfg" }
local SELLER = { "wts", "selling", "offering", "your mats", "ur mats", "tips", "tip", "free", "pst", "whisper", "w me",
  "available", "avail", "open", "services", "service" }
local GOODS = { "dust", "essence", "shard", "shards", "crystal", "crystals", "rod", "rods", "formula", "recipe", "wand", "oil" }

-- is this chat line an enchanter advertising?
function ns.enchantAd(line)
  local text = " " .. clean(line):lower():gsub("[^%w]+", " ") .. " "
  if not has(text, ABOUT) then return false end
  if has(text, WORK) then return true end
  if has(text, BUYER) and not has(text, { "wts" }) then return false end
  if has(text, GOODS) and not has(text, { "your mats", "ur mats", "enchanter" }) then return false end
  return has(text, SELLER) or false
end

-- three ranks, by enchanting skill
function ns.enchantRank(skill)
  if not skill or skill < 1 then return end
  if skill >= 275 then return "Master", 3 end
  if skill >= 150 then return "Expert", 2 end
  return "Novice", 1
end
function ns.enchantClaim(line) -- a skill their post states, like "300 enchanter"
  local text = " " .. clean(line):lower():gsub("[^%w]+", " ") .. " "
  local n = tonumber(text:match(" (%d+) enchant%a* ") or text:match(" enchant%a* (%d+) ")
    or text:match(" (%d+) chant%a* ") or text:match(" skill (%d+) "))
  return n and n >= 50 and n <= 300 and n or nil
end

local ads = {} -- who -> { name, text, where, at }
local lists = {} -- who -> { n, names, parts, at, asked, wanted }
local chosen, page = nil, 1
local rowPage, picked = 1, nil -- which six enchanters show, and the enchant I clicked
local asked, sent = {}, {} -- who I asked "open?", and what I whispered
local queue, answered = {}, {}
local paint

local function send(to, text) queue[#queue + 1] = { to = to, text = text } end

-- my own list, read when I open my enchanting window
local function save(names)
  if #names == 0 then return end
  EarLickerCharDB = EarLickerCharDB or {}
  table.sort(names)
  while #names > 250 do table.remove(names) end
  local before = EarLickerCharDB.enchants and #EarLickerCharDB.enchants
  EarLickerCharDB.enchants = names
  if before ~= #names then
    print("|cffffb84dEar Licker:|r saved your " .. #names .. " enchanting recipes. Ear Licker users who see your post can view them.")
  end
end

local function saveSkill(skill)
  if type(skill) == "number" and skill > 0 then
    EarLickerCharDB = EarLickerCharDB or {}
    EarLickerCharDB.enchantSkill = skill
  end
end

local function readModern()
  local ts = C_TradeSkillUI
  if not (ts and ts.GetAllRecipeIDs and ts.GetRecipeInfo) then return end
  if (ts.IsTradeSkillLinked and ts.IsTradeSkillLinked()) or (ts.IsTradeSkillGuild and ts.IsTradeSkillGuild())
    or (ts.IsNPCCrafting and ts.IsNPCCrafting()) then return end -- someone else's list
  local info = ts.GetBaseProfessionInfo and ts.GetBaseProfessionInfo()
  if not info or (info.professionID ~= 333 and info.parentProfessionID ~= 333 and info.professionName ~= "Enchanting") then return end
  local names, seen = {}, {}
  for _, id in ipairs(ts.GetAllRecipeIDs() or {}) do
    local r = ts.GetRecipeInfo(id)
    if r and r.learned and r.name and not seen[r.name] then seen[r.name] = true; names[#names + 1] = r.name end
  end
  saveSkill(info.skillLevel)
  save(names)
end

local function readClassic()
  if not (GetNumCrafts and GetCraftInfo) or (GetCraftName and GetCraftName() ~= "Enchanting") then return end
  local names = {}
  for i = 1, GetNumCrafts() do
    local name, _, kind = GetCraftInfo(i)
    if name and kind ~= "header" then names[#names + 1] = name end
  end
  if GetCraftDisplaySkillLine then saveSkill((select(2, GetCraftDisplaySkillLine()))) end
  save(names)
end

-- does this character have enchanting?
local function enchanter()
  if GetProfessions and GetProfessionInfo then
    local a, b = GetProfessions()
    for _, i in pairs({ a, b }) do
      if select(7, GetProfessionInfo(i)) == 333 then return true end
    end
    if a or b then return false end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      if GetSkillLineInfo(i) == "Enchanting" then return true end
    end
  end
  return EarLickerCharDB ~= nil and EarLickerCharDB.enchants ~= nil
end

ns.isEnchanter = enchanter

-- answering: "c?" how many do you have, "l?" send them all
local function answer(from, what)
  if not EarLickerDB or EarLickerDB.outOfService or not EarLickerCharDB or not enchanter() then return end
  local mine = EarLickerCharDB.enchants
  if not mine or #mine == 0 then return end
  local key = from .. what
  if answered[key] and GetTime() - answered[key] < 30 then return end
  answered[key] = GetTime()
  if what == "c?" then send(from, "C|" .. #mine .. "|" .. (EarLickerCharDB.enchantSkill or 0)) return end
  local parts, part = {}, ""
  for _, name in ipairs(mine) do
    name = name:gsub("[;|]", " "):sub(1, 60)
    if #part + #name > 220 then parts[#parts + 1] = part; part = "" end
    part = part .. name .. ";"
  end
  parts[#parts + 1] = part
  for i, p in ipairs(parts) do send(from, "L|" .. i .. "|" .. #parts .. "|" .. p) end
end

local function heard(from, text)
  if text == "c?" or text == "l?" then answer(from, text) return end
  if text == "o?" then -- am I open for service?
    local mine = EarLickerCharDB and EarLickerCharDB.enchantOpen and enchanter() and EarLickerCharDB.enchants
    if mine and (not answered[from .. text] or GetTime() - answered[from .. text] >= 30) then
      answered[from .. text] = GetTime()
      send(from, "O|" .. #mine .. "|" .. (EarLickerCharDB.enchantSkill or 0) .. "|" .. (GetRealZoneText() or ""))
    end
    return
  end
  local key = short(from)
  local n0, skill0, zone = text:match("^O|(%d+)|(%d+)|([^|]*)$")
  if n0 then
    n0, skill0 = tonumber(n0), tonumber(skill0)
    if not asked[key] or n0 < 1 or #zone > 60 then return end
    local l = lists[key] or { asked = GetTime() }
    lists[key] = l
    l.n, l.skill = math.min(n0, 250), skill0 >= 1 and skill0 <= 450 and skill0 or nil
    local ad = ads[key]
    if not ad or ad.open then
      ad = { name = from, text = "Open for service in " .. clean(zone), where = "Ear Licker", open = true }
      ads[key] = ad
    end
    ad.at, ad.live = GetTime(), GetTime()
    ad.zone, ad.zoneAt = clean(zone), GetTime() -- their own add-on knows best
    if paint then paint() end
    return
  end
  local l = lists[key]
  if not l then return end -- I never asked them
  local n, skill = text:match("^C|(%d+)|?(%d*)$")
  n, skill = tonumber(n), tonumber(skill)
  if n then
    l.skill = skill and skill >= 1 and skill <= 450 and skill or nil
    l.n = n > 0 and math.min(n, 250) or nil
    if paint then paint() end
    return
  end
  local i, total, body = text:match("^L|(%d+)|(%d+)|(.*)$")
  i, total = tonumber(i), tonumber(total)
  if not l.wanted or not i or i < 1 or total > 40 or i > total then return end
  l.parts = l.parts or {}
  l.parts[i] = body
  for k = 1, total do
    if not l.parts[k] then return end
  end
  local names = {}
  for k = 1, total do
    for name in l.parts[k]:gmatch("[^;]+") do names[#names + 1] = clean(name) end
  end
  l.names, l.parts, l.n = names, nil, #names
  if paint then paint() end
end

-- the page: the next spread of the book, after the map
local board = CreateFrame("Frame", "EarLickerEnchantPage", ns.win)
board:SetAllPoints()
local pages = ns.put(board, "Book", "BACKGROUND")
pages:SetPoint("TOPLEFT")
pages:SetVertexColor(0.93, 0.87, 1) -- a touch of violet on the parchment
board:Hide()
ns.button(board, "X", 40, 40, 884, -4, function() ns.win:Hide() end, "btn", 17)
local face = ns.map(board:CreateTexture(nil, "OVERLAY"), "Enchant") -- Waypoint, enchanting a sword
face:SetSize(92, 92)
ns.outfit(face, "Enchant")
face:SetPoint("TOPLEFT", 548, -558)
local cheer = ns.text(board, 16, ns.BROWN)
cheer:SetPoint("LEFT", board, "TOPLEFT", 648, -606)
cheer:SetWidth(320)
ns.enchantFox = cheer
local intro = ns.text(board, 12, ns.BROWN)
intro:SetPoint("TOPLEFT", 62, -82)
intro:SetWidth(420)
local note = ns.text(board, 12, ns.BROWN)
note:SetPoint("TOPLEFT", 62, -596)
note:SetWidth(420)

-- the magic: a slow rune circle and drifting sparkles behind everything
local ring = ns.map(board:CreateTexture(nil, "BORDER"), "Magic")
ring:SetTexCoord(0.5, 1, 0, 1)
ring:SetSize(400, 400)
ring:SetPoint("CENTER", board, "TOPLEFT", 273, -360)
ring:SetVertexColor(0.45, 0.15, 0.75, 0.28)
local stars = {}
for i = 1, 18 do
  local t = ns.map(board:CreateTexture(nil, "ARTWORK"), "Magic")
  t:SetTexCoord(0, 0.5, 0, 1)
  local size = 12 + (i * 7) % 17
  t:SetSize(size, size)
  if i % 3 == 0 then t:SetVertexColor(0.15, 0.35, 0.85) else t:SetVertexColor(0.5, 0.15, 0.8) end
  stars[i] = { t = t, x = 70 + (i * 197) % 880, y = -90 - (i * 131) % 520, speed = 1 + (i % 4) * 0.45 }
  t:SetPoint("CENTER", board, "TOPLEFT", stars[i].x, stars[i].y)
end

-- a page that turns over the spine: forward to this tab, and back again to the map
local leaf = CreateFrame("Frame", nil, ns.win)
leaf:SetSize(456, 612)
leaf:SetFrameLevel(ns.win:GetFrameLevel() + 90)
local paper = ns.art(leaf:CreateTexture(nil, "BACKGROUND"), "sheet")
paper:SetAllPoints()
local edge = leaf:CreateTexture(nil, "ARTWORK")
edge:SetColorTexture(0.25, 0.05, 0.4, 0.55)
edge:SetWidth(14)
leaf:Hide()
local turned, backward

local function turn(k) -- 0 to 1: one page lifts, crosses the spine and settles on the other side
  local first = k < 0.45
  local part = first and k / 0.45 or math.min(1, (k - 0.45) / 0.4)
  local open = first and 1 - part * part or 1 - (1 - part) * (1 - part)
  local right = first ~= backward -- which side of the spine the page is on just now
  leaf:ClearAllPoints()
  leaf:SetPoint(right and "TOPLEFT" or "TOPRIGHT", ns.win, "TOPLEFT", 518, -44)
  leaf:SetWidth(math.max(1, 456 * open))
  leaf:SetAlpha(k > 0.85 and (1 - k) / 0.15 or 1)
  edge:ClearAllPoints()
  edge:SetPoint(right and "TOPRIGHT" or "TOPLEFT")
  edge:SetPoint(right and "BOTTOMRIGHT" or "BOTTOMLEFT")
end

local LOOK = { -- paper, then an edge that matches the tab I clicked: red map, purple enchanting, brass locks
  [1] = { 1, 1, 1, 0.72, 0.13, 0.11, 0.95 },
  [3] = { 0.9, 0.82, 1, 0.25, 0.05, 0.4, 0.55 },
  [4] = { 1, 0.92, 0.72, 0.72, 0.5, 0.05, 0.9 },
}
local function flip(back, to)
  turned, backward = GetTime(), back
  local k = LOOK[to]
  paper:SetVertexColor(k[1], k[2], k[3])
  edge:SetColorTexture(k[4], k[5], k[6], k[7])
  turn(0)
  leaf:Show()
  if PlaySound then PlaySound(836) end -- the spellbook's page turn
end
leaf:SetScript("OnUpdate", function()
  local k = (GetTime() - (turned or 0)) / 0.7
  if k >= 1 then turned = nil; leaf:Hide() return end
  turn(k)
end)

local function shimmer()
  local now = GetTime()
  if ring.SetRotation then ring:SetRotation((now * 0.12) % 6.2832) end
  for i, s in ipairs(stars) do
    local wave = math.sin(now * s.speed + i * 1.7)
    s.t:SetAlpha(wave > 0 and wave or 0)
    s.t:SetPoint("CENTER", board, "TOPLEFT", s.x, s.y + (now * 8 + i * 23) % 40)
  end
end
board:SetScript("OnUpdate", shimmer)

local function line(parent, size, color, x, y, w)
  local t = ns.text(parent, size, color)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  if t.SetWordWrap then t:SetWordWrap(false) end
  return t
end

local function hasAddon(ad)
  local key = short(ad.name)
  if ad.open or (lists[key] and lists[key].n) then return true end
  if EarLickerDB and EarLickerDB.users and EarLickerDB.users[key] then return true end
  for name in pairs(ns.netMembers and ns.netMembers() or {}) do
    if short(name) == key then return true end
  end
  return false
end

local ask
local function whisper(ad, btn)
  if picked and chosen == short(ad.name) then ask(ad, picked, btn) return end -- name the enchant I picked
  if InCombatLockdown() then note:SetText("Can't send during combat. Try again after.") return end
  if not ad.checked then
    ns.askThere(ad, note, function() ad.checked = true; whisper(ad, btn); ad.checked = nil end, function() ads[short(ad.name)] = nil; paint() end, btn)
    return
  end
  local who = short(ad.name)
  if ns.askedLately(ad.name) then note:SetText(who .. " was just whispered. Try again in a few minutes.") return end
  ns.sending(ad.name)
  local say = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local text = "Hi! I saw your enchanting message. Are you free to do an enchant? I'm in " .. GetRealZoneText() .. "."
  if not hasAddon(ad) then text = text .. " (Sent with the Ear Licker Services addon.)" end -- as with mages and warlocks
  say(text .. " Thank you!", "WHISPER", nil, ad.name)
  ns.answered(ad.name)
  ns.enchantAsked(ad.name)
  sent[who] = { at = GetTime() }
  note:SetText("Whispered " .. who .. ".")
  ns.sent(btn)
  ns.chat("sent")
end

function ask(ad, enchant, btn)
  if InCombatLockdown() then note:SetText("Can't send during combat. Try again after.") return end
  local key = short(ad.name)
  if not ad.checked then
    ns.askThere(ad, note, function() ad.checked = true; ask(ad, enchant, btn); ad.checked = nil end, function() ads[key] = nil; paint() end, btn)
    return
  end
  if sent[key] and sent[key].what == enchant and GetTime() - sent[key].at < 60 then
    note:SetText("You just asked " .. key .. " for that.") return
  end
  if not sent[key] and ns.askedLately(ad.name) then note:SetText(key .. " was just whispered. Try again in a few minutes.") return end
  sent[key] = { what = enchant, at = GetTime() }
  ns.sending(ad.name)
  local say = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  say("Hi! Could I please get " .. enchant .. " from you? I'm in " .. GetRealZoneText() .. ". Thank you!", "WHISPER", nil, ad.name)
  ns.answered(ad.name)
  ns.enchantAsked(ad.name, enchant)
  note:SetText("Asked " .. key .. " for " .. enchant .. ".")
  ns.sent(btn)
  ns.chat("sent")
end

local function see(ad)
  local key = short(ad.name)
  chosen, page, picked = key, 1, nil
  ns.whereIs(ad.name, function(at) -- a quiet look while I read their list
    if at == false then ads[key] = nil end
    paint()
  end)
  if not (lists[key] and lists[key].n) then paint() return end
  local l = lists[key]
  if l and not l.names then
    l.wanted = true
    send(ad.name, "l?")
  end
  ns.chat("list")
  paint()
end

local city -- the row of city buttons, and everyone I know of for them
local everyone = {}
local function lookUp() -- sort out one of the unknowns
  ns.placeNext(everyone, function(ad, at)
    if at == false then ads[short(ad.name)] = nil end
    if at ~= nil then
      intro.said, intro.saidUntil = ns.foundNote(ad.name, at), GetTime() + 10
      C_Timer.After(10.1, paint)
    end
    paint()
  end)
end
city = ns.cityTabs(board, function()
  rowPage = 1
  paint()
  lookUp()
end)
ns.lookUpEnchant = lookUp -- the bookmark that opens this page is a click too

local rows = {}
for i = 1, ROWS do
  local row = CreateFrame("Button", nil, board)
  row:SetSize(420, 80)
  row:SetPoint("TOPLEFT", 62, -126 - (i - 1) * 84)
  ns.nine(row, "lite", 8)
  row.name = line(row, 16, ns.INK, 12, -9, 175)
  row.when = line(row, 12, ns.BROWN, 12, -32, 175)
  row.said = line(row, 12, ns.INK, 12, -54, 396)
  row.see = ns.button(row, "See enchants", 112, 30, 190, -10, function() if row.ad then see(row.ad) end end, "lite", 13)
  row.go = ns.whoClick(ns.button(row, "Whisper", 100, 30, 310, -10, function(self) if row.ad then whisper(row.ad, self) end end, "btn_p", 13))
  row:SetScript("OnClick", function() if row.ad then see(row.ad) end end)
  row:Hide()
  rows[i] = row
end

local side = CreateFrame("Frame", nil, board)
side:SetSize(426, 505)
side:SetPoint("TOPLEFT", 552, -56)
ns.nine(side, "lite", 8)
local sideHead = line(side, 17, ns.RED, 14, -12, 380)
local sideText = ns.text(side, 13, ns.INK)
sideText:SetPoint("TOPLEFT", 14, -42)
sideText:SetWidth(380)
local picks = {} -- one clickable line per enchant
for i = 1, LINES do
  local b = CreateFrame("Button", nil, side)
  b:SetSize(384, 22)
  b:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 22)
  local h = b:CreateTexture(nil, "HIGHLIGHT")
  h:SetAllPoints()
  h:SetColorTexture(0.5, 0.3, 0.1, 0.18)
  b.text = line(b, 13, ns.INK, 2, -4, 380)
  b:SetScript("OnClick", function() picked = b.enchant; paint() end)
  b:Hide()
  picks[i] = b
end
local said = ns.text(side, 12, ns.BROWN) -- their chat message, under their list
said:SetPoint("TOPLEFT", 14, -328)
said:SetWidth(398)
if said.SetMaxLines then said:SetMaxLines(4) end
local reviews = ns.text(side, 12, ns.INK) -- comments about them, under their list
reviews:SetPoint("TOPLEFT", 14, -282)
reviews:SetWidth(398)
if reviews.SetMaxLines then reviews:SetMaxLines(3) end
local back = ns.button(side, "Back", 90, 26, 14, -396, function() page = page - 1; paint() end, "lite", 13)
local more = ns.button(side, "More", 90, 26, 322, -396, function() page = page + 1; paint() end, "lite", 13)
local want = ns.text(side, 13, ns.BROWN)
want:SetPoint("TOPLEFT", 14, -428)
want:SetWidth(380)
local go = ns.whoClick(ns.button(side, "Send whisper", 160, 30, 133, -466, function(self)
  local ad = chosen and ads[chosen]
  if ad and picked then ask(ad, picked, self) end
end, "btn_p", 13))

local earlier = ns.button(board, "Previous", 90, 24, 62, -556, function() rowPage = rowPage - 1; paint() end, "lite", 12)
local later = ns.button(board, "Next", 90, 24, 392, -556, function() rowPage = rowPage + 1; paint() end, "lite", 12)

local open -- the enchanter's own switch
local function paintOpen()
  open:SetShown(enchanter())
  open:SetText("Open for service: " .. (EarLickerCharDB and EarLickerCharDB.enchantOpen and "ON" or "OFF"))
end
open = ns.button(board, "Open for service: OFF", 200, 32, 172, -552, function()
  if not (EarLickerCharDB and EarLickerCharDB.enchants and #EarLickerCharDB.enchants > 0) then
    note:SetText("Open your enchanting window once first, then press Open for service.") return
  end
  EarLickerCharDB.enchantOpen = not EarLickerCharDB.enchantOpen or nil
  paintOpen()
  if EarLickerCharDB.enchantOpen then ns.chat("open") ns.shiftStart() end
  note:SetText(EarLickerCharDB.enchantOpen and "You're listed. Ear Licker users can see your " .. #EarLickerCharDB.enchants .. " recipes."
    or "You're no longer listed.")
end, "btn_p", 13)

-- look for enchanters who are open, on any layer
local function lookAround()
  if not ns.netMembers then return end
  local me, n = UnitName("player"), 0
  for name in pairs(ns.netMembers()) do
    if n >= 20 then break end
    local ad = ads[name]
    if name ~= me and (not asked[name] or GetTime() - asked[name] >= ((ad and ad.open) and 120 or 300)) then
      asked[name] = GetTime()
      send(name, "o?")
      n = n + 1
    end
  end
end

function paint()
  local order = {}
  for key, ad in pairs(ads) do
    if GetTime() - ad.at > (ad.open and 300 or KEEP) then ads[key] = nil else order[#order + 1] = ad end
  end
  table.sort(order, function(a, b) return a.at > b.at end)
  for i, ad in ipairs(order) do -- do they have the add-on?
    local key = short(ad.name)
    local l = lists[key]
    if i <= 20 and (not l or (not l.n and GetTime() - l.asked > 300)) then
      l = l or {}
      l.asked = GetTime()
      lists[key] = l
      send(ad.name, "c?")
    end
    local l2 = lists[key]
    ad.skill = l2 and l2.skill or ad.claim
    ad.rank = select(2, ns.enchantRank(ad.skill)) or 0
  end
  table.sort(order, function(a, b) -- Masters first, then Experts, Novices and the unranked
    if a.rank ~= b.rank then return a.rank > b.rank end
    local ao, bo = a.live and GetTime() - a.live < 300, b.live and GetTime() - b.live < 300
    if ao ~= bo then return ao and true or false end
    return a.at > b.at
  end)
  local total
  everyone, total, order = order, #order, city.filter(order)
  local rowPages = math.max(1, math.ceil(#order / ROWS))
  rowPage = math.max(1, math.min(rowPage, rowPages))
  earlier:SetShown(rowPage > 1)
  later:SetShown(rowPage < rowPages)
  for i, row in ipairs(rows) do
    local ad = order[(rowPage - 1) * ROWS + i]
    row.ad = ad
    if ad then
      local key = short(ad.name)
      local l = lists[key]
      local mins = math.floor((GetTime() - ad.at) / 60)
      row.name:SetText((key:match("^[^%-]+") or key) .. ns.enchantStars(ad.name))
      row.when:SetText((ns.enchantRank(ad.skill) or "Unknown level") .. ", " .. (ns.zoneNote(ad) or ns.spotText(ad.name) or ad.open and "Open for service" or ad.where .. ", " .. (mins < 1 and "just now" or mins .. " min ago")))
      row.when:SetWidth(l and l.n and 175 or 285)
      row.said:SetText(ad.text)
      row.see:SetShown(l and l.n and true or false)
      row:Show()
    else
      row:Hide()
    end
  end
  intro:SetText(intro.said and GetTime() < intro.saidUntil and intro.said
    or #order > 0 and "Click a name for their enchants. Master 275+, Expert 150+."
    or total > 0 and "No one on this list yet. Try the others below."
    or "No enchanters yet. They show up as they post or open for service.")
  local l = chosen and lists[chosen]
  local names = l and l.names
  local pages = names and math.max(1, math.ceil(#names / LINES)) or 1
  page = math.max(1, math.min(page, pages))
  back:SetShown(page > 1)
  more:SetShown(page < pages)
  local text = ""
  if not chosen then
    sideHead:SetText("Their enchants")
    text = "Click an enchanter's name to see their list."
  elseif not (l and l.n) then
    sideHead:SetText(chosen:match("^[^%-]+") or chosen)
    local ad, has = ads[chosen], false
    for name in pairs(ns.netMembers and ns.netMembers() or {}) do
      if short(name) == chosen then has = true end
    end
    local found = not ad and "This enchanter is no longer listed." or ad.open and "Found through Ear Licker."
      or "Found in " .. ad.where .. "."
    local zone = ad and ns.zoneOf(ad)
    if ad then found = found .. (zone and " They're in " .. zone .. "." or " City unknown.") end
    local rank = ns.enchantRank(ad and ad.skill) -- their post may say
    text = found .. "\n\n" .. (has and "They haven't shared their list" or "They don't have the add-on")
      .. (rank and ", so their patterns are unknown.\nSkill level: " .. rank .. ", from their post."
        or ", so their skill level and patterns are unknown.")
  elseif not names then
    sideHead:SetText(chosen:match("^[^%-]+") or chosen)
    text = "Asking for their list..."
  else
    sideHead:SetText((chosen:match("^[^%-]+") or chosen) .. " (" .. #names .. ")")
  end
  local ad = chosen and ads[chosen]
  local quote = ad and not ad.open and "They said in " .. ad.where .. ":\n\"" .. ad.text .. "\""
  local comments = chosen and table.concat(ns.enchantComments(chosen), "\n") or ""
  if chosen then
    sideHead:SetText(sideHead:GetText() .. ns.enchantStars(chosen))
    if not names then
      text = text .. "\n\n" .. ns.enchantRating(chosen) .. (comments ~= "" and "\n" .. comments or "")
    end
  end
  reviews:SetText(names and (ns.enchantRating(chosen) .. (comments ~= "" and "\n" .. comments or "")) or "")
  if quote and not names then text = text .. "\n\n" .. quote end
  sideText:SetText(text)
  said:SetText(names and quote or "")
  for i, b in ipairs(picks) do
    local enchant = names and names[(page - 1) * LINES + i]
    b.enchant = enchant
    if enchant then
      b.text:SetText((enchant == picked and "> " or "") .. enchant)
      b:Show()
    else
      b:Hide()
    end
  end
  local can = names and picked and ads[chosen] and true or false
  want:SetText(can and "Ask for: " .. picked or names and "Click the enchant you want." or "")
  go:SetShown(can)
end

local function footer()
  local mine = EarLickerCharDB and EarLickerCharDB.enchants
  note:SetText(not enchanter() and "" or mine and ("Your list: " .. #mine .. " recipes saved. Open your enchanting window to update it.")
    or "Are you an enchanter? Open your enchanting window once so others can see your list.")
end

ns.enchantBoard = board
ns.mark(ns.book, "Enchant\nServices\nBeta", false, 84, 72, 996, -184, 3)
ns.mark(ns.stats, "Enchant\nServices\nBeta", false, 104, 72, 932, -186, 3, true)
ns.mark(board, "Lock\nPicking\nBeta", false, 84, 72, 996, -260, 4)
ns.mark(board, "Map", false, 84, 50, 996, -124, 1)
ns.mark(board, "Enchant\nServices\nBeta", true, 84, 72, 996, -184, 3)
ns.mark(board, "Ratings/\nSettings", false, 84, 60, 996, -336, 2)
-- The game's trade window in small, with my "Will not be traded" slot lit up: that's where the item goes.
function ns.tradeGuide(parent, x, y, them, mine, icon)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(360, 396)
  f:SetPoint("TOPLEFT", x, y)
  local function rect(px, py, w, h, level, r, g, b, a)
    local t = f:CreateTexture(nil, "ARTWORK", nil, level)
    t:SetSize(w, h)
    t:SetPoint("TOPLEFT", px, py)
    t:SetColorTexture(r, g, b, a or 1)
    return t
  end
  local function words(size, color, px, py, text)
    local t = ns.text(f, size, color)
    t:SetPoint("TOPLEFT", px, py)
    t:SetText(text)
  end
  rect(0, 0, 360, 396, -6, 0.55, 0.42, 0.2)     -- bronze frame
  rect(3, -3, 354, 390, -5, 0.17, 0.16, 0.15)   -- stone
  rect(8, -58, 170, 250, -4, 0.04, 0.04, 0.04)  -- my side is black
  rect(182, -58, 170, 250, -4, 0.29, 0.29, 0.29) -- theirs is grey
  rect(8, -312, 170, 46, -4, 0.04, 0.04, 0.04)
  rect(182, -312, 170, 46, -4, 0.29, 0.29, 0.29)
  words(14, ns.GOLD, 16, -10, "You")
  words(14, ns.GOLD, 190, -10, them)
  for i, c in ipairs({ { 1, 0.8, 0.2 }, { 0.8, 0.8, 0.85 }, { 0.8, 0.45, 0.2 } }) do -- gold, silver, copper
    local px = 8 + (i - 1) * 58
    rect(px, -32, 52, 20, -3, 0.04, 0.04, 0.04)
    rect(px + 40, -38, 8, 8, -2, c[1], c[2], c[3])
  end
  rect(182, -32, 170, 20, -3, 0.08, 0.08, 0.08)
  local function slot(px, py, grey)
    rect(px, py, 36, 36, -3, 0.45, 0.37, 0.17)
    rect(px + 2, py - 2, 32, 32, -2, 0.16, 0.16, 0.17)
    local shade = grey and 0.23 or 0.01
    rect(px + 40, py, 122, 36, -3, shade, shade, shade)
  end
  for i = 0, 5 do -- the six slots that do change hands
    slot(12, -58 - i * 39)
    slot(186, -58 - i * 39, true)
  end
  words(12, ns.CREAM, 16, -296, "Will not be traded")
  words(12, ns.CREAM, 190, -296, "Will not be traded")
  slot(186, -316, true)
  rect(9, -313, 168, 42, -1, 1, 0.82, 0.2) -- the row that matters, lit up
  rect(12, -316, 162, 36, 0, 0.09, 0.07, 0.03)
  rect(12, -316, 36, 36, 1, 1, 0.82, 0.2)
  rect(14, -318, 32, 32, 2, 0.45, 0.28, 0.12)
  local item = f:CreateTexture(nil, "ARTWORK", nil, 3) -- the game's own picture of it
  item:SetSize(32, 32)
  item:SetPoint("TOPLEFT", 14, -318)
  item:SetTexture("Interface\\Icons\\" .. icon)
  words(13, ns.GOLD, 54, -327, mine .. " here")
  for i, label in ipairs({ "Trade", "Cancel" }) do
    local px = 186 + (i - 1) * 85
    rect(px, -364, 80, 24, -3, 0.45, 0.07, 0.05)
    words(12, ns.GOLD, px + (i == 1 and 24 or 19), -370, label)
  end
  return f
end

-- "How it works", only the first time a service is opened: two spreads of the book. First how to pick and ask,
-- then how to get it done in the trade window. Lockpick.lua uses it too.
function ns.howto(page, tab, key, info)
  local f, first, second
  local function build()
    f = CreateFrame("Frame", nil, page)
    f:SetSize(912, 612)
    f:SetPoint("TOPLEFT", 62, -44)
    f:SetFrameLevel(page:GetFrameLevel() + 60)
    f:EnableMouse(true) -- nothing underneath can be clicked
    for i = 0, 1 do
      local sheet = ns.art(f:CreateTexture(nil, "BACKGROUND"), "sheet")
      sheet:SetSize(456, 612)
      sheet:SetPoint("TOPLEFT", i * 456, 0)
      sheet:SetVertexColor(LOOK[tab][1], LOOK[tab][2], LOOK[tab][3])
    end
    local function words(on, size, color, x, y, w, text, heading)
      local t = ns.text(on, size, color, heading)
      t:SetPoint("TOPLEFT", x, y)
      t:SetWidth(w)
      t:SetSpacing(3)
      t:SetText(text)
    end
    local function steps(on, title, list)
      words(on, 22, ns.RED, 36, -42, 390, title, true)
      for i, step in ipairs(list) do
        local y = -100 - (i - 1) * 64
        words(on, 24, ns.RED, 36, y, 28, tostring(i), true)
        words(on, 15, ns.INK, 72, y - 4, 344, step)
      end
    end
    local function spread()
      local s = CreateFrame("Frame", nil, f)
      s:SetAllPoints()
      return s
    end
    first, second = spread(), spread()

    steps(first, info.title, info.pick)
    words(first, 15, ns.RED, 36, -368, 380, "Heads up", true)
    words(first, 14, ns.INK, 36, -392, 380, info.warning)
    info.face(first:CreateTexture(nil, "OVERLAY"), first)
    words(first, 19, ns.RED, 486, -42, 396, info.pictureTitle, true)
    local box = CreateFrame("Frame", nil, first)
    box:SetSize(396, 280)
    box:SetPoint("TOPLEFT", 486, -84)
    ns.nine(box, "lite", 8)
    words(box, 16, ns.RED, 14, -12, 370, info.head)
    for i, line in ipairs(info.lines) do
      if i == info.chosen then
        local mark = box:CreateTexture(nil, "ARTWORK")
        mark:SetSize(380, 26)
        mark:SetPoint("TOPLEFT", 8, -40 - (i - 1) * 28)
        mark:SetColorTexture(0.5, 0.3, 0.1, 0.25)
      end
      words(box, 14, ns.INK, 16, -46 - (i - 1) * 28, 368, (i == info.chosen and "> " or "") .. line)
    end
    words(box, 14, ns.BROWN, 16, -196, 368, info.asking)
    local press = ns.button(box, info.button, 170, 32, 113, -232, function() end, "btn_p", 13)
    press:EnableMouse(false) -- only a picture of the button
    if tab == 4 then ns.brass(press) end
    words(first, 14, ns.BROWN, 486, -380, 396, "The whisper it sends:")
    local bubble = CreateFrame("Frame", nil, first)
    bubble:SetSize(396, 72)
    bubble:SetPoint("TOPLEFT", 486, -402)
    ns.nine(bubble, "panel", 12)
    words(bubble, 14, { 1, 0.55, 1 }, 14, -14, 370, info.whisper)

    steps(second, "How to get it done", info.done)
    words(second, 14, ns.BROWN, 36, -380, 380, info.foot)
    info.face(second:CreateTexture(nil, "OVERLAY"), second)
    words(second, 19, ns.RED, 486, -42, 396, "Where " .. info.mine:lower() .. " goes", true)
    words(second, 14, ns.INK, 486, -76, 390, "In the trade window, use the bottom slot on your side. " .. info.mine .. " stays yours the whole time.")
    ns.tradeGuide(second, 504, -130, info.them, info.mine, info.icon)

    ns.button(f, "Next >", 130, 34, 742, -548, function()
      if first:IsShown() then
        first:Hide(); second:Show()
      else
        f:Hide()
      end
      flip(false, tab)
    end, "btn", 15)
    page:HookScript("OnHide", function() f:Hide() end)
  end
  return function()
    EarLickerDB = EarLickerDB or {}
    if EarLickerDB[key] then return end
    EarLickerDB[key] = true -- only ever once, however it gets closed
    if not f then build() end
    first:Show(); second:Hide(); f:Show()
  end
end

local explain = ns.howto(board, 3, "seenEnchant3", {
  title = "How to pick your enchant",
  pick = {
    "Find an enchanter on the left page, from chat or open for service.",
    "Press See enchants, or click their name.",
    "Click the enchant you want.",
    "Press Send whisper. It asks them for that enchant.",
  },
  warning = "Their enchant list can only be gathered if they use this add-on and have opened their enchanting window. "
    .. "If it can't, the whisper just asks if they're free to do an enchant.",
  face = function(t, f)
    ns.map(t, "Enchant")
    t:SetSize(108, 108)
    ns.outfit(t, "Enchant")
    t:SetPoint("TOPLEFT", f, 176, -490)
  end,
  pictureTitle = "Picking an enchant",
  head = "Their enchants",
  lines = { "Enchant Bracer - Minor Health", "Enchant Chest - Minor Mana", "Enchant Boots - Minor Stamina", "Enchant Weapon - Minor Striking" },
  chosen = 2,
  asking = "Ask for: Enchant Chest - Minor Mana",
  button = "Send whisper",
  whisper = "Hi! Could I please get Enchant Chest - Minor Mana from you? I'm in Orgrimmar. Thank you!",
  done = {
    "Meet the enchanter and open a trade.",
    "Put your item in \"Will not be traded\".",
    "Add any materials or tip in the top slots. They cast the enchant.",
    "Press Trade, then give 1 to 5 stars.",
  },
  foot = "Enchanters: open your enchanting window once, then press Open for service. Enchant their item in that same slot.",
  them = "Enchanter", mine = "Your item", icon = "INV_Chest_Chain",
})

local showing -- the tab on screen, forgotten when the window closes
ns.win:HookScript("OnHide", function() showing = nil; leaf:Hide() end)
function ns.enchantPage(i)
  local came = showing
  showing = i
  -- the book's order is map, enchanting, lockpicking: turn forward or back to match
  local order = { [1] = 1, [3] = 2, [4] = 3 }
  if order[i] and came ~= i then
    local from = order[came] or 0
    if i ~= 1 and from < order[i] then flip(false, i) elseif came and from > order[i] then flip(true, i) end
  end
  board:SetShown(i == 3)
  if i == 3 then
    footer(); paintOpen(); lookAround(); paint()
    explain()
    if came ~= 3 then ns.chat("sparkle") end
  elseif i == 2 and came ~= 2 then ns.chat("stats") end
end

local ear = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_ADDON" }) do
  ear:RegisterEvent(event)
end
for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE" }) do pcall(ear.RegisterEvent, ear, event) end
ear:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    C_Timer.After(10, function()
      if EarLickerCharDB and EarLickerCharDB.enchantOpen and enchanter() then print("|cffffb84dEar Licker:|r you're open for enchanting. Change it on the Enchant Services tab.") end
    end)
  elseif event == "TRADE_SKILL_LIST_UPDATE" then
    readModern()
  elseif event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
    readClassic()
  elseif event == "CHAT_MSG_WHISPER" then -- someone wants an enchant: how have others found them?
    local text, sender = ...
    if secret(text) or secret(sender) or not enchanter() then return end
    local low = text:lower()
    if low:find("enchant", 1, true) or low:find("could i please get", 1, true) then ns.enchantAsker(sender) end
  elseif event == "CHAT_MSG_ADDON" then
    local prefix, text, dist, sender = ...
    if secret(prefix) or secret(text) or secret(sender) or prefix ~= PREFIX or dist ~= "WHISPER" then return end
    if short(sender) ~= UnitName("player") then heard(sender, text) end
  else
    local text, sender = ...
    local channel = select(9, ...)
    if secret(text) or secret(sender) or secret(channel) or not text or not sender then return end
    local where = event == "CHAT_MSG_SAY" and "Say" or event == "CHAT_MSG_YELL" and "Yell" or nil
    if event == "CHAT_MSG_CHANNEL" then
      where = (channel or ""):find("Trade", 1, true) and "Trade" or (channel or ""):find("General", 1, true) and "General" or nil
    end
    if where and short(sender) ~= UnitName("player") and ns.enchantAd(text) then
      local before = ads[short(sender)]
      ads[short(sender)] = { name = sender, text = clean(text), where = where, at = GetTime(), claim = ns.enchantClaim(text) }
      local ad = ads[short(sender)]
      if where ~= "Trade" then ad.zone, ad.zoneAt = GetRealZoneText(), GetTime() -- close enough to hear
      elseif ns.cityIn(text) then ad.zone, ad.zoneAt = ns.cityIn(text), GetTime()
      elseif before then ad.zone, ad.zoneAt = before.zone, before.zoneAt end
    end
  end
end)

C_Timer.NewTicker(1.2, function() -- one message at a time, so the game doesn't throttle us
  if InCombatLockdown() or IsInInstance() then return end
  local m = table.remove(queue, 1)
  if m then C_ChatInfo.SendAddonMessage(PREFIX, m.text, "WHISPER", m.to) end
end)
C_Timer.NewTicker(2, function() if board:IsVisible() then lookAround(); paint() end end)
