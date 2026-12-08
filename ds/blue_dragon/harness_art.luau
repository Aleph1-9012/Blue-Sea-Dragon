-- The agents' art in the sidebar, the tabs and the panel: who each chat's
-- agent is (its bucket and mark), and the painted ink the rows sit in.
local Art = require("./art")
local RegistryMark = require("@ds/registry_mark")
local layer_shader = require("./atlas_shader")("art")
local paint_bitmap = require("./paint_bitmap")
local paint = require("./harness_paint/atlas")
local ink = require("./harness_paint/ink")
local motion = require("@ds/motion")
local clocked = require("./layer_clock")

local M = {}

M.WORDS = 44
M.WORKING_ROOM = 16
-- The waterline: in from the rows' right edge, how wide its strip is, and
-- the room every row keeps before it (its words, its corner, its wash).
M.WATER_IN = 4
M.WATER_W = paint.water.w
M.ROOM = 6
-- The agent inks used by tab chips. Sidebar selections share Antigravity's ink.
local POOL: { [string]: { { number } } } = {
	claude = { { 110, 46, 32 }, { 217, 119, 87 } },
	openai = { { 58, 66, 76 }, { 170, 182, 194 } },
	antigravity = { { 26, 56, 110 }, { 90, 140, 230 } },
	others = { { 40, 70, 96 }, { 150, 200, 235 } },
}

local bitmap = paint_bitmap(function()
	return paint
end)
function M.ready(): boolean
	return bitmap() ~= nil
end

-- Resolve one device pixel of the original paint. Alpha is premultiplied in the
-- provider tiles so a transparent edge retains its pigment during filtering.
local INK_SAMPLE = [[
fn read_ink(uv: vec2<f32>, footprint: vec2<f32>) -> vec4<f32> {
	let texel = 1.0 / zgx_art_size();
	let span = sqrt(max(footprint * footprint - texel * texel, vec2(0.0)));
	let a = span * vec2(0.375, 0.125);
	let b = span * vec2(-0.125, 0.375);
	let c = 0.25 * (zgx_art(uv + a) + zgx_art(uv - a) + zgx_art(uv + b) + zgx_art(uv - b));
	return vec4(c.rgb / max(c.a, 0.00001), c.a);
}
]]

-- Neutral fibers in the OpenAI knot need a darker ink on paper. The gold knots
-- keep a separate tone, and the alpha curve leaves the holes between loops open.
local OPENAI_PAPER = [[
fn openai_on_paper(ink: vec4<f32>) -> vec4<f32> {
	let value = dot(ink.rgb, vec3(0.2126, 0.7152, 0.0722));
	let graphite = mix(vec3(0.35, 0.41, 0.48), vec3(0.055, 0.09, 0.14), smoothstep(0.42, 1.0, value));
	let ochre = mix(vec3(0.30, 0.15, 0.05), vec3(0.57, 0.33, 0.09), smoothstep(0.22, 0.84, value));
	let gold = smoothstep(0.09, 0.42, ink.r - ink.b);
	let gap = 1.0 - ink.a;
	return vec4(mix(graphite, ochre, gold), 1.0 - gap*gap*gap);
}
]]
local function paper_ink(): number
	return if Art.paper() then 1 else 0
end

-- A piece: params[0] its rect in the atlas (u, v, width, height);
-- params[1] its box in the element (points); params[2] its opacity, and
-- whether it repeats down the element (the waterline's tile), and whether it is a provider mark.
-- Where the panel rim's painted left part ends, of its width.
local RIM_SPLIT = 0.56
local SPRITE = INK_SAMPLE .. OPENAI_PAPER .. [[
fn layer(input: LayerInput) -> vec4<f32> {
	let r = input.params[0];
	let d = input.params[1];
	let o = input.params[2];
	var q = (input.p - d.xy) / d.zw;
	if o.y > 1.5 {
		// Use the painted corner at each end. Only the straight brushstroke
		// stretches; the turn into the vertical waterline stays at print scale.
		let split = input.size.x * $RIM_SPLIT;
		let left = input.p.x < split;
		let x = select(input.size.x - input.p.x, input.p.x, left);
		let run = select(input.size.x - split, split, left);
		let corner = min(20.0, run);
		let t = max(x - corner, 0.0) / max(run - corner, 1.0);
		q.x = 1.0 - (min(x,corner) + t * (d.z - corner - 8.0)) / d.z;
	} else if abs(o.y) > 0.5 {
		q.y = fract(q.y);
	}
	if any(q < vec2(0.0)) || any(q >= vec2(1.0)) {
		return vec4(0.0);
	}
	let uv = r.xy + q * r.zw;
	if o.z > 0.5 {
		let ink = read_ink(uv, r.zw / (d.zw * input.scale));
		if o.w > 0.5 { return openai_on_paper(ink); }
		return ink;
	}
	let c = zgx_art(uv);
	let taper = select(1.0, 1.0 - smoothstep(0.08, 1.0, input.p.y / input.size.y), o.y < 0.0);
	return vec4(c.rgb, c.a * o.x * taper);
}
]]
SPRITE = (string.gsub(SPRITE, "%$RIM_SPLIT", string.format("%.2f", RIM_SPLIT)))
local sprite_shader: any = nil
local function sprite(): any
	if sprite_shader == nil then
		sprite_shader = layer_shader(SPRITE, { images = { art = bitmap() } })
	end
	return sprite_shader
end

-- Two waves displace each Working creature's trail below its head.
local TRAIL = INK_SAMPLE .. OPENAI_PAPER .. [[
fn trail_hash(p: vec2<f32>) -> f32 {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
fn trail_noise(p: vec2<f32>) -> f32 {
	let i = floor(p);
	let f = fract(p);
	let u = f * f * (3.0 - 2.0 * f);
	let a = mix(trail_hash(i), trail_hash(i + vec2(1.0, 0.0)), u.x);
	let b = mix(trail_hash(i + vec2(0.0, 1.0)), trail_hash(i + vec2(1.0, 1.0)), u.x);
	return mix(a, b, u.y);
}
fn trail_drift(k: f32, y: f32, t: f32, seed: f32) -> f32 {
	// Amplitude (points), wavelength (points), period (seconds), and where
	// it leaves the creature; the second, smaller wave's; how much the far
	// end swings more.
	var w = vec4(1.4, 150.0, 6.0, 40.0);
	var v = vec3(0.5, 70.0, 3.75);
	var grow = 0.0;
	if k > 2.5 {
		w = vec4(1.2, 125.0, 4.0, 40.0);
		v = vec3(0.45, 60.0, 2.5);
		grow = 0.6;
	} else if k > 1.5 {
		w = vec4(1.6, 110.0, 5.0, 40.0);
		v = vec3(0.65, 52.0, 3.0);
	} else if k > 0.5 {
		w = vec4(0.9, 240.0, 7.5, 44.0);
		v = vec3(0.25, 90.0, 5.0);
	}
	let below = max(y - w.w, 0.0);
	let reach = smoothstep(0.0, 70.0, below) * (1.0 + grow * min(below / 400.0, 1.0));
	let tau = 6.2831853;
	return reach * (w.x * sin(tau * (y / w.y - t / w.z) + seed)
		+ v.x * sin(tau * (y / v.y - t / v.z) + seed * 1.7 + 1.3));
}
fn layer(input: LayerInput) -> vec4<f32> {
	let r = input.params[0];
	let d = input.params[1];
	let o = input.params[2];
	let m = input.params[3];
	let t = input.time + m.x;
	let y = 10.0 + input.p.y;
	let dx = trail_drift(o.y, y, t, m.y) * m.z;
	let q = (input.p - vec2(dx, 0.0) - d.xy) / d.zw;
	if any(q < vec2(0.0)) || any(q >= vec2(1.0)) {
		return vec4(0.0);
	}
	var c = read_ink(r.xy + q * r.zw, r.zw / (d.zw * input.scale));
	if c.a <= 0.0 {
		return vec4(0.0);
	}
	if m.w > 0.5 {
		let weight = mix(1.0, 0.46, smoothstep(0.43, 0.76, q.y));
		c = mix(c, openai_on_paper(c), weight);
	}
	// Each lit feature in its own time: a noise down the trail, slowly
	// changing, never a band sweeping it.
	let n = trail_noise(vec2(y / 14.0 + m.y * 9.0, t / 2.6));
	let lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	var lit = 0.16 * smoothstep(0.45, 0.8, lum);
	if o.y > 0.5 && o.y < 1.5 {
		lit = lit + 0.3 * smoothstep(0.12, 0.3, c.r - c.b);
	}
	let gain = 1.0 + lit * (2.0 * n - 1.0) * m.z;
	return vec4(min(c.rgb * gain, vec3(1.0)), c.a);
}
]]
-- By creature: its kind in TRAIL, its seed (so the four trails sway independently).
local KIND: { [string]: number } = { claude = 0, openai = 1, antigravity = 2, others = 3 }
local SEED: { [string]: number } = { claude = 0, openai = 2.1, antigravity = 4.4, others = 1.3 }

-- The Working portraits and their trails share a texture.
local ink_bitmap = paint_bitmap(function()
	return ink
end)
local function ink_ready(): boolean
	return ink_bitmap() ~= nil
end

local IW, IH, ISCALE = ink.size[1], ink.size[2], ink.scale

local trail_shader: any = nil

local function working_trail(bucket: string): Node
	if trail_shader == nil then
		trail_shader = layer_shader(TRAIL, { fps = 24, images = { art = ink_bitmap() } })
	end
	local r = ink.rects["working." .. bucket]
	local uv = { r[1] / IW, r[2] / IH, r[3] / IW, r[4] / IH }
	local box = { r[5], r[6], r[3] / ISCALE, r[4] / ISCALE }
	local offset, seen = clocked()
	return ui.div {
		absolute = true, left = 0, top = 0, w = M.WORDS + 4, bottom = 0,
		pointer_events = "none", aria_hidden = true, layer_clock = true, layer_shader = trail_shader,
		layer_params = function(): { { number } }
			return { uv, box, { 0, KIND[bucket], 0, 0 }, { offset:get(), SEED[bucket], if motion.reduced() then 0 else 1, if bucket == "openai" then paper_ink() else 0 } }
		end,
		on_visible = seen,
	}
end

-- A wash of ink pooled in a rounded box (the mock's `wash`): its outline
-- wandering, pigment granulated inside and gathered at its wet edge, a
-- neck of it drawn up the waterline. params[0] the wash's colour and
-- strength; params[1] the edge's; params[2] its left and top inset, how
-- far in from the right the waterline is, its rounding; params[3] its
-- outline's wander, its seed. (Its box: the row, less those.)
local POOL_SOURCE = [[
fn pool_hash(p: vec2<f32>) -> f32 {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
fn pool_noise(p: vec2<f32>) -> f32 {
	let i = floor(p);
	let f = fract(p);
	let u = f * f * (3.0 - 2.0 * f);
	let a = mix(pool_hash(i), pool_hash(i + vec2(1.0, 0.0)), u.x);
	let b = mix(pool_hash(i + vec2(0.0, 1.0)), pool_hash(i + vec2(1.0, 1.0)), u.x);
	return mix(a, b, u.y);
}
fn layer(input: LayerInput) -> vec4<f32> {
	let wash = input.params[0];
	let rim = input.params[1];
	let g = input.params[2];
	let k = input.params[3];
	let p = input.p;
	let line = input.size.x - g.z;
	let box = vec4(g.x, g.y, line + 2.0, input.size.y - g.y);
	let s = vec2(k.y * 17.0, k.y * 5.0);
	let n1 = pool_noise(p / 9.0 + s);
	let n2 = pool_noise(p / 2.2 + s + vec2(5.0, 3.0));
	let n3 = pool_noise(p / 0.7 + s + vec2(11.0, 7.0));
	let c = 0.5 * (box.xy + box.zw);
	let half = 0.5 * (box.zw - box.xy) - vec2(g.w);
	let q = abs(p - c) - half;
	var sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - g.w;
	// The neck: drawn up the waterline over the pool's right end.
	let ny = clamp(p.y, box.y + 7.0, box.w - 7.0);
	let neck = length(p - vec2(line - 3.0, ny)) - 2.4;
	sd = min(sd, neck);
	sd = sd + k.x * (n1 - 0.5) * 2.0 + 0.6 * (n2 - 0.5);
	let body = 1.0 - smoothstep(-0.6, 0.6, sd);
	let band = smoothstep(-2.6, -0.4, sd) * body;
	var a = body * wash.a * (0.75 + 0.5 * (n2 - 0.5)) * (0.85 + 0.3 * n3);
	a = max(a, band * rim.a * (0.7 + 0.3 * n3));
	if a <= 0.0 {
		return vec4(0.0);
	}
	return vec4(mix(wash.rgb, rim.rgb, band), a);
}
]]
local pool_shader: any = nil
local function pool(): any
	if pool_shader == nil then
		pool_shader = layer_shader(POOL_SOURCE, {})
	end
	return pool_shader
end

-- A pool's params (POOL_SOURCE's): its ink, its box's insets (left, top),
-- the waterline's (from the right), its rounding, its wander, its seed.
local function pool_params(bucket: string, left: number, top: number, line: number, round: number, wander: number, seed: number): { { number } }
	local c = POOL[bucket] or POOL.others
	return {
		{ c[1][1] / 255, c[1][2] / 255, c[1][3] / 255, 0.55 },
		{ c[2][1] / 255, c[2][2] / 255, c[2][3] / 255, 0.8 },
		{ left, top, line, round },
		{ wander, seed, 0, 0 },
	}
end

-- A piece's params, its top left at (x, y) in the element: its rect,
-- placed by the offset it was cropped at.
local W, H, SCALE = paint.size[1], paint.size[2], paint.scale
local NONE = { { 0, 0, 0, 0 }, { 0, 0, 1, 1 }, { 0, 0, 0, 0 } }
local function piece(key: string, x: number, y: number): { { number } }
	local r = paint.rects[key]
	if not r then
		return NONE
	end
	return {
		{ r[1] / W, r[2] / H, r[3] / W, r[4] / H },
		{ x + r[5], y + r[6], r[3] / SCALE, r[4] / SCALE },
		{ 1, 0, 0, 0 },
	}
end

-- A layer of the atlas over its box, its params as they stand.
local function layer(props: { [any]: any }, params: () -> { { number } }): Node
	props.pointer_events = "none"
	props.aria_hidden = true
	props.layer_clock = false
	props.layer_shader = sprite()
	props.layer_params = params
	return ui.div(props)
end

-- The isolated portrait and the smaller tab mark share the same paper ink.
local function painted_mark(key: string, size: number, extent: number?): Node
	local r = paint.rects[key]
	local uv = { r[1] / W, r[2] / H, r[3] / W, r[4] / H }
	local scale = (extent or size) / math.max(r[3], r[4])
	local w, height = r[3] * scale, r[4] * scale
	local box = { (size - w) / 2, (size - height) / 2, w, height }
	local openai = key == "creature.openai" or key == "chipmark.openai"
	return ui.div {
		w = size, h = size, shrink = 0, pointer_events = "none", aria_hidden = true,
		layer_clock = false, layer_shader = sprite(),
		layer_params = if openai then function()
			return { uv, box, { 1, 0, 1, paper_ink() } }
		end else { uv, box, { 1, 0, 1, 0 } },
	}
end

-- The top: the surface under the window's controls, its left corner
-- turning down into the actions' trail (a tide pool at each action), its
-- right corner into the waterline. Laid under the actions' column, in its
-- frame (x from its left, y from its top): `width` the column's, `rows`
-- how many actions it has. The rim is painted for widths a step apart,
-- stretched from the seam to fit; the trail for 2 to 6 actions.
local TOP = paint.top

local function panel_rim(width: () -> number): Node
	return ui.show(M.ready, function(): Node
		return ui.div {
			w_full = true, h_full = true, pointer_events = "none", aria_hidden = true,
			layer({ id = "blue-dragon-panel-rim", w_full = true, h = 24 }, function()
				local first, step, count = TOP.rim[1], TOP.rim[2], TOP.rim[3]
				local index = math.clamp(math.floor((width() * RIM_SPLIT + TOP.seam - first) / step + 0.5), 0, count - 1)
				local p = piece(`top.rim.{first + index * step}`, 0, TOP.pad)
				p[3] = { 1, 2, 0, 0 }
				return p
			end),
			layer({ absolute = true, right = M.WATER_IN - M.WATER_W / 2, w = M.WATER_W, top = 16, bottom = 0 }, function()
				local p = piece("water", 0, 0)
				p[2] = { 0, 0, M.WATER_W, paint.water.period }
				p[3] = { 1, -1, 0, 0 }
				return p
			end),
		}
	end)
end

local function project_trail(): Node
	return ui.show(M.ready, function()
		return layer({ w_full = true, h_full = true }, function()
			return piece("top.trail.2", -2, 10)
		end)
	end)
end

local ACTION = 32
export type TopProps = { width: () -> number, rows: () -> number }
local function top_trail(props: TopProps): Node
	return ui.show(M.ready, function(): Node
		local box = { absolute = true, left = 0, top = 0, right = 0, bottom = 0 }
		return ui.div {
			absolute = true,
			left = 0,
			right = 0,
			top = -TOP.pad,
			h = function(): number
				return props.rows() * ACTION + TOP.pad + 12
			end,
			pointer_events = "none",
			layer(table.clone(box), function(): { { number } }
				local k = math.clamp(props.rows(), TOP.rows[1], TOP.rows[2])
				return piece(`top.trail.{k}`, 0, TOP.pad)
			end),
			layer(table.clone(box), function(): { { number } }
				local wc = props.width()
				local from, step, count = TOP.rim[1], TOP.rim[2], TOP.rim[3]
				local i = math.clamp(math.floor((wc - from) / step + 0.5), 0, count - 1)
				local wv = from + i * step
				local p = piece(`top.rim.{wv}`, 0, TOP.pad)
				local seam = TOP.seam
				local sx = (wc - 4 - seam) / (wv - 4 - seam)
				local d = p[2]
				p[2] = { seam + (d[1] - seam) * sx, d[2], d[3] * sx, d[4] }
				return p
			end),
		}
	end)
end

-- An action's mark (plus, lens, branch) for its tide pool, 20 points
-- square; nothing until the atlas is decoded.
local function action_mark(name: string): Node
	return ui.show(M.ready, function(): Node
		return layer({ w = 20, h = 20, shrink = 0 }, function(): { { number } }
			return piece(`top.mark.{name}`, 0, 0)
		end)
	end)
end

-- The open tab uses its own agent's ink.
local function chip_pool(bucket: () -> string): Node
	return ui.div {
		absolute = true,
		left = 0,
		top = 0,
		right = 0,
		bottom = 0,
		pointer_events = "none",
		aria_hidden = true,
		layer_shader = pool(),
		layer_params = function(): { { number } }
			return pool_params(bucket(), 1, 1, 3, 10, 1.6, 0.11)
		end,
	}
end
-- The waterline down the sidebar's right edge: its painted tile repeated.
-- (The caller places it: its middle `WATER_IN` in from the rows' edge.)
-- (`flip`: mirrored across, its lit side to the right: the panel's, down
-- its left edge.)
local function waterline(props: { [any]: any }, flip: boolean?): Node
	return ui.show(M.ready, function(): Node
		return layer(props, function(): { { number } }
			local p = piece("water", 0, 0)
			p[2] = if flip then { M.WATER_W, 0, -M.WATER_W, paint.water.period } else { 0, 0, M.WATER_W, paint.water.period }
			p[3] = { 1, 1, 0, 0 }
			return p
		end)
	end)
end

local function trail(bucket: string): Node
	return ui.show(ink_ready, function() return working_trail(bucket) end)
end
local function selection(lane: () -> boolean, compact: () -> boolean): Node
	return ui.div {
		w_full = true, h_full = true, layer_shader = pool(),
		layer_params = function() return pool_params("antigravity", if lane() then 36 else 2, 2, M.WATER_IN, if compact() then 9 else 12, 2.6, 0.37) end,
	}
end
local function status(state: any): Node
	return ui.show(M.ready, function()
		return layer({ w_full = true, h_full = true }, function()
			local v = state:get()
			if v.status ~= "working" and v.status ~= "approval" and v.status ~= "input" then return NONE end
			local bead = v.status == "working"
			return piece(if bead then "bead" else "drop", 24-M.WATER_IN-(if bead then 7 else 16), (if v.compact then 15 else 23)-(if bead then 12 else 9))
		end)
	end)
end
-- Shared by the sidebar view menu and the title strip.
M.on = ui.persist("blue_dragon_sidebar_harness", true)

local NAMES = { claude = "Claude", openai = "OpenAI", antigravity = "Antigravity", others = "Other agents" }
local OWN: { [string]: boolean } = { claude = true, openai = true, antigravity = true }
local CREATURE_NAMES: { [string]: string } = {
	cursor = "Cursor", grok = "Grok", devin = "Devin", opencode = "OpenCode",
	pi = "Pi", hermes = "Hermes", muse = "Muse", factory = "Factory Droid",
}
-- Registry IDs and native harnesses can name the same painting.
local MARK_ALIASES: { [string]: string } = {
	["factory-droid"] = "factory", droid = "factory", ["opencode-v2"] = "opencode",
	["grok-build"] = "grok", ["muse-code"] = "muse", ["pi-acp"] = "pi",
	["claude-code"] = "claude", ["claude-acp"] = "claude", codex = "openai",
	["codex-acp"] = "openai", ["antigravity-acp"] = "antigravity",
}

type Agent = { agent: string?, harness: string? }

function M.bucket(s: Agent): string
	local a = s.agent or ""
	return if OWN[a] then a else "others"
end

local function mark_id(value: string?): string?
	if not value then return nil end
	local slug, registry_prefix = string.gsub(value, "^acp%.", "")
	local key = MARK_ALIASES[slug] or slug
	if CREATURE_NAMES[key] or OWN[key] then return key end
	return if registry_prefix > 0 then value else nil
end

local function agent_mark(s: Agent): string
	return mark_id(s.agent) or mark_id(s.harness) or "others"
end

-- Shared by Activity and the composer. A registry provider supplies its own fallback.
function M.ProviderMark(provider: string, size: number, fallback: () -> Node, label: string?): Node
	local id = mark_id(provider) or provider
	local key = "creature." .. id
	local art: Node
	if OWN[id] or CREATURE_NAMES[id] or id == "others" then
		art = Art.paint(Art.square(size), function(): Node
			return ui.show(M.ready, function(): Node? return painted_mark(key, size) end)
		end)
	else
		art = fallback()
	end
	return ui.div {
		w = size, h = size, shrink = 0, items = "center", justify = "center", pointer_events = "none",
		role = "img", label = label or CREATURE_NAMES[id] or NAMES[id] or (string.gsub(id, "^acp%.", "")),
		art,
	}
end

function M.ActivityMark(chat: () -> Agent, plain: () -> Node, size: number?): Node
	local slot = size or 20
	return ui.presence(function(): string
		return agent_mark(chat())
	end, function(id: string): Node
		return M.ProviderMark(id, slot, function(): Node
			if string.sub(id, 1, 4) == "acp." then
				return RegistryMark { harness = id, size = slot, bare = true }
			end
			return plain()
		end)
	end)
end

export type RowProps = {
	body: Node, bucket: string, compact: () -> boolean, selected: () -> boolean,
	has_art_lane: () -> boolean, working: () -> boolean, status: () -> string?,
	gap: number, marks: () -> boolean,
}
function M.Row(props: RowProps): Node
	return ui.div {
		relative = true, w_full = true, shrink = 0,
		ui.show(function() return M.on:get() and props.selected() end, function()
			local box = Art.fill()
			box.bottom = function() return if props.working() then -M.WORKING_ROOM else 0 end
			return Art.paint(box, function(): Node
				return selection(props.has_art_lane, props.compact)
			end)
		end),
		ui.div { w_full = true, props.body },
		ui.show(props.working, function()
			local box = Art.fill()
			box.bottom = -props.gap - M.WORKING_ROOM - 4
			return Art.paint(box, function(): Node return trail(props.bucket) end)
		end),
		ui.show(function()
			local s = props.status()
			return props.marks() and (s == "working" or s == "approval" or s == "input")
		end, function()
			return Art.paint({ absolute = true, right = 0, top = 0, w = 24, bottom = 0 }, function(): Node
				return status(ui.computed(function()
					return { status = props.status(), compact = props.compact() }
				end))
			end)
		end),
	}
end

M.TOP_LINE = 6.2
function M.Top(p: TopProps): Node
	return Art.paint(Art.fill(), function(): Node return top_trail(p) end)
end

function M.ActionMark(name: string): Node
	return Art.paint(Art.square(20), function(): Node return action_mark(name) end)
end

function M.ChipPool(bucket: () -> string): Node
	return Art.paint(Art.fill(), function(): Node return chip_pool(bucket) end)
end

function M.ChipMark(bucket, plain, individual): Node
	return ui.presence(bucket, function(id)
		if not OWN[id] then return if individual then individual() else plain() end
		return Art.paint(Art.square(20), function(): Node
			return ui.show(M.ready, function(): Node? return painted_mark("chipmark." .. id, 20, 19) end)
		end)
	end)
end

-- (`options.flip`: mirrored, for the panel's left edge; `capped`: starting
-- under the panel's rim.)
function M.Waterline(box: { [any]: any }, options: { flip: boolean?, capped: boolean? }?): Node
	return Art.paint(box, function(): Node
		local inner = Art.fill()
		if options and options.capped then inner.top = 18 end
		return waterline(inner, options ~= nil and options.flip == true)
	end)
end

-- The panel home's rim over its actions, `width()` across, and its
-- waterline down from it.
function M.PanelRim(box: { [any]: any }, width: () -> number): Node
	return Art.paint(box, function(): Node return panel_rim(width) end)
end

-- The project's trail into the panel home's actions.
function M.ProjectTrail(box: { [any]: any }): Node
	return Art.paint(box, project_trail)
end
return M
