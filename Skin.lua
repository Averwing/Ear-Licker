-- The look: one place for artwork, fonts, frames and buttons
local _, ns = ...
local PATH = "Interface\\AddOns\\EarLicker\\Textures\\"
-- name = x, y, width, height in the picture file (1024 x 1024), then size on screen
local R = {
  Book = { 0, 0, 1024, 692, 1036, 700 },
  Frame = { 0, 0, 1024, 767, 940, 704 },
  bag = { 462, 729, 64, 64, 32, 32 },
  bar = { 74, 825, 80, 28, 40, 14 },
  box = { 742, 353, 160, 120, 80, 60 },
  btn = { 322, 505, 200, 96, 100, 48 },
  btn_p = { 816, 862, 200, 96, 100, 48 },
  check_off = { 594, 729, 60, 60, 30, 30 },
  check_on = { 530, 729, 60, 60, 30, 30 },
  coin_g = { 922, 729, 40, 40, 20, 20 },
  coin_s = { 966, 729, 40, 40, 20, 20 },
  input = { 246, 729, 120, 88, 60, 44 },
  key = { 206, 2, 252, 347, 144, 198 },
  lite = { 526, 505, 200, 96, 100, 48 },
  lite_on = { 730, 505, 200, 96, 100, 48 },
  med_food = { 154, 353, 148, 148, 74, 74 },
  med_port = { 306, 353, 148, 148, 74, 74 },
  med_ring = { 741, 2, 164, 164, 82, 82 },
  med_summon = { 458, 353, 148, 148, 74, 74 },
  med_water = { 2, 353, 148, 148, 74, 74 },
  mini = { 610, 353, 128, 128, 64, 64 },
  mk_bg = { 818, 729, 48, 48, 24, 24 },
  mk_city = { 658, 729, 52, 52, 26, 26 },
  mk_dungeon = { 714, 729, 48, 48, 24, 24 },
  mk_fly = { 870, 729, 48, 48, 24, 24 },
  mk_raid = { 766, 729, 48, 48, 24, 24 },
  mk_sel = { 370, 729, 88, 88, 44, 44 },
  offer_on = { 2, 629, 200, 96, 100, 48 },
  panel = { 462, 2, 275, 200, 220, 160 },
  rib_off = { 162, 505, 156, 120, 78, 60 },
  rib_on = { 2, 505, 156, 120, 78, 60 },
  rib_p_off = { 2, 862, 156, 120, 78, 60 },
  rib_p_on = { 164, 862, 156, 120, 78, 60 },
  sheet = { 2, 2, 200, 200, 200, 200 },
  sq_food = { 398, 629, 92, 92, 46, 46 },
  sq_port = { 206, 629, 92, 92, 46, 46 },
  sq_star = { 494, 629, 92, 92, 46, 46 },
  sq_water = { 302, 629, 92, 92, 46, 46 },
  star_off = { 38, 825, 32, 32, 16, 16 },
  star_on = { 2, 825, 32, 32, 16, 16 },
  tab_off = { 2, 729, 240, 92, 120, 46 },
  tab_on = { 590, 629, 240, 92, 120, 46 },
  tab_p_off = { 326, 862, 240, 92, 120, 46 },
  tab_p_on = { 572, 862, 240, 92, 120, 46 },
}
local function smooth(t)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
  return t
end
function ns.art(t, key)
  local r = R[key]
  t:SetTexture(PATH .. ((key == "Book" or key == "Frame") and key or "Atlas"))
  t:SetTexCoord(r[1] / 1024, (r[1] + r[3]) / 1024, r[2] / 1024, (r[2] + r[4]) / 1024)
  return smooth(t)
end
function ns.put(parent, key, layer, w, h)
  local t = ns.art(parent:CreateTexture(nil, layer or "ARTWORK"), key)
  t:SetSize(w or R[key][5], h or w or R[key][6])
  return t
end
function ns.map(t, file) t:SetTexture(PATH .. file); return smooth(t) end
-- a picture inside a line of text
function ns.icon(key, size)
  local r = R[key]
  return ("|T%sAtlas:%d:%d:0:0:1024:1024:%d:%d:%d:%d|t"):format(PATH, size, size, r[1], r[1] + r[3], r[2], r[2] + r[4])
end

-- a frame drawn from nine pieces, so corners keep their shape at any size
function ns.nine(f, key, cap, layer)
  local p = {}
  for row = 1, 3 do for col = 1, 3 do
    local t = smooth(f:CreateTexture(nil, layer or "BACKGROUND"))
    t:SetTexture(PATH .. "Atlas")
    local l = col == 1 and { "LEFT", 0 } or col == 2 and { "LEFT", cap } or { "RIGHT", -cap }
    local r = col == 1 and { "LEFT", cap } or col == 2 and { "RIGHT", -cap } or { "RIGHT", 0 }
    local a = row == 1 and { "TOP", 0 } or row == 2 and { "TOP", -cap } or { "BOTTOM", cap }
    local b = row == 1 and { "TOP", -cap } or row == 2 and { "BOTTOM", cap } or { "BOTTOM", 0 }
    t:SetPoint("TOPLEFT", f, a[1] .. l[1], l[2], a[2])
    t:SetPoint("BOTTOMRIGHT", f, b[1] .. r[1], r[2], b[2])
    p[#p + 1] = t
  end end
  local skin = { pieces = p }
  function skin:Set(k, side) -- side = a hanging tab turned to stick out to the right
    local q = R[k]
    local c = cap * q[3] / q[5]
    local xs, ys = { q[1], q[1] + c, q[1] + q[3] - c, q[1] + q[3] }, { q[2], q[2] + c, q[2] + q[4] - c, q[2] + q[4] }
    for i, t in ipairs(p) do
      local col, row = (i - 1) % 3 + 1, math.floor((i - 1) / 3) + 1
      local top, bottom = ys[row], ys[row + 1]
      if side then
        col = math.max(col, 2)
        if row == 1 then top, bottom = ys[4], ys[3] end
      end
      t:SetTexCoord(xs[col] / 1024, xs[col + 1] / 1024, top / 1024, bottom / 1024)
    end
  end
  skin:Set(key)
  f.skin = skin
  return skin
end

ns.INK, ns.RED, ns.GOLD, ns.CREAM, ns.BROWN = { 0.17, 0.09, 0.03 }, { 0.45, 0.07, 0.05 }, { 1, 0.86, 0.5 }, { 1, 0.95, 0.79 }, { 0.32, 0.19, 0.07 }
local HEAD = "Interface\\AddOns\\EarLicker\\Fonts\\Heading.ttf"
function ns.setFont(f, size, heading, flags)
  if not (heading and f:SetFont(HEAD, size, flags or "")) then f:SetFont(STANDARD_TEXT_FONT, size, flags or "") end
end
function ns.text(parent, size, color, heading, flags)
  local f = parent:CreateFontString(nil, "OVERLAY")
  ns.setFont(f, size, heading, flags)
  f:SetTextColor(color[1], color[2], color[3])
  f:SetJustifyH("LEFT")
  if color == ns.GOLD or color == ns.CREAM then f:SetShadowColor(0, 0, 0, 1); f:SetShadowOffset(1, -1) end
  return f
end
local fonts = {}
function ns.font(size, color, gray)
  local id = size .. ":" .. color[1] .. (gray and "g" or "")
  if not fonts[id] then
    local o = CreateFont("EarLickerFont" .. size .. "x" .. math.floor(color[1] * 100) .. (gray and "g" or ""))
    ns.setFont(o, size)
    local m = gray and 0.6 or 1
    o:SetTextColor(color[1] * m, color[2] * m, color[3] * m)
    if color[1] > 0.9 then o:SetShadowColor(0, 0, 0, 1); o:SetShadowOffset(1, -1) end
    fonts[id] = o
  end
  return fonts[id]
end

-- kind: "btn" (red and gold) or "lite" (parchment); on = the look while chosen
function ns.dress(b, kind, size, on)
  local color = (kind == "btn" or kind == "btn_p") and ns.GOLD or ns.INK
  b.off, b.on = kind, on or "lite_on"
  ns.nine(b, kind, 8)
  b:SetNormalFontObject(ns.font(size, color))
  b:SetHighlightFontObject(ns.font(size, color))
  b:SetDisabledFontObject(ns.font(size, color, true))
  local h = b:CreateTexture(nil, "HIGHLIGHT")
  h:SetPoint("TOPLEFT", 4, -4); h:SetPoint("BOTTOMRIGHT", -4, 4)
  h:SetColorTexture(1, 0.9, 0.6, 0.18)
end
function ns.whoClick(b) -- a button whose click may look someone up: Here.lua's secure cover goes over it
  b:HookScript("OnEnter", function(self) if ns.coverOver then ns.coverOver(self) end end)
  return b
end
function ns.button(parent, text, w, h, x, y, onClick, kind, size, on)
  local b = CreateFrame("Button", nil, parent)
  ns.dress(b, kind or "btn", size or 12, on)
  b:SetSize(w, h)
  b:SetPoint("TOPLEFT", x, y)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end
-- the art drained of colour and tinted: brass gold for lockpicking, or the colour given (ratings are green)
function ns.tint(t, r, g, b)
  if t.SetDesaturated then t:SetDesaturated(true) end
  t:SetVertexColor(r or 1, g or 0.76, b or 0.22)
end
function ns.brass(b, r, g, bl) for _, t in ipairs(b.skin.pieces) do ns.tint(t, r, g, bl) end end
function ns.choose(b, on) b.skin:Set(on and b.on or b.off) end

-- a box to tick, with a line of explanation
function ns.check(parent, title, note, x, y, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(520, 40)
  b:SetPoint("TOPLEFT", x, y)
  b.box = ns.put(b, "check_on")
  b.box:SetPoint("LEFT")
  local t = ns.text(b, 17, ns.CREAM); t:SetPoint("TOPLEFT", 40, -1); t:SetText(title)
  local n = ns.text(b, 13, { 0.85, 0.75, 0.56 }); n:SetPoint("TOPLEFT", 40, -22); n:SetText(note)
  b:SetScript("OnClick", onClick)
  function b:Tick(on) ns.art(self.box, on and "check_on" or "check_off") end
  return b
end
