--!strict
-- The moon jelly at the foot of the panel's home, swimming in place.
local Art = require("./art")
local layer_shader = require("./atlas_shader")("jelly")
local paint_bitmap = require("./paint_bitmap")
local motion = require("@ds/motion")
local clocked = require("./layer_clock")

local function texture(part: string)
	return paint_bitmap(function()
		local sheet = require("./harness_paint/panel_jelly")
		return sheet[part]
	end)
end
local atlas, poses = texture("encoded"), texture("poses")

local POSE = [[
// Interpolate decoded 16-bit poses. Blending high and low bytes in an 8-bit
// texture filter can make a slow-moving position jump across a byte boundary.
fn pose_value(frame: i32, row: i32) -> vec3<f32> {
    let xy = vec2<i32>(frame & 1023,row);
    let high = zgx_swim_texel(xy).rgb;
    let low = zgx_swim_texel(xy+vec2<i32>(0,201)).rgb;
    return (256.0*high+low)/257.0;
}
fn pose_at(frame: f32, row: i32) -> vec3<f32> {
    let i = i32(floor(frame));
    let t = fract(frame);
    let a = pose_value(i-1,row);
    let b = pose_value(i,row);
    let c = pose_value(i+1,row);
    let d = pose_value(i+2,row);
    return b+0.5*t*((c-a)+t*((2.0*a-5.0*b+4.0*c-d)+t*(3.0*(b-c)+d-a)));
}
fn bell_position(p: vec2<f32>, left: vec3<f32>, right: vec3<f32>) -> vec2<f32> {
    let stroke = mix(left,right,smoothstep(51.0,149.0,p.x));
    let core = stroke.r;
    let rim = (stroke.g-.30)/.55;
    let shoulder = smoothstep(8.0,70.0,p.y);
    let lip = smoothstep(51.0,80.0,p.y);
    let edge = min(1.35,abs(p.x-100.0)/77.0);
    let width = 1.045-core*(.065+.19*shoulder)-.245*rim*lip;
    let drop = core*(-6.0+10.5*shoulder)+lip*(rim*(3.8+9.0*edge*edge)+4.9*edge*edge*stroke.b);
    return vec2<f32>(100.0+(p.x-100.0)*width,55.0+.79*(p.y-55.0)+drop);
}
fn bell_inverse(q: vec2<f32>, left: vec3<f32>, right: vec3<f32>) -> vec2<f32> {
    var rest = vec2<f32>(q.x,55.0+(q.y-55.0)/.79);
    for (var i=0; i<4; i++) {
        let point = bell_position(rest,left,right);
        let err = point-q;
        if dot(err,err)<1e-10 { break; }
        let dx = (bell_position(rest+vec2<f32>(.25,0),left,right)-point)*4.0;
        let dy = (bell_position(rest+vec2<f32>(0,.25),left,right)-point)*4.0;
        let det = max(.20,dx.x*dy.y-dx.y*dy.x);
        let delta = vec2<f32>(dy.y*err.x-dy.x*err.y,dx.x*err.y-dx.y*err.x)/det;
        rest -= clamp(delta,vec2<f32>(-40),vec2<f32>(40));
    }
    return rest-q;
}
fn run(input: PassInput) -> vec4<f32> {
    let cell = vec2<i32>(input.pixel);
    // The swim cycle is 32 s; params[0].y is the shared clock's offset.
    let frame = 1024.0*fract((input.time+input.params[0].y)/32.0);
    if cell.x<19 {
        let q = vec2<f32>(cell)*vec2<f32>(200.0/18.0,144.0/32.0);
        return vec4<f32>(bell_inverse(q,pose_at(frame,1),pose_at(frame,2)),0,1);
    }
    if cell.x<25 {
        let row = 3+(cell.x-19)*33+cell.y;
        let v = pose_at(frame,row)-.5;
        let sn = 2.0*v.b;
        return vec4<f32>(300.0*v.r,160.0*v.g,sn,sqrt(max(0.0,1.0-sn*sn)));
    }
    if cell.y>1 { return vec4<f32>(0); }
    // The whole animal faces one direction. Keep its rotation beside its
    // position so the colour pass can reuse both at every painted pixel.
    let path = pose_at(frame,0);
    let heading = (path.z-.5)*3.14159265;
    let transform = 128.0*vec4<f32>(path.xy,cos(heading),sin(heading));
    if cell.y==0 { return floor(transform)/128.0; }
    return fract(transform);
}
]]

local SOURCE = [[
// The bell and six wet ribbons share one small pose texture for this frame.
fn moon_jelly_bell(q: vec2<f32>) -> vec2<f32> {
    let cell = clamp(q*vec2<f32>(18.0/200.0,32.0/144.0),vec2<f32>(0),vec2<f32>(18,32));
    return q+zgx_pose((cell+.5)/vec2<f32>(26,33)).xy;
}
fn strand_source(q: vec2<f32>, part: f32, root: f32) -> vec2<f32> {
    let row = 32.0*clamp((q.y-48.0)/240.0,0.0,1.0);
    let m = zgx_pose(vec2<f32>(19.5+part,.5+row)/vec2<f32>(26,33));
    let dx = q.x-root;
    return vec2<f32>(root+m.x+m.w*dx,q.y+m.y-m.z*dx);
}
fn ink_level(texel: vec2<f32>, level: f32) -> vec4<f32> {
    let offsets = array<vec2<f32>,4>(vec2<f32>(0,0),vec2<f32>(0,1320),vec2<f32>(600,1320),vec2<f32>(900,1320));
    let at = offsets[i32(level)]+texel*exp2(-level);
    let ink = zgx_jelly(at/zgx_jelly_size());
    return vec4<f32>(ink.rgb*ink.a,ink.a);
}
fn pigment(p: vec2<f32>, crop: vec4<f32>, origin: vec2<f32>, paper: f32, lod: f32) -> vec4<f32> {
    if any(p<crop.xy) || any(p>=crop.zw) { return vec4<f32>(0); }
    let texel = 2.5*(origin+p-crop.xy+vec2<f32>(0,264.0*paper));
    let base = floor(lod);
    let ink = ink_level(texel,base);
    if lod==base { return ink; }
    return mix(ink,ink_level(texel,base+1.0),fract(lod));
}
fn over(under: vec4<f32>, ink: vec4<f32>) -> vec4<f32> {
    return ink+under*(1.0-ink.a);
}
fn arm(q: vec2<f32>, part: f32, root: f32, crop: vec4<f32>, x: f32, paper: f32, lod: f32) -> vec4<f32> {
    return pigment(strand_source(q,part,root),crop,vec2<f32>(x,0),paper,lod);
}
fn layer(input: LayerInput) -> vec4<f32> {
    let pose = zgx_pose_texel(vec2<i32>(25,0))+zgx_pose_texel(vec2<i32>(25,1))/128.0;
    let units = 232.0/max(1.0,input.size.y-8.0);
    let width = units*input.size.x;
    let scale = .765*clamp(width/275.0,.48,1.0);
    let lod = clamp(log2(2.5*units/(scale*input.scale))-.18,0.0,3.0);
    // Rotate about the bell's centre of mass. The arms lag behind that turn.
    let inset = 5.0+10.0*(1.0-smoothstep(390.0,535.0,width));
    let center = vec2<f32>(width*.5+(2.0*pose.x-1.0)*max(0.0,width*.5-112.0*scale-inset),
                           72.0+(pose.y-.5)*128.0);
    let d = ((input.p-vec2<f32>(0,4))*units-center)/scale;
    let q = vec2<f32>(pose.z*d.x+pose.w*d.y,-pose.w*d.x+pose.z*d.y)+vec2<f32>(100,55);
    if q.x < -86.0 || q.x > 285.0 || q.y < 0.0 || q.y > 289.0 { return vec4<f32>(0); }
    let paper = input.params[0].x;
    var ink = vec4<f32>(0);
    if q.y>48.0 {
        if q.y<226.0 {
            let free = mix(strand_source(q,0.0,28.0),strand_source(q,1.0,172.0),smoothstep(28.0,172.0,q.x));
            let fringe = mix(moon_jelly_bell(q),free,smoothstep(95.0,138.0,q.y));
            ink = pigment(fringe,vec4<f32>(0,60,200,212),vec2<f32>(0,108),paper,lod);
        }
        ink = over(ink,arm(q,2.0,64.0,vec4<f32>(24,60,88,267),201.0,paper,lod));
        ink = over(ink,arm(q,3.0,130.0,vec4<f32>(107,60,169,267),267.0,paper,lod));
        ink = over(ink,arm(q,4.0,83.0,vec4<f32>(53,60,105,267),331.0,paper,lod));
        ink = over(ink,arm(q,5.0,108.0,vec4<f32>(82,60,157,267),385.0,paper,lod));
    }
    if q.y<123.0 {
        ink = over(ink,pigment(moon_jelly_bell(q),vec4<f32>(0,0,200,104),vec2<f32>(0),paper,lod));
    }
    return vec4<f32>(ink.rgb/max(ink.a,.00001),ink.a);
}

]]

local shader: any = nil

-- Its height at a width: the painting's own proportions, within reason.
local function tall(w: number): number
	return 32 + math.max(w*207/600, math.clamp(w*0.44,112,205))
end

local function swim(width: () -> number): Node
	local function height(): number
		return tall(width())
	end

	local function portrait(): Node
		return ui.image {
			src = function(): string
				return if Art.paper() then "assets/blue-dragon/moon-jelly/paper.webp" else "assets/blue-dragon/moon-jelly/graphite.webp"
			end,
			absolute = true, left = 0, w_full = true, fit = "contain",
			top = function(): number return height()*0.072 end,
			h = function(): number return height()*0.856 end,
			pointer_events = "none", aria_hidden = true,
		}
	end

	local function ready(): boolean
		if motion.reduced() then return false end
		local pigment, track = atlas(), poses()
		return pigment ~= nil and track ~= nil
	end
	return ui.div {
		id = "blue-dragon-jellyfish", w_full = true, h_full = true, shrink = 0, overflow = "hidden",
		pointer_events = "none", aria_hidden = true,
		ui.show(ready, function(): Node
			if shader == nil then
				shader = layer_shader(SOURCE, {
					images = { jelly = atlas(), swim = poses() },
					passes = { { name = "pose", shader = POSE, size = {26,33}, format = "rgba16float" } },
				})
			end
			local offset, seen = clocked()
			return ui.div {
				id = "blue-dragon-jelly-swim", w_full = true, h_full = true,
				layer_clock = true, layer_shader = shader,
				layer_params = function(): {{number}} return {{if Art.paper() then 1 else 0, offset:get()}} end,
				on_visible = seen,
				pointer_events = "none", aria_hidden = true, portrait(),
			}
		end, portrait),
	}
end

return function(width: () -> number): Node
	return Art.paint({
		id = "panel-moon-jelly", w_full = true, shrink = 0, overflow = "hidden",
		h = function(): number return tall(width()) end,
	}, function(): Node
		return swim(width)
	end)
end
