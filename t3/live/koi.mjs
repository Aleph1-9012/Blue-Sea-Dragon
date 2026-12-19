// Blue Sea Dragon's swim_motion.luau. Positions are CSS points, rates in body lengths per second.
const TAU = Math.PI * 2;
const profiles = [
  { length: 219, frequency: 1.43, x: 0.20, y: 0.46, heading: -0.38, phase: 0, scull: 4.1, glide: 0.04, scale: 0.34 },
  { length: 169, frequency: 1.73, x: 0.77, y: 0.60, heading: 2.82, phase: Math.PI, scull: 1.5, glide: 0.32, scale: 0.27 },
  { length: 185, frequency: 1.57, x: 0.29, y: 0.76, heading: -0.92, phase: 1.81, scull: 5.2, glide: 0.52, scale: 0.27 },
  { length: 156, frequency: 1.84, x: 0.72, y: 0.25, heading: 2.18, phase: 4.35, scull: 2.8, glide: 0.21, scale: 0.24 },
];

function clamp(x, low, high) {
  return Math.max(low, Math.min(high, x));
}

function follow(value, target, rate, dt) {
  return value + (target - value) * (1 - Math.exp(-rate * dt));
}

function random(stream) {
  stream.seed = (stream.seed * 16807) % 2147483647;

  return stream.seed / 2147483647;
}

function chooseGoal(f, width, height) {
  const margin = 0.55 * f.length;

  for (let attempt = 0; attempt < 6; attempt++) {
    const bearing = f.heading + (random(f) - 0.5) * 2.30;
    const reach = f.length * (1.35 + 2.4 * random(f));
    const x = f.x + Math.cos(bearing) * reach;
    const y = f.y + Math.sin(bearing) * reach;

    if (x > margin && x < width - margin && y > margin && y < height - margin) {
      f.tx = x;
      f.ty = y;
      f.goalTime = 2.3 + 3 * random(f);

      return;
    }
  }

  f.tx = width * (0.26 + 0.48 * random(f));
  f.ty = height * (0.26 + 0.48 * random(f));
  f.goalTime = 2.6;
}

function bearing(f, school, width, height, dt) {
  f.goalTime -= dt;
  let dx = f.tx - f.x;
  let dy = f.ty - f.y;

  if (f.goalTime <= 0 || dx * dx + dy * dy < (0.58 * f.length) ** 2) {
    chooseGoal(f, width, height);
    dx = f.tx - f.x;
    dy = f.ty - f.y;
  }

  const distance = Math.max(1, Math.sqrt(dx * dx + dy * dy));
  dx /= distance;
  dy /= distance;
  const c = Math.cos(f.heading);
  const s = Math.sin(f.heading);
  f.caution = 0;

  for (let i = 0; i < school.length; i++) {
    const peer = school[i];

    if (peer === f) continue;

    const rx = peer.x - f.x;
    const ry = peer.y - f.y;
    const vx = peer.vx - f.vx;
    const vy = peer.vy - f.vy;
    const ahead = clamp(-(rx * vx + ry * vy) / Math.max(1, vx * vx + vy * vy), 0, 2);
    const ax = rx + ahead * vx;
    const ay = ry + ahead * vy;
    const gap = Math.max(1, Math.sqrt(ax * ax + ay * ay));
    const room = 0.70 * (f.length + peer.length);
    const present = Math.max(1, Math.sqrt(rx * rx + ry * ry));
    const near = clamp(1 - present / room, 0, 1);
    const conflict = clamp(1 - gap / room, 0, 1);

    // Keep the same passing side until the paths are clear.
    if (conflict > 0) {
      f.passing[i] ||= c * ay - s * ax > 0.12 * f.length ? -1 : 1;
      const repel = 2.95 * conflict;
      dx = dx - repel * (ax / gap + s * f.passing[i]) - 3.5 * near * rx / present;
      dy = dy - repel * (ay / gap - c * f.passing[i]) - 3.5 * near * ry / present;
    } else {
      f.passing[i] = 0;
    }

    const closing = clamp((c * rx + s * ry) / present, 0, 1);
    f.caution = Math.max(f.caution, near, conflict * closing);
  }

  const nx = f.x + 1.27 * f.vx + 0.48 * f.length * c;
  const ny = f.y + 1.27 * f.vy + 0.48 * f.length * s;
  const margin = 0.95 * f.length;
  const wallX = Math.max(0, 1 - nx / margin) - Math.max(0, 1 - (width - nx) / margin);
  const wallY = Math.max(0, 1 - ny / margin) - Math.max(0, 1 - (height - ny) / margin);
  dx += 5.1 * wallX;
  dy += 5.1 * wallY;
  f.caution = Math.max(f.caution, clamp(-c * wallX - s * wallY, 0, 1));

  return Math.atan2(c * dy - s * dx, c * dx + s * dy);
}

function gait(f, error, dt) {
  f.timeLeft -= dt;

  if (f.coasting) {
    f.coastAge += dt;

    if (f.timeLeft > 0 && (f.coastAge < 0.25 || Math.abs(error) < 1.12)) return;

    const draw = random(f);
    const strokes = draw < 0.29 ? 1 : draw < 0.65 ? 2 : draw < 0.90 ? 3 : 4;
    f.cadence = f.frequency * (0.82 + 0.33 * random(f));
    f.intensity = 0.71 + 0.34 * random(f);
    f.timeLeft = (0.11 + 0.5 * strokes) / f.cadence;
    f.coasting = false;
  } else if (f.timeLeft <= 0) {
    f.coasting = true;
    f.coastAge = 0;
    f.timeLeft = (0.52 + 0.78 * random(f)) * (1.52 / f.frequency);
  }
}

function propel(f, dt, thrust, drag) {
  const c = Math.cos(f.heading);
  const s = Math.sin(f.heading);
  const forward = (f.vx * c + f.vy * s) / f.length;
  const side = (-f.vx * s + f.vy * c) / f.length * Math.exp(-8 * dt);
  const speed = Math.max(0, forward + (thrust - drag * forward * forward - 0.12 * forward) * dt);
  const vx = (speed * c - side * s) * f.length;
  const vy = (speed * s + side * c) * f.length;
  f.x += 0.5 * (f.vx + vx) * dt;
  f.y += 0.5 * (f.vy + vy) * dt;
  f.vx = vx;
  f.vy = vy;
}

function swim(f, dt) {
  let error = f.nextTurn;
  gait(f, error, dt);
  const drive = f.coasting ? 0 : f.intensity;
  f.effort = follow(f.effort, drive, f.coasting ? 8.5 : 10.5, dt);
  f.tailEffort = follow(f.tailEffort, f.effort, f.coasting ? 6.7 : 8.5, dt);
  f.rate = follow(f.rate, f.coasting ? 0.56 : f.cadence, f.coasting ? 3.8 : 7, dt);
  f.phase += TAU * f.rate * dt;

  // Commit to a turn near an about-face, where the target angle can wrap.
  if (Math.abs(error) > 2.45 && error * f.steer < 0 && Math.abs(f.steer) > 0.36) {
    error = -error;
  }

  const speed = Math.sqrt(f.vx * f.vx + f.vy * f.vy) / f.length;
  const limit = 1.75 + 0.85 * f.caution;
  const request = clamp(1.75 * error, -limit, limit);
  f.steer = follow(f.steer, request, 3.5 + 2.5 * f.caution, dt);
  const purchase = 0.54 + 0.63 * f.tailEffort + 0.25 * f.caution;
  const wantYaw = f.steer * (speed + 0.35 * f.caution) * purchase;
  f.yaw = follow(f.yaw, wantYaw, 5, dt);
  f.heading += f.yaw * dt;

  const curve = f.steer * (0.47 + 0.34 * f.effort + 0.15 * f.caution);
  f.bend = follow(f.bend, curve, 6.5, dt);
  f.tailBend = follow(f.tailBend, 1.24 * f.bend + 0.16 * f.yaw, 3.7, dt);
  const finTarget = 0.09 + 0.24 * f.effort + 0.22 * Math.abs(f.steer) + 0.24 * f.caution;
  f.fin = follow(f.fin, finTarget, 4.2, dt);
  f.scull += TAU * (0.40 + 0.30 * f.effort + 0.20 * f.caution) * dt;

  const sweep = Math.cos(f.phase);
  const thrust = (0.70 + 2.35 * sweep * sweep) * f.effort * f.tailEffort / (1 + 0.23 * Math.abs(f.steer));
  propel(f, dt, thrust * (1 - 0.64 * f.caution), 0.44 + 0.84 * f.effort + 2.2 * f.caution);
}

function advance(school, width, height, dt) {
  // Make every steering decision against the same instant.
  for (const f of school) f.nextTurn = bearing(f, school, width, height, dt);
  for (const f of school) swim(f, dt);
}

const mouth = { x: 0.478, y: 0.013, liftX: 0.030, liftY: 0.075 };
const ticksPerSample = 3;
const liftSamples = 6;
const clipSamples = 12;
const sampleDuration = 1 / 16;
const liftDuration = liftSamples * sampleDuration;
const settleDuration = 0.75;
const riseDuration = liftDuration + sampleDuration + settleDuration;

function bodyHeading(f) {
  return f.heading + 0.21 * f.bend + 0.02 * (f.steer - f.bend);
}

function riseHeight(age) {
  const amount = clamp(Math.min(age / liftDuration, (riseDuration - age) / settleDuration), 0, 1);

  return amount * amount * (3 - 2 * amount);
}

function muzzle(f, lift) {
  const head = bodyHeading(f);
  const c = Math.cos(head);
  const s = Math.sin(head);
  const x = mouth.x - mouth.liftX * lift;
  const y = (mouth.y + 0.0236 * f.effort * Math.sin(f.phase + 6.21)) * (1 + mouth.liftY * lift);

  return { x: f.x + f.length * (c * x - s * y), y: f.y + f.length * (s * x + c * y) };
}

// Only forecast when a fish has a long, quiet glide. The predicted contact must
// line up with the painted lip and have room for the full ripple.
function offerRise(school, index, width, height, pond, start) {
  const predicted = school.map(f => ({ ...f, passing: f.passing.slice() }));
  const peak = predicted[index];
  const f = school[index];
  let lastX;
  let lastY;

  for (let sample = 0; sample < liftSamples; sample++) {
    lastX = peak.x;
    lastY = peak.y;

    for (let step = 0; step < ticksPerSample; step++) {
      advance(predicted, width, height, sampleDuration / ticksPerSample);
    }
  }

  const angle = bodyHeading(peak);

  if (peak.effort > 0.16 || Math.abs(angle - bodyHeading(f)) > 0.28) return false;
  if ((peak.x - lastX) ** 2 + (peak.y - lastY) ** 2 > (0.65 * f.length * sampleDuration) ** 2) return false;

  const { x, y } = muzzle(peak, 1);
  const reach = clamp(0.145 * f.length, 14, 27);
  const margin = reach + 9;

  if (x < margin || y < margin || x > width - margin || y > height - margin) return false;

  for (const peer of predicted) {
    if (peer === peak) continue;
    if ((x - peer.x) ** 2 + (y - peer.y) ** 2 < (0.59 * peer.length + margin) ** 2) return false;
  }

  const from = muzzle(f, 0);

  return pond.tryRise({
    fromX: from.x, fromY: from.y, start, x, y, time: start + liftDuration,
    nx: Math.cos(angle), ny: Math.sin(angle), reach,
  });
}

function sample(f, pose) {
  pose[0] = bodyHeading(f);
  pose[1] = f.phase;
  pose[2] = f.effort;
  pose[3] = f.bend;
  pose[4] = f.scull;
  pose[5] = f.fin;
  pose[6] = f.length;
  pose[7] = f.tailBend;
  pose[8] = f.tailEffort;
  pose[9] = f.x;
  pose[10] = f.y;
}

export function createSchool(seed) {
  const fish = profiles.map((profile, index) => ({
    seed: Math.max(1, Math.floor(seed + (index + 1) * 7919) % 2147483647),
    x: 0, y: 0, vx: 0, vy: 0, heading: profile.heading, length: profile.length,
    frequency: profile.frequency, phase: profile.phase, cadence: 1, rate: 0.68,
    scull: profile.scull, effort: 0, tailEffort: 0, fin: 0,
    steer: 0, yaw: 0, bend: 0, tailBend: 0, caution: 0,
    coasting: true, timeLeft: profile.glide, coastAge: 0, intensity: 0,
    tx: 0, ty: 0, goalTime: 0, nextTurn: 0, passing: new Int8Array(profiles.length),
  }));

  const frames = fish.map(() => ({
    previous: new Float64Array(11), current: new Float64Array(11), params: new Float32Array(12),
  }));

  // The independent rise stream keeps changes to surface activity from
  // altering anyone's path.
  const rises = { seed: 1 + Math.floor(seed) % 2147483646 };
  let due = 27 + 21 * random(rises);
  let attemptedClip = 0;
  let visitor = rises.seed % fish.length;
  let rising = -1;
  let riseStart = 0;
  let width = 0;
  let height = 0;
  let ticks = 0;
  let now = 0;
  let lastTime = 0;

  function resize(w, h) {
    if (w <= 0 || h <= 0 || (width === w && height === h)) return;

    for (let i = 0; i < fish.length; i++) {
      const f = fish[i];
      const profile = profiles[i];
      const length = Math.min(profile.length, Math.min(w, h) * profile.scale);

      if (width > 0 && height > 0) {
        f.x = w * f.x / width;
        f.y = h * f.y / height;
        f.tx = w * f.tx / width;
        f.ty = h * f.ty / height;
        f.vx = f.vx * length / f.length;
        f.vy = f.vy * length / f.length;
        f.length = length;
      } else {
        f.x = w * profile.x;
        f.y = h * profile.y;
        f.vx = 0.50 * length * Math.cos(f.heading);
        f.vy = 0.50 * length * Math.sin(f.heading);
        f.length = length;
        chooseGoal(f, w, h);
      }

      sample(f, frames[i].current);
      frames[i].previous.set(frames[i].current);
    }

    width = w;
    height = h;
  }

  function step(dt, pond) {
    if (!width || !height) return;

    lastTime = now;
    now += dt;
    ticks++;
    advance(fish, width, height, dt);

    for (let i = 0; i < fish.length; i++) {
      const f = fish[i];
      const frame = frames[i];
      frame.previous.set(frame.current);
      sample(f, frame.current);

      if (ticks % ticksPerSample === 0) {
        const head = frame.current[0];
        const nose = 0.46 * f.length;
        pond.see(i, f.x + nose * Math.cos(head), f.y + nose * Math.sin(head), now);
      }
    }

    if (ticks % ticksPerSample !== 0 || now < due) return;

    const clip = Math.ceil(ticks / (clipSamples * ticksPerSample));

    if (clip === attemptedClip) return;

    const f = fish[visitor];

    if (f.coasting && f.coastAge >= 0.18 && f.timeLeft >= liftDuration &&
        f.tailEffort < 0.55 && Math.abs(f.yaw) < 0.65) {
      // The source considers one eligible visitor per 12-sample motion clip.
      attemptedClip = clip;

      if (offerRise(fish, visitor, width, height, pond, now)) {
        rising = visitor;
        riseStart = now;
        due = now + liftDuration + 42 + 34 * random(rises);
        visitor = (visitor + 1) % fish.length;
      }
    }
  }

  function draw(render, alpha, paper) {
    if (!width || !height) return;

    const elapsed = lastTime + alpha * (now - lastTime);

    for (let i = 0; i < frames.length; i++) {
      const { previous, current, params } = frames[i];

      for (let k = 0; k <= 8; k++) {
        const value = previous[k] + alpha * (current[k] - previous[k]);
        // Wrap after interpolation to keep sine inputs precise in long sessions.
        params[k] = k === 0 || k === 1 || k === 4 ? value % TAU : value;
      }

      params[9] = i === rising ? riseHeight(elapsed - riseStart) : 0;
      params[10] = i % 2;
      params[11] = (i >= 2 ? 2 : 0) + (paper ? 0 : 1);

      const x = previous[9] + alpha * (current[9] - previous[9]);
      const y = previous[10] + alpha * (current[10] - previous[10]);
      const side = Math.ceil(fish[i].length * 1.3) + 2;
      render("fish", x - side / 2, y - side / 2, side, side, params);
    }
  }

  return { resize, step, draw };
}

// The inverse spine, fin displacement, and two original ink washes from swimmers.luau.
export const fishShader = `
vec2 inside_tile(vec2 coord) {
  vec2 inset = vec2(0.5 / 640.0, 0.5 / 384.0);
  return clamp(coord, inset, vec2(1.0)-inset);
}

vec2 uv_of(vec2 p) {
  return (p+vec2(0.55,0.265))/vec2(1.1,0.66);
}

// Centreline offset and slope. The tail carries a travelling wave about
// one body length long. Amplitudes here are one-sided, in body lengths.
vec2 wave(float x, float phase, float front, float tail) {
  float q = clamp(0.5-x,0.0,1.08);
  float a = 0.025+q*(-0.065+0.14*q);
  float t = clamp((q-0.18)/0.72,0.0,1.0);
  float power = mix(front,tail,t*t*(3.0-2.0*t));
  float dPower = (front-tail)*(6.0/0.72)*t*(1.0-t);
  float angle = phase+6.35*(1.0-q);
  float sn = sin(angle);
  return vec2(power*a*sn, (power*(0.065-0.28*q)+a*dPower)*sn+power*6.35*a*cos(angle));
}

// Invert one arc in its own tangent frame. The shoulder and aft body meet
// with the same position and tangent while their curvatures can differ.
vec2 unarc(vec2 p, float k) {
  if (abs(k) < 0.001) { return p; }
  float a = k*p.x;
  float b = 1.0-k*p.y;
  return vec2(atan(a,b)/k,(2.0*p.y-k*dot(p,p))/(1.0+length(vec2(a,b))));
}

vec2 unbend(vec2 p, float front, float tail) {
  float shoulder = 0.23;
  float joint = -0.11;
  float span = joint-shoulder;
  float angle = front*span;
  float c = cos(angle);
  float s = sin(angle);
  // sinc and (1-cos(a))/a, stable when the shoulder passes through zero.
  float a2 = angle*angle;
  vec2 centre = vec2(shoulder+span*(1.0-a2*(1.0/6.0-a2/120.0)),
                    span*angle*(0.5-a2*(1.0/24.0-a2/720.0)));
  vec2 delta = p-centre;
  vec2 rear = vec2(c*delta.x+s*delta.y,-s*delta.x+c*delta.y);
  if (rear.x < 0.0) { return vec2(joint,0.0)+unarc(rear,tail); }
  if (p.x < shoulder) { return vec2(shoulder,0.0)+unarc(vec2(p.x-shoulder,p.y),front); }
  return p;
}

vec2 fin(vec2 p, vec2 stroke, vec2 zero) {
  vec2 coord = inside_tile(uv_of(p))*vec2(0.5,1.0);
  vec2 a = texture(fins, coord).rg-zero;
  vec2 b = texture(fins, coord+vec2(0.5,0.0)).rg-zero;
  return (a*stroke.x+b*stroke.y)*(255.0/1150.0);
}

vec4 paper_mark(vec2 coord) {
  return texture(atlas, inside_tile(coord) / vec2(2.0, 4.0));
}

// The first two atlas rows hold the original cobalt and vermilion koi.
vec4 original_ink(vec4 paint, vec2 tile, vec2 coord) {
  vec3 ink = paint.rgb;
  float chroma = max(max(ink.r, ink.g), ink.b) - min(min(ink.r, ink.g), ink.b);
  float pearl = (1.0 - smoothstep(0.10, 0.41, chroma)) * smoothstep(0.43, 0.80, ink.g);
  vec2 inset = vec2(1.0, 0.5) / vec2(textureSize(wash, 0));
  vec2 cell = clamp(coord, inset, vec2(1.0) - inset);
  vec3 guide = texture(wash, (vec2(tile.x, 0.0) + cell) * vec2(0.5, 1.0)).rgb;
  float value = dot(ink, vec3(0.21, 0.72, 0.07));
  vec3 rgb = ink;
  vec3 ground;
  if (tile.x < 0.5) {
    float gold = smoothstep(0.04, 0.25, ink.g - ink.b) * smoothstep(0.06, 0.35, ink.r - ink.b);
    float gold_weight = gold * (1.0 - pearl) * 0.30;
    rgb += gold_weight * vec3(0.57 * (1.0 - rgb.r), 0.24 * (1.0 - rgb.g), -0.32 * rgb.b);
    float blue = smoothstep(0.035, 0.41, ink.b - ink.r) * smoothstep(0.18, 0.44, ink.b);
    rgb += blue * vec3(-0.52 * rgb.r, -(0.10 + 0.24 * (1.0 - ink.g)) * rgb.g, 0.64 * (1.0 - rgb.b));
    vec3 dye = mix(vec3(0.96, 0.68, 0.40), vec3(0.24, 0.58, 0.93), guide.r);
    ground = mix(vec3(0.965, 0.947, 0.905), dye, 0.42 + 0.50 * guide.g);
    rgb = mix(rgb, ground * (0.79 + 0.21 * value), pearl * (0.62 + 0.32 * guide.g));
  } else {
    float hue = (ink.g - ink.b) / max(ink.r - ink.b, 0.04);
    float gilt = smoothstep(0.30, 0.55, hue);
    float pigment = smoothstep(0.10, 0.45, chroma) * smoothstep(0.19, 0.55, ink.r);
    rgb += pigment * mix(vec3(0.43*(1.0-ink.r), -0.19*ink.g, -0.18*ink.b),
                       vec3(0.40*(1.0-ink.r), 0.25*(1.0-ink.g), -0.29*ink.b), gilt);
    vec3 crimson = vec3(0.77, 0.14, 0.16);
    vec3 gold = vec3(0.85, 0.69, 0.27);
    vec3 shadow = vec3(0.72, 0.75, 0.76);
    // Where the pigments meet, their washes fade into a muted pearl ground.
    float red_share = smoothstep(0.49, 0.84, guide.r);
    float gold_share = 1.0 - smoothstep(0.16, 0.51, guide.r);
    ground = shadow + (0.32 + 0.50*guide.g) * (red_share*(crimson-shadow) + gold_share*(gold-shadow));
    if (pearl > 0.0 && paint.a > 0.0) {
      // Each glint follows a light stroke in the original print. Transparent neighbors carry no pigment.
      vec2 texel = vec2(2.0, 4.0) / vec2(textureSize(atlas, 0));
      vec4 mark = paper_mark(coord);
      vec4 a = paper_mark(coord + vec2(-8.0, -4.0) * texel);
      vec4 b = paper_mark(coord + vec2(8.0, -4.0) * texel);
      vec4 c = paper_mark(coord + vec2(0.0, 8.0) * texel);
      vec3 luma = vec3(0.24, 0.63, 0.13);
      float tone = dot(mark.rgb, luma);
      float weight = a.a + b.a + c.a;
      float surround = dot(a.rgb*a.a + b.rgb*b.a + c.rgb*c.a, luma) / max(0.001, weight);
      float crest = smoothstep(0.007, 0.071, tone-surround) * smoothstep(0.28, 0.68, tone);
      float silver = smoothstep(0.11, 0.47, mark.b-mark.r) * smoothstep(0.32, 0.73, tone);
      float painted = smoothstep(0.39, 0.79, mark.a) * smoothstep(0.30, 0.95, weight);
      float shine = mix(0.69 * silver, 0.97, crest) * painted;
      float family = smoothstep(0.35, 0.65, guide.r + 0.78*guide.r*(1.0-guide.r)*(mark.b-mark.r));
      vec3 glaze = mix(ground, mix(gold, crimson, family), 0.32 * (1.0 - smoothstep(0.34, 0.84, tone)));
      vec3 nacre = mix(vec3(0.78, 0.82, 0.84), vec3(0.965, 0.960, 0.935), tone);
      rgb = mix(rgb, mix(glaze * (0.81 + 0.19*value), nacre, shine), 0.96 * pearl);
    }
  }
  float coverage = paint.a + 0.40 * tile.y * (1.0 - pearl) * paint.a * (1.0 - paint.a);
  float under = (1.0 - coverage) * guide.b * mix(0.48, 0.32, tile.y);
  float alpha = coverage + under;
  return vec4((rgb * coverage + ground * under) / max(alpha, 0.00001), alpha);
}

vec4 layer() {
  vec4 pose = params[0];
  vec4 paddles = params[1];
  vec2 d = ((uv-0.5)*size)/max(1.0,paddles.z);
  if (dot(d,d) > 0.415) { return vec4(0.0); }
  float c = cos(pose.x);
  float s = sin(pose.x);
  vec2 local = vec2(c*d.x+s*d.y, -s*d.x+c*d.y);
  float rise = params[2].y;
  if (rise > 0.0) {
    // Pitch the head toward the viewer about the gills. The body still
    // follows its glide while the muzzle foreshortens and broadens.
    float lift = rise*smoothstep(0.02, 0.42, local.x);
    local = vec2(local.x + ${mouth.liftX}*lift, local.y/(1.0 + ${mouth.liftY}*lift));
  }
  if (local.x > 0.55) { return vec4(0.0); }
  vec2 p = unbend(local,pose.w,paddles.w);
  if (p.x < -0.63 || p.x > 0.56 || p.y < -0.42 || p.y > 0.47) { return vec4(0.0); }
  float x = p.x;
  for (int i = 0; i < 2; i++) {
    vec2 w = wave(x,pose.y,pose.z,params[2].x);
    x -= (x-p.x+(w.x-p.y)*w.y)/(1.0+w.y*w.y);
  }
  vec2 w = wave(x,pose.y,pose.z,params[2].x);
  float v = dot(p-vec2(x,w.x),vec2(-w.y,1.0))*inversesqrt(1.0+w.y*w.y);
  float q = clamp(0.5-x,0.0,1.1);
  vec2 rest = vec2(x-0.033*q*q*q*params[2].x*params[2].x,v);
  // Tail and dorsal follow the body. The paired fins can still paddle
  // gently on a glide and spread unequally as the fish changes heading.
  float front = smoothstep(-0.19,0.09,rest.x);
  float side = smoothstep(-0.035,0.035,rest.y)*2.0-1.0;
  vec2 tail = vec2(sin(pose.y),cos(pose.y))*params[2].x;
  float paddlePhase = paddles.x+side*(0.58+0.15*sin(paddles.x));
  vec2 paddle = vec2(sin(paddlePhase),cos(paddlePhase))*paddles.y*(1.0-0.22*side*pose.w);
  vec2 stroke = mix(tail,paddle,front);
  vec2 zero = texture(fins, vec2(0.0025,0.005)).rg;
  vec2 shift = fin(rest,stroke,zero);
  vec2 material = rest-shift;
  if (dot(shift,shift) > 0.000025) { material = rest-fin(material,stroke,zero); }
  vec2 coord = uv_of(material);
  if (any(lessThan(coord, vec2(0.0))) || any(greaterThan(coord, vec2(1.0)))) { return vec4(0.0); }
  vec2 tile = params[2].zw;
  vec4 paint = texture(atlas, (tile + inside_tile(coord)) / vec2(2.0, 4.0));
  if (tile.y < 2.0) { paint = original_ink(paint, tile, coord); }
  if (rise <= 0.0 || material.x < 0.18) { return paint; }
  float head = smoothstep(0.18, 0.46, material.x);
  vec3 lit = mix(paint.rgb, vec3(1.0, 0.97, 0.90), 0.09*rise*head);
  // A little oval opens on the painted muzzle only at the top of the rise.
  vec2 lip = (material - vec2(${mouth.x}, ${mouth.y})) / vec2(0.009, 0.019);
  float gape = smoothstep(0.76, 1.0, rise) * (1.0 - smoothstep(0.15, 1.0, dot(lip, lip)));
  return vec4(lit*(1.0 - 0.45*gape), paint.a);
}
`;
