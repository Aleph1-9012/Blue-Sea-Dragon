-- One brief disturbance at a time, at a leaf edge or a surfacing mouth.
local M = {}

local shader = ui.layer_shader([[
fn layer(input: LayerInput) -> vec4<f32> {
	let w = input.params[0]; // age, reach in points, outward direction
	let age = w.x;
	if age <= 0.0 || age >= 1.0 { return vec4(0.0); }
	let q = input.p - 0.5*input.size;
	let mouth = input.params[1].y > 0.5;
	let inset = select(0.38*w.y, 1.25, mouth);
	let v = select(q + inset*w.zw, q - 0.055*dot(q, w.zw)*w.zw, mouth);
	let distance = max(length(v), 0.001);
	let normal = v / distance;
	let fan = select(smoothstep(-0.25, 0.87, dot(normal, w.zw)), 1.0, mouth);
	// The crest clears the snout quickly, then keeps drifting outward as it fades.
	let mouth_front = mix(1.0 - pow(1.0-age, 6.75), age, 0.15);
	let travel = select(age*(1.19 - 0.19*age), mouth_front, mouth);
	let radius = inset + w.y*travel;
	let width = select(1.1 + 1.35*age, 1.05 + 1.25*age, mouth);
	let z = (distance - radius) / width;
	if abs(z) > 3.0 || fan <= 0.0 { return vec4(0.0); }
	// Just the two faces of one low crest, lit by the same sky as the pads.
	let slope = -2.1*z*exp(-z*z);
	let tilt = slope*dot(normal, vec2(-0.61, -0.79));
	let rise = smoothstep(0.0, select(0.12, 0.075, mouth), age);
	let life = rise * (1.0 - smoothstep(select(0.20, 0.27, mouth), 1.0, age));
	let night = input.params[1].x > 0.5;
	let glint = (max(tilt, 0.0) + 0.12*abs(slope)) * select(0.35, 0.28, night);
	let shade = max(-tilt, 0.0) * select(0.24, 0.34, night);
	let sky = select(vec3(1.0, 0.99, 0.91), vec3(0.64, 0.76, 0.78), night);
	let deep = select(vec3(0.33, 0.47, 0.49), vec3(0.015, 0.035, 0.05), night);
	let a = glint + shade;
	return vec4((sky*glint + deep*shade) / max(a, 0.00001), a*fan*life);
}
]], { fps = 60 })

export type Surface = {
	touch: (x: number, y: number, nx: number, ny: number, radius: number, late: number) -> (),
	sip: (x: number, y: number, nx: number, ny: number, reach: number, late: number) -> (),
	clear: () -> (),
}

function M.attach(props: { [any]: any }, night: boolean): Surface
	local showing = ui.use_state(false)
	local node: Element? = nil
	local clip: any = nil
	local half = 42
	local function park()
		clip = nil
		showing:set(false)
		-- Keep the idle node in the viewport, including after a resize.
		if node then anime.utils.set(node, {x = 0, y = 0, layerParam0 = 1}) end
	end
	local function clear()
		if clip then clip:cancel() end
		park()
	end
	table.insert(props, ui.div {
		absolute = true, left = 0, top = 0, w = 2*half, h = 2*half,
		aria_hidden = true, pointer_events = "none",
		layer_shader = shader, layer_clock = false,
		layer_on = function(): boolean return showing:get() end,
		layer_params = {{1, 16, 1, 0}, {if night then 1 else 0, 0, 0, 0}},
		on_visible = function(visible: boolean, el: Element)
			if visible then
				node = el
			elseif node == el then
				clear()
				node = nil
			end
		end,
	})
	local function play(x: number, y: number, nx: number, ny: number, reach: number, late: number, mouth: boolean)
		local el = node
		if not el or clip then return end
		local seconds = if mouth then 0.63 + 0.009*reach else 0.62 + 0.009*reach
		local age = math.max(0, late)/seconds
		if age >= 1 then return end
		showing:set(true)
		anime.utils.set(el, {x = x-half, y = y-half, layerParam1 = reach, layerParam2 = nx, layerParam3 = ny,
			layerParam5 = if mouth then 1 else 0})
		clip = anime.animate(el, {layerParam0 = {age, 1}, duration = 1000*seconds*(1-age),
			ease = "linear", frameRate = 60, onComplete = park})
	end
	return {
		clear = clear,
		touch = function(x, y, nx, ny, radius, late)
			play(x, y, nx, ny, math.clamp(10 + 0.43*radius, 13, 30), late, false)
		end,
		sip = function(x, y, nx, ny, reach, late)
			play(x, y, nx, ny, reach, late, true)
		end,
	}
end

return M
