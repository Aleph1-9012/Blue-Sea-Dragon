"""Check the actual T3 download and all its nested artwork offline."""

import base64
import io
import json
import re
import unittest
import xml.etree.ElementTree as ET
from urllib.parse import unquote

import numpy as np
from PIL import Image

import build


class ThemeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.theme = json.loads(build.OUTPUT.read_text())
        cls.css = cls.theme["css"]

    def test_import_limits(self):
        self.assertEqual(self.theme["version"], 1)
        self.assertEqual(self.theme["id"], "blue-sea-dragon")
        self.assertLessEqual(build.OUTPUT.stat().st_size, build.FILE_LIMIT)
        self.assertLessEqual(len(self.css.encode("utf-16-le")) // 2, build.CSS_LIMIT)

    def test_both_palettes(self):
        self.assertEqual(self.theme["appearance"], "dark")
        dark = self.theme["colors"]
        light = self.theme["variants"]["light"]
        self.assertEqual(len(dark), 61)
        self.assertEqual(set(dark), set(light))
        for mode, colors in [("dark", dark), ("light", light)]:
            original, syntax = build.palette(mode)
            self.assertEqual(colors, original)
            self.assertEqual(self.theme["syntax"][mode], syntax)
            for value in colors.values():
                self.assertRegex(value, r"^#[a-fA-F0-9]{6}$")

    def test_complete_styles(self):
        defined = set(re.findall(r"(--bsd-[\w-]+)\s*:", self.css))
        used = set(re.findall(r"var\((--bsd-[\w-]+)", self.css))
        self.assertEqual(used, defined)
        self.assertNotIn("#width=", self.css)
        self.assertNotIn("@import", self.css)

    def test_embedded_paintings(self):
        def webp(uri):
            prefix, data = uri.split(",", 1)
            self.assertEqual(prefix, "data:image/webp;base64")
            with Image.open(io.BytesIO(base64.b64decode(data, validate=True))) as image:
                self.assertEqual(image.format, "WEBP")
                image.load()

        urls = re.compile(r"""url\((['"])(.*?)\1\)""")
        self.assertNotIn("url(", urls.sub("", self.css))
        for _, uri in urls.findall(self.css):
            if not uri.startswith("data:image/svg+xml,"):
                webp(uri)
                continue
            svg = ET.fromstring(unquote(uri.split(",", 1)[1]))
            ids = {node.get("id") for node in svg.iter()}
            for node in svg.iter():
                self.assertFalse(node.tag.endswith("script"))
                href = node.get("href")
                if href and href.startswith("#"):
                    self.assertIn(href[1:], ids)
                elif href:
                    webp(href)

    def test_painted_edges(self):
        self.assertIn("border-image:var(--bsd-rim)", self.css)
        self.assertIn("border-image:var(--bsd-frame) 25% / 22px round", self.css)
        self.assertIn("border-image:var(--bsd-frame) 25% / 24px round", self.css)
        self.assertIn("background:var(--bsd-stroke) no-repeat", self.css)
        for prop, suffix, height in [
            ("--bsd-rim", " 100% 25 0 10 / 20px 20px 0 8px round", 25),
            ("--bsd-frame", "", 96),
            ("--bsd-stroke", " right / max(100%,600px) 100%", 15),
        ]:
            with self.subTest(prop=prop):
                rule = re.search(rf'{prop}:url\("data:image/webp;base64,([^"]+)"\){re.escape(suffix)}[;}}]', self.css)
                self.assertIsNotNone(rule)
                with Image.open(io.BytesIO(base64.b64decode(rule[1]))) as ink:
                    self.assertGreaterEqual(ink.height, height)
                    if prop == "--bsd-frame":
                        alpha = np.asarray(ink.getchannel("A"))
                        self.assertEqual(ink.width, ink.height)
                        for edge in (alpha, alpha.T):
                            self.assertTrue(np.all(edge[:10, 12:-12].max(axis=0) > 80))
                            self.assertTrue(np.all(edge[-10:, 12:-12].max(axis=0) > 80))
                        self.assertFalse(alpha[24:-24, 24:-24].any())

    def painting(self, name):
        match = re.search(rf'--bsd-{name}:url\("data:image/svg\+xml,([^"]+)"\)', self.css)
        self.assertIsNotNone(match)
        return unquote(match[1])

    def test_four_swimmers(self):
        source = self.painting("pond")
        self.assertEqual(source.count("offset-path:path("), 4)
        self.assertIn("prefers-reduced-motion:reduce", source)
        self.assertIn("@keyframes sip", source)
        self.assertNotIn("skewY(", source)
        self.assertNotIn("matrix(", source)

    def test_smooth_swim_paths(self):
        # Check the exported control points, including the join at the end of each lap.
        paths = re.findall(r"offset-path:path\(&quot;M(.*?)Z&quot;\)", self.painting("pond"))
        self.assertEqual(len(paths), 4)
        for path in paths:
            points = np.fromstring(path.replace("C", " "), sep=" ").reshape(-1, 2)
            np.testing.assert_allclose(points[0], points[-1])
            for order in (1, 2):
                delta = np.diff(points, n=order, axis=0)
                arriving = np.roll(delta[3 - order :: 3], 1, axis=0)
                np.testing.assert_allclose(arriving, delta[::3], atol=0.001)

    def test_artwork_at_125_percent(self):
        for name, sizes in [
            ("pond", {"c": 241, "v": 186, "d": 204, "r": 172}),
            ("pads", {"a": 126, "b": 102, "c": 84, "p": 27}),
            ("jelly", {"b": 84, "a": 84, "i": 84}),
        ]:
            source = self.painting(name)
            if name == "jelly":
                self.assertIn("prefers-reduced-motion:reduce", source)
            else:
                self.assertEqual(source.count("width='min(50%,660px)'"), 4)
                self.assertEqual(source.count("height='min(50%,460px)'"), 4)
            images = ET.fromstring(source).findall(".//{*}image")
            self.assertEqual(len(images), len(sizes))
            for node in images:
                key = node.get("id") or node.get("class")
                data = node.get("href").split(",", 1)[1]
                with Image.open(io.BytesIO(base64.b64decode(data))) as image:
                    self.assertGreaterEqual(image.width, round(sizes[key] * 1.25), (name, key))


if __name__ == "__main__":
    unittest.main()
