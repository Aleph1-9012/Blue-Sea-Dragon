"""Check the motion sent to Chromium, including the join between glides."""
import re
import unittest
from pathlib import Path

import numpy as np

from swim import FPS, movement, samples

ASSETS = Path(__file__).parent / "blue-sea-dragon/assets"


class MotionTests(unittest.TestCase):
    def test_recordings_match_native_poses(self):
        # Independent samples from swim_motion.luau at the first frame of
        # each clip. Units are body lengths, radians and normalized effort.
        anchors = {
            "cobalt": [3.6413088, 2.3495823, 5.66e-05, 0.1220599, 0.0016937],
            "vermilion": [2.4097309, 1.1980529, 0.0692455, 0.1744024, 0.2800279],
            "dragon-fruit": [4.6492608, 2.5735171, 0.0009572, 0.5524194, 0.0149334],
            "reef": [6.8834914, 2.0052034, 0.0119524, -0.6814751, 0.0883818],
            "cobalt-wide": [4.6950358, 2.3931806, 9.47e-05, -0.0793323, 0.0025038],
            "vermilion-wide": [6.3062229, 3.7589842, 0.0161603, 0.0858422, 0.1066923],
        }
        margin, clips = samples()
        self.assertEqual(clips.keys(), anchors.keys())
        for name, reference in anchors.items():
            np.testing.assert_allclose(clips[name][margin, [0, 1, 4, 5, 9]], reference, atol=1e-5)

    def test_no_jump_or_stall_at_the_seam(self):
        margin, clips = samples()
        for name, original in clips.items():
            with self.subTest(name=name):
                poses = movement(name)
                self.assertTrue(np.isfinite(poses).all())
                np.testing.assert_allclose(poses[0, [0, 1]], poses[-1, [0, 1]], atol=1e-8)
                np.testing.assert_allclose(poses[0, 3:], poses[-1, 3:], atol=1e-8)
                delta = poses[-1, 2] - poses[0, 2]
                self.assertAlmostEqual(np.cos(delta), 1)
                velocity = np.diff(poses[:, :2], axis=0) * FPS
                self.assertLess(np.linalg.norm(velocity[0] - velocity[-1]), .1)
                speeds = np.linalg.norm(velocity, axis=1)
                self.assertGreater(speeds.min(), .15)
                self.assertLess(speeds.max(), 1.15)
                native = np.diff(original[margin:-margin, :2], axis=0) * FPS
                self.assertAlmostEqual(speeds.mean(), np.linalg.norm(native, axis=1).mean(), delta=.035)

    def test_packaged_tracks_are_synchronized(self):
        for view in ("home", "chat"):
            rendered = []
            for mode in ("dark", "light"):
                svg = (ASSETS / f"{view}-{mode}.svg").read_text()
                groups = re.split(r'--period:([0-9.]+)s;', svg)
                self.assertEqual(len(groups), 9)
                tracks = []
                for duration, group in zip(groups[1::2], groups[2::2]):
                    channels = re.findall(r'animation-timing-function:linear\(([^)]+)\)', group)
                    self.assertEqual(len(channels), 9)
                    for channel in channels:
                        self.assertEqual(channel.count(","), FPS * float(duration))
                    tracks.append(channels)
                rendered.append(tracks)
            self.assertEqual(*rendered)


if __name__ == "__main__":
    unittest.main()
