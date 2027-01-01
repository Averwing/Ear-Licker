-- Holidays: Waypoint and his dungeon friends dress up and wish you well, then change back by themselves when it's over
local _, ns = ...

-- in the order they are drawn in Textures/Holiday.tga: Waypoint on the first row, then hats, neckwear and tilted hats
local DAYS = {
  { id = "newyear", names = "new year, new years", hello = "Happy New Year", lines = {
    "Happy New Year, %s! Where to first?", "New year, new places, %s!", "Cheers, %s! Here's to new roads." } },
  { id = "lunar", names = "chinese, chinese new year, lunar", hello = "Happy Chinese New Year", lines = {
    "Happy Chinese New Year, %s!", "Happy Year of the %z, %s!", "Luck and fortune to you, %s!" } },
  { id = "love", names = "valentine, valentines", hello = "Happy Valentine's Day", lines = {
    "Happy Valentine's Day, %s!", "You're my favourite traveller, %s!", "Love is in the air, %s!" } },
  { id = "easter", names = "easter, bunny", hello = "Happy Easter", lines = {
    "Happy Easter, %s! Hop to it!", "I found some eggs, %s! Where to?", "Some bunny's glad to see you, %s!" } },
  { id = "summer", names = "summer, midsummer", hello = "Happy Midsummer", lines = {
    "Happy Midsummer, %s!", "Sun's out, %s! Cold water?", "Too hot to walk, %s. Portal?" } },
  { id = "harvest", names = "thanksgiving, harvest", hello = "Happy Thanksgiving", lines = {
    "Happy Thanksgiving, %s!", "I'm thankful for you, %s!", "Save me some pie, %s!" } },
  { id = "hallow", names = "halloween, hallow", hello = "Happy Halloween", lines = {
    "Happy Halloween, %s!", "Trick or treat, %s?", "Boo! Did I scare you, %s?" } },
  { id = "winter", names = "christmas, xmas", hello = "Merry Christmas", lines = {
    "Merry Christmas, %s!", "Ho ho ho, %s! Where to?", "Bundle up, %s! It's cold out." } },
}
local ANIMALS = { [0] = "Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Pig" }
-- Chinese New Year follows the moon: month and day for each year
local LUNAR = { [2027] = { 2, 6 }, [2028] = { 1, 26 }, [2029] = { 2, 13 }, [2030] = { 2, 3 }, [2031] = { 1, 23 }, [2032] = { 2, 11 },
  [2033] = { 1, 31 }, [2034] = { 2, 19 }, [2035] = { 2, 8 }, [2036] = { 1, 28 }, [2037] = { 2, 15 }, [2038] = { 2, 4 },
  [2039] = { 1, 24 }, [2040] = { 2, 12 } }

local function day(y, m, d) -- a running day number, worked out from the calendar alone so clock changes can't shift it
  if m <= 2 then y, m = y - 1, m + 12 end
  return 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + math.floor((153 * m - 457) / 5) + d
end
local function easter(y) -- the Sunday, by the usual church sum
  local a, b, c = y % 19, math.floor(y / 100), y % 100
  local h = (19 * a + b - math.floor(b / 4) - math.floor((b - math.floor((b + 8) / 25) + 1) / 3) + 15) % 30
  local l = (32 + 2 * (b % 4) + 2 * math.floor(c / 4) - h - c % 4) % 7
  local n = h + l - 7 * math.floor((a + 11 * h + 22 * l) / 451) + 114
  return day(y, math.floor(n / 31), n % 31 + 1)
end
local function weekday(y, m, want, n) -- the n-th such day of a month (1 = Sunday)
  local first = (day(y, m, 1) + 2) % 7 + 1
  return day(y, m, 1 + (want - first) % 7 + (n - 1) * 7)
end
local function find(t) -- which holiday is on, by the computer's own calendar
  local y, md, now = t.year, t.month * 100 + t.day, day(t.year, t.month, t.day)
  local function around(middle, before, after) return now >= middle - before and now <= middle + after end
  if md >= 1231 or md <= 102 then return 1 end
  if LUNAR[y] and around(day(y, LUNAR[y][1], LUNAR[y][2]), 1, 7) then return 2 end
  if md >= 211 and md <= 215 then return 3 end
  if around(easter(y), 6, 1) then return 4 end
  if md >= 621 and md <= 705 then return 5 end
  if around(weekday(y, 10, 2, 2), 2, 0) or around(weekday(y, 11, 5, 4), 3, 3) then return 6 end -- Canada, then the United States
  if md >= 1018 and md <= 1101 then return 7 end
  if md >= 1215 then return 8 end
end
ns.findHoliday = find

local preview, current -- preview: tried on with "/earlicker holiday"
-- the holiday that's on now: its greeting and Waypoint's lines. Nothing on an ordinary day
function ns.holiday() return current and DAYS[current] end
function ns.holidayLine(name)
  local lines = DAYS[current].lines
  local animal = ANIMALS[(tonumber(date("%Y")) - 4) % 12]
  return (lines[math.random(#lines)]:gsub("%%z", animal):gsub("%%s", function() return name end))
end

-- where the hat and the neckwear go: across, down and size, on a picture 100 wide. false = nowhere for a scarf
local HAT, NECK = { 50, 27, 0.8 }, { 50, 68, 0.8 }
local FIT = {
  banner = { { 50, 13, 0.62 } }, wailing = { { 50, 27, 0.72 }, { 50, 62, 0.72 } }, deadmines = { { 50, 12, 0.62 } },
  blackfathom = { { 50, 31, 0.72 }, { 50, 68, 0.75 } }, gnomeregan = { { 50, 25, 0.8 }, { 50, 64, 0.8 } },
  kraul = { { 50, 28, 0.75 } }, scarlet = { { 50, 14, 0.75 } }, uldaman = { { 50, 20, 0.8 }, { 50, 65, 0.8 } },
  farrak = { { 48, 51, 0.72 }, false }, maraudon = { { 28, 54, 0.5 }, { 28, 83, 0.5 } }, depths = { { 50, 14, 0.7 } },
  scholo = { { 50, 11, 0.62 } }, stratholme = { { 50, 18, 0.8 }, { 50, 68, 0.85 } }, molten = { { 50, 28, 0.75 }, false },
  ruins = { { 50, 26, 0.7 }, { 50, 55, 0.72 } }, ahnqiraj = { { 50, 25, 0.8 }, false }, naxx = { { 50, 41, 0.8 }, false },
  thanes = { { 50, 13, 0.7 }, false }, lordaeron = { { 50, 13, 0.62 } }, excavation = { { 50, 13, 0.68 }, { 50, 73, 0.8 } },
  dalaran = { { 50, 28, 0.95 } }, drowned = { { 50, 20, 0.8 }, false }, krolok = { { 50, 29, 0.95 } }, alcaz = { { 50, 27, 0.62 }, false },
  shaper = { { 46, 24, 0.8 }, { 46, 67, 0.72 } },
  Enchant = { { 50, 20, 0.84 }, false }, Rogue = { { 53, 26, 0.84, 3 }, false }, -- Waypoint at his other jobs
}
local worn = {} -- every mascot picture on screen, by texture
local function cell(t, row) -- one costume piece out of the picture: 8 across, 4 down
  t:SetTexCoord((current - 1) / 8, current / 8, row / 4, (row + 1) / 4)
end
local function place(t, pet, fit, row)
  if not fit then t:Hide() return end
  local size = pet:GetWidth()
  local unit = size * 1.1625 / 128 -- one hundredth of the drawing
  t:SetSize(size * fit[3], size * fit[3])
  t:ClearAllPoints()
  -- a hat's brim is 20 under the middle of its picture
  t:SetPoint("CENTER", pet, "CENTER", (fit[1] - 50) * unit, (50 - fit[2] + (row == 2 and 0 or 20 * fit[3])) * unit)
  cell(t, row)
  t:Show()
end
local function paint(pet)
  local w = worn[pet]
  local key = w.key
  local waypoint = key == "cave"
  if waypoint and current then
    ns.map(pet, "Holiday")
    cell(pet, 0)
  elseif waypoint then
    ns.map(pet, "Mascots")
    pet:SetTexCoord(0, 0.125, 0, 0.125)
  end
  if not current or not key or waypoint then
    if w.hat then w.hat:Hide(); w.neck:Hide() end
    return
  end
  if not w.hat then
    w.neck = ns.map(pet:GetParent():CreateTexture(nil, "OVERLAY", nil, 1), "Holiday")
    w.hat = ns.map(pet:GetParent():CreateTexture(nil, "OVERLAY", nil, 2), "Holiday")
  end
  local fit = FIT[key] or {}
  local neck = fit[2]
  if neck == nil then neck = NECK end
  local hat = fit[1] or HAT
  place(w.neck, pet, neck, 2)
  place(w.hat, pet, hat, hat[4] or 1)
end
-- dress a mascot picture for today. Call it once the picture has its size. No key: nobody is showing
function ns.outfit(pet, key)
  worn[pet] = worn[pet] or {}
  worn[pet].key = key
  paint(pet)
end

local function check()
  local now = preview or find(date("*t"))
  if now == current then return end
  current = now
  for pet in pairs(worn) do paint(pet) end
end
check()
C_Timer.NewTicker(30, check) -- so they change at midnight, even in the middle of a game

-- "/earlicker holiday halloween" tries a costume on, "/earlicker holiday" the next one, "/earlicker holiday off" goes back to today
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  local rest = SlashCmdList.EARLICKER
  SlashCmdList.EARLICKER = function(text)
    local want = (text or ""):lower():match("^%s*holiday%s*(.-)%s*$")
    if not want then return rest(text) end
    local function out(t) print("|cffffb84dEar Licker:|r " .. t) end
    want = want:gsub("'", "")
    if want == "off" then
      preview = nil
      check()
      return out("Waypoint is back to today's outfit.")
    end
    local pick = want == "" and (preview or 0) % #DAYS + 1 or nil
    for i, d in ipairs(DAYS) do
      for name in d.names:gmatch("[^,]+") do if strtrim(name) == want then pick = i end end
    end
    if not pick then return out("try new year, chinese new year, valentines, easter, summer, thanksgiving, halloween, christmas or off.") end
    preview = pick
    check()
    out("trying on: " .. DAYS[pick].hello .. "! Type /earlicker holiday for the next one, or /earlicker holiday off to stop.")
  end
end)
