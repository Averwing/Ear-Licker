local _, ns = ...
-- Auto Invite, for portals and summons. When the customer and the helper both have it on:
-- the customer's whisper goes out with a hidden note, the helper's add-on invites them, and theirs joins.
-- It only ever invites someone who really whispered, and only ever joins someone I asked.
local PREFIX = "EarLickerInv"
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)

local core = ns.core
local orders = {} -- helper's side: who asked me for what
local notes = {} -- hidden notes; they can arrive just before or just after the whisper itself
local inviting -- the one person I've invited and am waiting for
local joining -- I just said yes to an invite
local blocked = {} -- what the game refused to let the add-on do

local GREETING = "Hi {name}! You asked for {service}. Is that right?"
local WORDS = { P = "a portal to ", S = "a summon to " }
local RATINGS = { "Any", 2, 3, 4, 5 }

local function DB() return EarLickerDB end
local function secret(v) return issecretvalue and issecretvalue(v) end
local function say(text) print("|cffffb84dEar Licker Services:|r " .. text) end
local function myClass() return (select(2, UnitClass("player"))) end
local function isHelper() local c = myClass() return c == "MAGE" or c == "WARLOCK" end
local function chatLocked() return C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() end

-- these end up in my own party message, so nothing odd gets through
local function cleanPlace(text)
  text = strtrim(text or "")
  if text ~= "" and #text <= 60 and not text:find("[^%a\128-\255 ',%-]") then return text end
end
local function cleanOffer(text)
  text = strtrim(text or "")
  if #text <= 14 and (text:match("^%d+g$") or text:match("^%d+s$") or text:match("^%d+g %d+s$")) then return text end
  return ""
end
local function silverIn(offer) -- whole silver, so 50s against 50s is never a rounding question
  return (tonumber(offer:match("(%d+)g")) or 0) * 100 + (tonumber(offer:match("(%d+)s")) or 0)
end
local function leastSilver() -- autoMinGold is in gold, and can be part of one: 0.5 is 50 silver
  return math.floor((DB().autoMinGold or 0) * 100 + 0.5)
end

-- customer's side ---------------------------------------------------------------------------------------------

-- sent along with every portal or summon whisper: service 3 is a portal, 4 a summon
function ns.askInvite(name, service, dest, offer)
  if service ~= 3 and service ~= 4 or IsInInstance() or chatLocked() then return end
  local auto = DB().autoInvite and not IsInGroup()
  C_ChatInfo.SendAddonMessage(PREFIX, table.concat({ "R", auto and 1 or 0, service == 3 and "P" or "S", dest or "", offer or "" }, "|"),
    "WHISPER", name)
end

-- did I ask this person for a portal or summon in the last few minutes?
local function iAsked(from)
  local short = core.who(from)
  for name, job in pairs(DB().served) do
    if (job.kind == "Mage port" or job.kind == "Warlock summon") and not job.done and not job.grouped
      and time() - job.at < 600 and (name == short or name:find(short .. " ", 1, true) == 1) then
      return true
    end
  end
end

local function invited(from)
  if not DB().autoInvite or blocked.accept or IsInGroup() or not iAsked(from) then return end
  joining = GetTime()
  AcceptGroup()
end

-- helper's side -----------------------------------------------------------------------------------------------

function ns.inviteCustomer(name)
  if blocked.invite then say("the game doesn't let add-ons send this invite. Please invite " .. core.who(name) .. " by hand.") return end
  local invite = C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
  invite(name)
end

local function described(order)
  if not order.what then return end
  return order.what .. (order.offer ~= "" and " for " .. order.offer or "")
end

local function tryInvite(name)
  local order, note, db = orders[name], notes[name], DB()
  if not (order and note) or order.invited or GetTime() - order.at > 30 or GetTime() - note.at > 30 then return end
  order.what, order.offer = note.what or order.what, note.what and note.offer or order.offer
  if not (note.auto and note.what and db.autoInvite) or blocked.invite then return end
  if note.kind ~= (myClass() == "MAGE" and "P" or myClass() == "WARLOCK" and "S") then return end
  if InCombatLockdown() or IsInInstance() or not ns.free() then return end -- busy, grouped, flying or not taking requests
  local away = UnitIsAFK("player")
  if secret(away) or away then return end
  if inviting and GetTime() - inviting.at < 60 then return end -- one customer at a time
  if silverIn(order.offer) < leastSilver() then return end
  local avg, n = core.score(name, "c")
  if db.autoMinStars and n > 0 and avg < db.autoMinStars then return end
  order.invited, inviting = true, { name = name, at = GetTime() }
  local job = db.requested[name] -- so the rating window comes up afterwards, even if their note came after the whisper
  if not job or time() - job.at > 60 then db.requested[name] = { at = time(), raw = order.raw, met = false } end
  EarLickerRequestBox:Hide() -- the card has nothing left to ask
  say("inviting " .. name .. ", who wants " .. described(order) .. ".")
  ns.inviteCustomer(order.raw)
end

local function heardNote(sender, text)
  local auto, kind, dest, offer = text:match("^R|([01])|([PS])|([^|]*)|([^|]*)$")
  if not auto then return end
  local name, place = core.who(sender), cleanPlace(dest)
  DB().users[name] = true
  notes[name] = { at = GetTime(), auto = auto == "1", kind = kind, what = place and WORDS[kind] .. place, offer = cleanOffer(offer) }
  tryInvite(name)
end

-- a whisper about a service. Someone already in my group is just talking to me, so they're left alone
local function heardWhisper(text, sender)
  if not isHelper() then return end
  local low, about = " " .. text:lower():gsub("[^%w]+", " ") .. " ", nil
  for _, word in ipairs({ "portal", "port", "summon", "summ", "water", "food" }) do
    about = about or low:find(" " .. word .. " ", 1, true)
  end
  local name = core.who(sender)
  if not about or core.partyHas(name) then return end
  local place = text:match("get a portal to (.-)%?")
  local kind = place and "P" or "S"
  place = cleanPlace(place or text:match("get a summon to (.-)%?"))
  local goods = text:match("buy (%d+ stacks? of level %d+ %a+)%?")
  orders[name] = { at = GetTime(), raw = sender, what = place and WORDS[kind] .. place or goods,
    offer = cleanOffer(text:match("can pay ([%dgs ]+)%.")) }
  -- after the main file has had its turn with this whisper, so the request card is up already
  C_Timer.After(0.1, function() tryInvite(name) end)
end

-- a whisper that only says "invite": invited if I posted my shop in the last 10 minutes, or have Auto Invite on.
-- They don't need the add-on for this one
local function saysInvite(text)
  local low = " " .. text:lower():gsub("[\"'\128-\255]", ""):gsub("[^%w]+", " ") .. " "
  if select(2, low:gsub("%w+", "")) > 8 then return end -- a longer story isn't a plain "invite please"
  for _, word in ipairs({ "no", "not", "dont", "stop", "cant", "guild", "raid", "dungeon", "why", "who" }) do
    if low:find(" " .. word .. " ", 1, true) then return end
  end
  for _, word in ipairs({ "invite", "inv", "invit", "invite me", "invs" }) do
    if low:find(" " .. word .. " ", 1, true) then return true end
  end
end
local wordAt = {}
local function heardInvite(text, sender)
  local db, name = DB(), core.who(sender)
  local selling = ns.selling and ns.selling()
  if db.noInviteWord or not isHelper() or not (selling or db.autoInvite) or not saysInvite(text) then return end
  if core.partyHas(name) or GetTime() - (wordAt[name] or -60) < 30 then return end
  if db.outOfService or InCombatLockdown() or IsInInstance() or IsInRaid() or UnitOnTaxi("player") then return end
  local away = UnitIsAFK("player")
  if secret(away) or away then return end
  if IsInGroup() and (not UnitIsGroupLeader("player") or GetNumGroupMembers() >= 5) then return end
  local order = orders[name]
  if order and order.invited and GetTime() - order.at < 30 then return end -- Auto Invite has done it already
  local offer = order and order.offer or ""
  if not selling and silverIn(offer) < leastSilver() then return end -- my shop has its own prices
  local avg, n = core.score(name, "c")
  if db.autoMinStars and n > 0 and avg < db.autoMinStars then return end
  wordAt[name] = GetTime()
  orders[name] = { at = GetTime(), raw = sender, what = order and GetTime() - order.at < 600 and order.what or nil, offer = offer, invited = true }
  db.requested[name] = { at = time(), raw = sender, met = false } -- for the tracker, and the rating window afterwards
  C_Timer.After(0.2, function() EarLickerRequestBox:Hide() end)
  if not blocked.invite then say("inviting " .. name .. ", who asked for an invite.") end
  ns.inviteCustomer(sender)
end

-- they joined: say what they asked for, or ask. Once for each request
local function greeting(name, order)
  local first, what = name:match("^(%S+)"), described(order)
  if not what then
    return "Hi " .. first .. "! " .. (myClass() == "MAGE" and "What can I help you with: a portal, water or food?"
      or "Do you need a summon? Where would you like to go?")
  end
  local values = { name = first, service = what }
  local text = (DB().autoGreeting or GREETING):gsub("{(%a+)}", values):gsub("|", "/")
  return #text <= 250 and text or GREETING:gsub("{(%a+)}", values)
end

local function greet()
  local db = DB()
  for name, order in pairs(orders) do
    if GetTime() - order.at > 1800 then orders[name] = nil
    elseif core.partyHas(name) then
      if inviting and inviting.name == name then inviting = nil end
      if not order.greeted then
        order.greeted = true
        if db.autoInvite and not db.autoQuiet and not IsInRaid() and not IsInInstance() then
          C_Timer.After(1.5, function() -- a moment for their chat to catch up with the new group
            if not core.partyHas(name) or chatLocked() then return end
            local send = C_ChatInfo.SendChatMessage or SendChatMessage
            send((greeting(name, order)), "PARTY")
          end)
        end
      end
    end
  end
end

-- settings ----------------------------------------------------------------------------------------------------

local function movable(f, w, h)
  f:SetSize(w, h)
  f:SetPoint("CENTER", 0, 60)
  ns.nine(f, "panel", 12)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  return f
end
local function line(parent, size, color, x, y, w, text)
  local t = ns.text(parent, size, color)
  t:SetPoint("TOPLEFT", x, y)
  if w then t:SetWidth(w) end
  t:SetText(text)
  return t
end
local function box(parent, x, y, w)
  local e = CreateFrame("EditBox", nil, parent)
  ns.nine(e, "input", 6)
  e:SetFontObject(ns.font(14, ns.INK))
  e:SetTextInsets(8, 6, 0, 0)
  e:SetSize(w, 30)
  e:SetPoint("TOPLEFT", x, y)
  e:SetAutoFocus(false)
  e:SetScript("OnEnterPressed", e.ClearFocus)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  return e
end

local panel
local function build()
  panel = movable(CreateFrame("Frame", "EarLickerInvitePanel", UIParent), 480, 424)
  line(panel, 20, ns.GOLD, 20, -18, nil, "Auto Invite")
  ns.button(panel, "X", 24, 24, 440, -14, function() panel:Hide() end)
  local helper = isHelper()
  local on = ns.check(panel, "Auto Invite", helper and "Invite portal or summon customers who have it on too."
    or "Join the mage or warlock you asked, when they invite you.", 20, -54, function(self)
    DB().autoInvite, DB().autoAsked = not DB().autoInvite or nil, true
    self:Tick(DB().autoInvite)
  end)
  on:SetWidth(440)
  panel.on = on
  if not helper then panel:SetHeight(118) return end

  panel.greet = ns.check(panel, "Greet customers", "Says what they asked for in party chat when they join.", 20, -104, function(self)
    DB().autoQuiet = not DB().autoQuiet or nil
    self:Tick(not DB().autoQuiet)
  end)
  panel.greet:SetWidth(440)
  line(panel, 13, ns.CREAM, 20, -154, 440, "Your greeting. {name} and {service} are filled in for you:")
  panel.words = box(panel, 20, -174, 440)
  panel.words:SetMaxLetters(150)
  ns.button(panel, "Use the standard greeting", 180, 24, 20, -210, function()
    DB().autoGreeting = nil
    panel.words:SetText(GREETING)
    panel.words:ClearFocus()
  end)
  line(panel, 14, ns.CREAM, 20, -254, nil, "Smallest offer to invite for")
  panel.gold, panel.silver = box(panel, 266, -246, 70), box(panel, 372, -246, 62)
  panel.gold:SetNumeric(true)
  panel.gold:SetMaxLetters(4)
  panel.silver:SetNumeric(true)
  panel.silver:SetMaxLetters(2)
  ns.put(panel, "coin_g"):SetPoint("TOPLEFT", 341, -251)
  ns.put(panel, "coin_s"):SetPoint("TOPLEFT", 439, -251)
  panel.gold:SetScript("OnTabPressed", function() panel.silver:SetFocus() end)
  panel.silver:SetScript("OnTabPressed", function() panel.gold:SetFocus() end)
  line(panel, 14, ns.CREAM, 20, -292, nil, "Lowest customer rating")
  panel.stars = ns.button(panel, "", 80, 28, 380, -284, function()
    local at = 1
    for i, v in ipairs(RATINGS) do if v == DB().autoMinStars then at = i end end
    local v = RATINGS[at % #RATINGS + 1]
    DB().autoMinStars = tonumber(v)
    panel.stars:SetText(v == "Any" and v or v .. " stars")
  end)
  line(panel, 12, { 0.85, 0.75, 0.56 }, 20, -324, 440,
    "Everyone else still gets the normal request card. Customers without ratings count as fine.")
  panel.word = ns.check(panel, 'Invite people who whisper "invite"', myClass() == "MAGE"
    and "For 10 minutes after each shop post, or any time with Auto Invite on." or "Any time Auto Invite is on.", 20, -368, function(self)
    DB().noInviteWord = not DB().noInviteWord or nil
    self:Tick(not DB().noInviteWord)
  end)
  panel.word:SetWidth(440)
  panel.words:SetScript("OnTextChanged", function(self, byHand)
    if not byHand then return end
    local text = strtrim(self:GetText())
    DB().autoGreeting = text ~= "" and text ~= GREETING and text or nil
  end)
  local function typed(_, byHand)
    if not byHand then return end
    local n = (tonumber(panel.gold:GetText()) or 0) + (tonumber(panel.silver:GetText()) or 0) / 100
    DB().autoMinGold = n > 0 and n or nil
  end
  panel.gold:SetScript("OnTextChanged", typed)
  panel.silver:SetScript("OnTextChanged", typed)
end

function ns.invitePanel()
  if not panel then build() end
  if panel:IsShown() then panel:Hide() return end
  local db = DB()
  panel.on:Tick(db.autoInvite)
  if panel.greet then
    panel.greet:Tick(not db.autoQuiet)
    panel.word:Tick(not db.noInviteWord)
    panel.words:SetText(db.autoGreeting or GREETING)
    local least = leastSilver()
    panel.gold:SetText(tostring(math.floor(least / 100)))
    panel.silver:SetText(tostring(least % 100))
    panel.stars:SetText(db.autoMinStars and db.autoMinStars .. " stars" or "Any")
  end
  if EarLickerInviteOffer then EarLickerInviteOffer:Hide() end -- it would sit right on top of this
  panel:Show()
end

-- offered once, the first time the book is opened after the introduction
local offer
local function offerIt()
  local db = DB()
  if db.autoAsked or db.autoInvite or not db.welcomed or not EarLickerFrame:IsShown() then return end
  db.autoAsked = true
  offer = offer or movable(CreateFrame("Frame", "EarLickerInviteOffer", UIParent), 380, 150)
  line(offer, 17, ns.GOLD, 20, -18, nil, "New: Auto Invite")
  line(offer, 13, ns.CREAM, 20, -44, 340, isHelper()
    and "Portal and summon customers who have it on too are invited for you when they ask. You can set a smallest offer and a lowest rating."
    or "Ask for a portal or summon and join the mage or warlock's group by yourself when they invite you. Only for people you asked.")
  ns.button(offer, "Turn it on", 120, 26, 20, -108, function()
    DB().autoInvite = true
    offer:Hide()
    if isHelper() and not (panel and panel:IsShown()) then ns.invitePanel() end
  end)
  ns.button(offer, "Not now", 100, 26, 150, -108, function() offer:Hide() end)
  offer:Show()
end
EarLickerFrame:HookScript("OnShow", function() C_Timer.After(1, offerIt) end)

-- events ------------------------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
for _, event in ipairs({ "CHAT_MSG_ADDON", "CHAT_MSG_WHISPER", "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE",
  "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }) do
  frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event, a, b, c, d)
  if not DB() then return end
  if event == "CHAT_MSG_ADDON" then
    if secret(a) or secret(b) or secret(d) or a ~= PREFIX or c ~= "WHISPER" or not isHelper() then return end
    if core.who(d) ~= UnitName("player") then heardNote(d, b) end
  elseif event == "CHAT_MSG_WHISPER" then
    if secret(a) or secret(b) then return end
    heardWhisper(a, b)
    heardInvite(a, b)
  elseif event == "PARTY_INVITE_REQUEST" then
    if secret(a) or type(a) ~= "string" then return end
    invited(a)
  elseif event == "GROUP_ROSTER_UPDATE" then
    if joining and IsInGroup() then -- closing the game's own question any sooner would turn the invite down
      if GetTime() - joining < 30 then StaticPopup_Hide("PARTY_INVITE") end
      joining = nil
    end
    greet()
  elseif a == "EarLicker" and type(b) == "string" then -- the game said no: fall back to doing it by hand
    if b:find("AcceptGroup", 1, true) and not blocked.accept then
      blocked.accept, joining = true, nil
      say("the game doesn't let add-ons join a group for you. Please click Accept on the invite.")
    elseif b:find("InviteUnit", 1, true) and not blocked.invite then
      blocked.invite, inviting = true, nil
      say("the game doesn't let add-ons send this invite. Please invite your customer by hand.")
    end
  end
end)
