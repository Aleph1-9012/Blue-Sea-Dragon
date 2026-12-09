--!strict
local Art = require("./art")
local layer_shader = require("./atlas_shader")("art")
-- The panel home as one colony (Blue Sea Dragon's screens/panel/home): a red
-- crab on driftwood heads it, the colony's stem hangs from the wood by a
-- holdfast, the openers ride in its swimming bells, and its members hang
-- off it below (run actions' polyps, ports' tentacles, chats' swimmers).
-- The pieces are painted (harness_paint/colony) and drawn by layer shaders.
local paint_bitmap = require("./paint_bitmap")
local motion = require("@ds/motion")
local clocked = require("./layer_clock")
local paint = require("./harness_paint/colony")

local M = {}

local bitmap = paint_bitmap(function()
	return paint
end)
function M.ready(): boolean
	return bitmap() ~= nil
end

-- WGSL numbers always carry a point.
local function n(v: number): string
	return string.format("%.4f", v)
end
-- A piece's rect on the sheet (pixels) and its box from its anchor
-- (points: top left, size).
local function rect(name: string): string
	local r = paint.rects[name]
	return `vec4<f32>({n(r[1])},{n(r[2])},{n(r[3])},{n(r[4])})`
end
local function box(name: string): string
	local r = paint.rects[name]
	return `vec4<f32>({n(r[5])},{n(r[6])},{n(r[3] / r[7])},{n(r[4] / r[7])})`
end

-- The stem and tail shaders draw these lines directly and bind no paint sheet.
local LINE_INK = [[
fn colony_over(under: vec4<f32>, ink: vec4<f32>) -> vec4<f32> {
    return ink+under*(1.0-ink.a);
}
// A line `half` points either side of its middle, `d` from it; thinner
// than a pixel, it keeps its ink and spreads.
fn colony_line(d: f32, half: f32, px: f32) -> f32 {
    let h = max(half,0.5*px);
    return (1.0-smoothstep(h-0.5*px,h+0.5*px,d))*min(1.0,half/h);
}
// The stem: a glass thread, a dim core between a lit left edge and a
// deeper right one; `dx` points right of its middle.
fn colony_stem(dx: f32, px: f32) -> vec4<f32> {
    let core = 0.82*colony_line(abs(dx),0.75,px);
    let dim = 0.78*colony_line(abs(dx-0.8),0.15,px);
    let lit = 0.9*colony_line(abs(dx+0.7),0.19,px);
    var c = vec4<f32>(vec3<f32>(0.133,0.243,0.502)*core,core);
    c = colony_over(c,vec4<f32>(vec3<f32>(0.357,0.553,0.910)*dim,dim));
    return colony_over(c,vec4<f32>(vec3<f32>(0.588,0.737,0.937)*lit,lit));
}
fn colony_out(c: vec4<f32>) -> vec4<f32> {
    if c.a <= 0.0 { return vec4<f32>(0.0); }
    return vec4<f32>(c.rgb/c.a,min(c.a,1.0));
}
]]

-- Reading the sheet: premultiplied, four taps across a device pixel's
-- footprint (`foot`: sheet texels a device pixel) so it doesn't shimmer
-- when drawn smaller than painted. Pieces compose premultiplied and leave
-- straight.
local INK = LINE_INK .. [[
fn colony_read(uv: vec2<f32>, foot: f32) -> vec4<f32> {
    let texel = 1.0/zgx_art_size();
    let fp = texel*max(foot,1.0);
    let span = sqrt(max(fp*fp-texel*texel,vec2<f32>(0.0)));
    let a = span*vec2<f32>(0.375,0.125);
    let b = span*vec2<f32>(-0.125,0.375);
    return 0.25*(zgx_art(uv+a)+zgx_art(uv-a)+zgx_art(uv+b)+zgx_art(uv-b));
}
fn colony_piece(p: vec2<f32>, r: vec4<f32>, b: vec4<f32>, foot: f32) -> vec4<f32> {
    let l = (p-b.xy)/b.zw;
    if any(l < vec2<f32>(0.0)) || any(l >= vec2<f32>(1.0)) { return vec4<f32>(0.0); }
    return colony_read((r.xy+l*r.zw)/zgx_art_size(),foot);
}
]]

-- ---------------------------------------------------------------------------
-- The head: the crab on its driftwood, the stem's top under the log.
--
-- Drawn over the panel home's block (its frame: x from the block's left
-- edge, its padding included; y from its top, its top padding included),
-- to `size.y` (the stem runs to the bottom). The crab stands on the log's
-- right part, its size stepping down in a narrow panel so the title keeps
-- its column; the log keeps its left end and fork where painted and is cut
-- at one seam to the panel's width. params[0]: the clock's offset
-- (seconds), whether it stands still.

local GRIP = paint.grip
local LOG_Y, LOG_W = paint.log.y, paint.log.w
local WOOD_W = 600
local SPLIT = 150 -- where the wood's left part ends and its cut right part begins

-- The crab's scale with the block's width (full from `from + span` wide,
-- never under `least`), and its middle from the block's right edge
-- (`inset + reach` at full scale). The page sets its tag by the same.
local CRAB = { from = 150, span = 182, least = 0.7, inset = 14, reach = 91 }
function M.crab_scale(block: number): number
	return math.clamp((block - CRAB.from) / CRAB.span, CRAB.least, 1)
end
function M.crab_right(block: number): number
	return CRAB.inset + CRAB.reach * M.crab_scale(block)
end

-- The crab's room (crab units from its centre) with its claws' swing.
local CRAB_MIN, CRAB_MAX = "vec2<f32>(-50.0,-40.0)", "vec2<f32>(50.0,24.0)"

-- A shader's source with its `$NAME`s filled in.
local function fill(src: string, vars: { [string]: string }): string
	return (string.gsub(src, "%$([%w_]+)", function(key: string): string
		local v = vars[key]
		assert(v, key)
		return v
	end))
end

local HEAD = INK .. paint.crab .. fill([[
fn layer(input: LayerInput) -> vec4<f32> {
    let w = input.size.x;
    let p = input.p;
    let px = 1.0/input.scale;
    let k = clamp((w-$SCALE_FROM)/$SCALE_SPAN,$SCALE_MIN,1.0);
    let crab_at = vec2<f32>(w-$CRAB_IN-$CRAB_REACH*k,$GRIP-43.2*k);
    let o = input.params[0];
    let ph = select(fract((input.time+o.x)/3.0),0.0,o.y > 0.5);
    let stem_x = 0.5*w;
    var col = vec4<f32>(0.0);
    if p.y > $STEM_TOP {
        col = colony_stem(p.x-stem_x,px);
    }
    let fade = smoothstep($SPLIT_IN,$SPLIT,p.x);
    let wood_foot = $WOOD_PX/input.scale;
    var wood = vec4<f32>(0.0);
    if fade < 1.0 {
        wood = colony_piece(p,$WOOD_R,$WOOD_B,wood_foot)*(1.0-fade);
    }
    if fade > 0.0 {
        wood += colony_piece(p+vec2<f32>($WOOD_W-w,0.0),$WOOD_R,$WOOD_B,wood_foot)*fade;
    }
    col = colony_over(col,wood);
    col = colony_over(col,colony_piece(p-vec2<f32>(stem_x,0.0),$HOLD_R,$HOLD_B,2.5/input.scale));
    let u = (p-crab_at)/(2.4*k);
    if all(u > $CRAB_MIN) && all(u < $CRAB_MAX) {
        col = colony_over(col,crab_ink(u,ph,0.0,0.0,2.5/(k*input.scale)));
    }
    return colony_out(col);
}
]], {
	GRIP = n(GRIP), STEM_TOP = n(LOG_Y + LOG_W - 1), SPLIT_IN = n(SPLIT - 16), SPLIT = n(SPLIT),
	WOOD_PX = n(paint.rects.wood[7]), WOOD_R = rect("wood"), WOOD_B = box("wood"), WOOD_W = n(WOOD_W),
	HOLD_R = rect("holdfast"), HOLD_B = box("holdfast"), CRAB_MIN = CRAB_MIN, CRAB_MAX = CRAB_MAX,
	SCALE_FROM = n(CRAB.from), SCALE_SPAN = n(CRAB.span), SCALE_MIN = n(CRAB.least), CRAB_IN = n(CRAB.inset), CRAB_REACH = n(CRAB.reach),
})

local head_shader: any = nil
local function head(): Node
	return ui.show(M.ready, function(): Node
		if head_shader == nil then
			head_shader = layer_shader(HEAD, { fps = 24, images = { art = bitmap() } })
		end
		local offset, seen = clocked()
		return ui.div {
			id = "blue-dragon-colony-head", w_full = true, h_full = true,
			pointer_events = "none", aria_hidden = true,
			layer_clock = true, layer_shader = head_shader,
			layer_params = function(): { { number } }
				return { { offset:get(), if motion.reduced() then 1 else 0, 0, 0 } }
			end,
			on_visible = seen,
		}
	end)
end

-- ---------------------------------------------------------------------------
-- The bells: the openers' dock. The stem straight down its middle, a
-- swimming bell each step down it (alternating, the first left), each
-- bell's stalk to a node on the stem; after them the bud where the next
-- would grow, then the stem swinging over to the members' line. Each bell
-- beats now and then, a little out of step with the next.
--
-- Its frame: the dock's (the block's width inside its padding), from the
-- dock's top. params[0]: how many bells, the members' line (x), the
-- clock's offset, whether it stands still; params[1].x: whether no crab
-- heads the stem (no chat open), so it fades in under the surface instead
-- of running on from the log. ds/panel_home places the bells' cells by
-- the same measures.

local BELL_TOP, BELL_STEP, TURN = 27, 31, 48
M.BELL_TOP, M.BELL_STEP, M.TURN = BELL_TOP, BELL_STEP, TURN

local DOCK = INK .. fill([[
fn dock_bump(u: f32, a: f32, b: f32) -> f32 {
    if u <= a || u >= b { return 0.0; }
    let s = sin(3.14159265*(u-a)/(b-a));
    return s*s;
}
fn dock_bell(p: vec2<f32>, sx: f32, i: f32, t: f32, still: f32, foot: f32) -> vec4<f32> {
    let left = i-2.0*floor(i*0.5) < 0.5;
    let side = select(1.0,-1.0,left);
    let c = vec2<f32>(sx+side*33.0,$TOP+$STEP*i);
    let beat = select(dock_bump(fract(t/4.6+i*0.29),0.0,0.3),0.0,still > 0.5);
    // The beat squeezes the bell's body, not its stalk to the stem.
    let body = 1.0-smoothstep(22.0,31.0,abs(p.x-c.x));
    let q = vec2<f32>(c.x+(p.x-c.x)/(1.0-0.05*beat*body),c.y+(p.y-c.y)/(1.0+0.02*beat*body));
    if left {
        return colony_piece(q-c,$BELL_L_R,$BELL_L_B,foot);
    }
    return colony_piece(q-c,$BELL_R_R,$BELL_R_B,foot);
}
fn layer(input: LayerInput) -> vec4<f32> {
    let p = input.p;
    let px = 1.0/input.scale;
    let o = input.params[0];
    let count = o.x;
    let lane = o.y;
    let t = input.time+o.z;
    let still = o.w;
    let sx = 0.5*input.size.x;
    let foot = 2.5/input.scale;
    let yn = $TOP+$STEP*count;
    var dx = p.x-sx;
    if p.y > yn+$TURN {
        dx = p.x-lane;
    } else if p.y > yn {
        let v = (p.y-yn)/$TURN;
        let s = v*v*(3.0-2.0*v);
        let slope = (lane-sx)*6.0*v*(1.0-v)/$TURN;
        dx = (p.x-(sx+(lane-sx)*s))/sqrt(1.0+slope*slope);
    }
    var col = colony_stem(dx,px);
    if input.params[1].x > 0.5 {
        col *= smoothstep(0.0,$CAP,p.y);
    }
    let bud = p-vec2<f32>(sx,yn);
    if count-2.0*floor(count*0.5) < 0.5 {
        col = colony_over(col,colony_piece(bud,$BUD_L_R,$BUD_L_B,foot));
    } else {
        col = colony_over(col,colony_piece(bud,$BUD_R_R,$BUD_R_B,foot));
    }
    let i0 = round((p.y-$TOP)/$STEP);
    for (var j = -1.0; j < 1.5; j += 1.0) {
        let i = i0+j;
        if i >= 0.0 && i < count-0.5 {
            col = colony_over(col,dock_bell(p,sx,i,t,still,foot));
        }
    }
    return colony_out(col);
}
]], {
	TOP = n(BELL_TOP), STEP = n(BELL_STEP), TURN = n(TURN), CAP = n(12),
	BELL_L_R = rect("bell.l"), BELL_L_B = box("bell.l"), BELL_R_R = rect("bell.r"), BELL_R_B = box("bell.r"),
	BUD_L_R = rect("bellbud.l"), BUD_L_B = box("bellbud.l"), BUD_R_R = rect("bellbud.r"), BUD_R_B = box("bellbud.r"),
})

local dock_shader: any = nil
local function dock(values: () -> any): Node
	return ui.show(M.ready, function(): Node
		if dock_shader == nil then
			dock_shader = layer_shader(DOCK, { fps = 24, images = { art = bitmap() } })
		end
		local offset, seen = clocked()
		return ui.div {
			id = "blue-dragon-colony-dock", w_full = true, h_full = true,
			pointer_events = "none", aria_hidden = true,
			layer_clock = true, layer_shader = dock_shader,
			layer_params = function(): { { number } }
				local v = values() or {}
				return {
					{ v.count or 0, v.lane or 38, offset:get(), if motion.reduced() then 1 else 0 },
					{ if v.capped then 1 else 0, 0, 0, 0 },
				}
			end,
			on_visible = seen,
		}
	end)
end

-- ---------------------------------------------------------------------------
-- The stem down a part of the page (Run, Ports, Chats): its members hang
-- one a step apart from `y0`, and between them it bows, out to one side
-- and the other, through each member's node; above the first and below
-- the last it runs straight down the members' line.
--
-- Its frame: the part's gutter, from its top, on past its foot through
-- the gap under it. params[0]: the line (x), the first member's node (y),
-- the step, how many; params[1]: how far it bows.

local STEM = LINE_INK .. [[
fn layer(input: LayerInput) -> vec4<f32> {
    let p = input.p;
    let o = input.params[0];
    let lane = o.x;
    let y0 = o.y;
    let step = max(o.z,1.0);
    let count = o.w;
    let amp = input.params[1].x;
    // The gap after the last row can be shorter than one more row.
    let end = min(y0+step*count,input.size.y-1.0);
    var dx = p.x-lane;
    if p.y > y0 && p.y < end {
        let taper = min(0.75*step,end-y0);
        let u = clamp((end-p.y)/taper,0.0,1.0);
        let envelope = u*u*(3.0-2.0*u);
        let omega = 3.14159265/step;
        let phase = (p.y-y0)*omega;
        let bend = amp*sin(phase);
        let slope = amp*omega*cos(phase)*envelope-bend*6.0*u*(1.0-u)/taper;
        dx = (p.x-lane-bend*envelope)/sqrt(1.0+slope*slope);
    }
    return colony_out(colony_stem(dx,1.0/input.scale));
}
]]

local stem_shader: any = nil
local function stem(values: () -> any): Node
	if stem_shader == nil then
		stem_shader = layer_shader(STEM, {})
	end
	return ui.div {
		id = "blue-dragon-colony-stem", w_full = true, h_full = true,
		pointer_events = "none", aria_hidden = true,
		layer_clock = false, layer_shader = stem_shader,
		layer_params = function(): { { number } }
			local v = values() or {}
			return { { v.lane or 38, v.y0 or 0, v.step or 50, v.count or 0 }, { v.bow or 6, 0, 0, 0 } }
		end,
	}
end

-- ---------------------------------------------------------------------------
-- A member, in its row's gutter: a run action's polyp (running: swollen,
-- its stomach lit, it swells and eases), Add action's bud, an import's
-- dim polyp; a port's tentacle (its knots drift); a chat's swimmer
-- (working: tilted, a wake behind, its bell beating; needs you: flushed
-- coral; done or idle: upright).
--
-- params[0]: which piece, where its anchor is (x, y: a polyp's or a
-- tentacle's node on the stem, a swimmer's middle), whether it stands
-- still; params[1]: the clock's offset, a seed.

local KINDS = { "polyp.run", "polyp.idle", "polyp.add", "tentacle", "swimmer.working", "swimmer.needs", "swimmer.done" }
local KIND: { [string]: number } = {}
for i, k in KINDS do
	KIND[k] = i - 1
end
-- The kinds that move.
local MOVES: { [string]: boolean } = { ["polyp.run"] = true, tentacle = true, ["swimmer.working"] = true }

local function piece_calls(): string
	local out = {}
	for i, k in KINDS do
		table.insert(out, `    if kind < {n(i - 0.5)} \{ return colony_piece(q,{rect(k)},{box(k)},foot); }`)
	end
	return table.concat(out, "\n")
end

local MEMBER = INK .. fill([[
fn member_piece(q: vec2<f32>, kind: f32, foot: f32) -> vec4<f32> {
$CALLS
    return vec4<f32>(0.0);
}
fn layer(input: LayerInput) -> vec4<f32> {
    let o = input.params[0];
    let kind = o.x;
    let at = o.yz;
    let still = o.w > 0.5;
    let t = select(input.time+input.params[1].x,0.0,still);
    let seed = input.params[1].y;
    let tau = 6.2831853;
    var q = input.p-at;
    if kind < 0.5 {
        // Running: its flask swells and eases about the members' line.
        let swell = 1.0+0.055*sin(tau*t/1.8+seed);
        let below = smoothstep(4.0,10.0,q.y);
        q.x = -8.0+(q.x+8.0)/mix(1.0,swell,below);
    } else if kind < 3.5 && kind > 2.5 {
        // A tentacle: its far end drifts with the water.
        let reach = clamp(q.y/44.0,0.0,1.2);
        q.x -= 1.6*sin(tau*t/5.5+seed)*reach*reach;
    } else if kind < 4.5 && kind > 3.5 {
        // Working: it beats and swims on the spot.
        q.x -= 1.2*sin(tau*t/3.2+seed);
        q.y = q.y/(1.0+0.045*sin(tau*t/1.1+seed));
    }
    return colony_out(member_piece(q,kind,2.5/input.scale));
}
]], { CALLS = piece_calls() })

local member_shader: any = nil
local function member(values: () -> any): Node
	return ui.show(M.ready, function(): Node
		if member_shader == nil then
			member_shader = layer_shader(MEMBER, { fps = 24, images = { art = bitmap() } })
		end
		return ui.presence(function(): string
			local v = values() or {}
			return v.kind or "polyp.idle"
		end, function(kind: string): Node
			local moves = MOVES[kind] == true
			local offset, seen = clocked()
			return ui.div {
				w_full = true, h_full = true, pointer_events = "none", aria_hidden = true,
				layer_clock = moves, layer_shader = member_shader,
				layer_params = function(): { { number } }
					local v = values() or {}
					local still = if moves and not motion.reduced() then 0 else 1
					return { { KIND[kind] or 1, v.x or 38, v.y or 4, still }, { offset:get(), v.seed or 0, 0, 0 } }
				end,
				on_visible = if moves then seen else nil,
			}
		end, { w_full = true, h_full = true })
	end)
end

-- ---------------------------------------------------------------------------
-- The tail: past the last member the stem trails off into plain threads
-- (no knots: they're not ports), fanning down toward the jelly, as long
-- as the room under the page's parts. The current reaches the free ends
-- below the last fork. The outer tips follow it a little later.

local TAIL = LINE_INK .. [[
fn tail_offset(v: f32, lean: f32, wave: f32, ph: f32) -> f32 {
    return (lean+4.5*sin(v*wave+ph))*v;
}
fn tail_thread(p: vec2<f32>, x0: f32, top: f32, len: f32, lean: f32, wave: f32, ph: f32, px: f32) -> vec4<f32> {
    let v = (p.y-top)/len;
    if v < 0.0 || v > 1.0 { return vec4<f32>(0.0); }
    let x = x0+tail_offset(v,lean,wave,ph);
    let slope = (lean+4.5*(sin(v*wave+ph)+v*wave*cos(v*wave+ph)))/len;
    let d = abs(p.x-x)/sqrt(1.0+slope*slope);
    let half = 0.55*(1.0-0.75*v);
    let a = 0.69*colony_line(d,half,px);
    let lit = 0.47*colony_line(abs(p.x-x+0.35),0.18,px)*(1.0-smoothstep(0.3,0.5,v));
    let c = vec4<f32>(vec3<f32>(0.498,0.659,0.941)*a,a);
    let taper = smoothstep(0.0,3.0,min(p.y-top,top+len-p.y));
    return colony_over(c,vec4<f32>(vec3<f32>(0.804,0.871,0.961)*lit,lit))*taper;
}
fn tail_fork(p: vec2<f32>, lane: f32, reach: f32, at: f32, len: f32, lean: f32, wave: f32, ph: f32, px: f32) -> vec4<f32> {
    let root = lane+tail_offset(at/0.95,-6.0,3.2,0.0);
    return tail_thread(p,root,2.0+reach*at,reach*len,lean,wave,ph,px);
}
fn layer(input: LayerInput) -> vec4<f32> {
    var p = input.p;
    let px = 1.0/input.scale;
    let o = input.params[0];
    let lane = o.x;
    if abs(p.x-lane-8.0) > 27.0+px { return vec4<f32>(0.0); }
    let reach = max(40.0,input.size.y-8.0);
    let free = smoothstep(0.38,0.95,(p.y-2.0)/reach);
    if free > 0.0 && o.z > 0.5 {
        let t = input.time+o.y;
        let lag = 1.15*free+0.025*(p.x-lane);
        let current = sin(0.76*t-lag)+0.18*sin(0.41*t-0.7*lag);
        p.x -= min(3.25,0.04*reach)*free*current;
    }
    var col = vec4<f32>(0.0);
    if p.y < 10.0 {
        col = colony_stem(p.x-lane,px)*(1.0-smoothstep(4.0,10.0,p.y));
    }
    col = colony_over(col,tail_thread(p,lane,2.0,reach*0.95,-6.0,3.2,0.0,px));
    col = colony_over(col,tail_fork(p,lane,reach,0.12,0.82,10.0,3.6,1.7,px));
    col = colony_over(col,tail_fork(p,lane,reach,0.24,0.69,22.0,4.0,3.4,px));
    col = colony_over(col,tail_fork(p,lane,reach,0.36,0.56,4.0,4.4,5.1,px));
    return colony_out(col);
}
]]

local tail_shader: any = nil
local function tail(values: () -> any): Node
	if tail_shader == nil then
		tail_shader = layer_shader(TAIL, { fps = 24 })
	end
	local function threads(moving: boolean): Node
		local offset, seen = clocked()
		return ui.div {
			id = "blue-dragon-colony-tail", w_full = true, h_full = true,
			pointer_events = "none", aria_hidden = true,
			layer_clock = moving, layer_shader = tail_shader,
			layer_params = function(): { { number } }
				local v = values() or {}
				return { { v.lane or 38, offset:get(), if moving then 1 else 0, 0 } }
			end,
			on_visible = if moving then seen else nil,
		}
	end
	return ui.show(motion.reduced, function() return threads(false) end, function() return threads(true) end)
end

-- Each part in `box`, following `values()` (Head has none).
local function placed(part: (values: () -> any) -> Node): (box: { [any]: any }, values: () -> any) -> Node
	return function(box: { [any]: any }, values: () -> any): Node
		return Art.paint(box, function(): Node
			local v = ui.computed(values)
			return part(function(): any return v:get() end)
		end)
	end
end
function M.Head(box: { [any]: any }): Node
	return Art.paint(box, head)
end
M.Dock = placed(dock)
M.Stem = placed(stem)
M.Member = placed(member)
M.Tail = placed(tail)

return M
