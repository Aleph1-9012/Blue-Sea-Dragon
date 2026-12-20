"""Rebuild the data-only desktop plugin and paired Antigravity CLI themes."""
import json
import re
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from cli_palette import terminal

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
PLUGIN = HERE / "blue-sea-dragon"
ARCHIVE = HERE / "Blue-Sea-Dragon-Antigravity.zip"

# water.py shares T3's pigment and jellyfish renderers.
sys.path.insert(0, str(ROOT / "t3"))
from water import column, logo, pond_scene


def theme(mode):
    source = (ROOT / f"ds/themes/zeron-{mode}.json").read_text(encoding="utf-8")
    tokens = json.loads(re.sub(r"(?m)^\s*//.*", "", source))["tokens"]
    app = tokens["zeron"]
    dark = mode == "dark"
    ink = app["ink"]
    page = "#060606" if dark else tokens["surface"]["base"]
    seeds = {
        "background": page,
        "foreground": tokens["text"]["primary"],
        "primary": tokens["accent"],
        "primaryForeground": tokens["accent.text"],
        "codeForeground": app["syntax"]["variable"],
        "sidebar": "#090e16" if dark else "#ebeef5",
        "card": "#101a29" if dark else "#fffdf8",
        "homeGlow": ink["t3"] + ("20" if dark else "16"),
        "border": ink["t3" if dark else "t5"] + "59",
        "cardBorder": ink["t3" if dark else "t4"] + "ab",
        "link": tokens["info"],
        "success": tokens["success"],
        "warning": tokens["warning"],
        "error": tokens["danger"],
        "sidebarStrong": "#000000" if dark else "#e4e9f2",
        "cardStrong": "#0c1420" if dark else "#ffffff",
        "borderStrong": ink["t2" if dark else "t5"] + "ad",
        "cardBorderStrong": ink["t2" if dark else "t4"] + "d8",
    }
    syntax = app["syntax"]
    prism = {key: syntax[key] for key in (
        "punctuation", "property", "deleted", "inserted", "tag", "constant", "number",
        "string", "operator", "variable", "keyword", "function", "regex",
    )}
    prism.update(comment=tokens["text"]["tertiary"], attrName=syntax["attribute"],
                 attrValue=syntax["string"], builtin=syntax["macro"], className=syntax["type"])
    return {
        "id": f"blue-sea-dragon-{mode}",
        "label": "Blue Sea Dragon",
        "mode": mode,
        "seeds": seeds,
        "syntax": prism,
        "wallpapers": {
            "home": {"src": f"assets/home-{mode}.svg"},
            "chat": {"src": f"assets/chat-{mode}.svg"},
            "chatColumn": {"src": f"assets/column-{mode}.svg"},
        },
    }


def write_json(path, content):
    path.write_text(json.dumps(content, indent=2) + "\n", encoding="utf-8")


def package(paths):
    with ZipFile(ARCHIVE, "w") as archive:
        for name in sorted(paths):
            info = ZipInfo(f"{PLUGIN.name}/{name}")
            info.external_attr = 0o100644 << 16
            archive.writestr(info, (PLUGIN / name).read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)


def main():
    assets = PLUGIN / "assets"
    for folder in (assets, PLUGIN / "themes", HERE / "cli"):
        folder.mkdir(exist_ok=True)
    # Include only this build's outputs, even if the folder contains local previews.
    paths = {"plugin.json", "assets/logo.svg"}
    (assets / "logo.svg").write_text(logo(ROOT), encoding="utf-8")
    for mode in ("dark", "light"):
        preset = theme(mode)
        filename = preset["id"] + ".json"
        paths.add(f"themes/{filename}")
        write_json(PLUGIN / "themes" / filename, preset)
        write_json(HERE / "cli" / filename, terminal(preset))
        for surface, spec in preset["wallpapers"].items():
            paths.add(spec["src"])
            path = PLUGIN / spec["src"]
            drawing = (column(preset["seeds"]["background"]) if surface == "chatColumn"
                       else pond_scene(ROOT, mode, surface))
            size = len(drawing.encode("utf-8"))
            if size > 512 * 1024:
                raise ValueError(f"{path.name} is {size} bytes, above the 512 KiB limit")
            path.write_text(drawing, encoding="utf-8")
            print(path.name, size)
    package(paths)
    print(ARCHIVE.name, ARCHIVE.stat().st_size)


if __name__ == "__main__":
    main()
