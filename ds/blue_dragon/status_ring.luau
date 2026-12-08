-- The working ring's shader, for ds/status's ring (its run 3.2 s, no rest).
return [[
// A point on the rounded square (half-side h, corners rc), `f` of the way
// round it clockwise from the top side's left end.
fn bd_edge(f:f32,h:f32,rc:f32)->vec2<f32> {
 let ls=2.*(h-rc);
 let side=ls+1.5707963*rc;
 let s=fract(f)*4.*side;
 let k=floor(s/side);
 let t=s-k*side;
 var p=vec2(-(h-rc)+t,-h);
 if t>ls {
  let a=(t-ls)/rc;
  p=vec2(h-rc+rc*sin(a),-(h-rc)-rc*cos(a));
 }
 // A quarter turn clockwise for each side gone round.
 for (var i=0;i<4;i++) {
  if f32(i)<k { p=vec2(-p.y,p.x); }
 }
 return p;
}
fn bd_hash(n:f32)->f32 { return fract(sin(n*12.9898+4.1414)*43758.5453); }
fn fill(input:FillInput)->vec4<f32> {
 let ink=input.params[0];
 let u=min(input.size.x,input.size.y)/24.;
 let d=input.p-input.size*.5;
 let h=7.*u; let rc=3.*u;
 let LAP=1.6;
 let lead=fract(input.time/LAP);
 // (The ink comes linear: middle grey there is about .2, not .5.)
 let toward=select(vec3(0.),vec3(1.),dot(ink.rgb,vec3(.2126,.7152,.0722))>.2);
 var col=vec3(0.);
 var a=0.;
 for (var i=0;i<16;i++) {
  let fi=f32(i);
  let f=(fi+.15*bd_hash(fi))/16.;
  // How long since the brush passed it (0 just now, near 1 a lap ago).
  let age=fract(lead-f);
  let wet=exp(-age*1.7);
  let swell=(1.+.3*exp(-age*10.))*(.8+.3*wet);
  let c=bd_edge(f,h,rc);
  var sd=1e5;
  for (var k=0;k<3;k++) {
   let fk=f32(k);
   let ang=6.2831853*bd_hash(fi*3.+fk)+.6*sin(3.1415927*input.time/LAP+fi);
   let off=vec2(cos(ang),sin(ang))*.7*u;
   let r=(1.75+.5*bd_hash(fi*7.+fk+1.))*u*swell;
   sd=min(sd,length(d-c-off)-r);
  }
  let cov=clamp(.5-sd*input.scale,0.,1.);
  let al=cov*(.16+.84*wet)*(.82+.18*bd_hash(fi+9.));
  let tone=mix(ink.rgb,toward,.3*wet);
  col=col*(1.-al)+tone*al;
  a=a*(1.-al)+al;
 }
 return vec4(col/max(a,.0001),ink.a*a);
}
]]
