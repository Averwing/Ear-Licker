local _, ns = ...
-- Lockpicking (Beta): rogues who advertise in chat or are open for service, a Whisper button for each,
-- and a list of lockboxes that shows who has the skill to open yours. The next spread after enchanting.

local PREFIX, KEEP, ROWS = "EarLickerPick", 900, 5

-- the boxes and the skill each one needs
local BOXES = { { "Ornate Bronze Lockbox", 1 }, { "Heavy Bronze Lockbox", 25 }, { "Iron Lockbox", 70 },
  { "Strong Iron Lockbox", 125 }, { "Steel Lockbox", 175 }, { "Reinforced Steel Lockbox", 225 },
  { "Mithril Lockbox", 225 }, { "Thorium Lockbox", 225 }, { "Eternium Lockbox", 225 } }
ns.boxes = BOXES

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

local ABOUT = { "lockpick", "lockpicks", "lockpicking", "lockpicker", "picklock", "pick lock", "pick locks", "lock picking",
  "lockbox", "lockboxes", "lock box", "lock boxes", "locks", "junkbox", "junkboxes" }
local BUYER = { "wtb", "buying", "lf", "looking", "need", "needs", "anyone", "any", "can someone", "can anyone", "could someone",
  "can i get", "who can", "where", "lfm", "lfg", "my box", "my lockbox", "my lockboxes", "my boxes" }
local SERVICE = { "lockpicking", "lockpicker", "picklock", "pick lock", "pick locks", "lock picking", "picking", "opening",
  "unlocking", "open lockboxes", "open boxes", "open locks", "open your", "your boxes", "your lockboxes", "service", "services" }
local SELLER = { "wts", "selling", "offering", "tips", "tip", "free", "pst", "whisper", "w me", "available", "avail",
  "service", "services", "your boxes", "your lockboxes", "open your", "opening", "unlocking", "for tips" }

-- is this chat line a rogue offering to open locks?
function ns.pickAd(line)
  local text = " " .. clean(line):lower():gsub("[^%w]+", " ") .. " "
  if not has(text, ABOUT) then return false end
  if has(text, { "lfw", "lf work", "looking for work" }) then return true end
  if has(text, BUYER) and not has(text, { "wts" }) then return false end
  return has(text, SERVICE) and has(text, SELLER) or false -- "WTS Iron Lockbox" sells a box, not a service
end

function ns.pickClaim(line) -- a skill their post states, like "300 lockpicking"
  local text = " " .. clean(line):lower():gsub("[^%w]+", " ") .. " "
  local n = tonumber(text:match(" (%d+) lockpick%a* ") or text:match(" lockpick%a* (%d+) ") or text:match(" skill (%d+) "))
  return n and n >= 50 and n <= 300 and n or nil
end

local ads = {} -- who -> { name, text, where, at, claim }
local known = {} -- who -> { skill, at, asked }
local chosen, box, rowPage = nil, nil, 1
local asked, sent, queue, answered = {}, {}, {}, {}
local paint

local function send(to, text) queue[#queue + 1] = { to = to, text = text } end

local function rogue()
  local _, class = UnitClass("player")
  return class == "ROGUE" and (UnitLevel("player") or 0) >= 16
end
ns.isPicker = rogue

local function mySkill()
  if not (GetNumSkillLines and GetSkillLineInfo) then return 0 end
  for i = 1, GetNumSkillLines() do
    local name, header, _, rank = GetSkillLineInfo(i)
    if name == "Lockpicking" and not header then return rank or 0 end
  end
  return 0
end

local function listed() return EarLickerCharDB and EarLickerCharDB.pickOpen and rogue() end

local function heard(from, text)
  if text == "o?" or text == "c?" then
    local key = from .. text
    if not rogue() or (text == "o?" and not listed()) or (EarLickerDB and EarLickerDB.outOfService) then return end
    if answered[key] and GetTime() - answered[key] < 30 then return end
    answered[key] = GetTime()
    send(from, text == "o?" and ("O|" .. mySkill() .. "|" .. (GetRealZoneText() or "")) or ("C|" .. mySkill()))
    return
  end
  local who = short(from)
  local skill, zone = text:match("^O|(%d+)|([^|]*)$")
  if skill then
    if not asked[who] or #zone > 60 then return end
    skill = tonumber(skill)
    known[who] = known[who] or { asked = GetTime() }
    known[who].skill, known[who].addon = skill >= 1 and skill <= 450 and skill or nil, true
    local ad = ads[who]
    if not ad or ad.open then
      ad = { name = from, text = "Open for service in " .. clean(zone), where = "Ear Licker", open = true }
      ads[who] = ad
    end
    ad.at, ad.live = GetTime(), GetTime()
    ad.zone, ad.zoneAt = clean(zone), GetTime() -- their own add-on knows best
    if paint then paint() end
    return
  end
  skill = tonumber(text:match("^C|(%d+)$"))
  if skill and known[who] then
    known[who].skill, known[who].addon = skill >= 1 and skill <= 450 and skill or nil, true
    if paint then paint() end
  end
end

-- the page
local board = CreateFrame("Frame", "EarLickerPickPage", ns.win)
board:SetAllPoints()
local pages = ns.put(board, "Book", "BACKGROUND")
pages:SetPoint("TOPLEFT")
pages:SetVertexColor(1, 0.94, 0.78) -- a touch of brass on the parchment
board:Hide()
ns.button(board, "X", 40, 40, 884, -4, function() ns.win:Hide() end, "btn", 17)
local face = ns.map(board:CreateTexture(nil, "OVERLAY"), "Rogue") -- Waypoint, picking a lock
face:SetSize(112, 112)
ns.outfit(face, "Rogue")
face:SetPoint("TOPLEFT", 548, -534)
local cheer = ns.text(board, 16, ns.BROWN)
cheer:SetPoint("LEFT", board, "TOPLEFT", 668, -590)
cheer:SetWidth(296)
ns.pickFox = cheer
local intro = ns.text(board, 12, ns.BROWN)
intro:SetPoint("TOPLEFT", 62, -82)
intro:SetWidth(420)
local note = ns.text(board, 12, ns.BROWN)
note:SetPoint("TOPLEFT", 62, -596)
note:SetWidth(420)

local function line(parent, size, color, x, y, w)
  local t = ns.text(parent, size, color)
  t:SetPoint("TOPLEFT", x, y)
  t:SetWidth(w)
  if t.SetWordWrap then t:SetWordWrap(false) end
  return t
end

local function skillOf(ad)
  local k = known[short(ad.name)]
  return k and k.skill or ad.claim
end

local function hasAddon(ad)
  local who = short(ad.name)
  if ad.open or (known[who] and known[who].addon) then return true end
  if EarLickerDB and EarLickerDB.users and EarLickerDB.users[who] then return true end
  for name in pairs(ns.netMembers and ns.netMembers() or {}) do
    if short(name) == who then return true end
  end
  return false
end

local function whisper(ad, btn)
  if InCombatLockdown() then note:SetText("Can't send during combat. Try again after.") return end
  local who = short(ad.name)
  if not ad.checked then
    ns.askThere(ad, note, function() ad.checked = true; whisper(ad, btn); ad.checked = nil end, function() ads[who] = nil; paint() end, btn)
    return
  end
  local what = box and box[1]
  if sent[who] and sent[who].what == what and GetTime() - sent[who].at < 60 then note:SetText("You just asked " .. who .. ".") return end
  if not sent[who] and ns.askedLately(ad.name) then note:SetText(who .. " was just whispered. Try again in a few minutes.") return end
  sent[who] = { what = what, at = GetTime() }
  ns.sending(ad.name)
  local say = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  local text = "Hi! Could you please open " .. (what and ("my " .. what) or "a lockbox for me") .. "? I'm in " .. GetRealZoneText() .. "."
  if not hasAddon(ad) then text = text .. " (Sent with the Ear Licker Services addon.)" end
  say(text .. " Thank you!", "WHISPER", nil, ad.name)
  ns.answered(ad.name)
  ns.pickAsked(ad.name, what)
  note:SetText("Whispered " .. who .. ".")
  ns.sent(btn)
  ns.chat("sent")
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
ns.lookUpPick = lookUp -- the bookmark that opens this page is a click too

local rows = {}
for i = 1, ROWS do
  local row = CreateFrame("Button", nil, board)
  row:SetSize(420, 80)
  row:SetPoint("TOPLEFT", 62, -126 - (i - 1) * 84)
  ns.nine(row, "lite", 8)
  row.name = line(row, 16, ns.INK, 12, -9, 285)
  row.when = line(row, 12, ns.BROWN, 12, -32, 285)
  row.said = line(row, 12, ns.INK, 12, -54, 396)
  row.go = ns.whoClick(ns.button(row, "Whisper", 100, 30, 310, -10, function(self) if row.ad then whisper(row.ad, self) end end, "btn_p", 13))
  ns.brass(row.go)
  row:SetScript("OnClick", function()
    if not row.ad then return end
    local name = row.ad.name
    chosen = short(name)
    ns.whereIs(name, function(at) -- a quiet look while I read about them
      if at == false then ads[short(name)] = nil end
      paint()
    end)
    paint()
  end)
  row:Hide()
  rows[i] = row
end

local side = CreateFrame("Frame", nil, board)
side:SetSize(426, 470)
side:SetPoint("TOPLEFT", 552, -56)
ns.nine(side, "lite", 8)
line(side, 17, ns.RED, 14, -12, 390):SetText("Which lockbox do you have?")
local picks = {}
for i, info in ipairs(BOXES) do
  local b = CreateFrame("Button", nil, side)
  b:SetSize(398, 22)
  b:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 22)
  local h = b:CreateTexture(nil, "HIGHLIGHT")
  h:SetAllPoints()
  h:SetColorTexture(0.6, 0.42, 0.05, 0.2)
  b.text = line(b, 13, ns.INK, 2, -4, 300)
  local need = line(b, 12, ns.BROWN, 306, -4, 90)
  need:SetText("Skill " .. info[2])
  b:SetScript("OnClick", function() box = box ~= info and info or nil; if box then ns.chat("box") end; paint() end)
  picks[i] = b
end
local detail = ns.text(side, 13, ns.INK) -- the rogue I clicked
detail:SetPoint("TOPLEFT", 14, -250)
detail:SetWidth(398)
if detail.SetMaxLines then detail:SetMaxLines(14) end

local earlier = ns.button(board, "Previous", 90, 24, 62, -556, function() rowPage = rowPage - 1; paint() end, "lite", 12)
local later = ns.button(board, "Next", 90, 24, 392, -556, function() rowPage = rowPage + 1; paint() end, "lite", 12)

local open -- the rogue's own switch
local function paintOpen()
  open:SetShown(rogue())
  open:SetText("Open for service: " .. (EarLickerCharDB and EarLickerCharDB.pickOpen and "ON" or "OFF"))
end
open = ns.button(board, "Open for service: OFF", 200, 32, 172, -552, function()
  EarLickerCharDB = EarLickerCharDB or {}
  EarLickerCharDB.pickOpen = not EarLickerCharDB.pickOpen or nil
  paintOpen()
  if EarLickerCharDB.pickOpen then ns.chat("open") ns.shiftStart() end
  note:SetText(EarLickerCharDB.pickOpen and "You're listed. Ear Licker users can find you here." or "You're no longer listed.")
end, "btn_p", 13)
ns.brass(open)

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

-- 2 = can open my box, 1 = can't tell, 0 = not enough skill
local function fit(ad)
  local skill = skillOf(ad)
  if not box or not skill then return 1 end
  return skill >= box[2] and 2 or 0
end

function paint()
  local order = {}
  for who, ad in pairs(ads) do
    if GetTime() - ad.at > (ad.open and 300 or KEEP) then ads[who] = nil else order[#order + 1] = ad end
  end
  table.sort(order, function(a, b) return a.at > b.at end)
  for i, ad in ipairs(order) do -- ask their skill, if they have the add-on
    local who = short(ad.name)
    local k = known[who]
    if i <= 20 and not ad.open and (not k or (not k.addon and GetTime() - k.asked > 300)) then
      k = k or {}
      k.asked = GetTime()
      known[who] = k
      send(ad.name, "c?")
    end
  end
  table.sort(order, function(a, b) -- those who can open it first, then the most skilled
    local x, y = fit(a), fit(b)
    if x ~= y then return x > y end
    local s, t = skillOf(a) or 0, skillOf(b) or 0
    if s ~= t then return s > t end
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
      local who = short(ad.name)
      local mins = math.floor((GetTime() - ad.at) / 60)
      local skill, f = skillOf(ad), fit(ad)
      row.name:SetText((who:match("^[^%-]+") or who) .. ns.pickStars(ad.name))
      local about = skill and ("Skill " .. skill) or "Skill unknown"
      if box and skill then about = about .. (f == 2 and ", can open yours" or ", not enough for yours") end
      row.when:SetText(about .. " - " .. (ns.zoneNote(ad) or ns.spotText(ad.name) or ad.open and "Open for service" or ad.where .. ", " .. (mins < 1 and "just now" or mins .. " min ago")))
      row.said:SetText(ad.text)
      row:Show()
    else
      row:Hide()
    end
  end
  intro:SetText(intro.said and GetTime() < intro.saidUntil and intro.said
    or #order > 0 and "Pick your lockbox on the right, then press Whisper."
    or total > 0 and "No one on this list yet. Try the others below."
    or "No rogues yet. They show up as they post or open for service.")
  for i, b in ipairs(picks) do b.text:SetText((BOXES[i] == box and "> " or "") .. BOXES[i][1]) end
  local text = "Put the box in the \"Will not be traded\" slot of the trade window, and keep it: the rogue unlocks it there."
  local ad = chosen and ads[chosen]
  if ad then
    local comments = table.concat(ns.pickComments(chosen), "\n")
    text = (chosen:match("^[^%-]+") or chosen) .. (ns.zoneOf(ad) and ", " .. ns.zoneOf(ad) or ", city unknown") .. "\n" .. ns.pickRating(chosen) .. (comments ~= "" and "\n" .. comments or "")
      .. (ad.open and "" or "\n\nThey said in " .. ad.where .. ":\n\"" .. ad.text .. "\"") .. "\n\n" .. text
  end
  if ad and not skillOf(ad) then -- say so, rather than leave them guessing
    local who = chosen:match("^[^%-]+") or chosen
    text = "Heads up: " .. who .. "'s skill couldn't be gathered. It is only known if they use this add-on or say it in their post, so ask them first.\n\n" .. text
  end
  detail:SetText(text)
end

ns.pickBoard = board
ns.mark(ns.book, "Lock\nPicking\nBeta", false, 84, 72, 996, -260, 4)
ns.mark(ns.stats, "Lock\nPicking\nBeta", false, 104, 72, 932, -262, 4, true)
ns.mark(board, "Map", false, 84, 50, 996, -124, 1)
ns.mark(board, "Enchant\nServices\nBeta", false, 84, 72, 996, -184, 3)
ns.mark(board, "Lock\nPicking\nBeta", true, 84, 72, 996, -260, 4)
ns.mark(board, "Ratings/\nSettings", false, 84, 60, 996, -336, 2)

local explain = ns.howto(board, 4, "seenPick3", {
  title = "How to pick your lockbox",
  pick = {
    "Click your lockbox on the right page.",
    "Rogues who can open it move to the top of the left page.",
    "Press Whisper. It asks them to open that box.",
  },
  warning = "A rogue's skill can only be gathered if they use this add-on or say it in their chat post. "
    .. "If it can't, they show as Skill unknown, so ask them first.",
  face = function(t, f)
    ns.map(t, "Rogue")
    t:SetSize(104, 104)
    ns.outfit(t, "Rogue")
    t:SetPoint("TOPLEFT", f, 176, -492)
  end,
  pictureTitle = "Picking your lockbox",
  head = "Which lockbox do you have?",
  lines = { "Heavy Bronze Lockbox  (skill 25)", "Iron Lockbox  (skill 70)", "Strong Iron Lockbox  (skill 125)", "Steel Lockbox  (skill 175)" },
  chosen = 2,
  asking = "Corwin: Skill 300, can open yours",
  button = "Whisper",
  whisper = "Hi! Could you please open my Iron Lockbox? I'm in Orgrimmar. Thank you!",
  done = {
    "Meet the rogue and open a trade.",
    "Put the box in \"Will not be traded\".",
    "They pick the lock. Add a tip in the top slots if you like.",
    "Press Trade, then give 1 to 5 stars.",
  },
  foot = "Rogues: press Open for service to be listed. Unlock their box in that same slot.",
  them = "Rogue", mine = "Your box", icon = "INV_Box_01",
})

local showing
ns.win:HookScript("OnHide", function() showing = nil end)
function ns.pickPage(i)
  local came = showing
  showing = i
  board:SetShown(i == 4)
  if i == 4 then
    local mine = mySkill()
    note:SetText(rogue() and (mine > 0 and "Your lockpicking skill: " .. mine or "Press Open for service to be listed.") or "")
    paintOpen(); lookAround(); paint()
    explain()
    if came ~= 4 then ns.chat("sneak") end
  end
end

local ear = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_ADDON" }) do
  ear:RegisterEvent(event)
end
ear:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    C_Timer.After(11, function()
      if listed() then print("|cffffb84dEar Licker:|r you're open for lockpicking. Change it on the Lock Picking tab.") end
    end)
  elseif event == "CHAT_MSG_WHISPER" then -- someone wants a box opened: how have others found them?
    local text, sender = ...
    if secret(text) or secret(sender) or not rogue() then return end
    local low = text:lower()
    if low:find("lock", 1, true) or low:find("junkbox", 1, true) then ns.pickAsker(sender) end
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
    if where and short(sender) ~= UnitName("player") and ns.pickAd(text) then
      local before = ads[short(sender)]
      ads[short(sender)] = { name = sender, text = clean(text), where = where, at = GetTime(), claim = ns.pickClaim(text) }
      local ad = ads[short(sender)]
      if where ~= "Trade" then ad.zone, ad.zoneAt = GetRealZoneText(), GetTime() -- close enough to hear
      elseif ns.cityIn(text) then ad.zone, ad.zoneAt = ns.cityIn(text), GetTime()
      elseif before then ad.zone, ad.zoneAt = before.zone, before.zoneAt end
    end
  end
end)

C_Timer.NewTicker(1.3, function() -- one message at a time, so the game doesn't throttle us
  if InCombatLockdown() or IsInInstance() then return end
  local m = table.remove(queue, 1)
  if m then C_ChatInfo.SendAddonMessage(PREFIX, m.text, "WHISPER", m.to) end
end)
C_Timer.NewTicker(2, function() if board:IsVisible() then lookAround(); paint() end end)
