"""Check the actual T3 download and all its nested artwork offline."""

import base64
import io
import json
import re
import unittest
import xml.etree.ElementTree as ET
from urllib.parse import unquote

import build
from PIL import Image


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

    def test_four_swimmers(self):
        pond = re.search(r'--bsd-pond:url\("data:image/svg\+xml,([^"]+)"\)', self.css)
        self.assertIsNotNone(pond)
        source = unquote(pond[1])
        self.assertEqual(source.count("offset-path:path("), 4)
        self.assertIn("prefers-reduced-motion:reduce", source)
        self.assertIn("@keyframes sip", source)


if __name__ == "__main__":
    unittest.main()
