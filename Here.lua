-- Is that seller still around? A quiet /who. The game only lets a /who through from a secure click,
-- so an invisible secure button (the cover, below) sits over the button the mouse is on and sends it.
local _, ns = ...
local GAP, FRESH = 5, 45 -- the server wants a few seconds between searches; an answer this new is still good
local job, blocked, muted = nil, false, {}
local armed -- set only while the cover is being clicked: the search it should send
ns.spot = {} -- name -> { at, zone }  zone false: not found online
local function short(name) return Ambiguate(name, "none") end
local ear = CreateFrame("Frame")

local function unmute()
  if job then return end
  if ns.searching and ns.searching() then C_Timer.After(1, unmute) return end -- my own search is using the reply
  for frame in pairs(muted) do frame:RegisterEvent("WHO_LIST_UPDATE") end
  wipe(muted)
  C_FriendList.SetWhoToUi(false)
end

local function finish(replied)
  local j = job
  if not j then return end
  job = nil
  local list, complete = {}, false
  if replied then
    local n, total = C_FriendList.GetNumWhoResults()
    for i = 1, n do list[#list + 1] = C_FriendList.GetWhoInfo(i) end
    complete = (total or n) <= n and n < 50 -- a cut-off list can't prove anyone is missing
  end
  C_Timer.After(1, unmute)
  for _, done in ipairs(j.done) do done(replied, list, complete) end
end

local function run(key, query, done)
  if job then
    if job.key == key then job.done[#job.done + 1] = done return true end
    return false
  end
  if blocked or InCombatLockdown() or not armed then return false end
  if ns.searching and ns.searching() then return false end
  if ns.checkedAt and GetTime() - ns.checkedAt < GAP then return false end
  if ns.searchAge and ns.searchAge() < GAP then return false end
  local mine = { key = key, done = { done } }
  job, ns.checkedAt = mine, GetTime()
  for _, frame in ipairs({ GetFramesRegisteredForEvent("WHO_LIST_UPDATE") }) do
    if frame ~= ear and frame ~= ns.win then frame:UnregisterEvent("WHO_LIST_UPDATE"); muted[frame] = true end
  end
  C_FriendList.SetWhoToUi(true)
  armed.q = query -- the cover's macro sends it the moment this click finishes
  C_Timer.After(3, function() if job == mine then finish(false) end end)
  return true
end

ear:RegisterEvent("WHO_LIST_UPDATE")
ear:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(ear.RegisterEvent, ear, "ADDON_ACTION_BLOCKED")
ear:SetScript("OnEvent", function(_, event, addon, what)
  if event == "WHO_LIST_UPDATE" then finish(true)
  elseif event == "PLAYER_REGEN_DISABLED" then ns.uncover()
  elseif addon == "EarLicker" and tostring(what):find("SendWho", 1, true) then
    blocked = true -- the game won't have it: stop asking, and whisper as before
    finish(false)
  end
end)

-- The cover: one secure button, moved over whichever lookup button the mouse is on (never in combat).
-- A click on it presses the button under it as usual, and sends the /who that button asked for.
-- It hangs off UIParent and is placed by numbers, so the windows under it stay free to move and hide.
local cover = CreateFrame("Button", "EarLickerWhoCover", UIParent, "SecureActionButtonTemplate")
cover:Hide()
cover:RegisterForClicks("LeftButtonUp")
cover:SetAttribute("type", "macro")
cover:SetAttribute("useOnKeyDown", false)
cover:SetAttribute("macrotext", "")
do
  local h = cover:CreateTexture(nil, "HIGHLIGHT") -- the same glow the button under it would show
  h:SetPoint("TOPLEFT", 4, -4); h:SetPoint("BOTTOMRIGHT", -4, 4)
  h:SetColorTexture(1, 0.9, 0.6, 0.18)
end
local function usable(b) return b and b:IsVisible() and b:IsEnabled() and b:IsMouseOver() end
local function place(b)
  if InCombatLockdown() or not usable(b) or not b:GetLeft() then return end
  local k = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
  cover:ClearAllPoints()
  cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", b:GetLeft() * k, b:GetBottom() * k)
  cover:SetSize(b:GetWidth() * k, b:GetHeight() * k)
  if cover.target ~= b then
    cover:SetFrameStrata(b:GetFrameStrata())
    cover:SetFrameLevel(b:GetFrameLevel() + 20)
  end
  cover.target = b
  cover:Show()
end
function ns.uncover()
  if InCombatLockdown() then return end
  cover:SetAttribute("macrotext", "")
  cover:Hide()
  cover.target = nil
end
cover:SetScript("OnUpdate", function(self)
  if InCombatLockdown() then return end
  if usable(self.target) then place(self.target) else ns.uncover() end
end)
cover:SetScript("OnEnter", function(self) -- tooltips still come from the button under it
  local f = self.target and self.target:GetScript("OnEnter")
  if f then f(self.target) end
end)
cover:SetScript("OnLeave", function(self)
  local f = self.target and self.target:GetScript("OnLeave")
  if f then f(self.target) end
end)
cover:SetScript("PreClick", function(self)
  if InCombatLockdown() then return end
  self:SetAttribute("macrotext", "")
  local b = self.target
  if not (b and b:IsVisible() and b:IsEnabled()) then return end
  armed = {}
  local ok, err = pcall(b.Click, b, "LeftButton")
  local q = armed.q
  armed = nil
  if q then self:SetAttribute("macrotext", "/who " .. q) end
  if not ok then geterrorhandler()(err) end
end)
cover:SetScript("PostClick", function(self)
  if not InCombatLockdown() then self:SetAttribute("macrotext", "") end
end)
ns.coverOver = place -- Skin.lua's ns.whoClick buttons call this on hover

-- where is this one person? done(zone), done(false) not found, done(nil) couldn't tell
function ns.whereIs(name, done)
  local key = short(name)
  local s = ns.spot[key]
  if s and GetTime() - s.at < FRESH then return done(s.zone) end
  local first = name:match("^[^%s%-]+") or name
  if not run(key, 'n-"' .. first .. '"', function(replied, list, complete)
    if not replied then return done(nil) end
    local alike
    for _, info in ipairs(list) do
      if info.fullName and short(info.fullName) == key then
        ns.spot[key] = { at = GetTime(), zone = info.area }
        return done(info.area)
      end
      if info.fullName and info.fullName:find(first, 1, true) then alike = true end
    end
    if alike or not complete then return done(nil) end
    ns.spot[key] = { at = GetTime(), zone = false }
    done(false)
  end) then done(nil) end
end

-- For a button that already runs its own macro (the whisper card): start the search and hand back the line to add.
-- The whisper that follows the click then waits for this same answer. nil: nothing to ask, or too soon to ask.
function ns.whoLine(name)
  if InCombatLockdown() then return end
  armed = {}
  local ok, err = pcall(ns.whereIs, name, function() end)
  local q = armed.q
  armed = nil
  if not ok then geterrorhandler()(err) end
  return q and "/who " .. q
end

-- everyone of one class in a zone, in one go: done(here, complete), where here[name] is true
function ns.whoIsIn(class, zone, done)
  return run(class .. " " .. zone, ('z-"%s" c-"%s"'):format(zone, LOCALIZED_CLASS_NAMES_MALE[class]), function(replied, list, complete)
    if not replied then return end
    local here = {}
    for _, info in ipairs(list) do
      if info.fullName and info.area == zone then
        here[short(info.fullName)] = true
        ns.spot[short(info.fullName)] = { at = GetTime(), zone = zone }
      end
    end
    done(here, complete)
  end)
end

-- Before a whisper to someone who has to be in `zone`. send() goes ahead, gone(where) is told they aren't there.
-- When the game can't say, the whisper goes as before.
local busy = {}
function ns.ifThere(name, zone, send, gone, btn)
  local key = short(name)
  if busy[key] then return end
  busy[key] = true
  local label
  ns.whereIs(name, function(at)
    busy[key] = nil
    if label then btn:SetText(label); btn:SetEnabled(true) end
    if at == nil or at == zone then send() else gone(at); if ns.chat then ns.chat("left") end end
  end)
  if btn and busy[key] then -- no answer yet: say what the wait is
    label = btn:GetText()
    btn:SetText("Checking...")
    btn:SetEnabled(false)
    if ns.chat then ns.chat("checking") end
  end
end

-- the button says it went, then goes back to what it was
function ns.sent(btn)
  if not btn or btn:GetText() == "Sent!" then return end
  local label = btn:GetText()
  btn:SetText("Sent!")
  btn:SetEnabled(false)
  C_Timer.After(1.5, function()
    if btn:GetText() == "Sent!" then btn:SetText(label); btn:SetEnabled(true) end
  end)
end

-- the same for enchanters and rogues, who may be worth asking from another zone: a second press sends anyway
local warned = {}
function ns.askThere(ad, note, send, offline, btn)
  local key = short(ad.name)
  if warned[key] and GetTime() - warned[key] < 30 then warned[key] = nil return send() end
  ns.ifThere(ad.name, GetRealZoneText(), send, function(at)
    if at then
      warned[key] = GetTime()
      note:SetText(key .. " is in " .. at .. " now. Press again to whisper anyway.")
    else
      note:SetText(key .. " isn't online any more, so I took them off the list.")
      offline()
    end
  end, btn)
end

-- what a list row says after checking
function ns.spotText(name)
  local s = ns.spot[short(name)]
  if not s or GetTime() - s.at > 120 or not s.zone then return end
  return s.zone == GetRealZoneText() and "still here" or "now in " .. s.zone
end

-- Enchanters and rogues, one list per city, starting with the one I'm in
local CITIES = {
  Alliance = { { "Stormwind City", "Stormwind", "stormwind", "sw" }, { "Ironforge", "Ironforge", "ironforge" }, { "Darnassus", "Darnassus", "darnassus", "darn" } },
  Horde = { { "Orgrimmar", "Orgrimmar", "orgrimmar", "org" }, { "Undercity", "Undercity", "undercity", "uc" }, { "Thunder Bluff", "T. Bluff", "thunder bluff", "tb" } },
}
function ns.cityIn(line) -- a city their post names (trade chat carries from every city)
  local text = " " .. line:lower():gsub("[^%a]+", " ") .. " "
  for _, c in ipairs(CITIES[UnitFactionGroup("player")] or {}) do
    for i = 3, #c do
      if text:find(" " .. c[i] .. " ", 1, true) then return c[1] end
    end
  end
end
function ns.zoneOf(ad) -- the newest thing I know: a /who answer, or what their listing said
  local s = ns.spot[short(ad.name)]
  if s and s.zone and GetTime() - s.at < 900 and s.at >= (ad.zoneAt or 0) then return s.zone end
  return ad.zone
end
function ns.zoneNote(ad) -- what a row says when they aren't known to be here
  local zone = ns.zoneOf(ad)
  if not zone then return "city unknown" end
  if zone ~= GetRealZoneText() then return "in " .. zone end
end
function ns.placeNext(list, done) -- only from a click: find out where one person with no city is
  local next
  for _, ad in ipairs(list) do -- whoever has waited longest, so one hard name doesn't hold up the rest
    if not ns.zoneOf(ad) and (not next or (ad.tried or 0) < (next.tried or 0)) then next = ad end
  end
  if not next then return end
  next.tried = GetTime()
  ns.whereIs(next.name, function(at) done(next, at) end)
end

function ns.cityTabs(board, clicked)
  local chosen, buttons, tabs = "near", {}, {}
  for i = 1, 5 do
    buttons[i] = ns.whoClick(ns.button(board, "", 82, 24, 62, -99, function(self) chosen = self.key; clicked() end, "lite", 11))
  end
  function tabs.filter(order) -- the people on the chosen list; also paints the buttons
    local here = GetRealZoneText()
    local list = { { key = "near", zone = here, label = "Near me" } }
    for _, c in ipairs(CITIES[UnitFactionGroup("player")] or {}) do
      if c[1] == here then list[1].label = c[2] else list[#list + 1] = { key = c[1], zone = c[1], label = c[2] } end
    end
    list[#list + 1] = { key = "other", label = "Other" }
    local by, of = {}, {}
    for _, t in ipairs(list) do
      by[t.key] = {}
      if t.zone then of[t.zone] = t.key end
    end
    for _, ad in ipairs(order) do -- not knowing where they are doesn't make them local
      table.insert(by[of[ns.zoneOf(ad) or ""] or "other"], ad)
    end
    if not by[chosen] then chosen = "near" end
    local w = math.floor((420 - (#list - 1) * 4) / #list)
    for i, b in ipairs(buttons) do
      local t = list[i]
      b:SetShown(t ~= nil)
      if t then
        b.key = t.key
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 62 + (i - 1) * (w + 4), -99)
        b:SetText((t.key == chosen and "> " or "") .. t.label .. " " .. #by[t.key])
      end
    end
    return by[chosen]
  end
  return tabs
end
function ns.foundNote(name, at) -- say where a looked-up person went, so they don't just vanish
  if at == nil then return end
  name = short(name)
  if not at then return name .. " is offline, so they're off the list." end
  for _, c in ipairs(CITIES[UnitFactionGroup("player")] or {}) do
    if c[1] == at then return "Found " .. name .. " in " .. c[2] .. ". Moved to that list." end
  end
  return name .. " is in " .. at .. ", so they're under Other."
end
