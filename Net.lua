local _, ns = ...
-- Finding other Ear Licker users on any layer. Everyone sits in one hidden chat channel, which is used only to see
-- who is there. Someone looking then whispers them "are you open?", and open mages and warlocks whisper back.
-- (Addon messages sent straight into a channel don't reliably arrive on Forever, so whispers carry everything.)
local CHANNEL, PREFIX = "EarLickerNet", "EarLickerNet"
local AGAIN, BATCH = 300, 20 -- seconds before asking the same player again, and how many to ask at once
C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)

local members, asked, answered, queue, gathering = {}, {}, {}, {}, {}
local listedAt, sellers, curious = -600, {}, {} -- curious: who asked me lately, free or not

local function secret(v) return issecretvalue and issecretvalue(v) end
local function short(name) return Ambiguate(name, "none") end
local function locked()
  return InCombatLockdown() or IsInInstance() or (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
end
local function channelId() return (GetChannelName(CHANNEL)) or 0 end

local function hide()
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    local frame = _G["ChatFrame" .. i]
    if frame then
      if ChatFrame_RemoveChannel then ChatFrame_RemoveChannel(frame, CHANNEL)
      elseif frame.RemoveChannel then frame:RemoveChannel(CHANNEL)
      elseif RemoveChatWindowChannel then RemoveChatWindowChannel(i, CHANNEL) end
    end
  end
end
local function join()
  if channelId() == 0 then JoinTemporaryChannel(CHANNEL) end
  hide()
end

-- keep the channel's comings and goings out of chat. Newer clients keep this function in ChatFrameUtil
local addFilter = ChatFrame_AddMessageEventFilter or ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or function() end
local function ours(_, _, ...)
  local base = select(9, ...)
  return not secret(base) and base == CHANNEL
end
for _, event in ipairs({ "CHAT_MSG_CHANNEL_LIST", "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE",
  "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER" }) do
  addFilter(event, ours)
end
-- someone who logged off since the list was read: no "No player named ..." for them
addFilter("CHAT_MSG_SYSTEM", function(_, _, text)
  if secret(text) or not ERR_CHAT_PLAYER_NOT_FOUND_S then return false end
  for name, at in pairs(asked) do
    if GetTime() - at < 60 and text == ERR_CHAT_PLAYER_NOT_FOUND_S:format(name) then
      members[name] = nil
      return true
    end
  end
  return false
end)

local function listMembers()
  if GetTime() - listedAt < 60 then return end
  if channelId() == 0 then join() return end
  listedAt = GetTime()
  wipe(gathering)
  ListChannelByName(CHANNEL)
  C_Timer.After(3, function() -- a long list arrives in pieces, so wait for all of them
    if next(gathering) then
      wipe(members)
      for name in pairs(gathering) do members[name] = true end
    end
  end)
end

function ns.netMembers() listMembers() return members end -- everyone with the add-on, for Enchant.lua

local function askAround()
  if locked() or #queue > 0 then return end
  listMembers()
  local me, n = UnitName("player"), 0
  for name in pairs(members) do
    if n >= BATCH then break end
    if name ~= me and GetTime() - (asked[name] or -AGAIN) >= AGAIN then
      asked[name] = GetTime()
      queue[#queue + 1] = { to = name, text = "?" }
      n = n + 1
    end
  end
end

-- what I answer: only a mage or warlock who is taking requests and free
local function myAnswer()
  local _, class = UnitClass("player")
  if class ~= "MAGE" and class ~= "WARLOCK" then return end
  if not (ns.free and ns.free()) then return end
  return table.concat({ "O", class, UnitLevel("player"), GetRealZoneText() or "" }, "|")
end

function ns.netTell() -- my summon shop changed: tell those who were looking in the last few minutes
  local n, answer = 0, myAnswer()
  for name, c in pairs(curious) do
    if GetTime() - c.at > 420 then curious[name] = nil
    elseif n < BATCH then
      n = n + 1
      for i = #queue, 1, -1 do -- an older note still waiting to go out is out of date
        if queue[i].to == c.to and queue[i].text:sub(1, 2) == "M|" then table.remove(queue, i) end
      end
      if answer then queue[#queue + 1] = { to = c.to, text = answer } end
      queue[#queue + 1] = { to = c.to, text = ns.summonNote() }
    end
  end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("CHAT_MSG_CHANNEL_LIST")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    C_Timer.After(25, join) -- after the game's own channels, so General and Trade keep their numbers
  elseif event == "CHAT_MSG_CHANNEL_LIST" then
    local text, base = (...), select(9, ...)
    if secret(text) or secret(base) or base ~= CHANNEL then return end
    for entry in text:gmatch("[^,]+") do
      local name = entry:gsub("^[%s%*@#]+", ""):gsub("%s+$", "")
      if name ~= "" then gathering[short(name)] = true end
    end
  else
    local prefix, text, dist, sender = ...
    if secret(prefix) or secret(text) or secret(sender) or prefix ~= PREFIX or dist ~= "WHISPER" then return end
    local from = short(sender)
    if from == UnitName("player") then return end
    if text == "?" then
      curious[from] = { at = GetTime(), to = sender }
      local answer = myAnswer()
      if answer and GetTime() - (answered[from] or -60) >= 30 then
        answered[from] = GetTime()
        queue[#queue + 1] = { to = sender, text = answer }
        if ns.shopNote then queue[#queue + 1] = { to = sender, text = ns.shopNote() } end -- what I sell and my prices
        if ns.summonOpen and ns.summonOpen() then queue[#queue + 1] = { to = sender, text = ns.summonNote() } end
      end
      return
    end
    if text:match("^S|[%d=;]*$") and sellers[from] then
      if ns.netShop then ns.netShop(sender, text) end
      return
    end
    local price, size, place = text:match("^M|(%d+)|(%d)|([^|]+)$")
    if price then
      price = tonumber(price)
      if sellers[from] and price <= 9999 and #place <= 60 and not place:find("[^%w\128-\255 ',:%-]") and ns.netSummon then
        ns.netSummon(sender, price, tonumber(size), place)
      end
      return
    end
    local class, level, zone = text:match("^O|(%u+)|(%d+)|([^|]*)$")
    level = tonumber(level)
    if (class == "MAGE" or class == "WARLOCK") and level and level >= 1 and level <= 90 and #zone <= 60 and ns.netSeller then
      sellers[from] = { at = GetTime(), class = class, level = level, zone = zone }
      ns.netSeller(sender, class, level, zone)
    end
  end
end)

C_Timer.NewTicker(1.5, function() -- one message at a time, so the game doesn't throttle us
  if locked() then return end
  local m = table.remove(queue, 1)
  if m then C_ChatInfo.SendAddonMessage(PREFIX, m.text, "WHISPER", m.to) end
end)
C_Timer.NewTicker(5, function()
  if ns.looking and ns.looking() then askAround() end
end)

-- "/earlicker layers" shows what it can see, for testing
local rest = SlashCmdList.EARLICKER
SlashCmdList.EARLICKER = function(text)
  if (text or ""):lower():match("^%s*layers%s*$") then
    listedAt = -600
    listMembers()
    wipe(asked)
    print("|cffffb84dEar Licker:|r looking on every layer...")
    C_Timer.After(4, askAround)
    C_Timer.After(15, function()
      local others, open = 0, {}
      for name in pairs(members) do
        if name ~= UnitName("player") then others = others + 1 end
      end
      for name, s in pairs(sellers) do
        if GetTime() - s.at < 600 then open[#open + 1] = name .. " (level " .. s.level .. ", " .. s.zone .. ")" end
      end
      print("|cffffb84dEar Licker:|r channel " .. (channelId() > 0 and "joined" or "not joined") .. ", " .. others
        .. " other users seen. Open sellers: " .. (#open > 0 and table.concat(open, ", ") or "none") .. ".")
    end)
    return
  end
  return rest(text)
end
