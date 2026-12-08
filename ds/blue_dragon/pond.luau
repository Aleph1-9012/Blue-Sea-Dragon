local Art = require("./art")
local layer_shader = require("./atlas_shader")("pond")
-- Floating pads and petals. A brush from a koi rocks the object and can
-- leave a small dimple at the point of contact.
local paint_bitmap = require("./paint_bitmap")
local motion = require("@ds/motion")
local art = require("./swimmer_grids/pond")
local water = require("./koi_water")

local M = {}

-- A floating piece's paint, turned and nudged by the water, its rim lit
-- toward the pond's light and shaded away from it, its shadow cast down
-- and right onto whatever swims below.
-- params[0]: the piece's width and height in points, its turn (radians),
-- where in its swell it starts; params[1]: how far it drifts (points), the
-- swell's pace, how far it rocks (radians), how fast it spins (radians a
-- second); params[2]: its paint's rect in the atlas; params[3]: how hard
-- it's bobbing (1 when a fish has just lifted it, easing to 0), the way
-- the fish pushed it (a unit vector), how far its shadow falls (points).
local PIECE_SOURCE = [[
fn piece(uv: vec2<f32>, rect: vec4<f32>) -> vec4<f32> {
	if any(uv < vec2(0.0)) || any(uv >= vec2(1.0)) { return vec4(0.0); }
	return zgx_pond(rect.xy + uv * rect.zw);
}
fn layer(input: LayerInput) -> vec4<f32> {
	let s = input.params[0];
	let k = input.params[1];
	let r = input.params[2];
	let b = input.params[3];
	let t = input.time * k.y + s.w;
	let bob = b.x * b.x * sin(10.4 * (1.0 - b.x));
	let turn = s.z + k.z * sin(t) + k.w * input.time + 0.045 * bob;
	let off = k.x * vec2(sin(0.7 * t + 1.3), cos(0.53 * t)) + b.yz * 2.5 * bob;
	let grow = 1.0 + 0.02 * bob;
	let c = cos(turn);
	let n = sin(turn);
	let rotate = mat2x2<f32>(vec2(c,-n),vec2(n,c));
	let per_point = 1.0/(grow*s.xy);
	let uv = vec2(.5) + (rotate*(input.p-off-.5*input.size))*per_point;
	let light = (rotate*normalize(vec2(-1.0,-1.2)))*per_point;
	let colour = piece(uv,r);
	var shade = 0.0;
	if colour.a < 1.0 { shade = .38*piece(uv+light*b.w*(1.0+.4*bob),r).a; }
	if colour.a == 0.0 { return vec4(0.0,0.0,0.0,shade); }
	let toward = piece(uv+light*1.3,r).a;
	let away = piece(uv-light*1.3,r).a;
	var rgb = mix(colour.rgb,vec3(1.0,.99,.9),.3*clamp(colour.a-toward,0.0,1.0));
	rgb *= 1.0-.28*clamp(colour.a-away,0.0,1.0);
	let a = colour.a+shade*(1.0-colour.a);
	return vec4(rgb * colour.a / a, a);
}
]]

-- The pads, gathered as they grow, in clusters: which side (-1 left, 1
-- right), how far across its margin from the page's edge (0) toward the
-- middle column (1), how far down the page; then each pad's piece, where
-- it lies from the cluster's anchor (points, `inward` toward the column),
-- and its turn in degrees. Later pads lie over earlier ones.
type Member = { piece: string, inward: number, down: number, turn: number }
type Cluster = { side: number, across: number, down: number, pads: { Member } }
local CLUSTERS: { Cluster } = {
	{ side = -1, across = 0.38, down = 0.13, pads = {
		{ piece = "pad_mottled", inward = -30, down = 92, turn = 300 },
		{ piece = "pad_small", inward = 78, down = -44, turn = 200 },
		{ piece = "pad_lily_big", inward = 0, down = 0, turn = 20 },
	} },
	{ side = -1, across = 0.5, down = 0.66, pads = {
		{ piece = "pad_small", inward = -60, down = -50, turn = 40 },
		{ piece = "pad_mid", inward = 0, down = 0, turn = 120 },
		{ piece = "pad_lily", inward = 70, down = 52, turn = 250 },
	} },
	{ side = 1, across = 0.45, down = 0.2, pads = {
		{ piece = "pad_small", inward = 58, down = 50, turn = 160 },
		{ piece = "pad_lily", inward = 0, down = 0, turn = 80 },
	} },
	{ side = 1, across = 0.42, down = 0.8, pads = {
		{ piece = "pad_mottled", inward = -20, down = -100, turn = 210 },
		{ piece = "pad_mid", inward = 95, down = -55, turn = 30 },
		{ piece = "pad_big", inward = 0, down = 0, turn = 330 },
		{ piece = "pad_small", inward = 60, down = 72, turn = 100 },
	} },
}
local PETALS = { "petal", "petal_small", "petal", "petal_small" }
-- The page height the pond is painted for; on a shorter page its pieces
-- shrink with it.
local TALL = 900
-- How far a piece's shadow falls (points, at full size).
local SHADOW = 3.5

-- Petals: how fast they drift (points a second).
local PETAL_SPEED = 6

local atlas = paint_bitmap(function()
	return art
end)
local piece_shader: any = nil

local function pieces(): any
	if piece_shader == nil then
		piece_shader = layer_shader(PIECE_SOURCE, { fps = 30, images = { pond = atlas() } })
	end
	return piece_shader
end

type Size = { w: number, h: number }
type Offset = { x: number, y: number }
type Float = {
	el: Element?, project: ((number) -> (number, number, number))?,
	x: number, y: number, radius: number, last: { [number]: Offset }, bob: any,
}
type Surface = { water: water.Surface, floats: { Float }, sampleTime: number? }
export type MouthContact = {
	from_x: number, from_y: number, start: number,
	x: number, y: number, time: number, nx: number, ny: number, reach: number,
}
export type Watcher = {
	surface: Surface?,
	see: (index: number, nose_x: number, nose_y: number, time: number, present: number) -> (),
	try_rise: (MouthContact, number) -> boolean,
	reset: () -> (),
	Surface: (State<Size>) -> Node,
}

local function scale(size: Size): number
	return math.clamp(size.h / TALL, 0.65, 1)
end

local function pad_radius(m: Member, k: number): number
	return (art.pieces[m.piece].w - 6) / 2 * k
end

-- How far in from the page's edge a cluster's anchor lies: its share of
-- the margin, or as far in as keeps its outermost pad on the page.
local function anchor_across(c: Cluster, page: Size, margin: number): number
	local k = scale(page)
	local need = 0
	for _, m in c.pads do
		need = math.max(need, pad_radius(m, k) - m.inward * k + 2)
	end
	return math.max(margin * c.across, need)
end

-- How far down the page a cluster's anchor lies, kept so its pads stay
-- between the page's top and foot.
local function anchor_down(c: Cluster, page: Size): number
	local k = scale(page)
	local top, foot = 0, 0
	for _, m in c.pads do
		top = math.max(top, pad_radius(m, k) - m.down * k + 2)
		foot = math.max(foot, pad_radius(m, k) + m.down * k + 2)
	end
	return math.clamp(page.h * c.down, top, math.max(page.h - foot, top))
end

local function projected(item: Float, ahead: number): (number, number, number)
	if item.project then return item.project(ahead) end
	return item.x, item.y, item.radius
end

local function bind_float(slot: Float, visible: boolean, el: Element)
	if visible then
		slot.el = el
	elseif slot.el == el then
		if slot.bob then slot.bob:cancel() end
		slot.el, slot.bob = nil, nil
		table.clear(slot.last)
	end
end

-- ZGX binds layer_clock when it mounts a node. Carry the pond's visible
-- time into the replacement so Reduce Motion freezes the existing paint.
local function floating_ink(clock: () -> number, props_at, bind)
	local origin = clock()
	local function draw(running: boolean): Node
		local held: Element? = nil
		local props = props_at(clock()-origin)
		props.layer_shader, props.layer_clock = pieces(), running
		props.on_visible = function(visible: boolean, el: Element)
			if visible and held ~= el then
				held = el
				bind(true,el)
			elseif not visible and held == el then
				bind(false,el)
				held = nil
			end
		end
		ui.on_cleanup(function()
			if held then bind(false,held) end
		end)
		return ui.div(props)
	end
	return ui.show(motion.reduced, function(): Node return draw(false) end, function(): Node return draw(true) end)
end

local function pad(c: Cluster, m: Member, size: State<Size>, night: boolean, slot: Float, clock: () -> number, column: () -> number): Node
	local paint = art.pieces[m.piece]
	local phase = math.random() * math.pi * 2
	local pace = 0.3 + math.random() * 0.2
	-- A pad's contact centre changes with the layout. Petals follow their drifting clips.
	local layout = ui.computed(function()
		local page = size:get()
		local k = scale(page)
		local margin = math.max((page.w - column()) / 2, 0)
		local from_edge = anchor_across(c, page, margin) + m.inward * k
		local radius = pad_radius(m, k)
		return {
			x = if c.side < 0 then from_edge else page.w - from_edge,
			y = anchor_down(c, page) + m.down * k,
			radius = radius,
			-- The circular ink bounds include antialiasing. Leave room for
			-- the largest swell, contact nudge and shadow in the shader.
			side = 2*math.ceil(1.02*paint.ink_radius*k + 3*k + 2.5 + 1.4*SHADOW*k)+2,
			visible = margin > 0 and from_edge + radius <= margin,
		}
	end)
	return ui.show(function(): boolean
		local position = layout:get()
		slot.x, slot.y, slot.radius = position.x, position.y, position.radius
		return position.visible
	end, function(): Node
		return floating_ink(clock, function(offset: number)
			return {
				absolute = true,
				left = function(): number
					local p = layout:get()
					return p.x - p.side / 2
				end,
				top = function(): number
					local p = layout:get()
					return p.y - p.side / 2
				end,
				w = function(): number return layout:get().side end,
				h = function(): number return layout:get().side end,
				pointer_events = "none",
				aria_hidden = true,
				layer_params = function(): { { number } }
					local k = scale(size:get())
					return {
						{ paint.w * k, paint.h * k, math.rad(m.turn), phase+pace*offset },
						{ 3 * k, pace, 0.05, 0 },
						if night then paint.night else paint.day,
						{ 0, 0, 0, SHADOW * k },
					}
				end,
			}
		end, function(visible: boolean, el: Element)
			bind_float(slot,visible,el)
		end)
	end)
end

local function petal(name: string, size: State<Size>, night: boolean, slot: Float, clock: () -> number): Node
	local paint = art.pieces[name]
	local side = math.ceil(math.sqrt(paint.w^2+paint.h^2)+2*SHADOW)+2
	local tx, ty = 0, 0
	local from_x, from_y = 0, 0
	local leg: any = nil
	local seconds = 1
	local paused_at: number? = nil
	local spin = (if math.random() < 0.5 then -1 else 1) * (0.03 + math.random() * 0.04)

	-- tx and ty are the destination. Locate the painted petal at
	-- the sample's display time, including the easing of its native clip.
	slot.project = function(ahead: number): (number, number, number)
		local r = 0.45*paint.h
		local cursor = if leg then leg.currentTime else paused_at
		if not cursor then return tx, ty, r end
		local t = math.clamp((cursor/1000 + ahead)/seconds, 0, 1)
		local blend = 0.5 - 0.5*math.cos(math.pi*t)
		return from_x + (tx-from_x)*blend, from_y + (ty-from_y)*blend, r
	end

	local function drift()
		local el = slot.el
		local page = size:peek()
		if not el or motion.reduced_now() or page.w <= 0 then
			return
		end
		if not paused_at then
			local nx, ny = tx, ty
			for _ = 1, 8 do
				local aim = math.random() * math.pi * 2
				local far = 120 + math.random() * 240
				nx, ny = tx + math.cos(aim) * far, ty + math.sin(aim) * far
				if nx > side and nx < page.w - side and ny > side and ny < page.h - side then
					break
				end
				nx, ny = side + math.random() * (page.w - 2 * side), side + math.random() * (page.h - 2 * side)
			end
			local far = math.sqrt((nx - tx) ^ 2 + (ny - ty) ^ 2)
			from_x, from_y = tx, ty
			tx, ty = nx, ny
			seconds = math.max(far / PETAL_SPEED, 4)
		end
		leg = anime.animate(el, {
			x = { from_x - side / 2, tx - side / 2 },
			y = { from_y - side / 2, ty - side / 2 },
			duration = seconds * 1000,
			ease = "inOutSine",
			frameRate = 30, autoplay = false,
			onComplete = function()
				if slot.el == el then
					leg = nil
					drift()
				end
			end,
		})
		if paused_at then leg:seek(paused_at) end
		paused_at = nil
		leg:play()
	end

	local turn, phase = math.random()*math.pi*2, math.random()*math.pi*2
	return floating_ink(clock, function(offset: number)
		return {
			absolute = true,
			left = 0,
			top = 0,
			w = side,
			h = side,
			pointer_events = "none",
			aria_hidden = true,
			layer_params = {
				{ paint.w, paint.h, turn+spin*offset, phase+0.4*offset },
				{ 0, 0.4, 0.15, spin },
				if night then paint.night else paint.day,
				{ 0, 0, 0, SHADOW * 0.6 },
			},
		}
	end, function(visible: boolean, el: Element)
		if visible then
			local page = size:peek()
			if tx == 0 and ty == 0 then
				tx = side + math.random() * math.max(page.w - 2 * side, 1)
				ty = side + math.random() * math.max(page.h - 2 * side, 1)
			end
			bind_float(slot, true, el)
			local x, y = projected(slot,0)
			anime.utils.set(el, { x = x - side / 2, y = y - side / 2 })
			drift()
		elseif slot.el == el then
			if leg then
				paused_at = leg.currentTime
				leg:cancel()
				leg = nil
			end
			bind_float(slot, false, el)
		end
	end)
end

local function surface(size: State<Size>, watcher: Watcher, night: boolean, clock: () -> number, column: () -> number): Node
	local props: { [any]: any } = {
		absolute = true,
		left = 0,
		top = 0,
		w = 0,
		h = 0,
		overflow = "visible",
		pointer_events = "none",
		aria_hidden = true,
	}
	local here: Surface = { water = water.attach(props, night), floats = {} }
	watcher.surface = here
	ui.on_cleanup(function()
		if watcher.surface == here then
			watcher.reset()
			watcher.surface = nil
		end
	end)
	local function float_slot(): Float
		local slot: Float = {x = 0, y = 0, radius = 0, el = nil, bob = nil, last = {}, project = nil}
		table.insert(here.floats, slot)
		return slot
	end
	for _, c in CLUSTERS do
		for _, m in c.pads do
			table.insert(props, pad(c, m, size, night, float_slot(), clock, column))
		end
	end
	for _, name in PETALS do
		table.insert(props, petal(name, size, night, float_slot(), clock))
	end
	return ui.div(props)
end

-- First entry into a floating object's rim between two nose positions.
-- Relative coordinates also account for the drift of a small petal.
local function entry(ox: number, oy: number, x: number, y: number, radius: number): number?
	local outside = ox*ox + oy*oy - radius*radius
	if outside <= 0 then return nil end
	local dx, dy = x-ox, y-oy
	local along = -(ox*dx + oy*dy)
	if along <= 0 then return nil end
	local length2 = dx*dx + dy*dy
	local disc = along*along - length2*outside
	if disc <= 0 then return nil end
	local fraction = outside / (along + math.sqrt(disc))
	return if fraction <= 1 then fraction else nil
end

-- Swim tracks are authored a fraction of a second ahead. Schedule only
-- actual contacts. A late clip handoff starts each packet at its proper age.
function M.new(clock: () -> number, column: () -> number): Watcher
	local watcher: Watcher
	local pending: { [() -> ()]: boolean } = {}
	local previous: { [number]: {x: number, y: number, time: number} } = {}
	local quiet_until = 0
	local last_brush = -math.huge
	local quiet_gap = 8
	local function at_pose(here: Surface, time: number, present: number, play: (number) -> ())
		local delay = time - present
		if delay <= 0 then
			play(-delay)
			return
		end
		local cancel: () -> ()
		cancel = ui.after(delay*1000, function()
			pending[cancel] = nil
			if watcher.surface == here and not motion.reduced_now() then
				play(math.max(0, clock() - time))
			end
		end)
		pending[cancel] = true
	end
	watcher = {
		surface = nil,
		reset = function()
			for cancel in pending do cancel() end
			table.clear(pending)
			table.clear(previous)
			local here = watcher.surface
			if not here then return end
			here.sampleTime = nil
			here.water.clear()
			for _, item in here.floats do
				table.clear(item.last)
				if item.bob then
					item.bob:cancel()
					item.bob = nil
					if item.el then anime.utils.set(item.el, {layerParam12 = 0}) end
				end
			end
		end,
		see = function(index: number, hx: number, hy: number, time: number, present: number)
			local here = watcher.surface
			if not here then return end
			local field = here.water
			local nose = previous[index]
			local refresh = here.sampleTime ~= time
			here.sampleTime = time
			for _, item in here.floats do
				local el = item.el
				if not el then continue end
				if refresh and item.project then item.x, item.y, item.radius = item.project(time-present) end
				local r = item.radius
				local dx, dy = hx-item.x, hy-item.y
				local last = item.last[index]
				if not last or not nose then
					item.last[index] = {x = dx, y = dy}
					continue
				end
				local ox, oy = last.x, last.y
				last.x, last.y = dx, dy
				local fraction = entry(ox, oy, dx, dy, r)
				if not fraction then continue end
				local nx = (ox + (dx-ox)*fraction)/r
				local ny = (oy + (dy-oy)*fraction)/r
				local px = nose.x + (hx-nose.x)*fraction
				local py = nose.y + (hy-nose.y)*fraction
				local hit = nose.time + (time-nose.time)*fraction
				last_brush = math.max(last_brush, hit)
				at_pose(here, hit, present, function(late)
					if item.el ~= el or item.bob or late >= 0.95 then return end
					anime.utils.set(el, {layerParam13 = -nx, layerParam14 = -ny})
					item.bob = anime.animate(el, {layerParam12 = {1-late/0.95, 0}, duration = 950-1000*late,
						ease = "linear", frameRate = 30, onComplete = function() item.bob = nil end})
					-- A cluster can rock together. Give the pond time to settle
					-- before drawing another visible disturbance.
					local now = hit + late
					if now >= quiet_until then
						quiet_until = now + quiet_gap
						field.touch(px, py, nx, ny, r, late)
					end
				end)
			end
			if nose then
				nose.x, nose.y, nose.time = hx, hy, time
			else
				previous[index] = {x = hx, y = hy, time = time}
			end
		end,
		try_rise = function(c: MouthContact, present: number): boolean
			local here = watcher.surface
			if not here or motion.reduced_now() or c.time < quiet_until or c.time-last_brush < quiet_gap then
				return false
			end
			-- Sweep the approaching mouth against the moving floats. Leave
			-- room for the entire ripple and the petal's drift as it fades.
			for _, item in here.floats do
				if not item.el then continue end
				local x0, y0, r = projected(item,c.start-present)
				local x1, y1 = projected(item,c.time-present)
				local ox, oy = c.from_x-x0, c.from_y-y0
				local clearance = r + c.reach + 10
				if ox*ox+oy*oy <= clearance*clearance or entry(ox, oy, c.x-x1, c.y-y1, clearance) then
					return false
				end
			end
			local field = here.water
			quiet_until = c.time + quiet_gap
			at_pose(here, c.time, present, function(late)
				quiet_until = math.max(quiet_until, c.time + late + quiet_gap)
				field.sip(c.x, c.y, c.nx, c.ny, c.reach, late)
			end)
			return true
		end,
		Surface = function(size: State<Size>): Node
			return ui.show(function(): boolean
				return size:get().w > 0 and atlas() ~= nil
			end, function(): Node
				return ui.show(function(): boolean
					return not Art.paper()
				end, function(): Node
					return surface(size, watcher, true, clock, column)
				end, function(): Node
					return surface(size, watcher, false, clock, column)
				end)
			end)
		end,
	}
	return watcher
end

return M
