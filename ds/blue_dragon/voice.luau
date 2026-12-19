-- The composer's ink wave. The microphone feeds the middle of the stroke.
-- Its last few syllables spread towards both ends and settle into dry ink.
local Art = require("./art")
local Ink = require("./ink")
local Sea = require("./sea")
local clocked = require("./layer_clock")
local motion = require("@ds/motion")
local locale = require("@ds/locale")

local M = {}
local LIMIT, WARN = 60, 10

-- The first five numbers pack 15 meter readings, three bytes apiece.
-- The rest of the second row holds the live levels and their arrival time.
-- The final two rows carry the palette and the travelling wave's clock.
local SOURCE = [==[
fn voice_rgb(p: f32) -> vec3<f32> {
    let n = u32(p);
    return vec3(f32(n >> 16u), f32((n >> 8u) & 255u), f32(n & 255u)) / 255.;
}
fn voice_level(input: LayerInput, i: u32) -> f32 {
    let k = i / 3u;
    let row = select(input.params[0], input.params[1], k >= 4u);
    let n = u32(row[k % 4u]);
    return f32((n >> ((i % 3u) * 8u)) & 255u) / 255.;
}
// Interpolate the older readings as the ink moves out to the ends.
fn voice_pressure(input: LayerInput, age: f32) -> f32 {
    let p = clamp(age + .5, 0., 13.99);
    let i = u32(p);
    let t = fract(p);
    let a = voice_level(input, max(i, 1u) - 1u);
    let b = voice_level(input, i);
    let c = voice_level(input, i + 1u);
    return b + .5 * ((a - b) * (1. - t) * (1. - t) + (c - b) * t * t);
}
// Sample the original paint at one point per point. Only its path changes.
fn wash(x: f32, offset: f32, row: f32, pitch: f32, opacity: f32) -> vec4<f32> {
    if abs(offset) >= pitch * .5 || opacity <= 0. { return vec4(0.); }
    let cov = 1. - smoothstep(.37, .50, abs(offset) / pitch);
    // Reflect only on extra-wide tracks, rather than stretching the ink.
    let column = 576. - abs(576. - abs(x) % 1152.);
    let dab = zgx_sample(vec2(column, pitch * row + offset));
    return vec4(dab.rgb, 1.) * (dab.a * opacity * cov);
}
fn over(base: vec4<f32>, top: vec4<f32>) -> vec4<f32> {
    return base * (1. - top.a) + top;
}
// Use the actual arrival time here. Only the moving wake should wait
// for the next 60 ms slot. Keep the beginning of each stroke soft.
fn live_pressure(input: LayerInput, motion: f32) -> f32 {
    let meter = input.params[1];
    let age = max(0., input.time - meter.w);
    let duration = select(.068, .052, meter.z > meter.y);
    let t = max(0., 1. - (age + .008) / duration) * motion;
    return mix(meter.z, meter.y, .5 * t * (1. + t));
}
fn lift(level: f32) -> f32 {
    return sqrt(level) * smoothstep(.015, .115, level);
}
fn layer(input: LayerInput) -> vec4<f32> {
    let state = input.params[3];
    let listening = state.x == 1.;
    let finishing = state.x > 1.5;
    let p = input.p;
    let width = max(1., input.size.x);
    let u = p.x / width;
    let v = (u * 2. - 1.) / mix(1., .92, smoothstep(160., 440., width));
    if abs(v) >= 1. { return vec4(0.); }
    let elapsed = max(0., input.time - state.y);
    let clock = input.time * state.z;
    // Only the travelling washes need a frame of slack for uneven meter delivery.
    let remaining = .06 + 1. / 60. - elapsed;
    let lag = max(0., remaining / .06) * state.z;
    let dt = max(0., -remaining);
    // Once Zeron freezes the meter, let the last swells coast and drain.
    let brake = max(0., 1. - dt / .32);
    let coast = select(0., 2.6 * (1. - brake * brake), finishing);
    let settle = select(0., smoothstep(0., .59, dt * (1. + .43 * abs(v)) + 1. - state.z), finishing);

    // The leading edge of each syllable arrives just before its body.
    let side = v / sqrt(v * v + .004);
    let span = clamp(width / 36., 3.2, 17.);
    let distance = v * side * span * (1. + .08 * v);
    let travel = max(0., distance * .52 - coast);
    let age = travel * state.z + lag;
    let sea = .56 * input.size.y + .64 * sin(.067 * p.x);
    let live = live_pressure(input, state.z);
    let focus = 1. - smoothstep(.02, .42, abs(v)) * state.z;
    let level = mix(voice_pressure(input, age), live, focus);
    let lip = mix(voice_pressure(input, max(0., travel - .55) * state.z + lag), live, focus);
    // Let the wake drain at its own pace. A fresh syllable should
    // lift the centre without relighting the end of the last stroke.
    let envelope = voice_pressure(input, lag);
    let wake_gain = mix(.10, 1., smoothstep(.065, .36, envelope));
    let reach = (1. - smoothstep(.54, 1., abs(v))) * (1. - settle) * mix(wake_gain, 1., focus);
    let power = lift(level) * reach;
    let peak = lift(lip) * reach;
    let wet = smoothstep(.04, .51, power);
    let pitch = input.size.y / 4.;
    let edge = 1. - smoothstep(.74, 1., abs(v));
    if abs(p.y - sea) > .5 * pitch && power + peak <= .001 && listening { return vec4(0.); }
    let blue = voice_rgb(input.params[2].y);
    let deep = voice_rgb(input.params[2].x);
    let pearl = voice_rgb(input.params[2].z);
    let gold = voice_rgb(input.params[2].w);
    let rest = wash(p.x, p.y - sea, 2.5, pitch, .52 - .29 * wet);
    var c = vec4(mix(rest.rgb, mix(blue, deep, state.w) * rest.a, .32), rest.a);

    if power + peak > .001 {
        let lift_scale = .83;
        let back = voice_pressure(input, age + .74 * state.z);
        let attack = smoothstep(.04, .61, lip - back);
        let phase = .82 * distance - 4.85 * clock + 1.08 * side
                  + .75 * sin(.42 * distance - 1.97 * clock) + .57 * (back - level);
        let fold = mix(sin(phase + .53 * cos(phase)), .38, .53 * focus);
        let high = sea - lift_scale * peak * (10.3 + 5.45 * fold + 1.94 * attack);
        let mid = sea - lift_scale * power * (4.8 + 4.1 * fold - 2.2 * cos(phase));
        let flow = p.x - side * power * (3. + 4. * cos(phase));
        let foam = p.x - side * peak * (3.8 + 2.6 * attack + 2.4 * cos(phase));

        let wake = lift(back) * reach * smoothstep(.0, .18, power);
        let low = sea + lift_scale * (wake * (6.3 - 4.4 * fold) + 1.8 * power);
        c = over(c, wash(p.x, p.y - low, 3.5, pitch, .59 * wake));
        c = over(c, wash(width - p.x, p.y - low, 2.5, pitch, .56 * wake));
        let shoulder = mix(mid, high, .48);
        let body = wash(flow, p.y - mid, 1.5, pitch, wet);
        c = over(c, vec4(body.rgb * vec3(.47, .83, 1.05), body.a));
        let ridge = wash(width - flow, p.y - shoulder, 2.5, pitch, .92 * wet);
        c = over(c, vec4(ridge.rgb * vec3(.8, 1., 1.08), ridge.a));
        c = over(c, wash(foam, p.y - high, .5, pitch, smoothstep(.11, .63, peak)));
        let spray = max(4., high - peak * (2.7 + 3. * attack));
        c = over(c, wash(width - foam, p.y - spray, 3.5, pitch, .74 * smoothstep(.26, .85, peak)));
    }
    if !listening {
        let progress = select(clock, dt, finishing);
        let gap = fract(progress * .58) * 1.50 - .13 - u;
        let head = (1. - smoothstep(.0, .13, abs(gap))) * state.z;
        let trail = smoothstep(-.06, .03, gap) * (1. - smoothstep(.02, .36, gap)) * state.z;
        let ink = select(pearl, gold, finishing);
        let height = select(3., 5., finishing);
        let mark = wash(p.x, p.y - sea + height * head + trail, .5, pitch, trail);
        let strength = max(.74 * trail, .65 * settle * (1. - state.z));
        c = vec4(mix(c.rgb, ink * c.a, strength), c.a);
        c = over(c, vec4(mix(mark.rgb, ink * mark.a, .71), mark.a));
    }
    return vec4(c.rgb / max(c.a, .001), c.a * edge);
}
]==]

local shader: any = nil
-- Follow the display while the recording is visible. A fixed 60 Hz
-- limit rounds down to 55 Hz on a 165 Hz window.
local function prepare_shader()
	if not shader then shader = ui.layer_shader(SOURCE) end
end

-- Give the renderer a chance to compile after the composer opens.
-- An immediate press can still use the same shader synchronously.
function M.prepare()
	if not shader then ui.after(250, prepare_shader) end
end

local function packed(hex: string): number
	return tonumber(string.sub(hex, 2, 7), 16) or 0
end

local function colours(): { number }
	local ink = Sea.palette()
	return { packed(ink.t6), packed(ink.t3), packed(ink.t1), packed(ink.peach) }
end

local function byte(level: number?): number
	return math.round(255 * math.clamp(level or 0, 0, 1))
end

local function pack(levels: { number }, i: number): number
	return byte(levels[i]) + 256 * byte(levels[i + 1]) + 65536 * byte(levels[i + 2])
end

-- The meter holds peaks even in a pause. Reduce that tail, leaving a
-- rising syllable at its original strength.
local function fresh(levels: { number }, i: number): number
	local peak = levels[i] or 0
	return math.max(0, peak - .80 * math.max(0, (levels[i + 1] or 0) - peak))
end

local function wave(levels: any, phase: () -> string): Node
	prepare_shader()
	local inks = ui.computed(colours)
	-- Consecutive peaks belong to 60 ms slots. Frame delivery can jitter
	-- by a tick, but a missed slot or a new capture must resync immediately.
	local last_slot: number? = nil
	local last_arrival: number? = nil
	local meter = ui.computed(function()
		local p = phase()
		local history = if levels and p ~= "starting" then levels:get() else {}
		local arrival = ui.now()
		local at = arrival
		if p == "listening" then
			if last_slot and math.abs(at - last_slot - 60) < 24 then at = last_slot + 60 end
			last_slot, last_arrival = at, arrival
		elseif p == "starting" then
			last_slot, last_arrival = nil, nil
		else
			-- Finish interpolating the last syllable even on a mid-slot release.
			arrival = last_arrival or arrival
			at = last_slot or at
		end
		return {
			recent = { pack(history, 1), pack(history, 4), pack(history, 7), pack(history, 10) },
			tail = pack(history, 13),
			previous = fresh(history, 2), current = fresh(history, 1), arrival = arrival,
			stage = if p == "starting" then 0 elseif p == "listening" then 1 else 2,
			at = at,
		}
	end)
	local function paint(animate: boolean): Node
		-- A layer's clock stops when either the window or the row disappears.
		-- Convert the meter timestamp to visible seconds since this mount.
		local offset, seen = clocked()
		local epoch = ui.now() - 1000 * offset:peek()
		local visible = ui.use_state(true)
		ui.effect(function()
			seen(visible:get() and ui.window.shown:get())
		end)
		return ui.div {
			id = "voice-wave",
			aria_hidden = true,
			grow = 1, min_w = 0, h_full = true,
			layer_shader = shader,
			-- Cover the last texel when a fractional display scale rounds the clip outwards.
			layer_bleed = 1,
			layer_clock = animate,
			on_visible = function(shown: boolean) visible:set(shown) end,
			layer_params = function(): { { number } }
				local sample = meter:get()
				local origin = epoch + offset:get() * 1000
				local at = (sample.at - origin) / 1000
				local arrival = (sample.arrival - origin) / 1000
				return {
					sample.recent, { sample.tail, sample.previous, sample.current, arrival }, inks:get(),
					{ sample.stage, at, if animate then 1 else 0, if Art.paper() then 1 else 0 },
				}
			end,
			-- Four rows of the original ink, painted at 2×. Crop at the
			-- composer's width so the bristles keep their natural size.
			overflow = "hidden",
			ui.image {
				src = function(): string
					return if Art.paper() then "assets/blue-dragon/voice/light.png" else "assets/blue-dragon/voice/dark.png"
				end,
				absolute = true, left = 0, top = 0, w = 576, h = 40, fit = "fill",
				aria_hidden = true, pointer_events = "none",
			},
		}
	end
	return ui.show(motion.reduced, function(): Node return paint(false) end, function(): Node return paint(true) end)
end

-- Count capture time only. Model startup and transcription can take much
-- longer than the recording, especially on the first use of a model.
local function elapsed(phase: () -> string): State<number>
	local seconds = ui.use_state(0)
	local since = 0
	local stop: (() -> ())? = nil
	local function tick()
		seconds:set(math.clamp((ui.now() - since) // 1000, 0, LIMIT))
	end
	local function finish()
		if stop then
			stop()
			stop = nil
			tick()
		end
	end
	ui.effect(function()
		if phase() == "listening" then
			if not stop then
				since = ui.now()
				seconds:set(0)
				stop = ui.every(500, tick)
			end
		else
			finish()
		end
	end)
	ui.on_cleanup(finish)
	return seconds
end

M.Track = ui.component(function(props: { spoken: any, width: () -> number }): Node
	local spoken, width = props.spoken, props.width
	local function phase(): string
		return if spoken and spoken.phase then spoken.phase:get() else "listening"
	end
	local function status(): string
		return if spoken and spoken.status then spoken.status() else locale.s("ds.composer.listening")
	end
	local seconds = elapsed(phase)
	return ui.row {
		absolute = true, left = 0, right = 0, top = 0, bottom = 0,
		items = "center", gap = "$space.2",
		role = "status", label = status, live = "polite",
		ui.show(function(): boolean return width() >= 115 end, function(): Node
			return ui.show(function(): boolean return phase() == "listening" end,
				function(): Node return Ink.scallop(false) end, function(): Node return Ink.scallop(true) end)
		end),
		ui.show(function(): boolean return width() >= 56 end, ui.column {
			-- A change of phase must not shift the wave under an incoming syllable.
			w = function(): number return if width() >= 178 then 86 else 32 end,
			items = "start", shrink = 0, gap = "$zeron.space.hair",
			ui.show(function(): boolean return width() >= 178 end, ui.text {
				id = "voice-label", status, lines = 1, max_w = 86,
				text_size = "$font.size.sm", weight = "$font.weight.medium", color = "$text.primary",
			}),
			ui.text {
				id = "voice-timer",
				function(): string
					local s = seconds:get()
					return `{s // 60}:{string.format("%02d", s % 60)}`
				end,
				tabular = true, font = "$font.mono", text_size = "$font.size.sm",
				color = function(): string
					if LIMIT - seconds:get() <= WARN then return "$warning" end
					return if Art.paper() then "$zeron.ink.t6" else "$zeron.ink.t2"
				end,
			},
		}),
		wave(if spoken then spoken.levels else nil, phase),
	}
end)

return M
