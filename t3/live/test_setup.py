"""Exercise the downloaded setup with a real Linux desktop build and a disposable home."""
import filecmp
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from build import assemble, compact_archive


class SetupTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = Path(os.environ.get("T3_APP", Path.home() / ".local/opt/t3code/t3code"))
        work = TemporaryDirectory()
        cls.addClassCleanup(work.cleanup)
        cls.root = Path(work.name)
        cls.reference = cls.root / "full"
        cls.reference.mkdir()
        cls.version = assemble(cls.app, cls.reference)
        cls.zip = cls.root / "setup.zip"
        compact_archive(cls.reference, cls.zip)

    def setUp(self):
        self.home = self.root / self._testMethodName / "Koi 水"
        self.setup = self.home / "Blue Sea Dragon Setup"
        self.installed = self.home / "Blue Sea Dragon" / self.version
        with ZipFile(self.zip) as archive:
            archive.extractall(self.home)

    def launch(self, *args):
        env = {**os.environ, "HOME": str(self.home), "DISPLAY": "", "WAYLAND_DISPLAY": ""}
        return subprocess.run(
            ["sh", self.setup / "Linux.sh", *args], env=env, stdin=subprocess.DEVNULL,
            text=True, capture_output=True, timeout=30,
        )

    def test_download_contains_only_setup_and_theme(self):
        self.assertLess(self.zip.stat().st_size, 2_600_000)
        with ZipFile(self.zip) as archive:
            for name in ("Linux.sh", "Mac.command"):
                self.assertTrue(archive.getinfo("Blue Sea Dragon Setup/" + name).external_attr >> 16 & 0o111)
            for entry in archive.namelist():
                self.assertNotIn("/assets/", entry)
                self.assertFalse(entry.endswith((".asar", ".exe", ".wasm", ".glb", ".zst")))

    def test_initial_theme_does_not_include_the_fallback_or_animation_modules(self):
        theme = self.reference / "blue-sea-dragon"
        css = (theme / "live.css").read_bytes()
        script = (theme / "main.mjs").read_bytes()
        self.assertLess(len(css) + len(script), 32_000)
        self.assertNotIn(b"--bsd-jelly:", css)
        self.assertIn(b"--bsd-jelly:", (theme / "fallback.css").read_bytes())
        self.assertNotRegex(script, rb"(?m)^\s*import\s")

    def test_auto_detected_install_matches_full_build_and_preserves_existing_files(self):
        app = self.home / ".local/opt/t3code/t3code"
        app.parent.mkdir(parents=True)
        app.symlink_to(self.app.resolve())
        result = self.launch()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(str(self.installed), result.stdout)
        files = {p.relative_to(self.reference) for p in self.reference.rglob("*") if p.is_file()}
        self.assertEqual(files, {p.relative_to(self.installed) for p in self.installed.rglob("*") if p.is_file()})
        for name in files:
            self.assertTrue(filecmp.cmp(self.reference / name, self.installed / name, shallow=False), name)

        index = self.installed / "index.html"
        index.write_text("personal edit", encoding="utf-8")
        self.assertNotEqual(self.launch().returncode, 0)
        self.assertEqual(index.read_text(encoding="utf-8"), "personal edit")

    def test_partial_extraction_cannot_install(self):
        (self.setup / "data/blue-sea-dragon/atlas.webp").unlink()
        result = self.launch(self.app)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Incomplete or damaged theme", result.stderr)
        self.assertEqual(list(self.installed.parent.iterdir()), [])

    def test_missing_application(self):
        result = self.launch(self.home / "not installed")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Could not locate", result.stderr)
        self.assertFalse(self.installed.exists())


if __name__ == "__main__":
    unittest.main()
