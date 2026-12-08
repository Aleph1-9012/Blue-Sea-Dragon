-- SEA: the Blue Sea Dragon's own world, as the composer's marks. Each is drawn
-- live on a canvas, in an 18-point box scaled to its size, in the theme's
-- ink ramp (`zeron.ink.t0`, palest, to `t6`) and its peach; never the
-- painting itself.
--
--   Sting        The access mode: a stinging capsule it took from its prey.
--                Supervised, lidded, its thread coiled; edits, the lid open,
--                the thread part out; full access, fired all the way out,
--                barbed, in peach. A change whips the thread; the pointer
--                holds it out.
--   Velella      Where it works: the by-the-wind sailor it drifts among. It
--                rocks under the pointer.
--   ManOWar      Dictation: the man o' war stood up as the microphone, its
--                float the head, its tentacles the cradle and the stand.
--                Listening, its crest ripples with the voice and the float
--                fills.
--   Wind         Fast mode: three wavy streaks, running while it's on.
--   Rhinophores  Plan mode: the two feelers on its head, raised when on.
--   Porpita      Starred: the blue button, inked and reaching when starred.
--   Eggs         What is left of the plan: its egg string, wet ink for
--                what's left, dried pale for what's used; the outer turn
--                the week (seven eggs), the inner the session (five).
--
-- At rest they hold still. They move only while something is happening to
-- them (the pointer on them, listening, a change), and never with motion
-- reduced.

local Art = require("./art")
local FadeText = require("@ds/fade_text")
local Tooltip = require("@ds/tooltip")
local motion = require("@ds/motion")
local Ink = require("./ink")

local M = {}

local TAU = math.pi * 2

-- Colours ------------------------------------------------------------------

-- A token's colour now, as #rrggbb.
local function hex(name: string, fallback: string): string
	local v = ui.theme.get(name)
	local s = if v ~= nil then tostring(v) else ""
	if string.sub(s, 1, 1) == "#" and #s >= 7 then
		return string.sub(s, 1, 7)
	end
	return fallback
end

local function channels(h: string): (number, number, number)
	return tonumber(string.sub(h, 2, 3), 16) or 0, tonumber(string.sub(h, 4, 5), 16) or 0, tonumber(string.sub(h, 6, 7), 16) or 0
end

-- Two colours mixed, `k` of the way from `a` to `b`.
function M.mix(a: string, b: string, k: number): string
	local t = math.clamp(k, 0, 1)
	local ar, ag, ab = channels(a)
	local br, bg, bb = channels(b)
	return string.format(
		"#%02x%02x%02x",
		math.floor(ar + (br - ar) * t + 0.5),
		math.floor(ag + (bg - ag) * t + 0.5),
		math.floor(ab + (bb - ab) * t + 0.5)
	)
end
local mix = M.mix

function M.at(h: string, a: number): string
	return h .. string.format("%02x", math.clamp(math.floor(a * 255 + 0.5), 0, 255))
end
local at = M.at

export type Palette = {
	t0: string,
	t1: string,
	t2: string,
	t3: string,
	t4: string,
	t5: string,
	t6: string,
	peach: string,
	danger: string,
	text3: string,
	dim: string,
}

-- The ramp, the warm notes and the text's greys, read once a draw (and
-- followed as the theme changes).
function M.palette(): Palette
	local _ = ui.theme.current:get()
	return {
		t0 = hex("zeron.ink.t0", "#e8eff9"),
		t1 = hex("zeron.ink.t1", "#cddef5"),
		t2 = hex("zeron.ink.t2", "#96bcef"),
		t3 = hex("zeron.ink.t3", "#7fa8f0"),
		t4 = hex("zeron.ink.t4", "#5b8de8"),
		t5 = hex("zeron.ink.t5", "#4e84e2"),
		t6 = hex("zeron.ink.t6", "#3d6fe0"),
		peach = hex("zeron.ink.peach", "#f4b880"),
		danger = hex("danger", "#f6927a"),
		text3 = hex("text.tertiary", "#6e6e6e"),
		dim = hex("text.disabled", "#4a4a4a"),
	}
end

-- Drawing in the 18-point box ------------------------------------------------

-- A box `size` points across, centred on (cx, cy): where its points land,
-- and `w`, how its strokes thin a little as it grows (a large mark stays a
-- drawing).
type Pen = { c: any, x0: number, y0: number, k: number }

local function pen(c: any, cx: number, cy: number, size: number): (Pen, number)
	local k = size / 18
	return { c = c, x0 = cx - size / 2, y0 = cy - size / 2, k = k }, k ^ -0.3
end

-- A path through the box's points (x, y, x, y, …).
local function path_of(p: Pen, pts: { number }, closed: boolean?): any
	local k, ox, oy = p.k, p.x0, p.y0
	local path = ui.path():move(ox + pts[1] * k, oy + pts[2] * k)
	for i = 3, #pts - 1, 2 do
		path = path:line(ox + pts[i] * k, oy + pts[i + 1] * k)
	end
	if closed then
		path = path:close()
	end
	return path
end

local ROUND = { cap = "round", join = "round" }

-- Nothing finer than these, in points: a stroke under about a pixel and a
-- half, or a dot under a pixel and a half across, smears rather than reads
-- as ink at the window's scale.
local LINE_MIN, DOT_MIN = 1.1, 0.6

-- A stroke's width in points: `width` box units, never under LINE_MIN.
local function line_w(p: Pen, width: number): number
	return math.max(width * p.k, LINE_MIN)
end

local function draw_line(p: Pen, pts: { number }, colour: string, width: number, a: number?)
	p.c:stroke(path_of(p, pts), at(colour, a or 1), line_w(p, width), ROUND)
end

local function seg(p: Pen, x0: number, y0: number, x1: number, y1: number, colour: string, width: number, a: number?)
	draw_line(p, { x0, y0, x1, y1 }, colour, width, a)
end

-- A quadratic bend from (x0, y0) to (x1, y1), pulled toward (cx, cy).
local function bend(p: Pen, x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, colour: string, width: number)
	local k, ox, oy = p.k, p.x0, p.y0
	local path = ui.path():move(ox + x0 * k, oy + y0 * k):quad(ox + cx * k, oy + cy * k, ox + x1 * k, oy + y1 * k)
	p.c:stroke(path, at(colour, 1), line_w(p, width), ROUND)
end

-- A round blot, `r` box units.
local function blot(p: Pen, x: number, y: number, r: number, colour: string, a: number?)
	local k = p.k
	local bx, by, br = p.x0 + x * k, p.y0 + y * k, math.max(r * k, DOT_MIN)
	p.c:fill(ui.path():move(bx + br, by):arc(bx, by, br, 0, 360), at(colour, a or 1))
end

-- Round blots at (x, y, r) box units, added to `path` (one fill for many:
-- where they overlap they never stack).
local function dots_into(p: Pen, path: any, x: number, y: number, r: number): any
	local k = p.k
	local bx, by, br = p.x0 + x * k, p.y0 + y * k, math.max(r * k, DOT_MIN)
	return path:move(bx + br, by):arc(bx, by, br, 0, 360)
end

-- Points round an ellipse at (cx, cy), radii (rx, ry), turned by `rot`,
-- from angle a0 to a1 (radians, clockwise on screen), in `n` steps, added
-- to `out`.
local function oval(cx: number, cy: number, rx: number, ry: number, rot: number, a0: number, a1: number, n: number, out: { number }): { number }
	local cr, sr = math.cos(rot), math.sin(rot)
	for i = 0, n do
		local a = a0 + (a1 - a0) * i / n
		local x, y = math.cos(a) * rx, math.sin(a) * ry
		table.insert(out, cx + x * cr - y * sr)
		table.insert(out, cy + x * sr + y * cr)
	end
	return out
end

-- A quadratic's points, added to `out` (its first left out with `skip`).
local function quad_pts(x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, n: number, out: { number }, skip: boolean?): { number }
	for i = if skip then 1 else 0, n do
		local s = i / n
		local u = 1 - s
		table.insert(out, u * u * x0 + 2 * u * s * cx + s * s * x1)
		table.insert(out, u * u * y0 + 2 * u * s * cy + s * s * y1)
	end
	return out
end

-- The marks ------------------------------------------------------------------

-- The sting: `level` 0 (supervised), 1 (edits) or 2 (full access); `whip`
-- (0 to 1) throws the thread further and curls it.
function M.draw_sting(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, level: number, whip: number)
	local p, w = pen(c, cx, cy, size)
	local lean = 0.5 + math.sin(t * 1.4) * 0.04
	local ccx, ccy, rx, ry = 7, 11.8, 2.9, 4.7
	local ax, ay = math.sin(lean), -math.cos(lean)
	-- A point along the capsule's axis (`s`, toward its mouth) and across it.
	local function along(s: number, q: number): (number, number)
		return ccx + ax * s - ay * q, ccy + ay * s + ax * q
	end
	local shell = oval(ccx, ccy, rx, ry, lean, 0, TAU, 28, {})
	local fill = if level == 0 then 0.6 elseif level == 1 then 0.3 else 0.08
	p.c:fill(path_of(p, shell, true), at(ink.t5, fill))
	p.c:stroke(path_of(p, shell, true), ink.t3, line_w(p, 1.2 * w), ROUND)
	-- The thread coiled inside, while there's any left in it.
	local coil_to = if level == 0 then 2.8 elseif level == 1 then -0.6 else nil
	if coil_to then
		local pts = {}
		local s, i = -3.4, 0
		while s <= coil_to + 1e-6 do
			local x, y = along(s, (if i % 2 == 1 then 1 else -1) * 1.4)
			table.insert(pts, x)
			table.insert(pts, y)
			s += 0.85
			i += 1
		end
		draw_line(p, pts, ink.t1, 0.8 * w, 0.95)
	end
	local mx, my = along(ry, 0)
	if level == 0 then
		-- Lidded.
		local l0x, l0y = along(ry - 0.4, -1.7)
		local l1x, l1y = along(ry - 0.4, 1.7)
		bend(p, l0x, l0y, mx + ax * 1.2, my + ay * 1.2, l1x, l1y, ink.t2, 1.25 * w)
		return
	end
	-- The lid thrown open, and the thread out of the mouth.
	local hx, hy = along(ry - 0.3, 1.6)
	seg(p, hx, hy, hx + ax * 1.3 - ay * 1.5, hy + ay * 1.3 + ax * 1.5, ink.t2, 1.1 * w)
	local reach = (if level == 1 then 4.2 else 7.4) + whip * 1.6
	local thread = if level == 2 then ink.peach else ink.t2
	local pts = { mx, my }
	local d = 0.5
	while d <= reach + 1e-6 do
		local curl = if level == 1 then 1.1 * math.sin(d * 1.5 - t * 3) else (0.1 + whip * 0.6) * math.sin(d * 1.6 - t * 4)
		table.insert(pts, mx + ax * d - ay * curl)
		table.insert(pts, my + ay * d + ax * curl)
		d += 0.5
	end
	draw_line(p, pts, thread, 1.0 * w)
	if level ~= 2 then
		return
	end
	-- Fired: barbed, halfway and at its tip.
	for _, barb in { { reach * 0.5, 0.9 }, { reach, 1.25 } } do
		local bd, bk = barb[1], barb[2]
		local bx, by = mx + ax * bd, my + ay * bd
		for _, q in { -1, 1 } do
			seg(p, bx, by, bx - ax * bk - ay * q * bk * 0.8, by - ay * bk + ax * q * bk * 0.8, thread, 0.85 * w)
		end
	end
	blot(p, mx + ax * reach, my + ay * reach, 0.5 * w, thread)
end

-- Velella on the water: its flat float, the sail set across it, its
-- fringe below. `rock` (0 to 1) rocks it.
function M.draw_velella(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, rock_by: number)
	local p, w = pen(c, cx, cy, size)
	local rock = math.sin(t * 2.6) * 0.2 * rock_by + math.sin(t * 0.9) * 0.03
	local water = {}
	local x = 1.2
	while x <= 16.8 + 1e-6 do
		table.insert(water, x)
		table.insert(water, 13.4 + math.sin(x * 0.9 - t * 1.6) * 0.45)
		x += 0.5
	end
	draw_line(p, water, ink.t4, 0.85 * w, 0.9)
	-- Rocked about the float's middle.
	local cr, sr = math.cos(rock), math.sin(rock)
	local function turn(px: number, py: number): (number, number)
		local dx, dy = px - 9, py - 13
		return 9 + dx * cr - dy * sr, 13 + dx * sr + dy * cr
	end
	local function turned(pts: { number }): { number }
		for i = 1, #pts - 1, 2 do
			pts[i], pts[i + 1] = turn(pts[i], pts[i + 1])
		end
		return pts
	end
	for _, fx in { 6.2, 8.4, 10.6, 12.6 } do
		local x0, y0 = turn(fx - 0.3, 14.2)
		local x1, y1 = turn(fx + math.sin(t * 2 + fx) * 0.45, 16.4)
		seg(p, x0, y0, x1, y1, ink.t4, 0.7 * w, 0.85)
	end
	local float = turned(oval(9.4, 12.9, 5.4, 1.45, -0.04, 0, TAU, 28, {}))
	p.c:fill(path_of(p, float, true), at(ink.t4, 0.9))
	p.c:stroke(path_of(p, float, true), ink.t3, line_w(p, 0.9 * w), ROUND)
	local sail = quad_pts(5.6, 12.4, 7.4, 5.6, 11.6, 2.6, 10, {})
	quad_pts(11.6, 2.6, 12.6, 7.6, 13.6, 12.2, 10, sail, true)
	turned(sail)
	p.c:fill(path_of(p, sail, true), at(ink.t1, 0.16))
	p.c:stroke(path_of(p, sail, true), ink.t2, line_w(p, 1.0 * w), ROUND)
end

-- A voice level to listen to with none given: never still, never a clean
-- wave.
function M.voice_level(t: number, on: number): number
	return on * (0.35 + 0.65 * math.abs(math.sin(t * 6.1) * math.sin(t * 2.3 + 1.1)))
end

-- The man o' war as the microphone. `on` (0 to 1) listening, `stir` the
-- pointer on it, `level` the voice (0 to 1).
function M.draw_man_o_war(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, on: number, stir_by: number, level: number)
	local p, w = pen(c, cx, cy, size)
	local stir = math.max(on, stir_by * 0.6)
	local r = 3.2
	local top, low = 1.4 + r, 10.6 - r
	-- The float, upright: a capsule.
	local float = oval(9, top, r, r, 0, math.pi, TAU, 14, {})
	oval(9, low, r, r, 0, 0, math.pi, 14, float)
	p.c:fill(path_of(p, float, true), at(mix(ink.t6, ink.t4, level), 0.5 + 0.35 * on))
	p.c:stroke(path_of(p, float, true), ink.t3, line_w(p, 1.15 * w), ROUND)
	-- Its crest down the middle, rippling with the voice.
	local amp = 0.35 + 1.1 * level + 0.2 * stir
	local crest = {}
	for i = 0, 12 do
		local s = i / 12
		table.insert(crest, 9 + math.sin(s * TAU * 1.5 - t * (1 + 9 * on)) * amp * math.sin(s * math.pi))
		table.insert(crest, 3 + s * 6)
	end
	draw_line(p, crest, ink.t1, 0.85 * w, 0.9)
	draw_line(p, oval(9, top, r - 1.1, r - 1.1, 0, math.pi * 1.12, math.pi * 1.42, 6, {}), ink.t0, 0.7 * w, 0.55)
	-- The cradle: two tentacles cupping it.
	local drift = math.sin(t * 1.3) * 0.35 * (0.3 + stir)
	local k, ox, oy = p.k, p.x0, p.y0
	local cradle = ui.path()
		:move(ox + 4 * k, oy + 6.6 * k)
		:cubic(ox + (4 + drift) * k, oy + 13.6 * k, ox + (14 + drift) * k, oy + 13.6 * k, ox + 14 * k, oy + 6.6 * k)
	p.c:stroke(cradle, ink.t4, line_w(p, 1.2 * w), ROUND)
	blot(p, 4, 6.6, 0.65 * w, ink.t2)
	blot(p, 14, 6.6, 0.65 * w, ink.t2)
	-- The stand: the rest trailing below.
	for _, i in { -1, 0, 1 } do
		local sway = math.sin(t * 1.6 + i * 1.3) * 0.5 * (0.3 + stir)
		local ex, ey = 9 + i * 1.6 + sway, 16.9 - math.abs(i) * 0.6
		bend(p, 9 + i * 0.3, 12, 9 + i * 0.5 + sway * 0.4, 14.4, ex, ey, if i ~= 0 then ink.t4 else ink.t3, (if i ~= 0 then 0.8 else 1.1) * w)
		blot(p, ex, ey, 0.45 * w, ink.t2)
	end
end

local WIND = { { 5.6, 4.6, 9.5 }, { 9.2, 2.2, 13.4 }, { 12.8, 5.8, 8.6 } }

-- The wind: three wavy streaks, grey off, pale blue on (`on`, 0 to 1).
-- Beside small text it draws heavier; each wave is sampled finely and drawn
-- unbroken, so it stays smooth small.
function M.draw_wind(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, on: number)
	local p, w = pen(c, cx, cy, size)
	local heavy = if size < 24 then 1.45 else 1.1
	local colour = mix(ink.text3, mix(ink.t2, ink.t1, 0.4), on)
	for _, row in WIND do
		local y, x0, len = row[1], row[2], row[3]
		local steps = math.floor(len * 4 + 0.5)
		local pts = {}
		for i = 0, steps do
			local x = x0 + len * i / steps
			table.insert(pts, x)
			table.insert(pts, y + math.sin(x * 0.85 - t * 5 * on) * 0.75)
		end
		draw_line(p, pts, colour, 1.05 * w * heavy)
	end
end

-- The rhinophores: its head's crown and two feelers, raised as `on` goes to 1.
function M.draw_rhinophores(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, on: number)
	local p, w = pen(c, cx, cy, size)
	local twitch = math.sin(t * 3.1) * 0.06 * on
	local body = mix(ink.dim, ink.t4, on)
	local tip = mix(ink.dim, ink.t2, on)
	p.c:fill(path_of(p, oval(9, 17, 5.4, 4.2, 0, math.pi, TAU, 20, {}), true), body)
	seg(p, 6.2, 15.4, 11.8, 15.4, mix(ink.text3, ink.t1, on), 0.7 * w, 0.8)
	for _, side in { -1, 1 } do
		local a = -math.pi / 2 + side * (1.05 - on * 0.78) + twitch * side
		local len = 2.6 + on * 4.4
		local rx, ry = 9 + side * 2.4, 13.4
		local tx, ty = rx + math.cos(a) * len, ry + math.sin(a) * len
		bend(p, rx, ry, rx + math.cos(a) * len * 0.5 + side * 0.4, ry + math.sin(a) * len * 0.5, tx, ty, body, 1.15 * w)
		blot(p, tx, ty, 1.05 * w, tip)
	end
end

-- Porpita, the blue button: a disc ringed with knobbed tentacles, which
-- reach out and ink as `on` goes to 1.
function M.draw_porpita(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, on: number)
	local p, w = pen(c, cx, cy, size)
	local edge = mix(ink.dim, ink.t3, on)
	local tip = mix(ink.dim, ink.t6, on)
	for i = 0, 9 do
		local a = i / 10 * TAU + t * 0.12
		local len = 1.6 + on * 2.4 + math.sin(t * 2 + i) * 0.25 * on
		local r0 = 4.1
		local ex, ey = 9 + math.cos(a) * (r0 + len), 9 + math.sin(a) * (r0 + len)
		seg(p, 9 + math.cos(a) * r0, 9 + math.sin(a) * r0, ex, ey, edge, 0.85 * w)
		blot(p, ex, ey, 0.7 * w, tip)
	end
	if on > 0.02 then
		blot(p, 9, 9, 3.3, ink.t5, on)
	end
	draw_line(p, oval(9, 9, 3.3, 3.3, 0, 0, TAU, 24, {}), edge, 1 * w)
	if on > 0.02 then
		draw_line(p, oval(9, 9, 1.5, 1.5, 0, 0, TAU, 16, {}), ink.t1, 0.75 * w, on * 0.9)
	end
end

-- The reasoning track (ds/effort_slider): the dragon's body lying along it,
-- its head the thumb. Each level is a station where a pair of cerata grows
-- as the head passes, pale stalks and dark tips; the stations ahead are
-- buds on a faint wake, the one under the pointer lit. Drawn in points:
-- the stations run from `TRACK.inset` in from each end, evenly, and the
-- head leads the station it has reached by `TRACK.lead`.
M.TRACK = { h = 78, inset = 34, tail = 8, lead = 14 }

-- Station `i` of `n` (from 0) across a track `w` points wide.
function M.track_x(i: number, n: number, w: number): number
	local x0, x1 = M.TRACK.inset, w - M.TRACK.inset
	return if n <= 1 then (x0 + x1) / 2 else x0 + i * (x1 - x0) / (n - 1)
end

-- A station's pair, `land` of the way grown (0 to 1).
local function fan(p: Pen, ink: Palette, x: number, cy: number, land: number, i: number, n: number, t: number)
	local fingers = 5
	local reach = (21 - (if n > 1 then i / (n - 1) else 0) * 5) * land
	for _, side in { -1, 1 } do
		local sway = math.sin(t * 1.5 + i * 0.9 + side * 0.6) * 0.08
		for f = 0, fingers - 1 do
			local off = f / (fingers - 1) - 0.5
			local a = side * (math.pi / 2 + 0.22) + off * side * 1.15 + sway
			local len = reach * (1 - math.abs(off) * 0.3)
			local rx, ry = x + off * 3.6, cy + side * 2.2
			local tx, ty = rx + math.cos(a) * len, ry + math.sin(a) * len
			local mx = rx + math.cos(a - side * 0.14) * len * 0.5
			local my = ry + math.sin(a - side * 0.14) * len * 0.5
			bend(p, rx, ry, mx, my, tx, ty, ink.t2, 1.45)
			seg(p, rx + (tx - rx) * 0.56, ry + (ty - ry) * 0.56, tx, ty, if f % 2 == 1 then ink.t5 else ink.t4, 1.65)
			blot(p, tx, ty, 1.45 * math.min(1, land * 1.4), ink.t6)
		end
	end
end

-- The track, `w` by `h` points, `n` stations, the head's station at `at`
-- points across (between stations while it moves), `near` the station
-- under the pointer (from 0; -1 none).
function M.draw_track(c: any, ink: Palette, w: number, h: number, t: number, n: number, at: number, near: number)
	local p: Pen = { c = c, x0 = 0, y0 = 0, k = 1 }
	local T = M.TRACK
	local cy = h / 2
	local hx = at + T.lead
	local wx = hx + 10
	while wx <= w - T.inset + T.lead + 4 do
		blot(p, wx, cy, 0.8, ink.text3, 0.5)
		wx += 6
	end
	for i = 0, n - 1 do
		local x = M.track_x(i, n, w)
		local land = math.clamp((hx - x) / T.lead, 0, 1)
		if land <= 0 then
			local lit = if i == near then 1 else 0
			local tone = if lit == 1 then ink.t2 else ink.text3
			blot(p, x, cy - 5, 1.3 + lit * 0.6, tone, 0.7 + lit * 0.3)
			blot(p, x, cy + 5, 1.3 + lit * 0.6, tone, 0.7 + lit * 0.3)
		else
			fan(p, ink, x, cy, land, i, n, t)
		end
	end
	-- The body: banded blots swelling toward the head, a slow wave in it
	-- that stills toward the head, a pale line along its back.
	local span = math.max(hx - T.tail, 1)
	local function wave(x: number): number
		return cy + math.sin(x * 0.07 - t * 1.6) * 0.9 * (1 - (x - T.tail) / span)
	end
	local steps = math.max(4, math.floor(span / 1.5))
	for i = 0, steps do
		local u = i / steps
		local x = T.tail + span * u
		local band = math.floor(x / 8) % 3
		blot(p, x, wave(x), 0.6 + 2.4 * u ^ 0.85, if band == 0 then ink.t6 elseif band == 1 then ink.t5 else ink.t4)
	end
	local back = { T.tail + 4, wave(T.tail + 4) }
	local bx = T.tail + 6
	while bx <= hx - 4 do
		table.insert(back, bx)
		table.insert(back, wave(bx))
		bx += 2
	end
	if #back >= 4 then
		draw_line(p, back, ink.t1, 1, 0.85)
	end
	-- The head, and its rhinophores lifting.
	blot(p, hx + 2, cy, 4.3, ink.t3)
	blot(p, hx + 3, cy, 2.6, ink.t2)
	local lift = math.sin(t * 2.2) * 0.4
	for _, side in { -1, 1 } do
		bend(p, hx + 5, cy + side * 1.8, hx + 8, cy + side * 3, hx + 10.5, cy + side * (5 + lift), ink.t2, 1.2)
		blot(p, hx + 10.5, cy + side * (5 + lift), 1.1, ink.t1)
	end
end

-- Motion -----------------------------------------------------------------------

local function never(): boolean
	return false
end

-- A mark's clock, in seconds: it runs while `moving()` is true and motion
-- isn't reduced, and otherwise stands where it stopped.
function M.clock(moving: () -> boolean): any
	local t = ui.use_state(0)
	local running: any = nil
	ui.effect(function()
		local on = moving() and not motion.reduced()
		if on and running == nil then
			local from = t:peek()
			running = anime.animate(t, { value = { from, from + 3600 }, duration = 3600000, ease = "linear", frameRate = 30 })
		elseif not on and running ~= nil then
			running:cancel()
			running = nil
		end
	end)
	ui.on_cleanup(function()
		if running ~= nil then
			running:cancel()
			running = nil
		end
	end)
	return t
end

-- A state that runs from 1 to 0 over `ms` each time `watch()` changes
-- (not as it's made): what a change sets off.
local function settling(watch: () -> any, ms: number): any
	local left = ui.use_state(0)
	local first = true
	ui.effect(function()
		watch()
		if first then
			first = false
			return
		end
		if motion.reduced_now() then
			return
		end
		anime.animate(left, { value = { 1, 0 }, duration = ms, ease = "linear" })
	end)
	return left
end

local function eased(when: (() -> boolean)?, ms: number): any
	return Ink.follow(when or never, 1, 0, ms)
end

-- A mark's canvas, `box` points square: drawn with the palette and its
-- size, redrawn as what it reads changes.
local function canvas(w: number, h: number, draw: (c: any, ink: Palette, w: number, h: number) -> ()): Node
	return ui.canvas {
		w = w,
		h = h,
		shrink = 0,
		pointer_events = "none",
		draw = function(c: any, cw: number, ch: number)
			draw(c, M.palette(), cw, ch)
		end,
	}
end

-- Ink for what is left: from a fifth, peach; from a tenth, coral.
local function low_ink(ink: Palette, left: number, calm: string): string
	return if left <= 0.1 then ink.danger elseif left <= 0.2 then ink.peach else calm
end

-- A steady grain for a blot's place along a stroke, 0 to 1.
local function grain(i: number): number
	local x = math.sin(i * 127.1 + 311.7) * 43758.5453
	return x - math.floor(x)
end

-- The egg string: Glaucus lays its eggs in strings, and this is one, a
-- single brushed stroke coiling in from the top, beaded as the eggs swell
-- along it: seven on its outer turn (the week's days), five inside (the
-- session's hours), a pale knot between. What is left is wet ink, dense,
-- each egg a dark core with a glint; past it only the dry thread is left,
-- each egg there an empty shell. A window not reported is dry all along,
-- fainter. `swell` (0 to 1) sways the coil.
function M.draw_eggs(c: any, ink: Palette, cx: number, cy: number, size: number, t: number, week: number?, session: number?, swell: number)
	local p, w = pen(c, cx, cy, size)
	local turns, r0, r1 = 1.62, 7.0, 2.2
	local function at(u: number): (number, number)
		local a = -math.pi * 0.62 + u * turns * TAU
		local r = r0 + (r1 - r0) * u ^ 0.92 + math.sin(u * 16 - t * 2) * 0.15 * swell
		return 9 + math.cos(a) * r, 9 + math.sin(a) * r
	end
	local function strand(u0: number, u1: number, n: number, left: number?, thick: number, steps: number)
		local wet = if left ~= nil and left > 0.005 then left else 0
		local dry = if left ~= nil then ink.text3 else ink.dim
		-- The wet stretch, beaded, as one fill (its blots never stack into a
		-- soft mottle), narrowing at its edge; the dry rest a thread.
		local ink_path, thread = ui.path(), {}
		local inked = false
		for i = 0, steps do
			local v = i / steps
			local x, y = at(u0 + (u1 - u0) * v)
			local bead = 0.5 + 0.5 * math.cos(v * n * TAU - math.pi)
			local edge = if wet > 0 then math.clamp((wet - v) / 0.06 + 0.5, 0, 1) else 0
			if edge > 0 then
				local r = thick * (0.55 + 0.45 * bead) * (0.85 + 0.15 * grain(i + n))
				ink_path = dots_into(p, ink_path, x, y, r * (0.6 + 0.4 * edge))
				inked = true
			else
				if #thread == 0 and i > 0 then
					-- (From the last wet step: the thread runs on from the ink.)
					local px, py = at(u0 + (u1 - u0) * (i - 1) / steps)
					table.insert(thread, px)
					table.insert(thread, py)
				end
				table.insert(thread, x)
				table.insert(thread, y)
			end
		end
		if #thread >= 4 then
			draw_line(p, thread, dry, 0.5, 0.45)
		end
		if inked then
			p.c:fill(ink_path, low_ink(ink, wet, mix(ink.t5, ink.t4, 0.35)))
		end
		for j = 0, n - 1 do
			local v = (j + 0.5) / n
			local x, y = at(u0 + (u1 - u0) * v)
			if wet > 0 and v <= wet then
				blot(p, x + 0.12, y + 0.16, thick * 0.42, low_ink(ink, wet, ink.t6))
				blot(p, x - 0.32 * thick, y - 0.34 * thick, 0.2 * thick + 0.06, ink.t1, 0.8)
			else
				-- (Crisp but quiet: brighter, the used shells read as a spinner.)
				draw_line(p, oval(x, y, thick * 0.62, thick * 0.62, 0, 0, TAU, 14, {}), dry, 0.4 * w, 0.5)
			end
		end
	end
	strand(0, 0.56, 7, week, 1.32, 70)
	strand(0.62, 1, 5, session, 1, 44)
	local kx, ky = at(0.59)
	blot(p, kx, ky, 0.5 * w, ink.t2, 0.9)
end

-- The components ------------------------------------------------------------------

export type StingProps = { level: () -> number, hover: (() -> boolean)?, box: number? }

local function painted_sting(props: StingProps, box: number): Node
	local held = eased(props.hover, 220)
	local kick = settling(props.level, 550)
	local hover = props.hover or never
	local t = M.clock(function(): boolean
		return hover() or kick:get() > 0
	end)
	return canvas(box, box, function(c, ink, w, h)
		local k = kick:get()
		local whip = math.max(if k > 0 then math.sin((1 - k) * math.pi) else 0, held:get() * 0.99)
		local level = math.clamp(math.floor(props.level() + 0.5), 0, 2)
		M.draw_sting(c, ink, w / 2, h / 2, w * 0.95, t:get(), level, whip)
	end)
end

export type VelellaProps = { hover: (() -> boolean)?, box: number? }

local function painted_velella(props: VelellaProps, box: number): Node
	local rock = eased(props.hover, 400)
	local hover = props.hover or never
	local t = M.clock(function(): boolean
		return hover() or rock:get() > 0.01
	end)
	return canvas(box, box, function(c, ink, w, h)
		M.draw_velella(c, ink, w / 2, h / 2, w * 0.95, t:get(), rock:get())
	end)
end

export type ManOWarProps = { on: (() -> boolean)?, hover: (() -> boolean)?, level: (() -> number?)?, box: number? }

local function painted_manowar(props: ManOWarProps, box: number): Node
	local listening = eased(props.on, 360)
	local stir = eased(props.hover, 300)
	local on, hover = props.on or never, props.hover or never
	local t = M.clock(function(): boolean
		return on() or hover() or listening:get() > 0.01 or stir:get() > 0.01
	end)
	return canvas(box, box, function(c, ink, w, h)
		local now = t:get()
		local l = listening:get()
		local given = if props.level then props.level() else nil
		local level = if given ~= nil then math.clamp(given, 0, 1) * l else M.voice_level(now, l)
		M.draw_man_o_war(c, ink, w / 2, h / 2, w * 0.955, now, l, stir:get(), level)
	end)
end

export type WindProps = { on: (() -> boolean)?, visible: (() -> boolean)?, w: number?, h: number? }

local function painted_wind(props: WindProps, bw: number, bh: number): Node
	local on = eased(props.on, 300)
	-- The picker retains hidden controls, so its caller supplies their visible state.
	local is_on, visible = props.on or never, props.visible
	local t = M.clock(function(): boolean
		return (visible == nil or visible()) and is_on()
	end)
	return canvas(bw, bh, function(c, ink, w, h)
		M.draw_wind(c, ink, w / 2, h / 2, w, t:get(), on:get())
	end)
end

export type FlagProps = { on: () -> boolean, hover: (() -> boolean)?, box: number? }

local function painted_rhinophores(props: FlagProps, box: number): Node
	local on = eased(props.on, 320)
	local hover = props.hover or never
	local t = M.clock(function(): boolean
		return hover() or (on:get() > 0.01 and on:get() < 0.99)
	end)
	return canvas(box, box, function(c, ink, w, h)
		M.draw_rhinophores(c, ink, w / 2, h / 2, w, t:get(), on:get())
	end)
end

local function painted_porpita(props: FlagProps, box: number): Node
	local on = eased(props.on, 320)
	local hover = props.hover or never
	local t = M.clock(function(): boolean
		return hover() or (on:get() > 0.01 and on:get() < 0.99)
	end)
	return canvas(box, box, function(c, ink, w, h)
		M.draw_porpita(c, ink, w / 2, h / 2, w, t:get(), on:get())
	end)
end

-- `week` and `session`: how much of each window is left, 0 to 1 (nil: not
-- reported). Still at rest; under the pointer the coil sways, and it
-- stirs a moment as what is left changes.
export type EggProps = { week: () -> number?, session: () -> number?, hover: (() -> boolean)?, moving: (() -> boolean)?, box: number? }

local function painted_eggs(props: EggProps, box: number): Node
	local swell = eased(props.hover, 320)
	local week, session = ui.computed(props.week), ui.computed(props.session)
	local change = settling(function(): string
		return `{week:get() or -1}|{session:get() or -1}`
	end, 900)
	local hover = props.hover or never
	local moving = props.moving or never
	local t = M.clock(function(): boolean
		return hover() or moving() or swell:get() > 0.01 or change:get() > 0
	end)
	return canvas(box, box, function(c, ink, w, h)
		local s = change:get()
		local stir = math.max(swell:get(), if s > 0 then math.sin(s * math.pi) else 0)
		M.draw_eggs(c, ink, w / 2, h / 2, w, t:get(), week:get(), session:get(), stir)
	end)
end

-- The composer's marks, each in its box: `box` points square (Wind's
-- `w` by `h`), following the live values its caller gives it.
local function mark(draw: (props: any, w: number, h: number) -> Node, props: any, w: number, h: number): Node
	return Art.paint({ w = w, h = h, shrink = 0 }, function(): Node
		return draw(props, w, h)
	end)
end

function M.Sting(p: StingProps): Node
	local size = p.box or 20
	return mark(painted_sting, p, size, size)
end
function M.Velella(p: VelellaProps): Node
	local size = p.box or 20
	return mark(painted_velella, p, size, size)
end
function M.ManOWar(p: ManOWarProps): Node
	local size = p.box or 22
	return mark(painted_manowar, p, size, size)
end
function M.Wind(p: WindProps): Node
	return mark(painted_wind, p, p.w or 18, p.h or 14)
end
function M.Rhinophores(p: FlagProps): Node
	local size = p.box or 18
	return mark(painted_rhinophores, p, size, size)
end
function M.Porpita(p: FlagProps): Node
	local size = p.box or 18
	return mark(painted_porpita, p, size, size)
end
function M.Eggs(p: EggProps): Node
	local size = p.box or 22
	return mark(painted_eggs, p, size, size)
end

-- The effort slider's track in `box`: `values()` gives its stops (`count`),
-- where the head is (`position`), the stop nearest it (`near`) and whether
-- it can be seen (`visible`: its clock runs only then).
function M.EffortTrack(box: { [any]: any }, values: () -> any): Node
	return Art.paint(box, function(): Node
		local v = ui.computed(values)
		local clock = M.clock(function(): boolean return v:get().visible end)
		return ui.canvas { w_full = true, h_full = true, draw = function(c, w, h)
			local p = v:get()
			M.draw_track(c, M.palette(), w, h, clock:get(), p.count, p.position, p.near)
		end }
	end)
end

-- The pill's chips ------------------------------------------------------------------

-- A control's size on the pill (ds/composer_layout's).
M.CONTROL = 28

-- A chip on the pill's own row (the access mode, the model), a dropdown's
-- trigger: its mark, anything `beside` it, then its words (fading out at
-- their end past `max_w`), what comes in the `middle`, a quieter detail
-- and a `trail`. Folded, the mark and `beside` alone, at least `folded_w`
-- across (a control's square). Washed under the pointer and while its menu
-- is open; `hovered` follows the pointer, for the mark's motion. `h` and
-- `rounded` (a control's square and corner unless given) and `lift` (its
-- words raised, none unless given) let it stand among other rows' words:
-- the composer's strip.
export type ChipProps = {
	menu: { open: State<boolean>, toggle: () -> (), on_hover: ((inside: boolean) -> ())? },
	label: any,
	hint: { text: () -> string, show: () -> boolean }?,
	id: string?,
	hovered: State<boolean>,
	folded: () -> boolean,
	folded_w: (() -> number)?,
	mark: Node,
	beside: Node?,
	words: () -> string,
	middle: Node?,
	detail: (() -> string)?,
	trail: Node?,
	max_w: number?,
	h: number?,
	rounded: string?,
	lift: string?,
}

function M.Chip(p: ChipProps): Node
	local function unfolded(): boolean
		return not p.folded()
	end
	local detail = p.detail
	local hint = p.hint
	local function said(): string
		return if detail then detail() else ""
	end
	return ui.button {
		id = p.id,
		label = p.label,
		description = if hint then hint.text else nil,
		relative = hint ~= nil,
		h = p.h or M.CONTROL,
		min_w = function(): number
			return if p.folded() and p.folded_w then p.folded_w() else M.CONTROL
		end :: any,
		shrink = 1,
		pl = function(): any
			return ui.raw(if p.folded() then 0 else 4, "the mark close to the chip's edge")
		end :: any,
		pr = function(): any
			return ui.raw(if p.folded() then 0 else 8, "the words' room to the chip's edge")
		end :: any,
		gap = ui.raw(5, "a chip's mark to its words"),
		items = "center",
		justify = "center",
		rounded = p.rounded or "$radius.md",
		text_size = "$font.size.sm",
		weight = "$font.weight.medium",
		bg = function(): string
			return if p.menu.open:get() then "$hover" else "#00000000"
		end,
		color = "$text.secondary",
		hover = { bg = "$hover", color = "$text.primary" },
		active = { bg = "$pressed", color = "$text.primary" },
		on_hover = function(inside: boolean)
			p.hovered:set(inside)
			local forward = p.menu.on_hover
			if forward then
				forward(inside)
			end
		end,
		on_click = p.menu.toggle,
		ui.div {
			shrink = 0, items = "center", justify = "center",
			p.mark,
			-- Anchor the hint to the button while keeping it out of the row's measured gaps.
			if hint then ui.div {
				absolute = true, left = 0, right = 0, top = 0, bottom = 0,
				hidden = function(): boolean return not hint.show() end,
				aria_hidden = true, tooltip = Tooltip { hint.text },
			} else nil,
		},
		p.beside,
		ui.show(unfolded, FadeText {
			p.words,
			mb = p.lift,
			min_w = 0,
			shrink = 1,
			max_w = p.max_w or 160,
			fade = 16,
		}),
		p.middle,
		ui.show(function(): boolean
			return unfolded() and said() ~= ""
		end, ui.text { said, mb = p.lift, shrink = 0, color = "$text.tertiary" }),
		p.trail,
	}
end

return M
