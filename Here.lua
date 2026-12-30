-- Is that seller still around? A quiet /who. The game only allows one when I click something,
-- so everything here is called from a click and nothing runs on a timer.
local _, ns = ...
local GAP, FRESH = 5, 45 -- the server wants a few seconds between searches; an answer this new is still good
local job, blocked, muted = nil, false, {}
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
  if blocked or InCombatLockdown() or not (C_FriendList and C_FriendList.SendWho) then return false end
  if ns.searching and ns.searching() then return false end
  if ns.checkedAt and GetTime() - ns.checkedAt < GAP then return false end
  if ns.searchAge and ns.searchAge() < GAP then return false end
  local mine = { key = key, done = { done } }
  job, ns.checkedAt = mine, GetTime()
  for _, frame in ipairs({ GetFramesRegisteredForEvent("WHO_LIST_UPDATE") }) do
    if frame ~= ear and frame ~= ns.win then frame:UnregisterEvent("WHO_LIST_UPDATE"); muted[frame] = true end
  end
  C_FriendList.SetWhoToUi(true)
  C_FriendList.SendWho(query)
  C_Timer.After(3, function() if job == mine then finish(false) end end)
  return true
end

ear:RegisterEvent("WHO_LIST_UPDATE")
pcall(ear.RegisterEvent, ear, "ADDON_ACTION_BLOCKED")
ear:SetScript("OnEvent", function(_, event, addon, what)
  if event == "WHO_LIST_UPDATE" then finish(true)
  elseif addon == "EarLicker" and tostring(what):find("SendWho", 1, true) then
    blocked = true -- the game won't have it: stop asking, and whisper as before
    finish(false)
  end
end)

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
