import { pieces } from "./pieces.mjs";

// pond.luau's rotations, drift and contact pulse are constant across a piece.
// Compute them once per draw and keep the atlas sampling and lighting per pixel.
export const pieceShader = `
vec4 piece(vec2 p) {
  if (any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, vec2(1.0)))) {
    return vec4(0.0);
  }
  return texture(pond, params[1].xy + p * params[1].zw);
}

vec4 layer() {
  vec4 s = params[0];
  mat2 rotate = mat2(s.z, -s.w, s.w, s.z);
  vec2 p = vec2(.5) + rotate * ((uv - .5) * size - params[2].xy) / s.xy;
  vec2 light = rotate * normalize(vec2(-1.0, -1.2)) / s.xy;
  vec4 paint = piece(p);
  float shadow = 0.0;

  if (paint.a < 1.0) shadow = .38 * piece(p + light * params[2].z).a;
  if (paint.a == 0.0) return vec4(0.0, 0.0, 0.0, shadow);

  float toward = piece(p + light * 1.3).a;
  float away = piece(p - light * 1.3).a;
  vec3 rgb = mix(paint.rgb, vec3(1.0, .99, .9), .3 * clamp(paint.a - toward, 0.0, 1.0));
  rgb *= 1.0 - .28 * clamp(paint.a - away, 0.0, 1.0);
  float a = paint.a + shadow * (1.0 - paint.a);
  return vec4(rgb * paint.a / a, a);
}
`;

// koi_water.luau. A leaf sends out a fan, a mouth makes a full crest.
export const rippleShader = `
vec4 layer() {
  vec4 w = params[0];
  float age = w.x;
  vec2 q = (uv - .5) * size;
  bool mouth = params[1].y > .5;
  float inset = mouth ? 1.25 : .38 * w.y;
  vec2 v = mouth ? q - .055 * dot(q, w.zw) * w.zw : q + inset * w.zw;
  float dist = max(length(v), .001);
  vec2 normal = v / dist;
  float fan = mouth ? 1.0 : smoothstep(-.25, .87, dot(normal, w.zw));
  float travel = mouth ? mix(1.0 - pow(1.0 - age, 6.75), age, .15) : age * (1.19 - .19 * age);
  float radius = inset + w.y * travel;
  float width = mouth ? 1.05 + 1.25 * age : 1.1 + 1.35 * age;
  float z = (dist - radius) / width;

  if (abs(z) > 3.0 || fan <= 0.0) return vec4(0.0);

  float slope = -2.1 * z * exp(-z * z);
  float tilt = slope * dot(normal, vec2(-.61, -.79));
  float rise = smoothstep(0.0, mouth ? .075 : .12, age);
  float life = rise * (1.0 - smoothstep(mouth ? .27 : .20, 1.0, age));
  bool night = params[1].x > .5;
  float glint = (max(tilt, 0.0) + .12 * abs(slope)) * (night ? .28 : .35);
  float shade = max(-tilt, 0.0) * (night ? .34 : .24);
  vec3 sky = night ? vec3(.64, .76, .78) : vec3(1.0, .99, .91);
  vec3 deep = night ? vec3(.015, .035, .05) : vec3(.33, .47, .49);
  float a = glint + shade;
  return vec4((sky * glint + deep * shade) / max(a, .00001), a * fan * life);
}
`;

const TAU = 2 * Math.PI;
const SHADOW = 3.5;
const QUIET_GAP = 8;
const BOB_DURATION = 0.95;
const PETAL_SPEED = 6;

// Pad offsets are in page points, relative to a cluster on either bank.
const clusters = [
  { left: true, across: 0.38, down: 0.13, pads: [
    [pieces.pad_mottled, -30, 92, 300],
    [pieces.pad_small, 78, -44, 200],
    [pieces.pad_lily_big, 0, 0, 20],
  ] },
  { left: true, across: 0.5, down: 0.66, pads: [
    [pieces.pad_small, -60, -50, 40],
    [pieces.pad_mid, 0, 0, 120],
    [pieces.pad_lily, 70, 52, 250],
  ] },
  { left: false, across: 0.45, down: 0.2, pads: [
    [pieces.pad_small, 58, 50, 160],
    [pieces.pad_lily, 0, 0, 80],
  ] },
  { left: false, across: 0.42, down: 0.8, pads: [
    [pieces.pad_mottled, -20, -100, 210],
    [pieces.pad_mid, 95, -55, 30],
    [pieces.pad_big, 0, 0, 330],
    [pieces.pad_small, 60, 72, 100],
  ] },
];

function clamp(value, low, high) {
  return Math.max(low, Math.min(value, high));
}

function placePads(pads, w, h, columnWidth) {
  const k = clamp(h / 900, 0.65, 1);
  const margin = (w - columnWidth - 16) / 2;
  let i = 0;

  for (const cluster of clusters) {
    let across = margin * cluster.across;
    let top = 0;
    let foot = 0;

    for (const [paint, inward, down] of cluster.pads) {
      const space = (paint.w - 6) * 0.5 * k + 2;
      across = Math.max(across, space - inward * k);
      top = Math.max(top, space - down * k);
      foot = Math.max(foot, space + down * k);
    }

    const anchor = clamp(h * cluster.down, top, h - foot);

    for (const [paint, inward, down] of cluster.pads) {
      const item = pads[i++];
      const edge = across + inward * k;
      item.x = cluster.left ? edge : w - edge;
      item.y = anchor + down * k;
      item.radius = (paint.w - 6) * 0.5 * k;
      item.visible = edge + item.radius <= margin;
      item.swell = 3 * k;
      item.shadow = SHADOW * k;
      item.scale = k;
      item.side = 2 * Math.ceil(1.02 * paint.ink_radius * k + item.swell + 2.5 + 1.4 * item.shadow) + 2;
    }
  }
}

function driftDuration(petal) {
  return Math.max(Math.hypot(petal.dx, petal.dy) / PETAL_SPEED, 4);
}

function drift(petal, w, h, now, random) {
  const { x, y, side } = petal;
  let tx, ty;

  for (let i = 0; i < 8; i++) {
    const aim = random() * TAU;
    const reach = 120 + random() * 240;
    tx = x + Math.cos(aim) * reach;
    ty = y + Math.sin(aim) * reach;

    if (tx > side && tx < w - side && ty > side && ty < h - side) break;

    tx = side + random() * (w - 2 * side);
    ty = side + random() * (h - 2 * side);
  }

  petal.dx = tx - x;
  petal.dy = ty - y;
  petal.start = now;
  petal.duration = driftDuration(petal);
}

function progress(item, now) {
  if (!item.duration) return 0;

  const t = clamp((now - item.start) / item.duration, 0, 1);

  return 0.5 - 0.5 * Math.cos(Math.PI * t);
}

function drawPiece(render, item, now, paper) {
  const { paint, side, params } = item;
  const t = now * item.pace + item.phase;
  const b = clamp(1 - (now - item.hit) / BOB_DURATION, 0, 1);
  const bob = b * b * Math.sin(10.4 * (1 - b));
  const angle = item.turn + item.rock * Math.sin(t) + item.spin * now + 0.045 * bob;
  const k = item.scale * (1 + 0.02 * bob);
  const slide = progress(item, now);
  params[0] = paint.w * k;
  params[1] = paint.h * k;
  params[2] = Math.cos(angle);
  params[3] = Math.sin(angle);
  params.set(paper ? paint.day : paint.night, 4);
  params[8] = item.swell * Math.sin(0.7 * t + 1.3) + item.pushX * 2.5 * bob;
  params[9] = item.swell * Math.cos(0.53 * t) + item.pushY * 2.5 * bob;
  params[10] = item.shadow * (1 + 0.4 * bob);
  render("piece", item.x + item.dx * slide - side / 2, item.y + item.dy * slide - side / 2, side, side, params);
}

// First crossing of a moving rim in relative coordinates. Ignore exits and tangents.
function entry(ox, oy, x, y, radius) {
  const outside = ox * ox + oy * oy - radius * radius;
  const dx = x - ox;
  const dy = y - oy;
  const along = -(ox * dx + oy * dy);

  if (outside <= 0 || along <= 0) return null;

  const discriminant = along * along - (dx * dx + dy * dy) * outside;

  if (discriminant <= 0) return null;

  const fraction = outside / (along + Math.sqrt(discriminant));

  return fraction <= 1 ? fraction : null;
}

export function createPond(seed) {
  let state = 1 + Math.floor(seed) % 2147483646;
  let width = 0;
  let height = 0;
  let column = 0;
  let elapsed = 0;
  let stepSize = 0;
  let quietUntil = 0;
  let lastBrush = -Infinity;
  let ripple = null;
  const noses = [];

  function random() {
    state = state * 16807 % 2147483647;

    return state / 2147483647;
  }

  function floating(paint, turn) {
    return {
      paint, turn, phase: random() * TAU, scale: 1, visible: true,
      x: 0, y: 0, dx: 0, dy: 0, duration: 0, hit: -Infinity, pushX: 0, pushY: 0,
      params: new Float32Array(12), last: [],
    };
  }

  const pads = clusters.flatMap(cluster => cluster.pads.map(([paint, , , turn]) => ({
    ...floating(paint, turn * Math.PI / 180),
    pace: 0.3 + 0.2 * random(), spin: 0, rock: 0.05,
  })));

  const petals = [pieces.petal, pieces.petal_small, pieces.petal, pieces.petal_small].map(paint => ({
    ...floating(paint, random() * TAU),
    side: Math.ceil(Math.hypot(paint.w, paint.h) + 2 * SHADOW) + 2,
    radius: 0.45 * paint.h, shadow: SHADOW * 0.6,
    spin: (random() < 0.5 ? -1 : 1) * (0.03 + random() * 0.04),
    pace: 0.4, rock: 0.15, swell: 0,
  }));

  const floats = [...pads, ...petals];

  function resize(w, h, columnWidth) {
    if (w <= 0 || h <= 0 || (w === width && h === height && column === columnWidth)) return;

    placePads(pads, w, h, columnWidth);

    for (const petal of petals) {
      if (!width) {
        petal.x = petal.side + random() * (w - 2 * petal.side);
        petal.y = petal.side + random() * (h - 2 * petal.side);
        drift(petal, w, h, elapsed, random);
      } else if (w !== width || h !== height) {
        const fraction = (elapsed - petal.start) / petal.duration;
        petal.x *= w / width;
        petal.dx *= w / width;
        petal.y *= h / height;
        petal.dy *= h / height;
        petal.duration = driftDuration(petal);
        petal.start = elapsed - fraction * petal.duration;
      }
    }

    width = w;
    height = h;
    column = columnWidth;
    noses.length = 0;
    ripple = null;

    for (const item of floats) item.hit = -Infinity;
  }

  function step(dt) {
    if (!width) return;

    stepSize = dt;
    elapsed += dt;

    for (const petal of petals) {
      const end = petal.start + petal.duration;

      if (elapsed < end) continue;

      petal.x += petal.dx;
      petal.y += petal.dy;
      drift(petal, width, height, end, random);
    }
  }

  function see(index, x, y, time) {
    const nose = noses[index];

    for (const item of floats) {
      if (!item.visible) continue;

      const slide = progress(item, time);
      const dx = x - (item.x + item.dx * slide);
      const dy = y - (item.y + item.dy * slide);

      if (!nose) {
        item.last[index] = { x: dx, y: dy };
        continue;
      }

      const last = item.last[index];
      const ox = last.x;
      const oy = last.y;
      last.x = dx;
      last.y = dy;
      const f = entry(ox, oy, dx, dy, item.radius);

      if (f === null) continue;

      const hit = nose.time + (time - nose.time) * f;
      lastBrush = Math.max(lastBrush, hit);

      if (hit - item.hit < BOB_DURATION) continue;

      const nx = (ox + (dx - ox) * f) / item.radius;
      const ny = (oy + (dy - oy) * f) / item.radius;
      item.hit = hit;
      item.pushX = -nx;
      item.pushY = -ny;

      if (hit >= quietUntil) {
        quietUntil = hit + QUIET_GAP;
        ripple = {
          time: hit, nx, ny, mouth: false,
          reach: clamp(10 + 0.43 * item.radius, 13, 30),
          x: nose.x + (x - nose.x) * f, y: nose.y + (y - nose.y) * f,
        };
      }
    }

    if (nose) {
      nose.x = x;
      nose.y = y;
      nose.time = time;
    } else {
      noses[index] = { x, y, time };
    }
  }

  function tryRise({ fromX, fromY, start, x, y, time, nx, ny, reach }) {
    if (time < quietUntil || time - lastBrush < QUIET_GAP) return false;

    for (const item of floats) {
      if (!item.visible) continue;

      const a = progress(item, start);
      const b = progress(item, time);
      const ox = fromX - (item.x + item.dx * a);
      const oy = fromY - (item.y + item.dy * a);
      const dx = x - (item.x + item.dx * b);
      const dy = y - (item.y + item.dy * b);
      const clearance = item.radius + reach + 10;

      if (ox * ox + oy * oy <= clearance * clearance || entry(ox, oy, dx, dy, clearance) !== null) {
        return false;
      }
    }

    quietUntil = time + QUIET_GAP;
    ripple = { time, nx, ny, mouth: true, reach, x, y };

    return true;
  }

  function draw(render, alpha, paper) {
    if (!width) return;

    const now = elapsed - (1 - alpha) * stepSize;

    if (ripple) {
      const { time, reach, x, y, nx, ny, mouth } = ripple;
      const age = (now - time) / ((mouth ? 0.63 : 0.62) + 0.009 * reach);

      if (age >= 1) ripple = null;
      else if (age > 0) {
        render("ripple", x - 42, y - 42, 84, 84, [age, reach, nx, ny, paper ? 0 : 1, mouth ? 1 : 0, 0, 0]);
      }
    }

    for (const item of floats) {
      if (item.visible) drawPiece(render, item, now, paper);
    }
  }

  return { resize, step, see, tryRise, draw };
}
