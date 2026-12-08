-- Generated with the painting, not edited by hand: the panel home's
-- colony and crab. Each rect: x, y, w, h (sheet pixels), its top left (points from
-- its anchor; crab parts in crab units from the carapace's centre) and
-- its sheet pixels a point. The sheet stores premultiplied ink.
return {
	revision = "638cec371408b570",
	size = { 1024, 529 },
	fork_tip = { 48, 130.2 },
	grip = 159.2,
	log = { y = 164.4, w = 6.4 },
	rects = {
		["arm.add"] = { 0, 0, 120, 211, -30.3333, -26.6667, 2.5 },
		["arm.del"] = { 122, 0, 119, 210, 10.5, -26.5, 2.5 },
		["bell.l"] = { 286, 213, 180, 132, -35, -27, 2.5, icon = { -4, 1.5 } },
		["bell.r"] = { 468, 213, 180, 130, -37, -26, 2.5, icon = { 4, 1.5 } },
		["bellbud.l"] = { 790, 464, 38, 30, -15, -10, 2.5 },
		["bellbud.r"] = { 830, 464, 38, 30, 0.0, -10, 2.5 },
		["dac.add"] = { 908, 354, 35, 77, -24.6667, -26.1667, 2.5 },
		["dac.del"] = { 870, 354, 36, 78, 18.8333, -26.1667, 2.5 },
		["eye.l"] = { 759, 354, 55, 83, -14.3333, -24, 2.5 },
		["eye.r"] = { 816, 354, 52, 82, 5.3333, -24, 2.5 },
		["holdfast"] = { 693, 464, 95, 45, -19, 158, 2.5 },
		["leg.l0"] = { 401, 0, 158, 172, -39.1667, -9.6667, 2.5 },
		["leg.l1"] = { 143, 213, 141, 138, -38.8333, -3.8333, 2.5 },
		["leg.l2"] = { 114, 354, 125, 106, -36, 1.5, 2.5 },
		["leg.l3"] = { 636, 354, 121, 83, -33.3333, 6, 2.5 },
		["leg.r0"] = { 243, 0, 156, 173, 13.1667, -9.6667, 2.5 },
		["leg.r1"] = { 0, 213, 141, 139, 15.1667, -3.8333, 2.5 },
		["leg.r2"] = { 241, 354, 126, 105, 15, 1.6667, 2.5 },
		["leg.r3"] = { 511, 354, 123, 85, 13.1667, 5.8333, 2.5 },
		["polyp.add"] = { 772, 213, 65, 122, -18, -4, 2.5 },
		["polyp.idle"] = { 712, 213, 58, 122, -18, -4, 2.5 },
		["polyp.run"] = { 650, 213, 60, 122, -18, -4, 2.5 },
		["shell"] = { 561, 0, 254, 171, -21.3333, -14, 2.5 },
		["swimmer.done"] = { 0, 354, 112, 108, -22, -21, 2.5, icon = { -1, -2 } },
		["swimmer.needs"] = { 839, 213, 110, 112, -22, -21, 2.5, icon = { -1, -2 } },
		["swimmer.working"] = { 369, 354, 140, 102, -35, -22, 2.5, icon = { -1, -2 } },
		["tentacle"] = { 817, 0, 105, 155, -29, -4, 2.5 },
		["wood"] = { 0, 464, 691, 65, 42.4, 124, 1.25 },
	},
	crab = [[
fn crab_bump(u: f32, a: f32, b: f32) -> f32 {
    if u <= a || u >= b { return 0.0; }
    let s = sin(3.14159265*(u-a)/(b-a));
    return s*s;
}
fn crab_turn(p: vec2<f32>, about: vec2<f32>, deg: f32) -> vec2<f32> {
    let a = radians(deg);
    let d = p-about;
    return about+vec2<f32>(d.x*cos(a)+d.y*sin(a),-d.x*sin(a)+d.y*cos(a));
}
// A part turned `deg` (counter-clockwise on screen) about its pivot,
// then moved by `shift`: where `u` reads it from.
fn crab_part(u: vec2<f32>, r: vec4<f32>, o: vec4<f32>, pivot: vec2<f32>, deg: f32, shift: vec2<f32>, foot: f32) -> vec4<f32> {
    let a = radians(deg);
    let d = u-shift-pivot;
    let q = pivot+vec2<f32>(d.x*cos(a)-d.y*sin(a),d.x*sin(a)+d.y*cos(a));
    let l = (q-o.xy)/o.zw;
    if any(l < vec2<f32>(0.0)) || any(l >= vec2<f32>(1.0)) { return vec4<f32>(0.0); }
    return colony_read((r.xy+l*r.zw)/zgx_art_size(), foot);
}
fn crab_ink(u: vec2<f32>, ph: f32, lift: f32, tap: f32, foot: f32) -> vec4<f32> {
    let tau = 6.2831853;
    let bob = 0.55*sin(tau*ph);
    var col = vec4<f32>(0.0);
    col = colony_over(col, crab_part(u, vec4<f32>(401.0,0.0,158.0,172.0), vec4<f32>(-39.1667,-9.6667,26.3333,28.6667), vec2<f32>(-16.0,-3.5), 2.2*sin(tau*ph*2.0+0.0)*crab_bump(fract(ph+0.0),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(143.0,213.0,141.0,138.0), vec4<f32>(-38.8333,-3.8333,23.5,23.0), vec2<f32>(-18.2,0.6), 2.2*sin(tau*ph*2.0+1.4)*crab_bump(fract(ph+0.13),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(114.0,354.0,125.0,106.0), vec4<f32>(-36.0,1.5,20.8333,17.6667), vec2<f32>(-18.0,4.6), 2.2*sin(tau*ph*2.0+2.8)*crab_bump(fract(ph+0.26),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(636.0,354.0,121.0,83.0), vec4<f32>(-33.3333,6.0,20.1667,13.8333), vec2<f32>(-16.0,8.4), 2.2*sin(tau*ph*2.0+4.2)*crab_bump(fract(ph+0.39),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(243.0,0.0,156.0,173.0), vec4<f32>(13.1667,-9.6667,26.0,28.8333), vec2<f32>(16.0,-3.5), 2.2*sin(tau*ph*2.0+0.7)*crab_bump(fract(ph+0.0),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(0.0,213.0,141.0,139.0), vec4<f32>(15.1667,-3.8333,23.5,23.1667), vec2<f32>(18.2,0.6), 2.2*sin(tau*ph*2.0+2.1)*crab_bump(fract(ph+0.13),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(241.0,354.0,126.0,105.0), vec4<f32>(15.0,1.6667,21.0,17.5), vec2<f32>(18.0,4.6), 2.2*sin(tau*ph*2.0+3.5)*crab_bump(fract(ph+0.26),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(511.0,354.0,123.0,85.0), vec4<f32>(13.1667,5.8333,20.5,14.1667), vec2<f32>(16.0,8.4), 2.2*sin(tau*ph*2.0+4.9)*crab_bump(fract(ph+0.39),0.0,0.5), vec2<f32>(0.0,bob*0.4), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(561.0,0.0,254.0,171.0), vec4<f32>(-21.3333,-14.0,42.3333,28.5), vec2<f32>(0.0,0.0), 0.0, vec2<f32>(0.0,bob), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(759.0,354.0,55.0,83.0), vec4<f32>(-14.3333,-24.0,9.1667,13.8333), vec2<f32>(-7.2,-11.6), 10.0*sin(tau*ph+0.4)+6*crab_bump(ph,0.62,0.78), vec2<f32>(0.0,bob), foot));
    col = colony_over(col, crab_part(u, vec4<f32>(816.0,354.0,52.0,82.0), vec4<f32>(5.3333,-24.0,8.6667,13.6667), vec2<f32>(7.2,-11.6), 10.0*sin(tau*ph+2.3)+-6*crab_bump(ph,0.62,0.78), vec2<f32>(0.0,bob), foot));
    let a_add = -10.0*lift+3.0*sin(tau*ph);
    col = colony_over(col, crab_part(u, vec4<f32>(0.0,0.0,120.0,211.0), vec4<f32>(-30.3333,-26.6667,20.0,35.1667), vec2<f32>(-12.0,6.0), a_add, vec2<f32>(0.0,bob), foot));
    let h_add = crab_turn(vec2<f32>(-22.13,-14.75), vec2<f32>(-12.0,6.0), a_add);
    col = colony_over(col, crab_part(u, vec4<f32>(908.0,354.0,35.0,77.0), vec4<f32>(-24.6667,-26.1667,5.8333,12.8333), vec2<f32>(-22.13,-14.75), a_add+-6.0*lift, h_add-vec2<f32>(-22.13,-14.75)+vec2<f32>(0.0,bob), foot));
    let a_del = -12.0*tap+2.5*sin(tau*ph+1.0);
    col = colony_over(col, crab_part(u, vec4<f32>(122.0,0.0,119.0,210.0), vec4<f32>(10.5,-26.5,19.8333,35.0), vec2<f32>(12.0,6.0), a_del, vec2<f32>(0.0,bob), foot));
    let h_del = crab_turn(vec2<f32>(22.13,-14.75), vec2<f32>(12.0,6.0), a_del);
    col = colony_over(col, crab_part(u, vec4<f32>(870.0,354.0,36.0,78.0), vec4<f32>(18.8333,-26.1667,6.0,13.0), vec2<f32>(22.13,-14.75), a_del+5.0*tap, h_del-vec2<f32>(22.13,-14.75)+vec2<f32>(0.0,bob), foot));
    return col;
}
]],
	encoded = { path = "assets/blue-dragon/atlases/colony-0-638cec371408b570.webp", width = 1024, height = 529, alpha = "assets/blue-dragon/atlases/colony-0-638cec371408b570-alpha.webp" },
}
