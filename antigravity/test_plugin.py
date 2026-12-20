"""Check the shipping plugin, even on build machines without a Google login."""
import base64
import io
import json
import re
import unittest
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZipFile

from PIL import Image

HERE = Path(__file__).resolve().parent
PLUGIN = HERE / "blue-sea-dragon"


def contrast(a, b):
    def light(color):
        rgb = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        linear = [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in rgb]
        return sum(v * w for v, w in zip(linear, (.2126, .7152, .0722))) + .05

    left, right = light(a), light(b)
    return max(left, right) / min(left, right)


class PluginTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest = json.loads((PLUGIN / "plugin.json").read_bytes())
        cls.themes = {}
        for file in (PLUGIN / "themes").glob("*.json"):
            theme = json.loads(file.read_bytes())
            cls.themes[theme["mode"]] = theme

    def test_package_contains_only_the_referenced_theme_files(self):
        names = {"plugin.json", self.manifest["logo"]}
        for theme in self.themes.values():
            names.add(f"themes/{theme['id']}.json")
            names.update(spec["src"] for spec in theme["wallpapers"].values())
        with ZipFile(HERE / "Blue-Sea-Dragon-Antigravity.zip") as archive:
            self.assertCountEqual(archive.namelist(), [f"{PLUGIN.name}/{name}" for name in names])
            for name in names:
                self.assertEqual(archive.read(f"{PLUGIN.name}/{name}"), (PLUGIN / name).read_bytes())

    def test_paired_presets(self):
        self.assertEqual(set(self.themes), {"dark", "light"})
        for mode, theme in self.themes.items():
            self.assertEqual(theme["label"], "Blue Sea Dragon")
            self.assertEqual(theme["id"], f"blue-sea-dragon-{mode}")
            self.assertEqual(set(theme["wallpapers"]), {"home", "chat", "chatColumn"})
            file = PLUGIN / "themes" / (theme["id"] + ".json")
            self.assertLessEqual(file.stat().st_size, 64 * 1024)
            cli = json.loads((HERE / "cli" / file.name).read_bytes())
            self.assertEqual(cli["base"], mode)
            self.assertEqual(cli["colors"]["bg"], theme["seeds"]["background"])
            self.assertEqual(cli["code"]["func"], theme["syntax"]["function"])

    def test_legibility(self):
        for theme in self.themes.values():
            colors = theme["seeds"]
            self.assertGreaterEqual(contrast(colors["primary"], colors["primaryForeground"]), 4.5)
            for surface in ("card", "cardStrong", "background", "sidebar"):
                bg = colors[surface]
                for role in ("foreground", "codeForeground"):
                    self.assertGreaterEqual(contrast(colors[role], bg), 4.5, role)
                for role in ("link", "success", "warning", "error"):
                    self.assertGreaterEqual(contrast(colors[role], bg), 3, role)
                for role, value in theme["syntax"].items():
                    self.assertGreaterEqual(contrast(value, bg), 4.5, role)

    def test_artwork_is_self_contained(self):
        for path in (PLUGIN / "assets").glob("*.svg"):
            with self.subTest(path=path.name):
                raw = path.read_bytes()
                self.assertLessEqual(len(raw), 512 * 1024)
                self.assertNotIn(b"<!DOCTYPE", raw)
                root = ElementTree.fromstring(raw)
                self.assertEqual(root.tag, "{http://www.w3.org/2000/svg}svg")
                ids = [e.attrib["id"] for e in root.iter() if "id" in e.attrib]
                self.assertEqual(len(ids), len(set(ids)))
                if b"@keyframes" in raw:
                    self.assertIn(b"prefers-reduced-motion", raw)
                for ref in re.findall(rb"url\(#([\w-]+)\)", raw):
                    self.assertIn(ref.decode(), ids)
                for node in root.iter():
                    self.assertNotIn(node.tag.split("}")[-1], {"script", "foreignObject"})
                    url = node.get("href")
                    if not url:
                        continue
                    if url.startswith("#"):
                        self.assertIn(url[1:], ids)
                        continue
                    prefix, data = url.split(",", 1)
                    self.assertEqual(prefix, "data:image/webp;base64")
                    with Image.open(io.BytesIO(base64.b64decode(data, validate=True))) as image:
                        self.assertEqual(image.format, "WEBP")
                        image.load()


if __name__ == "__main__":
    unittest.main()
