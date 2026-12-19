-- INK: marks made the way the Blue Sea Dragon painting is made, drawn live on a
-- canvas (nothing of the painting itself is shown). A blot is four to eight
-- round lobes in one path, filled once at its alpha, so its edge is lumpy
-- and its lobes never stack; blots go down light first and dark over them,
-- in clumps of one tone, with gaps where the ground shows. Colours are the
-- theme's seven-tone ramp (`zeron.ink.t0`, palest, to `t6`, darkest) and
-- its peach (`zeron.ink.peach`: the painting's few warm flecks, otherwise
-- kept for things that need you), so every mark follows the scheme.
--
-- The composer uses three base ink shapes.
--
--   stroke  Two dark bands either side of a pale core, ending in loose
--           blots: position. As M.body, the composer's divider,
--           its head under Send; as a message goes, a pale stalk rises
--           from it into Send's hub.
--   fan     Tapered fingers out from a centre, darkest at their tips with
--           a pale band partway: readiness and activity (Send lit, Stop).
--   disc    A pale hub flecked with dark, that a fan grows from: alone, rest
--           (Send with nothing to send).
--
-- Each takes an `id`: its marks are seeded from it, so they are the same at
-- every draw and differ from mark to mark. A pass paints each tone's blots
-- as one fill: where blots of a tone overlap they never stack
-- into a soft mottle, so a mark reads as flat ink with a crisp edge, as the
-- painting's dried washes do; and no lobe is under a pixel across. `land` (a function, 0 to 1)
-- draws that share of its blots in paint order: ink landing as it lights.

local Art = require("./art")
local motion = require("@ds/motion")

local M = {}

local TONES = 7

-- A seeded stream of numbers in [0, 1).
local function stream(seed: number): () -> number
	local state = seed % 4294967296
	return function(): number
		state = (state * 1664525 + 1013904223) % 4294967296
		return state / 4294967296
	end
end

local function seed_of(id: string): number
	local h = 7
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 4294967296
	end
	return h
end

export type Blot = {
	x: number, -- where it sits: a share of the width (0 to 1)
	y: number, -- and of the height
	r: number, -- its size, in points
	dir: number, -- the way it's drawn out (radians)
	stretch: number, -- how far its lobes spread along that way
	dark: number, -- its tone, palest (0) to darkest (1)
	alpha: number,
	peach: boolean?,
	t: number?, -- (a stalk's: how far along it)
	lobes: { { number } },
}

local function blot(random: () -> number, b: { [string]: any }): Blot
	local lobes = {}
	for i = 1, 4 + math.floor(random() * 5) do
		lobes[i] = { (random() - 0.5) * 1.4, (random() - 0.5) * 1.3, 0.3 + random() * 0.38 }
	end
	b.lobes = lobes
	b.dir = b.dir or (random() - 0.5) * 0.9
	b.stretch = b.stretch or 1.15
	b.alpha = b.alpha or (0.62 + math.clamp(b.dark, 0, 1) * 0.2) * (0.85 + random() * 0.2)
	return b :: any
end

-- Light first, dark over.
local function in_paint_order(blots: { Blot }): { Blot }
	table.sort(blots, function(a, b)
		return a.dark < b.dark
	end)
	return blots
end

-- The ramp and the peach as colours now, at an alpha: read once a draw.
local function ramp(): { string }
	local out = {}
	for i = 0, TONES - 1 do
		out[i + 1] = string.sub(tostring(ui.theme.get(`zeron.ink.t{i}`) or "#000000"), 1, 7)
	end
	out[TONES + 1] = string.sub(tostring(ui.theme.get("zeron.ink.peach") or "#000000"), 1, 7)
	return out
end

local function at_alpha(hex: string, alpha: number): string
	return hex .. string.format("%02x", math.clamp(math.floor(alpha * 255 + 0.5), 0, 255))
end

-- No lobe narrower than this (points): smaller, it's a smudge, not ink.
local LOBE_MIN = 0.8

-- A blot's lobes at (cx, cy), in points, added to the path `p`.
local function lobes_into(p: any, b: Blot, cx: number, cy: number, grow: number?): any
	local g = grow or 1
	local ca, sa = math.cos(b.dir), math.sin(b.dir)
	local r = b.r * g
	for _, l in b.lobes do
		local lx, ly = l[1] * r * b.stretch, l[2] * r
		local x, y = cx + lx * ca - ly * sa, cy + lx * sa + ly * ca
		local lr = math.max(l[3] * r, LOBE_MIN)
		p = p:move(x + lr, y):arc(x, y, lr, 0, 360)
	end
	return p
end

-- A blot's place in the colours: a tone of the ramp, or the peach (last).
local function tone_of(b: Blot): number
	return if b.peach then TONES + 1 else math.clamp(math.floor(b.dark * (TONES - 1) + 0.5), 0, TONES - 1) + 1
end

type Washes = { [number]: { path: any, alpha: number, count: number } }

local function washes(blots: { Blot }, n: number, place: (Blot) -> (number, number), grow: number?): Washes
	local out: Washes = {}
	for i = 1, n do
		local b = blots[i]
		local t = tone_of(b)
		local wash = out[t]
		if not wash then
			wash = { path = ui.path(), alpha = 0, count = 0 }
			out[t] = wash
		end
		local x, y = place(b)
		wash.path = lobes_into(wash.path, b, x, y, grow)
		wash.alpha += b.alpha
		wash.count += 1
	end
	return out
end

local function paint(c: any, washes: Washes, colours: { string }, fade: number, order: { number }?)
	local function fill(t: number)
		local wash = washes[t]
		if wash then c:fill(wash.path, at_alpha(colours[t], wash.alpha / wash.count * fade)) end
	end
	if order then
		for _, t in order do fill(t) end
	else
		for t = 1, TONES + 1 do fill(t) end
	end
end

-- STROKE: along the width, two dark bands either side of a pale core, its
-- head (left) blunt and darkest, its tail thinning into loose blots. Painted
-- along its length (so `land` draws it out from the head), light under dark
-- at each step.
local function stroke_blots(id: string, steps: number, size: number): { Blot }
	local random = stream(seed_of(id))
	local blots: { Blot } = {}
	local HEAD, TAIL = 0.6, 0.97
	for i = 1, steps do
		local x = (i - 0.5) / steps * TAIL
		local tail = math.max(0, (x - HEAD) / (TAIL - HEAD))
		local head = math.max(0, 1 - x / 0.08)
		if tail > 0 and random() < tail * 0.75 then
			-- A loose blot, near the line, paler and smaller.
			table.insert(blots, blot(random, {
				x = x + (random() - 0.5) * 0.01,
				y = 0.5 + (random() - 0.5) * 1.1,
				r = size * (0.5 + random() * 0.4) * (1 - tail * 0.4),
				dark = 0.35 + random() * 0.2,
				dir = 0,
				stretch = 1.6,
			}))
		else
			local thin = 1 - tail * 0.55
			-- The pale core first, then the bands over it.
			table.insert(blots, blot(random, { x = x, y = 0.5, r = size * 0.8 * thin, dark = 0.12 + random() * 0.12 + head * 0.4, dir = 0, stretch = 2.8 }))
			for _, side in { -1, 1 } do
				table.insert(blots, blot(random, {
					x = x + (random() - 0.5) * 0.004,
					y = 0.5 + side * 0.3 * thin,
					r = size * (0.62 + random() * 0.3) * thin,
					dark = 0.72 + random() * 0.18 - tail * 0.25,
					dir = (random() - 0.5) * 0.25,
					stretch = 3,
				}))
			end
		end
	end
	return blots
end

-- The alternating fingers sway independently. Both halves share the same
-- seeded stroke sequence so drawing a finger never changes its neighbour.
function M.fan_halves(id: string, fingers: number, from: number, to: number, size: number): { { Blot } }
	local random = stream(seed_of(id))
	local turn = random() * math.pi * 2
	local spokes = {}
	for f = 1, fingers do
		local angle = turn + (f - 1 + (random() - 0.5) * 0.7) / fingers * math.pi * 2
		local reach = to * (0.68 + random() * 0.32)
		spokes[f] = { angle, reach }
	end
	local halves: { { Blot } } = { {}, {} }
	local steps = 6
	for s = 1, steps do
		local u = (s - 0.5) / steps
		local glint = if u > 0.3 and u < 0.5 then 0.22 else 0
		for f, spoke in spokes do
			local angle, reach = spoke[1], spoke[2]
			local rr = (from + (reach - from) * u) * 0.5
			local b = blot(random, {
				x = 0.5 + math.cos(angle) * rr,
				y = 0.5 + math.sin(angle) * rr,
				r = size * (1 - u * 0.45),
				dark = math.clamp(0.25 + u * 0.8 - glint, 0, 1),
				dir = angle,
				stretch = 2,
			})
			table.insert(halves[1 + f % 2], b)
		end
	end
	return halves
end

-- DISC: a pale disc of `count` blots, flecked with a few dark specks. Its
-- pale blots are near opaque: thinner, a pale ink over a dark ground turns
-- grey.
function M.disc_blots(id: string, count: number, size: number): { Blot }
	local random = stream(seed_of(id))
	local blots: { Blot } = {}
	for _ = 1, count do
		local t, rr = random() * math.pi * 2, math.sqrt(random()) * 0.36
		local speck = random() < 0.16
		local r = size * (if speck then 0.45 else 0.8 + random() * 0.4)
		local dark = if speck then 0.55 + random() * 0.2 else 0.06 + rr * 0.35 + random() * 0.08
		local alpha = if speck then nil else 0.82 + random() * 0.14
		table.insert(blots, blot(random, {
			x = 0.5 + math.cos(t) * rr,
			y = 0.5 + math.sin(t) * rr,
			r = r,
			dark = dark,
			alpha = alpha,
		}))
	end
	return in_paint_order(blots)
end

-- Positions follow the size of the button, while the bristles keep their size in points.
function M.canvas(blots: { Blot }, effect: { land: State<number>?, grow: State<number>? }): Node
	return ui.canvas {
		w_full = true, h_full = true, pointer_events = "none",
		draw = function(c: any, w: number, h: number)
			local _ = ui.theme.current:get()
			local land = if effect.land then effect.land:get() else 1
			local n = math.floor(#blots * math.clamp(land, 0, 1) + 0.5)
			if n == 0 then return end
			local marks = washes(blots, n, function(b: Blot): (number, number)
				return b.x * w, b.y * h
			end, if effect.grow then effect.grow:get() else nil)
			paint(c, marks, ramp(), 1)
		end,
	}
end

-- The shell opens from a narrow hinge. Lay down its blue scallops before
-- drawing the ribs so the fine pearl marks survive at toolbar size.
local function shell_blots(warm: boolean): { Blot }
	local random = stream(seed_of("listening"))
	local marks = {}
	local function dab(x: number, y: number, r: number, a: number, tone: number, peach: boolean?)
		table.insert(marks, blot(random, {
			x = x, y = y, r = r, dir = a, stretch = 1.2,
			dark = tone, alpha = .92, peach = peach,
		}))
	end
	local lip = { {2.6, 9.3}, {4, 6.4}, {6.6, 4.3}, {9.6, 3.5}, {12.8, 4}, {15.7, 5.9}, {17.5, 8.9} }
	for i, tip in lip do
		local angle = math.atan2(tip[2] - 16.5, tip[1] - 10.5)
		for step = 1, 7 do
			local t = step / 7
			local x = 10.5 + (tip[1] - 10.5) * math.pow(t, .74)
			local y = 16.5 + (tip[2] - 16.5) * t
			dab(x, y, 1 + t, angle, if i % 2 == 0 then .72 else .98)
			if step == 7 then
				dab(x, y - .6, 1.06, angle, .28, warm)
			elseif i % 2 == 0 and step > 1 then
				dab(x - .25, y, .88, angle, .09, warm and step > 4)
			end
		end
	end
	dab(7.6, 16.7, 1.15, -.4, .64)
	dab(13, 16.3, 1.14, .4, .56)
	dab(10.4, 16.2, 1.67, 0, .18, true)
	return marks
end

-- The two shell poses only differ in pigment. Share their finished
-- paths across mic presses and read the current palette at draw time.
local shells: { [boolean]: Washes } = {}
function M.scallop(warm: boolean): Node
	local box = Art.square(20)
	box.aria_hidden = true
	box.draw = function(c: any)
		local _ = ui.theme.current:get()
		if not shells[warm] then
			local marks = shell_blots(warm)
			shells[warm] = washes(marks, #marks, function(b: Blot): (number, number) return b.x, b.y end)
		end
		paint(c, shells[warm], ramp(), 1, { 7, 6, 5, 4, 3, 2, 1, 8 })
	end
	return ui.canvas(box)
end

-- THE BODY: the painting's foot as a divider, and the pale stalk its
-- cerata grow on. The stroke runs along the foot of the box, turned so its
-- head is at the right and its tail breaks into loose blots at the left.
-- From its head the stalk rises to `to` (points: in from the box's right,
-- down from its top), under a fan's hub. Its head sits `head` points left of
-- the stalk's top. The stroke inks from its head to its tail as `land` goes
-- from 0 to 1. The base stays visible as the focused ink fades. The stalk is only
-- there as a message goes: `rise` (0 to 1) draws it from the head up into
-- the hub, `dry` its strength (M.pulse's pair).
local BODY_H, STALK = 9, 9
-- How far the box reaches under the stroke's middle: room for its bands and
-- its tail's loose blots, which a canvas would otherwise cut flat.
M.BODY_FOOT = 7.5

-- Loose blots, dark bands, pale core, then peach.
local BODY_ORDER = { 4, 6, 2, TONES + 1 }
-- Each mounted composer holds the same unscaled divider. Drop the geometry
-- once all composers release it; positions and ink state stay per canvas.
local stroke_cache = setmetatable({} :: { body: { Blot }? }, { __mode = "v" })
local function body_stroke(): { Blot }
	local cached = stroke_cache.body
	if cached then return cached end
	-- (160 steps: at 80 its blots barely met along a wide composer and the
	-- body read as scattered specks.)
	local stroke = stroke_blots("composer-body", 160, 4.4)
	-- Lay the thin pale core over the dark bands. The loose blots use the middle tone.
	for _, b in stroke do
		b.x = 1 - b.x
		b.dir = -b.dir
		if b.dark < 0.3 then
			b.dark = 1 / 6
			b.r *= 0.5
		else
			b.dark = if b.dark < 0.6 then 0.5 else 5 / 6
		end
	end
	stroke_cache.body = stroke
	return stroke
end

local function stroke_body(props: { [string]: any }): Node
	local land, fade, base, rise, dry, to, head = props.land, props.fade, props.base, props.rise, props.dry, props.to, props.head
	local p = { w_full = true, h_full = true, pointer_events = "none" }
	local stroke = body_stroke()
	-- The stalk's blots, from the head up: `t` how far down it (0 at the
	-- hub), `x` a step aside (points); a few flecks of peach, as the
	-- painting's.
	local random = stream(seed_of("composer-stalk"))
	local stalk: { Blot } = {}
	for i = STALK - 1, 0, -1 do
		local t = i / (STALK - 1)
		table.insert(stalk, blot(random, { t = t, x = 0, y = 0, r = 2.1 * (0.75 + t * 0.25), dark = 0.12 + random() * 0.18, alpha = 0.85, stretch = 1.6 }))
		if random() < 0.25 then
			table.insert(stalk, blot(random, { t = t, x = (random() - 0.5) * 3, y = 0, r = 1, dark = 0.2, alpha = 0.8, peach = true }))
		end
	end
	-- The base and the focused divider share the same painted paths at this size.
	local width, height, complete = 0, 0, nil :: Washes?
	p.draw = function(c: any, w: number, h: number)
		local _ = ui.theme.current:get()
		local colours = ramp()
		local sx, sy = w - to[1], to[2]
		local hx, hy = sx - head, h - M.BODY_FOOT
		local sw = hx + 4
		local along = math.atan2(hy - sy, hx - sx)
		if w ~= width or h ~= height then
			width, height, complete = w, h, nil
		end
		local function pass(share: number, alpha: number)
			local n = math.floor(#stroke * math.clamp(share, 0, 1) + 0.5)
			if n == 0 or alpha <= 0 then return end
			local marks = if n == #stroke then complete else nil
			if marks == nil then
				marks = washes(stroke, n, function(b: Blot): (number, number)
					return b.x * sw, hy + (b.y - 0.5) * BODY_H
				end, nil)
				if n == #stroke then complete = marks end
			end
			paint(c, marks, colours, alpha, BODY_ORDER)
		end
		pass(1, base)
		pass(land(), fade())
		local strength = dry()
		if strength <= 0 then
			return
		end
		local n = math.floor(#stalk * math.clamp(rise(), 0, 1) + 0.5)
		if n == 0 then return end
		local marks = washes(stalk, n, function(b: Blot): (number, number)
			local t = b.t :: number
			b.dir = along
			return sx + (hx - sx) * t + math.sin(t * math.pi) * 3 + b.x, sy + (hy - sy) * t
		end, nil)
		paint(c, marks, colours, strength)
	end
	return ui.canvas(p)
end

-- A state that anime moves toward `to` whenever `when()` changes: `on` (the
-- value while true) or `off`, over `ms`. With motion reduced it jumps.
function M.follow(when: () -> boolean, on: number, off: number, ms: number): State<number>
	local value = ui.use_state(if when() then on else off)
	local last_target = value:peek()
	ui.effect(function()
		local target = if when() then on else off
		if target == last_target then return end
		last_target = target
		if motion.reduced_now() then
			value:set(target)
			return
		end
		anime.animate(value, { value = target, duration = ms, ease = "out(2)" })
	end)
	return value
end

-- The divider's stroke in `props`' box (the rest of `props`: its ink).
function M.body(props: { [string]: any }): Node
	local box = table.clone(props)
	for _, key in { "land", "fade", "base", "rise", "dry", "to", "head" } do box[key] = nil end
	return Art.paint(box, function(): Node
		return stroke_body(props)
	end)
end

-- A stroke inked as `when()` turns true: `land` drawn from nothing over
-- `ms`, head to tail; as it turns false, `fade` dries it away (ink is never
-- un-painted). A reload keeps where they are and plays nothing.
function M.inking(when: () -> boolean, ms: number): (any, any)
	local now = if when() then 1 else 0
	local land = ui.use_state(now)
	local fade = ui.use_state(now)
	local first = true
	ui.effect(function()
		local on = when()
		if first then
			first = false
			return
		end
		if motion.reduced_now() then
			land:set(if on then 1 else 0)
			fade:set(if on then 1 else 0)
			return
		end
		if on then
			anime.animate(fade, { value = 1, duration = 120, ease = "out(2)" })
			anime.animate(land, { value = { 0, 1 }, duration = ms, ease = "out(3)" })
		else
			anime.animate(fade, { value = 0, duration = ms * 0.7, ease = "out(2)" })
		end
	end)
	return land, fade
end

-- A mark inked once each time `fire()` is called: `land` drawn from nothing
-- over `rise` ms, held `hold` ms at full strength, then `fade` dries it away
-- over `dry` ms. A second call starts it over. With motion reduced nothing is
-- drawn: it would only be a flash.
function M.pulse(rise: number, hold: number, dry: number): (any, any, () -> ())
	local land = ui.use_state(0)
	local fade = ui.use_state(0)
	local running: { any } = {}
	local function fire()
		for _, a in running do
			a:cancel()
		end
		table.clear(running)
		if motion.reduced_now() then
			fade:set(0)
			return
		end
		fade:set(1)
		table.insert(running, anime.animate(land, { value = { 0, 1 }, duration = rise, ease = "out(2)" }))
		table.insert(running, anime.animate(fade, { value = 0, delay = rise + hold, duration = dry, ease = "in(2)" }))
	end
	return land, fade, fire
end

return M
