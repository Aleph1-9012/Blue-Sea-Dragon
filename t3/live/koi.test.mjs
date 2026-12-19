import assert from "node:assert/strict";
import test from "node:test";
import { createSchool } from "./koi.mjs";

const dt = 1 / 48;

function stillWater() {
  return { see() {}, tryRise: () => false };
}

function poses(school, alpha = 1, paper = false) {
  const result = [];

  school.draw((name, left, top, width, height, params) => {
    assert.equal(name, "fish");
    result.push({ x: left + width / 2, y: top + height / 2, params: Array.from(params) });
  }, alpha, paper);

  return result;
}

function close(actual, expected) {
  assert.ok(Math.abs(actual - expected) < 0.00001, `${actual} != ${expected}`);
}

test("all four trajectories match swim_motion.luau through a resize", () => {
  const school = createSchool(90210);
  const pond = stillWater();
  school.resize(1640, 954);

  for (let i = 0; i < 240; i++) school.step(dt, pond);

  school.resize(845, 640);

  for (let i = 0; i < 240; i++) school.step(dt, pond);

  // Luau reference at t=10 s: x, y, heading, phase, effort, bend, scull, fin, length, tail bend/effort.
  const expected = [
    [440.430611, 170.135908, -6.266823, 79.424565, 0.483855, 1.087052, 45.759319, 0.600289, 217.6, 1.220611, 0.349194],
    [448.711608, 492.994968, -2.431240, 92.466876, 0.932153, 1.953303, 43.201206, 0.928374, 169.0, 2.349263, 0.929165],
    [662.621255, 277.753496, 0.673971, 86.940035, 0.851773, 2.019927, 48.116441, 0.953440, 172.8, 2.346530, 0.849590],
    [299.193701, 403.007198, 2.325349, 86.025421, 0.621947, 1.270008, 42.002437, 0.685009, 153.6, 1.347121, 0.466374],
  ];

  const frame = poses(school);
  assert.equal(frame.length, expected.length);

  for (const [i, fish] of frame.entries()) {
    const [x, y, ...params] = expected[i];
    close(fish.x, x);
    close(fish.y, y);

    for (const [k, value] of params.entries()) {
      const angle = k === 0 || k === 1 || k === 4;
      close(fish.params[k], angle ? value % (2 * Math.PI) : value);
    }
  }
});

test("drawing between ticks and switching palettes leave simulation state intact", () => {
  const school = createSchool(32);
  school.resize(1366, 768);
  const first = poses(school);

  school.step(dt, stillWater());

  const last = poses(school);
  const middle = poses(school, 0.5, true);
  assert.deepEqual(poses(school, 0), first);
  assert.deepEqual(poses(school), last);

  for (const [i, fish] of middle.entries()) {
    close(fish.x, (first[i].x + last[i].x) / 2);
    close(fish.y, (first[i].y + last[i].y) / 2);
    assert.equal(fish.params[11], last[i].params[11] - 1);
  }
});

test("ripple meets the raised muzzle without steering the school", () => {
  const active = createSchool(90210);
  const reference = createSchool(90210);
  const quiet = stillWater();
  const contacts = [];

  const pond = {
    see() {},
    tryRise(contact) {
      contacts.push(contact);

      return true;
    },
  };

  active.resize(1640, 954);
  reference.resize(1640, 954);
  let touches = 0;

  for (let tick = 1; tick <= 120 * 48; tick++) {
    active.step(dt, pond);
    reference.step(dt, quiet);
    const contact = contacts.at(-1);

    if (!contact || Math.abs(contact.time - tick * dt) > 1e-6) continue;

    const raised = poses(active).filter(f => f.params[9] === 1);
    assert.equal(raised.length, 1);
    const { x, y, params } = raised[0];
    const [heading, phase, effort] = params;
    const length = params[6];
    const lip = (0.013 + 0.0236 * effort * Math.sin(phase + 6.21)) * 1.075;
    close(contact.nx, Math.cos(heading));
    close(contact.ny, Math.sin(heading));
    close(contact.x, x + length * (contact.nx * 0.448 - contact.ny * lip));
    close(contact.y, y + length * (contact.ny * 0.448 + contact.nx * lip));
    touches++;
  }

  assert.equal(touches, 2);
  assert.ok(contacts[1].time - contacts[0].time > 42);
  assert.deepEqual(poses(active), poses(reference));
});
