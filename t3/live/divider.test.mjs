import assert from "node:assert/strict";
import test from "node:test";
import { drawInk } from "./divider.mjs";

function print(width, paper) {
  const blots = [];
  const inks = [];

  drawInk({
    beginPath() {},
    moveTo() {},
    arc(x, y, radius) {
      blots.push({ x, y, radius });
    },
    fill() {
      inks.push(this.fillStyle);
    },
  }, width, 17, paper);

  return { blots, inks };
}

test("the same ink fits narrow and wide composers without stretching or clipping", () => {
  const small = print(240, false);
  const large = print(880, false);
  assert.equal(small.blots.length, 2647);
  assert.equal(small.blots.length, large.blots.length);

  for (const [i, blot] of small.blots.entries()) {
    const wide = large.blots[i];
    assert.equal(blot.radius, wide.radius);
    assert.equal(blot.y, wide.y);
    assert.ok(blot.x - blot.radius >= 0 && blot.x + blot.radius <= 240);
    assert.ok(wide.x - wide.radius >= 0 && wide.x + wide.radius <= 880);
    assert.ok(blot.y - blot.radius >= 0 && blot.y + blot.radius <= 17);
  }
});

test("paper switches the ink palette without moving the stroke", () => {
  const night = print(693, false);
  const day = print(693, true);
  assert.deepEqual(night.blots, day.blots);
  assert.deepEqual(night.inks, ["#7fa8f0", "#4e84e2", "#cddef5"]);
  assert.deepEqual(day.inks, ["#4e84e2", "#183ca2", "#cddef5"]);
});
