local Art = require("./art")
local Sea = require("./sea")
local motion = require("@ds/motion")
local M = {}
-- Blue Sea Dragon: a point on a rounded square round (cx, cy), half its side
-- `s`, its corners `rc`, `f` of the way round it clockwise from twelve
-- o'clock: the loaders' square (ds/status), so the ring reads as one of them.
local function on_square(cx: number, cy: number, s: number, rc: number, f: number): (number, number)
	local straight = 2 * (s - rc)
	local side = straight + math.pi / 2 * rc
	-- (From the top's left end, the top's middle a half straight on.)
	local d = ((f % 1) * 4 * side + straight / 2) % (4 * side)
	local k = math.floor(d / side)
	local t = d - k * side
	local x, y = -(s - rc) + t, -s
	if t > straight then
		local a = (t - straight) / rc
		x, y = s - rc + rc * math.sin(a), -(s - rc) - rc * math.cos(a)
	end
	for _ = 1, k do
		x, y = -y, x
	end
	return cx + x, cy + y
end

-- The square's line from twelve o'clock round to `f`.
local function square(cx: number, cy: number, f: number): any
	local STEPS = 48
	local n = math.max(1, math.floor(STEPS * f + 0.5))
	local x, y = on_square(cx, cy, 4.75, 2, 0)
	local p = ui.path():move(x, y)
	for i = 1, n do
		x, y = on_square(cx, cy, 4.75, 2, i / STEPS)
		p = p:line(x, y)
	end
	return p
end

-- The ring itself: a faint track under a line from twelve o'clock, in the
-- ink of how full it is, the chips' glyph size (12 across its ink, so it
-- reads as one of them rather than a size up). (Blue Sea Dragon: squared, as
-- the loaders are.)
local function ring(props: { fraction: () -> number, ink: (f: number) -> string }): Node
	local ink = props.ink
	return ui.canvas {
		w = 12,
		h = 12,
		shrink = 0,
		draw = function(c, w, h)
			local f = props.fraction()
			c:stroke(square(w / 2, h / 2, 1):close(), "$border.strong", 1.5)
			if f > 0 then
				c:stroke(square(w / 2, h / 2, f), ink(f), 1.5, { cap = "round" })
			end
		end,
	}
end

-- Blue Sea Dragon: the air bubble the dragon swallows to float, how full the
-- context is. Ink fills it by area under a slowly moving surface: ink in
-- water (noise folded through itself into dense clouds, dark gaps and pale
-- filaments), its wet edge pooled under a lumpy surface, a brushed rim
-- heavier on its shadow side and a paper-white highlight over it. The ink
-- stays blue; from three quarters the rim and the wet edge turn peach, from
-- nine tenths coral. Counted tokens with no window are a cloud of ink, a
-- window with nothing counted yet a drop falling, nothing known a quiet
-- dashed ring.
-- params[0]: t5, t6, t2, t3; [1]: t0, the warning's ink, the quiet ring's,
-- whether it warns; [2]: the surface's height over the radius (-1 the top,
-- 1 the bottom), what it shows (0 a level, 1 tokens, 2 a window, 3
-- nothing), the wobble. Each colour is one number, 0xRRGGBB, as sRGB, and
-- the ink is laid in sRGB throughout, as the window takes a fill's colour.
local BUBBLE_SOURCE = [==[
// A colour packed as one number, 0xRRGGBB (exact in an f32), as sRGB.
fn cb_rgb(v:f32)->vec3<f32> {
 let u=u32(max(v,0.)+.5);
 return vec3(f32((u>>16u)&255u),f32((u>>8u)&255u),f32(u&255u))/255.;
}
// A lattice point's hash, from its integer coordinates.
fn cb_hash(p:vec2<f32>)->f32 {
 let q=vec2<u32>(vec2<i32>(p));
 var h=(q.x*1597334677u)^(q.y*3812015801u);
 h=(h^(h>>16u))*2246822519u;
 h=h^(h>>13u);
 return f32(h&16777215u)/16777216.;
}
// Smooth value noise in [0, 1).
fn cb_noise(x:f32,y:f32)->f32 {
 let i=floor(vec2(x,y));
 let f=vec2(x,y)-i;
 let u=f*f*(3.-2.*f);
 let a=cb_hash(i);
 let b=cb_hash(i+vec2(1.,0.));
 let c=cb_hash(i+vec2(0.,1.));
 let d=cb_hash(i+vec2(1.,1.));
 return a+(b-a)*u.x+(c-a)*u.y+(a-b-c+d)*u.x*u.y;
}
// Three octaves of it, each turned against the last.
fn cb_fbm(x:f32,y:f32)->f32 {
 var v=0.;
 var a=.5;
 var px=x;
 var py=y;
 for (var i=0;i<3;i++) {
  v+=a*cb_noise(px,py);
  let nx=1.6*px+1.2*py+3.1;
  py=-1.2*px+1.6*py+1.7;
  px=nx;
  a*=.5;
 }
 return v/.875;
}
// Ink in water: the noise folded through itself twice, drifting slowly.
// About .3 to .75: under .42 a gap, up to .62 denser ink, near .7 the pale
// filaments. (Read where its gaps, ink and filaments share the bubble as the
// prototype's did: 34, 28 on its lattice.)
fn cb_marble(x0:f32,y0:f32,t:f32)->f32 {
 let x=x0+34.;
 let y=y0+28.;
 let qx=cb_fbm(x+.05*t,y);
 let qy=cb_fbm(x+5.2,y+1.3-.04*t);
 let rx=cb_fbm(x+3.*qx+1.7+.08*t,y+3.*qy+9.2);
 let ry=cb_fbm(x+3.*qx+8.3,y+3.*qy+2.8+.06*t);
 return cb_fbm(x+3.*rx,y+3.*ry);
}
// A colour laid over what the point holds so far (premultiplied, sRGB).
fn cb_put(d:vec4<f32>,c:vec3<f32>,al:f32)->vec4<f32> {
 let k=clamp(al,0.,1.);
 return vec4(d.rgb*(1.-k)+c*k,d.a*(1.-k)+k);
}
// The ink at a point: `v` its marbling, `more` how much denser it sits
// there, `cov` how much of it is there at all.
fn cb_ink(d:vec4<f32>,t5:vec3<f32>,t6:vec3<f32>,t2:vec3<f32>,v:f32,more:f32,cov:f32)->vec4<f32> {
 let dense=clamp((v-.42)/.2+more,0.,1.);
 let o=cb_put(d,mix(t5,t6,dense),(.38+.57*dense)*cov);
 let k=(v-.7)/.03;
 return cb_put(o,t2,.5*exp(-k*k)*cov);
}
fn fill(input:FillInput)->vec4<f32> {
 let p0=input.params[0];
 let p1=input.params[1];
 let p2=input.params[2];
 let t5=cb_rgb(p0.x);
 let t6=cb_rgb(p0.y);
 let t2=cb_rgb(p0.z);
 let t3=cb_rgb(p0.w);
 let t0=cb_rgb(p1.x);
 let tint=cb_rgb(p1.y);
 let quiet=cb_rgb(p1.z);
 let warn=p1.w>.5;
 // 0 a level, 1 tokens and no window, 2 a window and nothing counted, 3 nothing.
 let mode=i32(p2.y+.5);
 let t=input.time;
 let box=min(input.size.x,input.size.y)*.5;
 let big=box>20.;
 let r=select(box*7.5/11.,box*29./34.,big);
 let px=input.scale;
 let squash=sin(t*16.)*.07*p2.z;
 let c=input.p-input.size*.5;
 let x=c.x/(1.+squash);
 let y=c.y/(1.-squash);
 let d=length(vec2(x,y));
 if d>=r+1. { return vec4(0.); }
 let zoom=select(1.3,2.2,big);
 var dab=vec4(0.);
 let inside=clamp(.5-(d-r+.3)*px,0.,1.);
 dab=cb_put(dab,t5,.025*inside);
 if mode==0 {
  // The surface, by area: a slow swell, torn a little by the ink.
  let level=p2.x*r;
  let amp=select(.35,.9,big);
  let kx=select(.55,.18,big);
  let surf=level+amp*sin(x*kx+t*.9)+amp*.5*sin(x*kx*2.3-t*.6)+(cb_noise(x*select(.9,.45,big)+3.,t*.25)-.5)*select(.5,1.4,big);
  let under=y-surf;
  let inked=clamp(.5+under*px,0.,1.)*inside;
  if inked>0. {
   dab=cb_ink(dab,t5,t6,t2,cb_marble(x/r*zoom,y/r*zoom,t),clamp((y-level)/max(1.,r-level),0.,1.)*.3,inked);
   let ew=select(1.15,2.4,big);
   dab=cb_put(dab,select(t6,tint,warn),select(.8,.95,warn)*clamp((ew-under)/(ew*.55),0.,1.)*inked);
  }
 } else if mode==1 {
  // Counted, with no window: a cloud of ink.
  let oy=.12*r;
  let dc=length(vec2(x,y-oy));
  let ang=atan2(y-oy,x);
  let reach=.5*r*(.78+.44*cb_noise(cos(ang)*2.4+5.,sin(ang)*2.4+t*.08));
  let fade=clamp(1.-dc/reach,0.,1.);
  if fade>0. {
   dab=cb_ink(dab,t5,t6,t2,cb_marble(x/r*zoom,y/r*zoom,t),fade*.35,clamp(fade*6.,0.,1.)*inside);
  }
 } else if mode==2 {
  // A window with nothing counted: a drop falls and blooms on the bottom.
  let cycle=fract(t/2.6);
  let dr=select(.95,1.8,big);
  var sd=0.;
  var al=0.;
  if cycle<.75 {
   let yy=-.72*r+(cycle/.75)*1.38*r;
   sd=min(length(vec2(x,y-yy))-dr,length(vec2(x,y-(yy-dr*1.15)))-dr*.55);
   al=.95;
  } else {
   let g=(cycle-.75)/.25;
   let yy=.64*r;
   let rr=dr*(1.+g*1.6);
   sd=min(min(length(vec2(x+rr*.5,y-yy))-rr,length(vec2(x-rr*.55,y-yy-.2))-rr*.8),length(vec2(x,y-yy+rr*.3))-rr*.7);
   al=.9*(1.-g);
  }
  dab=cb_put(dab,t5,al*clamp(.5-sd*px,0.,1.)*inside);
 }
 // The rim: brushed, heavier on the shadow side, lumpy; nothing known, a
 // quiet dashed ring.
 let th=atan2(y,x);
 if mode==3 {
  let w=select(.95,1.2,big);
  let on=select(0.,1.,fract(th/6.2831853*select(9.,22.,big)+10.)<.55);
  dab=cb_put(dab,quiet,on*clamp(.5-(abs(d-(r-w*.5))-w*.5)*px,0.,1.));
 } else {
  let heavy=.5+.5*cos(th-.7853982);
  let wl=select(.8,.75,big);
  let wh=select(1.45,2.1,big);
  let w=(wl+(wh-wl)*heavy)*(1.+.12*sin(th*5.+1.3)+.08*sin(th*11.+.4));
  dab=cb_put(dab,select(mix(t2,t3,heavy),tint,warn),.95*clamp(.5-(abs(d-(r-w*.5))-w*.5)*px,0.,1.));
 }
 // The highlight: paper left white, a tapered crescent (and, large, a dot).
 let hr=r*select(.6,.72,big);
 let hw0=r*select(.2,.1,big);
 let ha=select(select(.75,.8,big),.3,mode==3);
 if th>-2.8 && th < -1.75 {
  let hw=hw0*pow(max(sin(3.1415927*(th+2.8)/1.05),0.),.8);
  dab=cb_put(dab,t0,ha*clamp(.5-(abs(d-hr)-hw*.5)*px,0.,1.));
 }
 if big {
  let spot=vec2(cos(-1.5),sin(-1.5))*hr;
  dab=cb_put(dab,t0,ha*clamp(.5-(length(vec2(x,y)-spot)-1.1)*px,0.,1.));
 }
 if dab.a<=.0001 { return vec4(0.); }
 return vec4(dab.rgb/dab.a,dab.a);
}
]==]
local bubble_shader: any = nil

-- Where the surface stands, over the radius, with `f` of the circle's area
-- under it.
local function surface(f: number): number
	f = math.clamp(f, 0, 1)
	local lo, hi = 0, 2
	for _ = 1, 24 do
		local d = (lo + hi) / 2
		local area = math.acos(1 - d) - (1 - d) * math.sqrt(math.max(0, 2 * d - d * d))
		if area / math.pi < f then
			lo = d
		else
			hi = d
		end
	end
	return 1 - (lo + hi) / 2
end

-- What it shows: 0 a level, 1 tokens with no window, 2 a window with
-- nothing counted, 3 nothing reported.
local function packed(h: string): number
	return tonumber(string.sub(h, 2, 7), 16) or 0
end

-- The bubble's eight colour numbers (the theme's, followed as it changes).
local function inks(f: number, mode: number): { number }
	local p = Sea.palette()
	local warn = if mode == 0 and f >= 0.9 then p.danger elseif mode == 0 and f >= 0.75 then p.peach else nil
	return {
		packed(p.t5), packed(p.t6), packed(p.t2), packed(p.t3),
		packed(p.t0), packed(warn or p.t6), packed(p.text3), if warn then 1 else 0,
	}
end

-- Its ink moves (twenty frames a second) only while something happens: the
-- pointer is on it, it has just changed, or it shows large in the card. At
-- rest it holds still where it was, and moves on from there.
local SETTLE = 1600

-- `size` points (22 in the composer's control square, 68 in the card).
local function bubble(props: { fraction: () -> number, mode: () -> number, hover: (() -> boolean)?, size: number?, moving: boolean? }): Node
	local size = props.size or 22
	local mode = ui.computed(props.mode)
	local level = ui.computed(function(): number
		return if mode:get() == 0 then surface(props.fraction()) else 0
	end)
	local colours = ui.computed(function(): { number }
		return inks(props.fraction(), mode:get())
	end)
	local moving: () -> boolean
	if props.moving == true then
		moving = function(): boolean return true end
	else
		local settling = ui.use_state(false)
		local previous_mode: number? = nil
		local previous_level: number? = nil
		local cancel: (() -> ())? = nil
		ui.effect(function()
			local next_mode, next_level = mode:get(), math.floor(props.fraction() * 1000)
			local changed = previous_mode ~= nil and (next_mode ~= previous_mode or next_level ~= previous_level)
			previous_mode, previous_level = next_mode, next_level
			if not changed then return end
			if cancel then cancel() end
			settling:set(true)
			cancel = ui.after(SETTLE, function()
				cancel = nil
				settling:set(false)
			end)
		end)
		ui.on_cleanup(function() if cancel then cancel() end end)
		moving = function(): boolean
			return (props.hover ~= nil and props.hover()) or settling:get()
		end
	end

	local el = ui.ref()
	-- The ink's clock: an hour's loop, made paused and played only while it
	-- moves (paused, it keeps its time).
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
	local function colour_params(c: { number }): { [string]: number }
		local out: { [string]: number } = {}
		for i, v in c do
			out[`shaderParam{i - 1}`] = v
		end
		return out
	end

	ui.effect(function()
		local set = colour_params(colours:get())
		set.shaderParam9 = mode:get()
		local node = el:peek()
		if node then
			anime.utils.set(node, set)
		end
	end)
	ui.effect(function()
		local to = level:get()
		local node = el:peek()
		if node then
			anime.animate(node, { shaderParam8 = to, duration = motion.ms(700), ease = "outCubic" })
		end
	end)
	ui.effect(function()
		local on = moving()
		local node = el:peek()
		if node then
			run(node, on)
		end
	end)
	local hover = props.hover
	if hover and props.moving ~= true then
		ui.effect(function()
			local to = if hover() then 1 else 0
			local node = el:peek()
			if node then anime.animate(node, { shaderParam10 = to, duration = motion.ms(260), ease = "outQuad" }) end
		end)
	end
	if not bubble_shader then bubble_shader = ui.shader(BUBBLE_SOURCE) end

	local c = colours:peek()
	return ui.div {
		ref = el,
		w = size,
		h = size,
		shrink = 0,
		pointer_events = "none",
		bg_shader = bubble_shader,
		shader_params = {
			{ c[1], c[2], c[3], c[4] },
			{ c[5], c[6], c[7], c[8] },
			{ level:peek(), mode:peek(), 0, 0 },
			{ 0, 0, 0, 0 },
		},
		on_mount = function(node)
			local set = colour_params(colours:peek())
			set.shaderParam8 = level:peek()
			set.shaderParam9 = mode:peek()
			anime.utils.set(node, set)
			run(node, moving())
		end,
	}
end

function M.Ring(props: { fraction: () -> number, ink: (f: number) -> string }): Node
	return Art.paint(Art.square(12), function(): Node return ring(props) end)
end

function M.Bubble(props: { fraction: () -> number, mode: () -> number, hover: (() -> boolean)?, size: number?, moving: boolean? }): Node
	return Art.paint(Art.square(props.size or 22), function(): Node return bubble(props) end)
end

return M
