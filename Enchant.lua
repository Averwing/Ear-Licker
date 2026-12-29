local _, ns = ...
-- Enchanting (Beta): enchanters who advertise in chat, a Whisper button for each, and the full list of
-- enchants for those who have the add-on. Lists travel by hidden add-on whisper, only when asked for.

local PREFIX, KEEP, ROWS, LINES = "EarLickerEnch", 900, 6, 19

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
local queue, answered = {}, {}
local paint

local function send(to, text) queue[#queue + 1] = { to = to, text = text } end

-- my own list, read when I open my enchanting window
local function save(names)
  if #names == 0 or not EarLickerDB then return end
  table.sort(names)
  while #names > 250 do table.remove(names) end
  local before = EarLickerDB.enchants and #EarLickerDB.enchants
  EarLickerDB.enchants = names
  if before ~= #names then
    print("|cffffb84dEar Licker:|r saved your " .. #names .. " enchanting recipes. Ear Licker users who see your post can view them.")
  end
end

local function saveSkill(skill)
  if EarLickerDB and type(skill) == "number" and skill > 0 then EarLickerDB.enchantSkill = skill end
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

-- answering: "c?" how many do you have, "l?" send them all
local function answer(from, what)
  if not EarLickerDB or EarLickerDB.outOfService then return end
  local mine = EarLickerDB.enchants
  if not mine or #mine == 0 then return end
  local key = from .. what
  if answered[key] and GetTime() - answered[key] < 30 then return end
  answered[key] = GetTime()
  if what == "c?" then send(from, "C|" .. #mine .. "|" .. (EarLickerDB.enchantSkill or 0)) return end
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
  local key = short(from)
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

-- the page: a board like Ratings and Settings
local board = CreateFrame("Frame", "EarLickerEnchantPage", ns.win)
board:SetSize(940, 704)
board:SetPoint("CENTER")
board:SetFrameLevel(ns.win:GetFrameLevel() + 50)
board:EnableMouse(true)
board:RegisterForDrag("LeftButton")
board:SetScript("OnDragStart", function() ns.win:StartMoving() end)
board:SetScript("OnDragStop", function() ns.win:StopMovingOrSizing() end)
board:Hide()
ns.put(board, "Frame", "BACKGROUND"):SetPoint("TOPLEFT")
local title = ns.text(board, 28, ns.GOLD, true)
title:SetPoint("CENTER", board, "TOPLEFT", 470, -32)
title:SetText("Enchant Services (Beta)")
ns.button(board, "X", 40, 40, 854, -38, function() ns.win:Hide() end, "btn", 17)
local badge = ns.map(board:CreateTexture(nil, "ARTWORK"), "Mascots")
badge:SetTexCoord(0.75, 1, 0.75, 1)
badge:SetSize(68, 68)
badge:SetPoint("TOPLEFT", 36, -14)
local face = ns.map(board:CreateTexture(nil, "OVERLAY"), "Mascots")
face:SetTexCoord(0, 0.125, 0, 0.125) -- Waypoint
face:SetSize(63, 63)
face:SetPoint("CENTER", badge, 0, 2)
local foxName = ns.text(board, 16, ns.GOLD, true)
foxName:SetPoint("LEFT", badge, "RIGHT", 8, -6)
foxName:SetText("Waypoint")

local intro = ns.text(board, 14, ns.CREAM)
intro:SetPoint("TOPLEFT", 40, -94)
intro:SetWidth(860)
local note = ns.text(board, 13, { 0.85, 0.75, 0.56 })
note:SetPoint("BOTTOMLEFT", 40, 30)
note:SetWidth(720)

local function line(parent, size, color, x, y, w)
  local t = ns.text(parent, size, color)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  if t.SetWordWrap then t:SetWordWrap(false) end
  return t
end

local function whisper(ad)
  if InCombatLockdown() then note:SetText("Can't send during combat. Try again after.") return end
  local who = short(ad.name)
  if ns.askedLately(ad.name) then note:SetText(who .. " was just whispered. Try again in a few minutes.") return end
  ns.sending(ad.name)
  local say = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  say("Hi! I saw your enchanting message. Are you free to do an enchant? I'm in " .. GetRealZoneText() .. ". Thank you!",
    "WHISPER", nil, ad.name)
  ns.answered(ad.name)
  note:SetText("Whispered " .. who .. ".")
end

local function see(ad)
  local key = short(ad.name)
  chosen, page = key, 1
  local l = lists[key]
  if l and not l.names then
    l.wanted = true
    send(ad.name, "l?")
  end
  paint()
end

local rows = {}
for i = 1, ROWS do
  local row = CreateFrame("Frame", nil, board)
  row:SetSize(500, 80)
  row:SetPoint("TOPLEFT", 38, -122 - (i - 1) * 85)
  ns.nine(row, "lite", 8)
  row.name = line(row, 16, ns.INK, 12, -9, 220)
  row.when = line(row, 12, ns.BROWN, 12, -32, 220)
  row.said = line(row, 12, ns.INK, 12, -54, 476)
  row.see = ns.button(row, "See enchants", 130, 30, 238, -10, function() if row.ad then see(row.ad) end end, "lite", 13)
  row.go = ns.button(row, "Whisper", 110, 30, 378, -10, function() if row.ad then whisper(row.ad) end end, "btn", 13)
  row:Hide()
  rows[i] = row
end

local side = CreateFrame("Frame", nil, board)
side:SetSize(350, 505)
side:SetPoint("TOPLEFT", 550, -122)
ns.nine(side, "lite", 8)
local sideHead = line(side, 17, ns.RED, 14, -12, 322)
local sideText = ns.text(side, 13, ns.INK)
sideText:SetPoint("TOPLEFT", 14, -42)
sideText:SetWidth(322)
sideText:SetSpacing(3)
local back = ns.button(side, "Back", 90, 28, 14, -466, function() page = page - 1; paint() end, "btn", 13)
local more = ns.button(side, "More", 90, 28, 246, -466, function() page = page + 1; paint() end, "btn", 13)

function paint()
  local order = {}
  for key, ad in pairs(ads) do
    if GetTime() - ad.at > KEEP then ads[key] = nil else order[#order + 1] = ad end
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
    return a.at > b.at
  end)
  for i, row in ipairs(rows) do
    local ad = order[i]
    row.ad = ad
    if ad then
      local key = short(ad.name)
      local l = lists[key]
      local mins = math.floor((GetTime() - ad.at) / 60)
      row.name:SetText(key:match("^[^%-]+") or key)
      row.when:SetText((ns.enchantRank(ad.skill) or "Not ranked") .. ", " .. ad.where .. ", " .. (mins < 1 and "just now" or mins .. " min ago"))
      row.said:SetText(ad.text)
      row.see:SetShown(l and l.n and true or false)
      row:Show()
    else
      row:Hide()
    end
  end
  intro:SetText(#order > 0 and "Offered enchanting in the last 15 minutes. Master 275+, Expert 150 to 274, Novice under 150."
    or "No enchanters heard yet. This list fills up as people post in trade and nearby chat.")
  local l = chosen and lists[chosen]
  local names = l and l.names
  local pages = names and math.max(1, math.ceil(#names / LINES)) or 1
  page = math.max(1, math.min(page, pages))
  back:SetShown(page > 1)
  more:SetShown(page < pages)
  if not chosen then
    sideHead:SetText("Their enchants")
    sideText:SetText("Enchanters who use Ear Licker have a See enchants button.")
  elseif not names then
    sideHead:SetText(chosen:match("^[^%-]+") or chosen)
    sideText:SetText("Asking for their list...")
  else
    sideHead:SetText((chosen:match("^[^%-]+") or chosen) .. " (" .. #names .. ")")
    local shown = {}
    for i = (page - 1) * LINES + 1, math.min(page * LINES, #names) do shown[#shown + 1] = names[i] end
    sideText:SetText(table.concat(shown, "\n"))
  end
end

local function footer()
  local mine = EarLickerDB and EarLickerDB.enchants
  note:SetText(mine and ("Your list: " .. #mine .. " recipes saved. Open your enchanting window to update it.")
    or "Are you an enchanter? Open your enchanting window once so others can see your list.")
end

ns.mark(ns.book, "Enchant\nServices\nBeta", false, 84, 72, 996, -248, 3)
ns.mark(ns.stats, "Enchant\nServices\nBeta", false, 104, 72, 932, -250, 3, true)
ns.mark(board, "Map", false, 104, 50, 932, -126, 1, true)
ns.mark(board, "Ratings/\nSettings", false, 104, 60, 932, -186, 2, true)
ns.mark(board, "Enchant\nServices\nBeta", true, 104, 72, 932, -250, 3, true)
function ns.enchantPage(i)
  board:SetShown(i == 3)
  if i == 3 then footer(); paint() end
end

local ear = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_ADDON" }) do
  ear:RegisterEvent(event)
end
for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE" }) do pcall(ear.RegisterEvent, ear, event) end
ear:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
  elseif event == "TRADE_SKILL_LIST_UPDATE" then
    readModern()
  elseif event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
    readClassic()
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
      ads[short(sender)] = { name = sender, text = clean(text), where = where, at = GetTime(), claim = ns.enchantClaim(text) }
    end
  end
end)

C_Timer.NewTicker(1.2, function() -- one message at a time, so the game doesn't throttle us
  if InCombatLockdown() or IsInInstance() then return end
  local m = table.remove(queue, 1)
  if m then C_ChatInfo.SendAddonMessage(PREFIX, m.text, "WHISPER", m.to) end
end)
C_Timer.NewTicker(2, function() if board:IsVisible() then paint() end end)
