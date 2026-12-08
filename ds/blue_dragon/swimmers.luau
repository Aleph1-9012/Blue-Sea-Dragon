local Art = require("./art")
local layer_shader = require("./atlas_shader")("atlas")
-- Shared koi pond for the transcript and new-chat backdrop.
local paint_bitmap = require("./paint_bitmap")
local motion = require("@ds/motion")
local swim = require("./swim_motion")

local M = {}

-- All four liveries share the original lossless fin displacement maps.
-- The painted lip on the koi's muzzle (its material's coordinates), and
-- how the head's rise toward the viewer moves it.
local MOUTH = { x = 0.478, y = 0.013, lift_x = 0.030, lift_y = 0.075 }
local fish_source = [[
fn inside_tile(uv: vec2<f32>) -> vec2<f32> {
	let inset = vec2(0.5 / 640.0, 0.5 / 384.0);
	return clamp(uv, inset, vec2(1.0)-inset);
}
fn uv_of(p: vec2<f32>) -> vec2<f32> {
	return (p+vec2(0.55,0.265))/vec2(1.1,0.66);
}
// Centreline offset and slope. The tail carries a travelling wave about
// one body length long. Amplitudes here are one-sided, in body lengths.
fn wave(x: f32, phase: f32, front: f32, tail: f32) -> vec2<f32> {
	let q = clamp(0.5-x,0.0,1.08);
	let a = 0.025+q*(-0.065+0.14*q);
	let t = clamp((q-0.18)/0.72,0.0,1.0);
	let power = mix(front,tail,t*t*(3.0-2.0*t));
	let dPower = (front-tail)*(6.0/0.72)*t*(1.0-t);
	let angle = phase+6.35*(1.0-q);
	let sn = sin(angle);
	return vec2(power*a*sn, (power*(0.065-0.28*q)+a*dPower)*sn+power*6.35*a*cos(angle));
}
// Invert one arc in its own tangent frame. The shoulder and aft body meet
// with the same position and tangent while their curvatures can differ.
fn unarc(p: vec2<f32>, k: f32) -> vec2<f32> {
	if abs(k) < 0.001 { return p; }
	let a = k*p.x;
	let b = 1.0-k*p.y;
	return vec2(atan2(a,b)/k,(2.0*p.y-k*dot(p,p))/(1.0+length(vec2(a,b))));
}
fn unbend(p: vec2<f32>, front: f32, tail: f32) -> vec2<f32> {
	let shoulder = 0.23;
	let joint = -0.11;
	let span = joint-shoulder;
	let angle = front*span;
	let c = cos(angle);
	let s = sin(angle);
	// sinc and (1-cos(a))/a, stable when the shoulder passes through zero.
	let a2 = angle*angle;
	let centre = vec2(shoulder+span*(1.0-a2*(1.0/6.0-a2/120.0)),
	                  span*angle*(0.5-a2*(1.0/24.0-a2/720.0)));
	let delta = p-centre;
	let rear = vec2(c*delta.x+s*delta.y,-s*delta.x+c*delta.y);
	if rear.x < 0.0 { return vec2(joint,0.0)+unarc(rear,tail); }
	if p.x < shoulder { return vec2(shoulder,0.0)+unarc(vec2(p.x-shoulder,p.y),front); }
	return p;
}
fn fin(p: vec2<f32>, stroke: vec2<f32>, zero: vec2<f32>) -> vec2<f32> {
	let uv = inside_tile(uv_of(p))*vec2(0.5,1.0);
	let a = zgx_fins(uv).rg-zero;
	let b = zgx_fins(uv+vec2(0.5,0.0)).rg-zero;
	return (a*stroke.x+b*stroke.y)*(255.0/1150.0);
}
fn paper_mark(uv: vec2<f32>) -> vec4<f32> {
	return zgx_atlas(inside_tile(uv) / vec2(2.0, 4.0));
}
// The first two atlas rows hold the original cobalt and vermilion koi.
fn original_ink(paint: vec4<f32>, tile: vec2<f32>, uv: vec2<f32>) -> vec4<f32> {
	let ink = paint.rgb;
	let chroma = max(max(ink.r, ink.g), ink.b) - min(min(ink.r, ink.g), ink.b);
	let pearl = (1.0 - smoothstep(0.10, 0.41, chroma)) * smoothstep(0.43, 0.80, ink.g);
	let inset = vec2(1.0, 0.5) / zgx_wash_size();
	let cell = clamp(uv, inset, vec2(1.0) - inset);
	let guide = zgx_wash((vec2(tile.x, 0.0) + cell) * vec2(0.5, 1.0)).rgb;
	let value = dot(ink, vec3(0.21, 0.72, 0.07));
	var rgb = ink;
	var wash: vec3<f32>;
	if tile.x < 0.5 {
		let gold = smoothstep(0.04, 0.25, ink.g - ink.b) * smoothstep(0.06, 0.35, ink.r - ink.b);
		let gold_weight = gold * (1.0 - pearl) * 0.30;
		rgb += gold_weight * vec3(0.57 * (1.0 - rgb.r), 0.24 * (1.0 - rgb.g), -0.32 * rgb.b);
		let blue = smoothstep(0.035, 0.41, ink.b - ink.r) * smoothstep(0.18, 0.44, ink.b);
		rgb += blue * vec3(-0.52 * rgb.r, -(0.10 + 0.24 * (1.0 - ink.g)) * rgb.g, 0.64 * (1.0 - rgb.b));
		let dye = mix(vec3(0.96, 0.68, 0.40), vec3(0.24, 0.58, 0.93), guide.r);
		wash = mix(vec3(0.965, 0.947, 0.905), dye, 0.42 + 0.50 * guide.g);
		rgb = mix(rgb, wash * (0.79 + 0.21 * value), pearl * (0.62 + 0.32 * guide.g));
	} else {
		let hue = (ink.g - ink.b) / max(ink.r - ink.b, 0.04);
		let gilt = smoothstep(0.30, 0.55, hue);
		let pigment = smoothstep(0.10, 0.45, chroma) * smoothstep(0.19, 0.55, ink.r);
		rgb += pigment * mix(vec3(0.43*(1.0-ink.r), -0.19*ink.g, -0.18*ink.b),
		                   vec3(0.40*(1.0-ink.r), 0.25*(1.0-ink.g), -0.29*ink.b), gilt);
		let crimson = vec3(0.77, 0.14, 0.16);
		let gold = vec3(0.85, 0.69, 0.27);
		let shadow = vec3(0.72, 0.75, 0.76);
		// Where the pigments meet, their washes fade into a muted pearl ground.
		let red_share = smoothstep(0.49, 0.84, guide.r);
		let gold_share = 1.0 - smoothstep(0.16, 0.51, guide.r);
		wash = shadow + (0.32 + 0.50*guide.g) * (red_share*(crimson-shadow) + gold_share*(gold-shadow));
		if pearl > 0.0 && paint.a > 0.0 {
			// Each glint follows a light stroke in the original print. Transparent neighbors carry no pigment.
			let texel = vec2(2.0, 4.0) / zgx_atlas_size();
			let mark = paper_mark(uv);
			let a = paper_mark(uv + vec2(-8.0, -4.0) * texel);
			let b = paper_mark(uv + vec2(8.0, -4.0) * texel);
			let c = paper_mark(uv + vec2(0.0, 8.0) * texel);
			let luma = vec3(0.24, 0.63, 0.13);
			let tone = dot(mark.rgb, luma);
			let weight = a.a + b.a + c.a;
			let surround = dot(a.rgb*a.a + b.rgb*b.a + c.rgb*c.a, luma) / max(0.001, weight);
			let crest = smoothstep(0.007, 0.071, tone-surround) * smoothstep(0.28, 0.68, tone);
			let silver = smoothstep(0.11, 0.47, mark.b-mark.r) * smoothstep(0.32, 0.73, tone);
			let painted = smoothstep(0.39, 0.79, mark.a) * smoothstep(0.30, 0.95, weight);
			let shine = mix(0.69 * silver, 0.97, crest) * painted;
			let family = smoothstep(0.35, 0.65, guide.r + 0.78*guide.r*(1.0-guide.r)*(mark.b-mark.r));
			let glaze = mix(wash, mix(gold, crimson, family), 0.32 * (1.0 - smoothstep(0.34, 0.84, tone)));
			let nacre = mix(vec3(0.78, 0.82, 0.84), vec3(0.965, 0.960, 0.935), tone);
			rgb = mix(rgb, mix(glaze * (0.81 + 0.19*value), nacre, shine), 0.96 * pearl);
		}
	}
	let coverage = paint.a + 0.40 * tile.y * (1.0 - pearl) * paint.a * (1.0 - paint.a);
	let under = (1.0 - coverage) * guide.b * mix(0.48, 0.32, tile.y);
	let alpha = coverage + under;
	return vec4((rgb * coverage + wash * under) / max(alpha, 0.00001), alpha);
}
fn layer(input: LayerInput) -> vec4<f32> {
	let pose = input.params[0];
	let fins = input.params[1];
	let d = (input.p-0.5*input.size)/max(1.0,fins.z);
	if dot(d,d) > 0.415 { return vec4(0.0); }
	let c = cos(pose.x);
	let s = sin(pose.x);
	var local = vec2(c*d.x+s*d.y, -s*d.x+c*d.y);
	let rise = input.params[2].y;
	if rise > 0.0 {
		// Pitch the head toward the viewer about the gills. The body still
		// follows its glide while the muzzle foreshortens and broadens.
		let lift = rise*smoothstep(0.02, 0.42, local.x);
		local = vec2(local.x + $LIFT_X*lift, local.y/(1.0 + $LIFT_Y*lift));
	}
	if local.x > 0.55 { return vec4(0.0); }
	let p = unbend(local,pose.w,fins.w);
	if p.x < -0.63 || p.x > 0.56 || p.y < -0.42 || p.y > 0.47 { return vec4(0.0); }
	var x = p.x;
	for (var i = 0; i < 2; i++) {
		let w = wave(x,pose.y,pose.z,input.params[2].x);
		x -= (x-p.x+(w.x-p.y)*w.y)/(1.0+w.y*w.y);
	}
	let w = wave(x,pose.y,pose.z,input.params[2].x);
	let v = dot(p-vec2(x,w.x),vec2(-w.y,1.0))*inverseSqrt(1.0+w.y*w.y);
	let q = clamp(0.5-x,0.0,1.1);
	let rest = vec2(x-0.033*q*q*q*input.params[2].x*input.params[2].x,v);
	// Tail and dorsal follow the body. The paired fins can still paddle
	// gently on a glide and spread unequally as the fish changes heading.
	let front = smoothstep(-0.19,0.09,rest.x);
	let side = smoothstep(-0.035,0.035,rest.y)*2.0-1.0;
	let tail = vec2(sin(pose.y),cos(pose.y))*input.params[2].x;
	let paddlePhase = fins.x+side*(0.58+0.15*sin(fins.x));
	let paddle = vec2(sin(paddlePhase),cos(paddlePhase))*fins.y*(1.0-0.22*side*pose.w);
	let stroke = mix(tail,paddle,front);
	let zero = zgx_fins(vec2(0.0025,0.005)).rg;
	let shift = fin(rest,stroke,zero);
	var material = rest-shift;
	if dot(shift,shift) > 0.000025 { material = rest-fin(material,stroke,zero); }
	let uv = uv_of(material);
	if any(uv < vec2(0.0)) || any(uv > vec2(1.0)) { return vec4(0.0); }
	let tile = input.params[2].zw;
	var paint = zgx_atlas((tile + inside_tile(uv)) / vec2(2.0, 4.0));
	if tile.y < 2.0 { paint = original_ink(paint, tile, uv); }
	if rise <= 0.0 || material.x < 0.18 { return paint; }
	let head = smoothstep(0.18, 0.46, material.x);
	let lit = mix(paint.rgb, vec3(1.0, 0.97, 0.90), 0.09*rise*head);
	// A little oval opens on the painted muzzle only at the top of the rise.
	let lip = (material - vec2($MOUTH_X, $MOUTH_Y)) / vec2(0.009, 0.019);
	let gape = smoothstep(0.76, 1.0, rise) * (1.0 - smoothstep(0.15, 1.0, dot(lip, lip)));
	return vec4(lit*(1.0 - 0.45*gape), paint.a);
}
]]
fish_source = (string.gsub(fish_source, "%$([%w_]+)", {
	MOUTH_X = string.format("%.3f", MOUTH.x), MOUTH_Y = string.format("%.3f", MOUTH.y),
	LIFT_X = string.format("%.3f", MOUTH.lift_x), LIFT_Y = string.format("%.3f", MOUTH.lift_y),
}))

local function texture(part: string)
	return paint_bitmap(function()
		local art = require("./swimmer_grids/painted")
		return art[part]
	end)
end
local bitmap, fins, wash = texture("encoded"), texture("fins"), texture("wash")
local shader = nil

local function fish_shader(): any
	if not shader then
		shader = layer_shader(fish_source, { images = { atlas = bitmap(), fins = fins(), wash = wash() } })
	end
	return shader
end

local SAMPLES_PER_SECOND = 16
local STEPS_PER_SAMPLE = 3
local STEP = 1 / (SAMPLES_PER_SECOND * STEPS_PER_SAMPLE)
local STRIDE = 12
-- The overlapping samples include contact even when the lift starts on the last committed sample.
local LIFT_FRAMES = 6
local SAMPLES = STRIDE + LIFT_FRAMES
local TAU = 2*math.pi
local LIFT = LIFT_FRAMES/SAMPLES_PER_SECOND
local HOLD = 1/SAMPLES_PER_SECOND
local SETTLE = 0.75

local function rise_height(age: number): number
	local amount = math.clamp(math.min(age/LIFT, (LIFT+HOLD+SETTLE-age)/SETTLE), 0, 1)
	return amount*amount*(3 - 2*amount)
end

local function box(f): number
	return math.ceil(f.length*1.30)+2
end

local function clone_school(school)
	local copy = table.create(#school)
	for i,f in school do copy[i] = table.clone(f) end
	return copy
end

-- A chat route can replace the pond before the old view has finished leaving.
-- Sample the native clip while it is mounted. On departure retain only the school
-- and its timing, so a later route starts without keeping the old view alive.
local read_current_pose = nil
local last_pose = nil

local function advance_school(fish, page, seconds: number)
	while seconds > 0.000001 do
		local dt = math.min(STEP, seconds)
		swim.step_school(fish, page.w, page.h, dt)
		seconds -= dt
	end
end

local function tracks()
	return {x={}, y={}, layerParam0={}, layerParam1={}, layerParam2={},
		layerParam3={}, layerParam4={}, layerParam5={}, layerParam7={}, layerParam8={}}
end

local function body_heading(f): number
	return f.heading + 0.21*f.bend + 0.02*(f.steer-f.bend)
end

local function sample(keys, f, frame)
	local half = box(f)/2
	keys.x[frame], keys.y[frame] = f.x-half, f.y-half
	keys.layerParam0[frame] = body_heading(f)
	keys.layerParam1[frame] = f.phase
	keys.layerParam2[frame], keys.layerParam3[frame] = f.effort, f.bend
	keys.layerParam4[frame], keys.layerParam5[frame] = f.scull, f.fin
	keys.layerParam7[frame], keys.layerParam8[frame] = f.tailBend, f.tailEffort
end

-- Map the painted lip to the pond using the same sampled pose as the
-- fish clip. At the tip the spine is straight and only the front wave acts.
local function muzzle(track, point: number, f, lift: number): (number, number)
	local head = track.layerParam0[point]
	local c, s = math.cos(head), math.sin(head)
	local x = MOUTH.x - MOUTH.lift_x*lift
	local y = (MOUTH.y + 0.0236*track.layerParam2[point]*math.sin(track.layerParam1[point]+6.21)) * (1+MOUTH.lift_y*lift)
	local half = box(f)/2
	return track.x[point]+half+f.length*(c*x-s*y), track.y[point]+half+f.length*(s*x+c*y)
end

function M.Layer(column: () -> number): (Node, (size: { w: number, h: number }) -> ())
	local page = {w=0, h=0}
	local size = ui.use_state(page)
	local seed = math.floor(ui.now()) % 2000000000
	local fish = swim.new_school(seed)
	local keys = table.create(#fish)
	for i = 1,#fish do keys[i] = tracks() end
	-- Told what the fish will do as each stretch is worked out, so its
	-- ripples start as the fish on screen makes them.
	local clip_start = 0
	local nodes = nil
	local clips = {}
	local nextFish = nil
	local stopTimer = nil
	local moving = not motion.reduced_now()
	-- A separate draw keeps the fish's route and the petals' drift independent
	-- of which fish rises. Only visible swimming time advances the interval.
	local rise_seed = 1 + seed%2147483646
	local function wait_between(low: number, high: number): number
		rise_seed = (16807*rise_seed)%2147483647
		return low + (high-low)*rise_seed/2147483647
	end
	local due = wait_between(27, 48)
	local visitor = 1 + rise_seed%#fish
	local rise: {index: number, start: number}? = nil

	local function elapsed(): number
		local _, clip = next(clips)
		return if clip then clip.currentTime/1000 else 0
	end

	local function snapshot()
		local school = clone_school(fish)
		local played = elapsed()
		advance_school(school, page, played)
		return { fish = school, w = page.w, h = page.h, time = clip_start + played,
			rise = rise, due = due, visitor = visitor, rise_seed = rise_seed }
	end

	local function resume_school()
		if read_current_pose == snapshot then return end
		local saved = if read_current_pose then read_current_pose() else last_pose
		if saved then
			fish = saved.fish
			clip_start = saved.time
			rise, due = saved.rise, saved.due
			visitor, rise_seed = saved.visitor, saved.rise_seed
			if saved.w ~= page.w or saved.h ~= page.h then
				for i, f in fish do
					local x, y, tx, ty = f.x, f.y, f.tx, f.ty
					swim.resize(f, saved.w, saved.h, page.w, page.h, i)
					-- New Chat leaves a little more water below the composer.
					-- A fish or waypoint in the overlap stays at the same point.
					if x >= 0 and x <= page.w and y >= 0 and y <= page.h then f.x, f.y = x, y end
					if tx >= 0 and tx <= page.w and ty >= 0 and ty <= page.h then f.tx, f.ty = tx, ty end
				end
			end
		end
		last_pose = nil
		read_current_pose = snapshot
	end

	local pond = require("./pond").new(function(): number return clip_start + elapsed() end, column)

	local function offer_rise(frame: number, present: number)
		local track = keys[visitor]
		local f = fish[visitor]
		local first, peak = frame+1, frame+1+LIFT_FRAMES
		if track.layerParam2[peak] > 0.16 or math.abs(track.layerParam0[peak]-track.layerParam0[first]) > 0.28 then return end
		local step_x = track.x[peak]-track.x[peak-1]
		local step_y = track.y[peak]-track.y[peak-1]
		if step_x*step_x + step_y*step_y > (0.65*f.length/SAMPLES_PER_SECOND)^2 then return end
		local x, y = muzzle(track, peak, f, 1)
		local reach = math.clamp(0.145*f.length, 14, 27)
		local margin = reach + 9
		if x < margin or y < margin or x > page.w-margin or y > page.h-margin then return end
		for other, peer in fish do
			if other == visitor then continue end
			local half = box(peer)/2
			local dx, dy = x-keys[other].x[peak]-half, y-keys[other].y[peak]-half
			if dx*dx + dy*dy < (0.59*peer.length+margin)^2 then return end
		end
		local from_x, from_y = muzzle(track, first, f, 0)
		local start = clip_start + frame/SAMPLES_PER_SECOND
		local angle = track.layerParam0[peak]
		if pond.try_rise({from_x=from_x, from_y=from_y, start=start, x=x, y=y, time=start+LIFT,
			nx=math.cos(angle), ny=math.sin(angle), reach=reach}, present) then
			rise = {index=visitor, start=start}
			due = start + LIFT + wait_between(42, 76)
			visitor = visitor%#fish + 1
		end
	end

	-- Overlapping clips contain the same poses. If a frame or a Lua wakeup
	-- arrives late, enter the next clip at the time already on screen.
	local function play(skip: number)
		local present = clip_start + skip
		if rise and clip_start >= rise.start+LIFT+HOLD+SETTLE then rise = nil end
		local candidate: number? = nil
		local predicted = clone_school(fish)
		for i,f in predicted do
			keys[i].layerParam9 = nil
			f.phase = f.phase%TAU
			f.heading, f.scull = f.heading%TAU, f.scull%TAU
			sample(keys[i],f,1)
		end
		for frame = 1,SAMPLES do
			for _ = 1,STEPS_PER_SAMPLE do
				swim.step_school(predicted,page.w,page.h,STEP)
			end
			for i,f in predicted do
				sample(keys[i],f,frame+1)
				if frame <= STRIDE then
					local time = clip_start + frame/SAMPLES_PER_SECOND
					if i == visitor and not candidate and not rise and time >= due and time >= present
						and f.coasting and f.coastAge >= 0.18 and f.timeLeft >= LIFT
						and f.tailEffort < 0.55 and math.abs(f.yaw) < 0.65 then
						candidate = frame
					end
					local head = keys[i].layerParam0[frame+1]
					local nose = 0.46*f.length
					pond.see(i, f.x+nose*math.cos(head), f.y+nose*math.sin(head),
						time, present)
				end
			end
			if frame == STRIDE then nextFish = clone_school(predicted) end
		end
		if candidate then offer_rise(candidate, present) end
		if rise then
			local heights = table.create(SAMPLES+1, 0)
			for frame = 0, SAMPLES do
				heights[frame+1] = rise_height(clip_start + frame/SAMPLES_PER_SECOND - rise.start)
			end
			keys[rise.index].layerParam9 = heights
		end
		for i,el in nodes do
			if clips[i] then clips[i]:cancel() end
			local track = keys[i]
			track.duration = 1000*SAMPLES/SAMPLES_PER_SECOND
			track.ease, track.autoplay = "linear", false
			clips[i] = anime.animate(el,track)
			if skip > 0 then clips[i]:seek(skip*1000) end
			clips[i]:play()
		end
	end

	-- Stop at the displayed pose on a resize, a palette swap, or hiding the
	-- page. While hidden or at reduced motion the animator owns no timer.
	local function pause()
		pond.reset()
		if stopTimer then stopTimer() stopTimer = nil end
		local played = elapsed()
		advance_school(fish, page, played)
		clip_start += played
		for _,clip in clips do clip:cancel() end
		table.clear(clips)
		nextFish = nil
	end

	local function start()
		if not nodes or page.w <= 0 or page.h <= 0 then return end
		for i,el in nodes do
			local f = fish[i]
			anime.utils.set(el,{
				x=f.x-box(f)/2, y=f.y-box(f)/2, layerParam0=body_heading(f)%TAU,
				layerParam1=f.phase%TAU, layerParam2=f.effort, layerParam3=f.bend,
				layerParam4=f.scull%TAU, layerParam5=f.fin, layerParam6=f.length,
				layerParam7=f.tailBend, layerParam8=f.tailEffort,
				layerParam9=if rise and rise.index == i then rise_height(clip_start - rise.start) else 0,
			})
		end
		if not moving then return end
		play(0)
		local strideSeconds = STRIDE/SAMPLES_PER_SECOND
		local function continue_clip()
			local skip = elapsed()-strideSeconds
			if nextFish and skip >= 0 then
				fish = nextFish
				clip_start += strideSeconds
				play(skip)
			end
			-- Timers can run just before the display advances the clip.
			stopTimer = ui.after(math.max(32,1000*(strideSeconds-elapsed())),continue_clip)
		end
		stopTimer = ui.after(1000*strideSeconds,continue_clip)
	end

	local function paint(index: number, night: boolean, ref): Node
		local function side(): number
			size:get()
			return box(fish[index])
		end
		local row = (if index > 2 then 2 else 0) + (if night then 1 else 0)
		return ui.div {
			id=`pond-koi-{index}`, ref=ref, absolute=true, left=0, top=0, w=side, h=side,
			aria_hidden=true, pointer_events="none", layer_clock=false,
			layer_shader=fish_shader(),
			layer_params={{0,0,0,0},{0,0,fish[index].length,0},{0,0,(index-1)%2,row}},
		}
	end

	ui.effect(function()
		local enabled = not motion.reduced()
		if enabled ~= moving then
			pause()
			moving = enabled
			start()
		end
	end)
	local function leave_school()
		if not nodes then return end
		pause()
		if read_current_pose == snapshot then
			last_pose = snapshot()
			read_current_pose = nil
		end
		nodes = nil
	end
	ui.on_cleanup(leave_school)

	local function school(night: boolean): Node
		local members, children = {}, {}
		for i = 1,#fish do
			members[i] = ui.ref()
			children[i] = paint(i,night,members[i])
		end
		local function leave()
			if nodes == members then leave_school() end
		end
		ui.on_cleanup(leave)
		-- The pond clips all its inhabitants together. One observer starts
		-- their shared simulation after every fish has a mounted target.
		return ui.div {
			absolute=true, left=0, top=0,
			w=function(): number return size:get().w end,
			h=function(): number return size:get().h end,
			pointer_events="none", aria_hidden=true,
			on_visible=function(visible: boolean)
				if visible and nodes ~= members then
					if nodes then pause() end
					resume_school()
					nodes = members
					start()
				elseif not visible then
					leave()
				end
			end,
			table.unpack(children),
		}
	end

	local koi = ui.show(function(): boolean
		if size:get().w <= 0 then return false end
		local pigment, displacement, underpaint = bitmap(), fins(), wash()
		return pigment ~= nil and displacement ~= nil and underpaint ~= nil
	end, function(): Node
		return ui.show(function(): boolean return not Art.paper() end,
			function(): Node return school(true) end,
			function(): Node return school(false) end)
	end)
	return ui.div {
		class="swimmers", absolute=true, left=0, top=0, w=0, h=0,
		overflow="visible", pointer_events="none", aria_hidden=true,
		koi, pond.Surface(size),
	}, function(nextSize: { w: number, h: number })
		if nextSize.w <= 0 or nextSize.h <= 0 or (page.w == nextSize.w and page.h == nextSize.h) then return end
		pause()
		for i,f in fish do swim.resize(f,page.w,page.h,nextSize.w,nextSize.h,i) end
		page = {w=nextSize.w,h=nextSize.h}
		size:set(page)
		start()
	end
end

-- The pond behind a chat, in `box` (the whole page unless given). Its pads
-- keep out of the middle: `width()`, the conversation's, its composer's 24
-- points either side and a 16-point gap.
function M.Pond(width: () -> number, box: { [any]: any }?): Node
	return Art.paint(box or Art.fill(), function(): Node
		local v = ui.computed(function(): number return width() + 48 + 16 end)
		local school, resize = M.Layer(function(): number return v:get() end)
		return ui.div {
			id = "blue-dragon-pond", absolute = true, left = 0, top = 0, right = 0, bottom = 0,
			overflow = "hidden", pointer_events = "none", aria_hidden = true, on_resize = resize, school,
		}
	end)
end

return M
