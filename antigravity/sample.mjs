// Run the existing port of Zeron's school only while building the wallpapers.
import { createSchool } from "../t3/live/koi.mjs";

const water = { see() {}, tryRise: () => false };
const margin = 8;

function record(index, seed, start, frames, width = 1310, height = 970) {
  const school = createSchool(seed);
  const poses = [];

  school.resize(width, height);

  function sample(_layer, left, top, w, h, pose) {
    // Atlas tiles encode the two columns and the dark row of each pair.
    const fish = pose[10] + pose[11] - 1;

    if (fish !== index) return;

    const [heading, phase, effort, bend, scull, fin, length, tailBend, tailEffort] = pose;

    poses.push([
      (left + w / 2) / length, (top + h / 2) / length,
      heading, phase, effort, bend, scull, fin, tailBend, tailEffort,
    ]);
  }

  for (let frame = 1; frame <= start + frames + margin; frame++) {
    for (let tick = 0; tick < 3; tick++) {
      school.step(1 / 48, water);
    }

    if (frame >= start - margin) school.draw(sample, 1, false);
  }

  return poses;
}

// Each cut returns near the same point and bearing in a glide. The two
// wider Home banks have room for a longer run between turns.
const clips = {
  cobalt: record(0, 33389930, 334, 166),
  vermilion: record(1, 156544416, 282, 164, 1466, 1170),
  "dragon-fruit": record(2, 32691071, 186, 174),
  reef: record(3, 14676039, 194, 196),
  "cobalt-wide": record(0, 35408856, 124, 202),
  "vermilion-wide": record(1, 110264420, 398, 204),
};

process.stdout.write(JSON.stringify({ margin, clips }));
