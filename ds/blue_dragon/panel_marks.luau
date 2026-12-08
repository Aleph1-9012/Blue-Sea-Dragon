--!strict
-- Blue Sea Dragon: the side panel's marks. Each keeps the shape its job is known
-- by, and each is made of a different ink from the dragon's world, so no two
-- read alike. Drawn live in the composer's 18-point box (./sea's pen), in
-- the ink ramp (`zeron.ink.t0` to `t6`) and its peach; never the painting.
--
--   side   Side chat: a speech bubble of marbled ink (a shader: ink in
--          water, as the context bubble's), the violet snail at its tail.
--          Working, pale bubbles rise in it; a new reply, a peach bubble.
--   fork   Fork: one banded stroke of the body, branching, pale hubs at
--          its tips. It leans apart under the pointer.
--   sub    Subagent: a hatchling curled in a pale egg, tethered to the chat
--          that sent it off. Working, it stirs; done, the shell has cracked.
--   term   Terminal: a prompt, its chevron a cerata cluster, its cursor a
--          banded stroke. Working, the cursor blinks.
--   file   File: a page laid in dry brush, lines scraped pale through it.
--   web    Browser: a moon jelly from above, its canals the globe's lines,
--          violet horseshoes, a blotted fringe. Loading, the bell pulses.
--   run    Run: a fin of rays drawn to a point, to the right. Running, its
--          rays beat.
--   git    Changes: a banded plus over a coral minus.
--   history  History (Git's): a commit on its line, a wet egg on the
--          egg string's thread, the commits behind it dry shells.
--
--   PanelMarks.Mark { kind, size?, state?, hover? }
--   PanelMarks.InkUnder()              the stroke under the open tab
--   PanelMarks.for_icon(name)          the mark standing for an icon's name
--   PanelMarks.PAD                     what a mark's canvas has round its box
--
-- At rest they hold still; they move only while something happens to them,
-- and never with motion reduced.

local Art = require("./art")
local motion = require("@ds/motion")
local Ink = require("./ink")
local Sea = require("./sea")

local M = {}

local TAU = math.pi * 2

-- Room round a mark's box on its canvas: its rims and fringe reach a
-- little past the box, and a canvas clips.
M.PAD = 2

-- Colours ------------------------------------------------------------------

local mix, at = Sea.mix, Sea.at

local function hex(name: string, fallback: string): string
	local v = ui.theme.get(name)
	local s = if v ~= nil then tostring(v) else ""
	if string.sub(s, 1, 1) == "#" and #s >= 7 then
		return string.sub(s, 1, 7)
	end
	return fallback
end

type Palette = Sea.Palette & { violet: string, shell: string, vivid: string }

local function palette(): Palette
	local p: any = Sea.palette()
	-- The violet snail's, and the shell's banding (a jelly's horseshoes).
	p.violet = hex("zeron.ink.violet", "#8f82e8")
	p.shell = mix(p.t5, p.violet, 0.45)
	-- The rail's blue, to stand out over the glass.
	p.vivid = hex("zeron.ink.vivid", "#5590ee")
	return p
end

-- The pen: the 18-point box ---------------------------------------------------

type Pen = { c: any, x0: number, y0: number, k: number }

local function pen(c: any, cx: number, cy: number, size: number): (Pen, number)
	local k = size / 18
	return { c = c, x0 = cx - size / 2, y0 = cy - size / 2, k = k }, k ^ -0.3
end

-- Nothing finer than these, in points (./sea's): finer smears.
local LINE_MIN, DOT_MIN = 1.1, 0.6
local ROUND = { cap = "round", join = "round" }

local function line_w(p: Pen, width: number): number
	return math.max(width * p.k, LINE_MIN)
end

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

local function draw_line(p: Pen, pts: { number }, colour: string, width: number, a: number?, closed: boolean?)
	p.c:stroke(path_of(p, pts, closed), at(colour, a or 1), line_w(p, width), ROUND)
end

local function fill_shape(p: Pen, pts: { number }, colour: string, a: number?)
	p.c:fill(path_of(p, pts, true), at(colour, a or 1))
end

local function seg(p: Pen, x0: number, y0: number, x1: number, y1: number, colour: string, width: number, a: number?)
	draw_line(p, { x0, y0, x1, y1 }, colour, width, a)
end

local function bend(p: Pen, x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, colour: string, width: number, a: number?)
	local k, ox, oy = p.k, p.x0, p.y0
	local path = ui.path():move(ox + x0 * k, oy + y0 * k):quad(ox + cx * k, oy + cy * k, ox + x1 * k, oy + y1 * k)
	p.c:stroke(path, at(colour, a or 1), line_w(p, width), ROUND)
end

-- Round blots added to `path` (one fill for many: where they overlap they
-- never stack into a mottle).
local function dots_into(p: Pen, path: any, x: number, y: number, r: number): any
	local k = p.k
	local bx, by, br = p.x0 + x * k, p.y0 + y * k, math.max(r * k, DOT_MIN)
	return path:move(bx + br, by):arc(bx, by, br, 0, 360)
end

local function blot(p: Pen, x: number, y: number, r: number, colour: string, a: number?)
	p.c:fill(dots_into(p, ui.path(), x, y, r), at(colour, a or 1))
end

-- Points round an ellipse at (cx, cy), radii (rx, ry), turned by `rot`,
-- from a0 to a1 (radians, clockwise on screen), in `n` steps.
local function oval(cx: number, cy: number, rx: number, ry: number, rot: number, a0: number, a1: number, n: number): { number }
	local pts = {}
	local cr, sr = math.cos(rot), math.sin(rot)
	for i = 0, n do
		local a = a0 + (a1 - a0) * i / n
		local x, y = math.cos(a) * rx, math.sin(a) * ry
		table.insert(pts, cx + x * cr - y * sr)
		table.insert(pts, cy + x * sr + y * cr)
	end
	return pts
end

-- A quadratic's points, as pairs.
local function curve(x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, n: number): { { number } }
	local out = {}
	for i = 0, n do
		local u = i / n
		local v = 1 - u
		table.insert(out, { v * v * x0 + 2 * v * u * cx + u * u * x1, v * v * y0 + 2 * v * u * cy + u * u * y1 })
	end
	return out
end

-- A steady run of numbers from a seed, 0 to 1 (the prototype's xorshift).
local function seeded(seed: number): () -> number
	local s = bit32.band(seed, 0xFFFFFFFF)
	if s == 0 then
		s = 1
	end
	return function(): number
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
end

-- Blots along a path, banded pale, mid and deep every 2.6 units as the
-- dragon's body is. Each band is one fill, laid in the order it runs.
local function banded(p: Pen, ink: Palette, pts: { { number } }, r0: number, r1: number, seed: number, step: number?, fade: number?, bands: { string }?)
	local stride = step or 1.1
	local strength = fade or 1
	local rnd = seeded(seed)
	local tones = bands or { ink.t1, ink.t4, ink.t6 }
	local travelled = 0
	local band, path, alpha = -1, nil :: any, 1
	local function flush()
		if path ~= nil then
			p.c:fill(path, at(tones[band + 1], alpha * strength))
		end
	end
	for i = 2, #pts do
		local ax, ay = pts[i - 1][1], pts[i - 1][2]
		local bx, by = pts[i][1], pts[i][2]
		local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
		local d = 0
		while d < len do
			local k = d / len
			local u = (i - 2 + k) / (#pts - 1)
			local r = (r0 + (r1 - r0) * u) * (0.8 + rnd() * 0.4)
			travelled += stride
			local now = math.floor(travelled / 2.6) % 3
			local x = ax + (bx - ax) * k + (rnd() - 0.5) * 0.5
			local y = ay + (by - ay) * k + (rnd() - 0.5) * 0.5
			local a = 0.85 + rnd() * 0.15
			if now ~= band then
				flush()
				band, path, alpha = now, ui.path(), a
			end
			path = dots_into(p, path, x, y, r)
			d += stride
		end
	end
	flush()
end

-- The marks -------------------------------------------------------------------

export type Look = { t: number, hov: number, state: string? }

-- Side chat: the bubble's outline (the ellipse's arc, then its tail).
local function speech(): { number }
	local pts = oval(9.8, 7.6, 7.4, 5.9, 0, 2.3, 1.72 + TAU, 40)
	table.insert(pts, 3.6)
	table.insert(pts, 15.2)
	return pts
end

-- Over its ink (the shader's): rising bubbles, its rim, the snail.
local function draw_side(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	if o.state == "work" then
		for i = 0, 2 do
			local q = (o.t * 0.5 + i / 3) % 1
			local a = if q < 0.8 then 1 else (1 - q) / 0.2
			blot(p, 7.2 + i * 2.8, 11.4 - q * 6.6, 0.75 + 0.4 * q, ink.t0, 0.85 * a)
		end
	end
	-- Its rim, brushed heavier on the shadow side, and a paper-white glint.
	draw_line(p, speech(), ink.t4, 1 * w, 1, true)
	draw_line(p, oval(9.8, 7.6, 7.4, 5.9, 0, -0.5, 1.55, 16), ink.t6, 1.8 * w)
	draw_line(p, oval(9.8, 7.6, 5.5, 4.1, 0, 3.55, 4.5, 8), ink.t0, 1 * w, 0.9)
	-- The snail at the tail, its shell banded violet.
	blot(p, 3.2, 15.4, 2, ink.shell)
	bend(p, 1.6, 15.2, 3, 13.9, 4.8, 15, mix(ink.t6, "#120f26", 0.45), 1.1 * w)
	blot(p, 2.3, 16.7, 0.95, mix(ink.t2, ink.violet, 0.35))
	blot(p, 3.9, 16, 0.45, ink.t0, 0.8)
	if o.state == "new" then
		blot(p, 15.8, 2.6, 2.1, ink.peach)
		blot(p, 15.2, 2, 0.6, "#fff2e4", 0.9)
	end
end

local function draw_fork(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p = pen(c, cx, cy, size)
	local lean = o.hov * 1.1
	banded(p, ink, { { 5.4, 16.2 }, { 5.4, 9 }, { 5.6, 3.6 } }, 1.2, 0.85, 7)
	banded(p, ink, curve(5.6, 11.6, 13 + lean, 11, 13 + lean, 4.4, 10), 0.95, 0.75, 11)
	for _, hub in { { 5.6, 2.6 }, { 13 + lean, 3.4 } } do
		local x, y = hub[1], hub[2]
		blot(p, x, y, 2.05, ink.t1)
		blot(p, x + 0.5, y + 0.5, 0.75, ink.t6)
		blot(p, x - 0.6, y - 0.6, 0.5, ink.t0)
	end
	if o.state == "new" then
		blot(p, 13 + lean, 3.4, 1.2, ink.peach)
	end
end

local function draw_sub(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	local work, done = o.state == "work", o.state == "done"
	blot(p, 2.8, 2.2, 1.45, ink.t1)
	bend(p, 2.8, 3.4, 3.2, 6.6, 6.4, 6.6, ink.t3, 1.05 * w)
	-- The egg rocks on its foot while the hatchling stirs.
	local wob = if work then math.sin(o.t * 6) * 0.05 else 0
	local cr, sr = math.cos(wob), math.sin(wob)
	local function turn(x: number, y: number): (number, number)
		local dx, dy = x - 10.8, y - 17.4
		return 10.8 + dx * cr - dy * sr, 17.4 + dx * sr + dy * cr
	end
	local function turned(pts: { number }): { number }
		for i = 1, #pts - 1, 2 do
			pts[i], pts[i + 1] = turn(pts[i], pts[i + 1])
		end
		return pts
	end
	local egg = turned(oval(10.8, 11.2, 5.5, 6.3, -0.35, 0, TAU, 36))
	fill_shape(p, egg, mix(ink.t0, ink.t1, 0.5), 0.92)
	-- The hatchling, curled: a banded body with two tufts of cerata.
	local stir = if work then math.sin(o.t * 3) * 0.3 else 0
	local spine: { { number } } = {}
	for i = 0, 14 do
		local u = i / 14
		local a = -2.3 + u * (4 + stir)
		local x, y = turn(10.9 + math.cos(a) * 3.2, 11.6 + math.sin(a) * 3.4)
		table.insert(spine, { x, y, u })
	end
	local hx, hy = turn(10.9, 11.6)
	for _, n in { 4, 8 } do
		local x, y = spine[n][1], spine[n][2]
		local out = math.atan2(y - hy, x - hx)
		for _, f in { -0.55, 0, 0.55 } do
			local a = out + f + (if work then math.sin(o.t * 4 + (n - 1)) * 0.15 else 0)
			local tx, ty = x + math.cos(a) * 1.9, y + math.sin(a) * 1.9
			seg(p, x, y, tx, ty, ink.t4, 0.85 * w)
			blot(p, tx, ty, 0.6 * w, ink.t6)
		end
	end
	local pale, deep = ui.path(), ui.path()
	for _, s in spine do
		local r = 0.4 + 1.05 * (1 - s[3])
		if s[3] < 0.35 then
			pale = dots_into(p, pale, s[1], s[2], r)
		else
			deep = dots_into(p, deep, s[1], s[2], r)
		end
	end
	p.c:fill(pale, ink.t5)
	p.c:fill(deep, ink.t6)
	blot(p, spine[1][1], spine[1][2], 1.45, ink.t6)
	blot(p, spine[1][1] - 0.45, spine[1][2] - 0.45, 0.4, ink.t0)
	draw_line(p, egg, ink.t3, 1.15 * w, 1, true)
	if done then
		-- Cracked across its crown.
		draw_line(p, turned({ 5.6, 8.8, 7, 7.4, 8.2, 8.6, 9.6, 6.6, 11, 7.8, 12.4, 5.8, 13.6, 6.8, 15, 5.4 }), ink.t6, 1.2 * w)
		local ax, ay = turn(16.2, 3.6)
		local bx, by = turn(14.6, 2.8)
		blot(p, ax, ay, 0.6, ink.t1, 0.9)
		blot(p, bx, by, 0.45, ink.t1, 0.8)
	end
end

local function draw_term(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	local hx, hy = 9.4, 8.6
	for _, f in { { 2.6, 3.2, 1.35, ink.t2 }, { 2.6, 14, 1.35, ink.t2 }, { 4.2, 6.4, 0.85, ink.t4 }, { 4.2, 10.8, 0.85, ink.t4 } } do
		local tx, ty, width, tone = f[1] :: number, f[2] :: number, f[3] :: number, f[4] :: string
		bend(p, hx, hy, (hx + tx) / 2 + 0.3, (hy + ty) / 2, tx, ty, tone, width * w)
		blot(p, tx, ty, (if width > 1 then 1.05 else 0.75) * w, ink.t6)
	end
	blot(p, hx, hy, 1.45, ink.t1)
	local on = if o.state == "work" then (if math.sin(o.t * 5) > -0.2 then 1 else 0.25) else 1
	local tones = { ink.t1, ink.t4, ink.t6 }
	for b = 0, 3 do
		local path = ui.path()
		for i = b * 2, b * 2 + 1 do
			local u = i / 7
			path = dots_into(p, path, 10.6 + u * 6, 14.4 + math.sin(u * 4) * 0.25, 1.35 - u * 0.85)
		end
		p.c:fill(path, at(tones[b % 3 + 1], on))
	end
end

-- The page's outline.
local function page(): { number }
	local pts = { 5, 1.6, 11.2, 1.6, 15, 5.4, 15, 15.4 }
	for _, q in { { 15, 15.4, 15, 16.6, 13.8, 16.6 }, { 5, 16.6, 3.8, 16.6, 3.8, 15.4 }, { 3.8, 2.8, 3.8, 1.6, 5, 1.6 } } do
		for _, pt in curve(q[1], q[2], q[3], q[4], q[5], q[6], 4) do
			table.insert(pts, pt[1])
			table.insert(pts, pt[2])
		end
	end
	return pts
end

local function draw_file(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	-- Dry brush, row on row, each dash kept inside the page (the canvas has
	-- no clip): the dog-ear's diagonal and the sides bound each row.
	local rnd = seeded(23)
	local y = 2.2
	while y < 16.3 do
		local right = if y < 5.4 then 11.2 + (y - 1.6) else 15
		local x = 3.4 + rnd() * 0.8
		while x < 15.2 do
			local len = 2.2 + rnd() * 5.5
			local pick = rnd()
			local tone = if pick < 0.5 then ink.t5 elseif rnd() < 0.6 then ink.t4 else ink.t6
			local j0, j1, j2 = (rnd() - 0.5) * 0.3, (rnd() - 0.5) * 0.5, (rnd() - 0.5) * 0.3
			local width = (0.8 + rnd() * 0.35) * w
			local a = 0.75 + rnd() * 0.25
			local half = math.max(width * p.k, LINE_MIN) / p.k / 2
			local x0 = math.max(x, 3.8 + half)
			local x1 = math.min(x + len, right - half)
			if x1 - x0 > 0.4 then
				bend(p, x0, y + j0, (x0 + x1) / 2, y + j1, x1, y + j2, tone, width, a)
			end
			x += len + 0.25 + rnd() * 0.7
		end
		y += 1.05
	end
	for _, l in { { 8, 12.6 }, { 10.7, 12.6 }, { 13.4, 9.8 } } do
		local ly, stop = l[1], l[2]
		bend(p, 6, ly, (6 + stop) / 2, ly - 0.35 - o.hov * 0.2, stop, ly, ink.t0, 1.05 * w, 0.95)
	end
	draw_line(p, page(), ink.t6, 0.8 * w, 1, true)
	local ear = { 11.2, 1.7, 11.2, 5.4, 14.9, 5.4 }
	fill_shape(p, ear, ink.t1)
	draw_line(p, ear, ink.t3, 0.7 * w, 1, true)
end

local function draw_web(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	local pulse = if o.state == "work" then 1 + 0.06 * math.sin(o.t * 5) else 1
	local r = 6.4 * pulse
	blot(p, 9, 9, r, ink.t2, 0.22)
	draw_line(p, oval(9, 9, r, r, 0, 0, TAU, 40), ink.t3, 1 * w, 1, true)
	draw_line(p, oval(9, 9, 2.8 * pulse, r, 0, 0, TAU, 32), ink.t1, 0.85 * w, 0.9, true)
	bend(p, 9 - r, 9, 9, 10.4, 9 + r, 9, ink.t1, 0.85 * w, 0.9)
	for k = 0, 3 do
		local a = k * (math.pi / 2) + math.pi / 4
		local gx, gy = 9 + math.cos(a) * 3.4, 9 + math.sin(a) * 3.4
		draw_line(p, oval(gx, gy, 1.25, 1.25, 0, a + math.pi - 1.3, a + math.pi + 1.3, 8), ink.shell, 1.3 * w)
	end
	local mid, deep = ui.path(), ui.path()
	for i = 0, 17 do
		local a = i / 18 * TAU
		local x, y = 9 + math.cos(a) * (r + 1.1), 9 + math.sin(a) * (r + 1.1)
		local br = if i % 2 == 1 then 0.42 else 0.55
		if i % 3 ~= 0 then
			mid = dots_into(p, mid, x, y, br)
		else
			deep = dots_into(p, deep, x, y, br)
		end
	end
	p.c:fill(mid, ink.t4)
	p.c:fill(deep, ink.t6)
end

local function draw_run(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	local beat = if o.state == "work" then math.sin(o.t * 6) * 0.45 else 0
	local roots = { { 4.4, 2.6 - beat }, { 3.6, 5.8 }, { 3.4, 9 }, { 3.6, 12.2 }, { 4.4, 15.4 + beat } }
	local fin = { 15.4, 9 }
	for _, rt in roots do
		table.insert(fin, rt[1])
		table.insert(fin, rt[2])
	end
	fill_shape(p, fin, if o.state == "work" then ink.t3 else ink.t4, 0.5)
	local ends = ui.path()
	for _, rt in roots do
		local x, y = rt[1], rt[2]
		bend(p, x, y, (x + 15.4) / 2, (y + 9) / 2 + (y - 9) * 0.12, 15.4, 9, ink.t2, 0.95 * w)
		ends = dots_into(p, ends, x, y, 0.8)
	end
	p.c:fill(ends, ink.t6)
	blot(p, 15, 9, 1.35, ink.t1)
end

local function draw_git(c: any, ink: Palette, cx: number, cy: number, size: number)
	local p = pen(c, cx, cy, size)
	banded(p, ink, { { 2.6, 6.4 }, { 10.6, 6.4 } }, 0.85, 0.85, 3, 0.9)
	banded(p, ink, { { 6.6, 2.4 }, { 6.6, 10.4 } }, 0.85, 0.85, 5, 0.9)
	local minus = ui.path()
	local x = 8.6
	while x <= 15.6 + 1e-6 do
		minus = dots_into(p, minus, x, 13.6 + math.sin(x * 2) * 0.15, 0.85)
		x += 0.9
	end
	p.c:fill(minus, at(ink.danger, 0.9))
end

-- History: a commit on its line, as the egg string lays them: the thread
-- brushed across, the commits behind it dry shells, this one a wet egg
-- with a dark core and a glint.
local function draw_history(c: any, ink: Palette, cx: number, cy: number, size: number)
	local p, w = pen(c, cx, cy, size)
	draw_line(p, { 1.2, 9.4, 3.6, 9, 6, 9.2, 8.4, 9 }, ink.t3, 0.9 * w, 0.8)
	draw_line(p, { 13.4, 9, 15, 8.8, 16.8, 9.1 }, ink.t3, 0.9 * w, 0.8)
	for _, x in { 2.6, 5.6 } do
		draw_line(p, oval(x, 9.1, 0.95, 0.95, 0, 0, TAU, 12), ink.t2, 0.7 * w, 0.75, true)
	end
	blot(p, 10.9, 9, 3.1, ink.t5)
	blot(p, 11.4, 9.5, 1.5, ink.t6)
	draw_line(p, oval(10.9, 9, 3.1, 3.1, 0, 0, TAU, 28), ink.t3, 1 * w, 1, true)
	blot(p, 9.9, 7.9, 0.7, ink.t1, 0.9)
end

-- Edit: a pen, its barrel banded as the body is, its nib a dark wet point
-- still drawing its line (longer as it writes).
local function draw_edit(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	banded(p, ink, { { 15.2, 2.8 }, { 7, 11 } }, 1.55, 1.2, 17, 1)
	fill_shape(p, { 5.6, 10.2, 7.9, 12.5, 3, 15.2 }, ink.t6)
	seg(p, 6.6, 11.4, 4.4, 13.8, ink.t1, 0.6 * w, 0.9)
	local reach = if o.state == "work" then 3 + 3 * ((o.t * 0.8) % 1) else 6
	bend(p, 3, 15.8, 3 + reach / 2, 16.4, 3 + reach, 15.6, ink.t4, 1 * w)
end

-- Search: a lens, its glass a pale wash with a glint, its rim inked, its
-- handle a banded stroke of the body. Searching, it sweeps.
local function draw_search(c: any, ink: Palette, cx: number, cy: number, size: number, o: Look)
	local p, w = pen(c, cx, cy, size)
	local sway = if o.state == "work" then math.sin(o.t * 4) * 0.6 else 0
	blot(p, 7.6 + sway, 7.6, 4.4, ink.t2, 0.2)
	draw_line(p, oval(7.6 + sway, 7.6, 4.6, 4.6, 0, 0, TAU, 32), ink.t3, 1.25 * w, 1, true)
	draw_line(p, oval(7.6 + sway, 7.6, 3, 3, 0, 3.5, 4.6, 6), ink.t0, 0.9 * w, 0.9)
	banded(p, ink, { { 11.2 + sway, 11.2 }, { 15.8, 15.8 } }, 1.3, 1, 29, 1)
end

-- A checklist: three eggs down a thread, two laid, one still to come.
local function draw_todo(c: any, ink: Palette, cx: number, cy: number, size: number)
	local p, w = pen(c, cx, cy, size)
	seg(p, 4.4, 3, 4.4, 15, ink.t3, 0.7 * w, 0.6)
	for _, e in { { 4, true }, { 9, true }, { 14, false } } do
		local y, laid = e[1] :: number, e[2] :: boolean
		if laid then
			blot(p, 4.4, y, 1.6, ink.t5)
			blot(p, 3.9, y - 0.5, 0.45, ink.t1)
		else
			draw_line(p, oval(4.4, y, 1.5, 1.5, 0, 0, TAU, 14), ink.t3, 0.8 * w, 1, true)
		end
		bend(p, 7.6, y, 11, y - 0.4, 15.4, y, if laid then ink.t4 else ink.t2, 1.05 * w, if laid then 1 else 0.7)
	end
end

local DRAW: { [string]: (c: any, ink: Palette, cx: number, cy: number, size: number, o: Look) -> () } = {
	edit = draw_edit,
	search = draw_search,
	todo = draw_todo,
	history = draw_history,
	fork = draw_fork,
	sub = draw_sub,
	term = draw_term,
	file = draw_file,
	web = draw_web,
	run = draw_run,
	git = draw_git,
}

-- Which kinds move while at work (the rest hold still whatever happens).
local MOVES: { [string]: boolean } = { side = true, sub = true, term = true, web = true, run = true, edit = true, search = true }

-- The side chat's ink: marbled, per point (ds/context_usage's ink in water,
-- the same lattice), inside the bubble's shape (an ellipse and its tail).
-- params[0]: t5, t6, t2 as 0xRRGGBB (sRGB); [1]: the mark's size and the
-- canvas's pad, in points.
local WASH_SOURCE = [==[
fn pm_rgb(v:f32)->vec3<f32> {
 let u=u32(max(v,0.)+.5);
 return vec3(f32((u>>16u)&255u),f32((u>>8u)&255u),f32(u&255u))/255.;
}
fn pm_hash(p:vec2<f32>)->f32 {
 let q=vec2<u32>(vec2<i32>(p));
 var h=(q.x*1597334677u)^(q.y*3812015801u);
 h=(h^(h>>16u))*2246822519u;
 h=h^(h>>13u);
 return f32(h&16777215u)/16777216.;
}
fn pm_noise(x:f32,y:f32)->f32 {
 let i=floor(vec2(x,y));
 let f=vec2(x,y)-i;
 let u=f*f*(3.-2.*f);
 let a=pm_hash(i);
 let b=pm_hash(i+vec2(1.,0.));
 let c=pm_hash(i+vec2(0.,1.));
 let d=pm_hash(i+vec2(1.,1.));
 return a+(b-a)*u.x+(c-a)*u.y+(a-b-c+d)*u.x*u.y;
}
fn pm_fbm(x:f32,y:f32)->f32 {
 var v=0.;
 var a=.5;
 var px=x;
 var py=y;
 for (var i=0;i<3;i++) {
  v+=a*pm_noise(px,py);
  let nx=1.6*px+1.2*py+3.1;
  py=-1.2*px+1.6*py+1.7;
  px=nx;
  a*=.5;
 }
 return v/.875;
}
// Ink in water, read where the context bubble reads it (34, 28).
fn pm_marble(x0:f32,y0:f32,t:f32)->f32 {
 let x=x0+34.;
 let y=y0+28.;
 let qx=pm_fbm(x+.05*t,y);
 let qy=pm_fbm(x+5.2,y+1.3-.04*t);
 let rx=pm_fbm(x+3.*qx+1.7+.08*t,y+3.*qy+9.2);
 let ry=pm_fbm(x+3.*qx+8.3,y+3.*qy+2.8+.06*t);
 return pm_fbm(x+3.*rx,y+3.*ry);
}
fn pm_put(d:vec4<f32>,c:vec3<f32>,al:f32)->vec4<f32> {
 let k=clamp(al,0.,1.);
 return vec4(d.rgb*(1.-k)+c*k,d.a*(1.-k)+k);
}
// How far outside a triangle (negative inside).
fn pm_tri(p:vec2<f32>,p0:vec2<f32>,p1:vec2<f32>,p2:vec2<f32>)->f32 {
 let e0=p1-p0;
 let e1=p2-p1;
 let e2=p0-p2;
 let v0=p-p0;
 let v1=p-p1;
 let v2=p-p2;
 let q0=v0-e0*clamp(dot(v0,e0)/dot(e0,e0),0.,1.);
 let q1=v1-e1*clamp(dot(v1,e1)/dot(e1,e1),0.,1.);
 let q2=v2-e2*clamp(dot(v2,e2)/dot(e2,e2),0.,1.);
 let s=sign(e0.x*e2.y-e0.y*e2.x);
 let d=min(min(vec2(dot(q0,q0),s*(v0.x*e0.y-v0.y*e0.x)),vec2(dot(q1,q1),s*(v1.x*e1.y-v1.y*e1.x))),vec2(dot(q2,q2),s*(v2.x*e2.y-v2.y*e2.x)));
 return -sqrt(d.x)*sign(d.y);
}
fn fill(input:FillInput)->vec4<f32> {
 let p0=input.params[0];
 let p1=input.params[1];
 let t5=pm_rgb(p0.x);
 let t6=pm_rgb(p0.y);
 let t2=pm_rgb(p0.z);
 let k=max(p1.x,1.)/18.;
 let b=(input.p-vec2(p1.y,p1.y))/k;
 let e=(length((b-vec2(9.8,7.6))/vec2(7.4,5.9))-1.)*5.9;
 let sd=min(e,pm_tri(b,vec2(8.7013,13.4346),vec2(3.6,15.2),vec2(4.8695,12.)));
 let cov=clamp(.5-sd*k*input.scale,0.,1.);
 if cov<=0. { return vec4(0.); }
 let u=(b.x-2.)/15.8;
 let v=(b.y-1.4)/14.4;
 let m=pm_marble(u*2.4,v*2.4*.9114,(input.time+2.7)*.5);
 let dense=clamp((m-.42)/.2+.45*v,0.,1.);
 var d=vec4(0.);
 d=pm_put(d,mix(t5,t6,dense),.16+.8*dense);
 let q=(m-.7)/.05;
 d=pm_put(d,t2,.55*exp(-q*q));
 if d.a<=.0001 { return vec4(0.); }
 return vec4(d.rgb/d.a,d.a*cov);
}
]==]

local wash: any = nil
local function wash_shader(): any
	if wash == nil then
		wash = ui.shader(WASH_SOURCE)
	end
	return wash
end

local function packed(h: string): number
	return tonumber(string.sub(h, 2, 7), 16) or 0
end

-- The component ---------------------------------------------------------------

export type MarkProps = {
	-- side, fork, sub, term, file, web, run, git.
	kind: string,
	-- Its box across, in points (its canvas has PAD more on each side).
	size: number?,
	-- "work", "new" (a side chat's or a fork's reply not yet seen), "done"
	-- (a subagent's cracked egg), or nil at rest.
	state: (() -> string?)?,
	-- The pointer on what it stands for: a fork leans apart, a page's lines
	-- lift.
	hover: (() -> boolean)?,
}

local function painted_mark(props: MarkProps): Node
	local kind = props.kind
	local size = props.size or 18
	local box = size + M.PAD * 2
	local state = props.state
	local hover = props.hover
	local hov = if hover and (kind == "fork" or kind == "file") then Ink.follow(hover, 1, 0, 240) else nil
	local function working(): boolean
		return state ~= nil and state() == "work"
	end
	local t = if state and MOVES[kind] then Sea.clock(working) else nil
	local function look(): Look
		return {
			t = if t then t:get() else 0,
			hov = if hov then hov:get() else 0,
			state = if state then state() else nil,
		}
	end
	if kind ~= "side" then
		local draw = DRAW[kind] or draw_term
		return ui.canvas {
			w = box,
			h = box,
			shrink = 0,
			pointer_events = "none",
			draw = function(c: any, w: number, h: number)
				local ink = palette()
				local o = look()
				draw(c, ink, w / 2, h / 2, size, o)
				-- Failed: a coral drop on its corner.
				if o.state == "failed" then
					local p = pen(c, w / 2, h / 2, size)
					blot(p, 15.4, 2.6, 2.2, ink.danger)
					blot(p, 14.8, 2, 0.6, ink.t0, 0.7)
				end
			end,
		}
	end
	local shader = wash_shader()
	local overlay = ui.canvas {
		w = box,
		h = box,
		shrink = 0,
		pointer_events = "none",
		draw = function(c: any, w: number, h: number)
			draw_side(c, palette(), w / 2, h / 2, size, look())
		end,
	}
	-- The ink's colours (the theme's, followed as it changes), and its clock:
	-- an hour's loop, played only while the chat is at work.
	local colours = ui.computed(function(): { number }
		local ink = Sea.palette()
		return { packed(ink.t5), packed(ink.t6), packed(ink.t2) }
	end)
	local el = ui.ref()
	local clock: any = nil
	ui.on_cleanup(function()
		if clock then
			clock:cancel()
			clock = nil
		end
	end)
	local function run(node: any, on: boolean)
		if on and not motion.reduced_now() then
			if clock == nil then
				clock = anime.animate(node, {
					shaderTime = { 0, 3600 },
					duration = 3600000,
					loop = true,
					ease = "linear",
					frameRate = 20,
					autoplay = false,
				})
			end
			clock:play()
		elseif clock then
			clock:pause()
		end
	end
	ui.effect(function()
		local cs = colours:get()
		local node = el:peek()
		if node then
			anime.utils.set(node, { shaderParam0 = cs[1], shaderParam1 = cs[2], shaderParam2 = cs[3] })
		end
	end)
	ui.effect(function()
		local on = working()
		local node = el:peek()
		if node then
			run(node, on)
		end
	end)
	local cs = colours:peek()
	return ui.div {
		ref = el,
		w = box,
		h = box,
		shrink = 0,
		pointer_events = "none",
		bg_shader = shader,
		shader_params = {
			{ cs[1], cs[2], cs[3], 0 },
			{ size, M.PAD, 0, 0 },
			{ 0, 0, 0, 0 },
			{ 0, 0, 0, 0 },
		},
		on_mount = function(node: any)
			local now = colours:peek()
			anime.utils.set(node, { shaderParam0 = now[1], shaderParam1 = now[2], shaderParam2 = now[3] })
			run(node, working())
		end,
		overlay,
	}
end

-- The open tab's stroke: a short stroke of the body under it, banded, as
-- wide as what holds it, 5 tall.
local function ink_under(): Node
	return ui.canvas {
		w_full = true,
		h = 5,
		shrink = 0,
		pointer_events = "none",
		draw = function(c: any, w: number, h: number)
			if w < 6 then
				return
			end
			local p: Pen = { c = c, x0 = 0, y0 = 0, k = 1 }
			banded(p, palette(), { { 2, h / 2 }, { w - 2, h / 2 } }, 1.25, 0.7, 13, 1.3)
		end,
	}
end

-- The transcript's tool rail (ds/activity): the dragon's banded body down
-- its gutter, each tool hanging off it on a cerata finger. The host supplies a
-- stable numeric seed to keep the banding continuous as rows reflow.

-- A steady number from a string (a tool's id).
function M.seed_of(id: string?): number
	local h = 5381
	for i = 1, #(id or "") do
		h = bit32.band(h * 33 + string.byte(id :: string, i), 0x7FFFFFFF)
	end
	return h
end

-- The native canvas retains its picture until its size changes. Keep the
-- row head at its regular size and uncover fixed strips as tool output grows.
local HEAD = 28
local STRIP = 171.6 -- 22 complete cycles of the three ink bands

local function rail_body(p: Pen, ink: Palette, x: number, height: number, seed: number, tapered: boolean)
	if height < 1 then return end
	banded(p, ink, { { x, 0 }, { x + 0.3, height / 2 }, { x, height } },
		1.15, if tapered then 0.55 else 1.15, seed, 1.1, 1, { ink.vivid, ink.t4, ink.t6 })
end

local tool_rail = ui.component(function(props: { seed: number, x: number, below: () -> boolean, mid: number?, tip: number? }): Node
	local x, below, mid, tip = props.x, props.below, props.mid, props.tip
	local width = (tip or x) + 1
	local seed = props.seed
	local strips = ui.use_state({} :: { number })
	return ui.column {
		absolute = true, left = 0, top = 0, bottom = 0, w = width,
		overflow = "hidden", pointer_events = "none",
		on_resize = function(size: { h: number })
			local count = math.max(0, math.ceil((size.h - HEAD) / STRIP))
			local previous = #strips:peek()
			-- Keep a small margin when text reflows around the edge of a strip.
			if count > previous or previous > count + 3 then
				local entries = table.create(count)
				for i = 1, count do entries[i] = i end
				strips:set(entries)
			end
		end,
		ui.canvas {
			w = width, h = HEAD, shrink = 0, pointer_events = "none",
			draw = function(c: any)
				local p: Pen = { c = c, x0 = 0, y0 = 0, k = 1 }
				local continuation = below()
				local ink = palette()
				if continuation then
					rail_body(p, ink, x, HEAD, seed, false)
				elseif mid then
					rail_body(p, ink, x, mid - 8, seed, true)
				end
				if mid and tip then
					bend(p, x, mid - 9, x + 0.6, mid, tip - 1.4, mid, ink.vivid, 1.35, 1)
					blot(p, tip - 0.6, mid, 1.25, ink.t6)
					blot(p, tip - 1, mid - 0.4, 0.4, ink.t1, 0.8)
				end
			end,
		},
		ui.show(below, function(): Node
			return ui.each(strips, function(i: number): Node
				return ui.canvas {
					w = width, h = STRIP, shrink = 0, pointer_events = "none",
					draw = function(c: any)
						local p: Pen = { c = c, x0 = 0, y0 = 0, k = 1 }
						rail_body(p, palette(), x, STRIP, bit32.bxor(seed, i * 2654435761), false)
					end,
				}
			end, { w = width, shrink = 0 })
		end),
	}
end)

-- A mark (`kind`: web, file, term, side, fork, git, history, run), `size`
-- points, in a box `PAD` larger all round.
function M.Mark(p: MarkProps): Node
	local size = p.size or 18
	return Art.paint(Art.square(size + M.PAD * 2), function(): Node
		return painted_mark { kind = p.kind, size = size, hover = p.hover, state = p.state }
	end)
end

function M.InkUnder(): Node
	return Art.paint({ w_full = true, h = 5, shrink = 0 }, ink_under)
end

-- The rail for the tool `id`, `x` points in.
function M.ToolRail(p: { id: string?, x: number, below: () -> boolean, mid: number?, tip: number? }): Node
	return Art.paint({ absolute = true, left = 0, top = 0, bottom = 0, w = (p.tip or p.x) + 1, overflow = "hidden" }, function(): Node
		return tool_rail { seed = M.seed_of(p.id), x = p.x, mid = p.mid, tip = p.tip, below = p.below }
	end)
end

local FOR_ICON: { [string]: string } = {
	global = "web",
	["folder-with-files"] = "file",
	terminal = "term",
	["side-chat"] = "side",
	["git-branch"] = "fork",
	["file-diff"] = "git",
	["git-commit"] = "history",
}

function M.for_icon(name: string?): string?
	return if name then FOR_ICON[name] else nil
end

return M
