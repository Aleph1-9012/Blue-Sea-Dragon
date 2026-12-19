import assert from "node:assert/strict";
import test from "node:test";
import { createSchool } from "./koi.mjs";
import { createPond } from "./pond.mjs";

const tick = 1 / 48;

function surface() {
  const pond = createPond(33);
  pond.resize(2000, 1000, 840);

  return pond;
}

function frame(pond, alpha = 1, paper = false) {
  const calls = [];
  pond.draw((kind, x, y, w, h, params) => {
    calls.push({ kind, x: x + w / 2, y: y + h / 2, params: [...params] });
  }, alpha, paper);

  return calls;
}

test("the four clusters leave the composer clear and switch paint without moving", () => {
  const pond = surface();
  const night = frame(pond);
  const day = frame(pond, 1, true);
  assert.equal(night.length, 16);
  assert.equal(day.length, night.length);

  for (const [i, piece] of night.entries()) {
    assert.equal(piece.x, day[i].x);
    assert.equal(piece.y, day[i].y);
    assert.ok(Math.abs(piece.params[5] - day[i].params[5] - 0.5) < 0.000001);
  }

  pond.resize(840, 900, 840);
  assert.equal(frame(pond).length, 4);
  pond.resize(2000, 1000, 840);
  assert.equal(frame(pond).length, 16);
});

test("a resize preserves petal progress and drift speed in pixels per second", () => {
  const pond = createPond(33);
  pond.resize(800, 450, 600);

  for (let i = 0; i < 480; i++) pond.step(tick);

  const prior = frame(pond, 0).slice(-4);
  const before = frame(pond).slice(-4);
  pond.resize(2400, 1350, 600);
  const after = frame(pond).slice(-4);
  pond.step(tick);
  const next = frame(pond).slice(-4);

  for (const [i, petal] of before.entries()) {
    assert.ok(Math.abs(after[i].x - 3 * petal.x) < 1e-8);
    assert.ok(Math.abs(after[i].y - 3 * petal.y) < 1e-8);

    const incoming = Math.hypot(petal.x - prior[i].x, petal.y - prior[i].y) / tick;
    const outgoing = Math.hypot(next[i].x - after[i].x, next[i].y - after[i].y) / tick;
    assert.ok(Math.abs(outgoing - incoming) < 0.05);
  }
});

test("a passing nose nudges the leaf and starts the fan at the swept contact", () => {
  const pond = surface();
  const pad = frame(pond)[0];
  const rim = pad.x - (pad.params[0] - 6) / 2;
  pond.see(0, rim - 2, pad.y, 0);

  for (let i = 0; i < 3; i++) pond.step(tick);

  pond.see(0, rim + 2, pad.y, 3 * tick);
  const [wave, touched] = frame(pond);
  assert.equal(wave.kind, "ripple");
  assert.equal(wave.x, rim);
  assert.equal(wave.y, pad.y);
  assert.equal(wave.params[2], -1);
  assert.equal(wave.params[5], 0);
  assert.ok(touched.params[0] > pad.params[0]);

  for (let i = 0; i < 48; i++) pond.step(tick);

  assert.equal(frame(pond)[0].params[0], pad.params[0]);
});

test("a rise clears the moving surface and its crest waits for the predicted contact", () => {
  const pond = surface();
  const petal = frame(pond).at(-1);
  const rise = { start: 0, time: 0.375, nx: 1, ny: 0, reach: 24 };
  const open = { ...rise, fromX: 980, fromY: 500, x: 1000, y: 500 };

  assert.equal(pond.tryRise({
    ...rise, fromX: petal.x - 60, fromY: petal.y, x: petal.x + 60, y: petal.y,
  }), false);
  assert.equal(pond.tryRise(open), true);

  for (let i = 0; i < 18; i++) pond.step(tick);

  assert.equal(frame(pond, 0.9)[0].kind, "piece");
  pond.step(tick);
  const [wave] = frame(pond, 0.5);
  assert.equal(wave.kind, "ripple");
  assert.equal(wave.params[5], 1);
  assert.ok(Math.abs(wave.params[0] - tick * 0.5 / (0.63 + 0.009 * rise.reach)) < 1e-8);
  assert.equal(pond.tryRise({ ...open, start: 2, time: 2.375 }), false);
});

test("live school creates both ripples with at least eight quiet seconds between starts", () => {
  const pond = surface();
  const school = createSchool(33);
  school.resize(2000, 1000);
  let lastStart = -Infinity;
  let lastAge = 1;
  const seen = new Set();

  for (let i = 1; i <= 120 * 48; i++) {
    pond.step(tick);
    school.step(tick, pond);
    pond.draw((kind, x, y, w, h, params) => {
      if (kind !== "ripple") return;

      if (params[0] < lastAge) {
        assert.ok(i * tick - lastStart >= 8 - 3 * tick);
        assert.ok(x + w > 0 && x < 2000 && y + h > 0 && y < 1000);
        lastStart = i * tick;
        seen.add(params[5]);
      }

      lastAge = params[0];
    }, 1, false);
  }

  assert.deepEqual(seen, new Set([0, 1]));
});
