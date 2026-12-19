"""Package the original Blue Sea Dragon paints as one offline T3 theme."""

import base64
import json
import re
import subprocess
from pathlib import Path

from pond import pond_css

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUTPUT = HERE / "blue-sea-dragon.json"
CSS_LIMIT = 100_000
FILE_LIMIT = 256 * 1024


def palette(mode):
    # Zeron uses JSON with full-line comments. Only copy literal colors.
    source = (ROOT / f"ds/themes/zeron-{mode}.json").read_text()
    tokens = json.loads(re.sub(r"(?m)^\s*//.*", "", source))["tokens"]
    theme = tokens["zeron"]
    dark = mode == "dark"
    canvas = "#060606" if dark else "#fefbf4"
    chrome = theme["window"]
    surface = theme["composer"]["solid"]
    edge = "#292929" if dark else "#d5d3ce"
    hover = "#191919" if dark else "#eae6dd"
    wash = "#122137" if dark else "#dce8f8"
    text, secondary, quiet = (tokens["text"][key] for key in ("primary", "secondary", "tertiary"))
    accent = tokens["accent"]
    ink = tokens["info"]
    colors = {
        "canvas": canvas,
        "chrome": chrome,
        "toolbar": chrome,
        "toolbarForeground": text,
        "toolbarBorder": edge,
        "toolbarControl": surface,
        "toolbarControlForeground": secondary,
        "toolbarControlHover": hover,
        "surface": surface,
        "surfaceRaised": "#141414" if dark else "#fffdf8",
        "surfaceOverlay": "#1f1f1f" if dark else "#fffdf8",
        "text": text,
        "textMuted": secondary,
        "border": edge,
        "input": "#383838" if dark else "#c7c5be",
        "focus": ink,
        "accent": accent,
        "accentForeground": tokens["accent.text"],
        "secondary": hover,
        "secondaryForeground": text,
        "muted": hover,
        "mutedForeground": quiet,
        "placeholder": quiet,
        "secondaryLabel": secondary,
        "iconMuted": quiet,
        "accentSurface": wash,
        "accentSurfaceForeground": ink,
        "messageSurface": "#151515" if dark else "#f2ecdf",
        "messageForeground": text,
        "messageAction": accent,
        "messageActionForeground": tokens["accent.text"],
        "messageActionHover": tokens["accent.hover"],
        "codeBackground": "#101010" if dark else "#f5f1e8",
        "codeForeground": text,
        "searchMatchBackground": "#573d25" if dark else "#ffe6c7",
        "searchMatchForeground": text,
        "searchMatchActiveBackground": accent,
        "searchMatchActiveForeground": tokens["accent.text"],
        "sidebar": chrome,
        "sidebarForeground": text,
        "sidebarMutedForeground": quiet,
        "sidebarControlSurface": surface,
        "sidebarRowHover": hover,
        "sidebarRowActive": wash,
        "sidebarRowSelected": wash,
        "sidebarBorder": edge,
        "terminalBackground": canvas,
        "terminalForeground": text,
        "terminalCursor": ink,
        "terminalSelection": "#2c4263" if dark else "#c3d9f4",
        "terminalScrollbar": edge,
        "terminalScrollbarHover": quiet,
    }
    for role, pigment, ground in (
        ("error", "danger", "#371d1b" if dark else "#fce1da"),
        ("warning", "warning", "#372718" if dark else "#ffebd4"),
        ("update", "success", "#102f31" if dark else "#d6edeb"),
    ):
        colors[role] = tokens[pigment]
        colors[role + "Foreground"] = canvas
        colors[role + "Surface"] = ground
    syntax = {key: {"color": value} for key, value in theme["syntax"].items() if key != "text"}
    syntax["foreground"] = {"color": text}
    return colors, syntax


def embed(match):
    path, width, quality = match.groups()
    # Width lives beside the CSS rule so the source and display sizes stay together.
    image = subprocess.check_output(
        [
            "magick",
            ROOT / path,
            "-resize",
            f"{width}x>",
            "-strip",
            "-quality",
            quality or "60",
            "-define",
            "webp:method=6",
            "-define",
            "webp:alpha-quality=39",
            "webp:-",
        ]
    )
    return 'url("data:image/webp;base64,' + base64.b64encode(image).decode("ascii") + '")'


def style(name):
    source = (HERE / f"{name}.css").read_text()
    css = re.sub(r"/\*.*?\*/", "", source, flags=re.DOTALL)
    # Leave the customization controls at the top legible in T3's editor.
    if name != "workspace":
        css = " ".join(line.strip() for line in css.splitlines() if line.strip())
    return re.sub(
        r"url\('((?:artwork|t3)/[\w./-]+\.png)#width=(\d+)(?:&quality=(\d+))?'\)", embed, css.strip()
    )


def build():
    dark, night = palette("dark")
    light, day = palette("light")
    css = "\n".join([style("workspace"), style("sidebar"), style("panel"), pond_css(ROOT)])
    if len(css) > CSS_LIMIT:
        raise ValueError(f"T3 accepts {CSS_LIMIT:,} CSS characters, got {len(css):,}")
    theme = {
        "version": 1,
        "id": "blue-sea-dragon",
        "name": "Blue Sea Dragon",
        "appearance": "dark",
        "colors": dark,
        "variants": {"light": light},
        "syntax": {"dark": night, "light": day},
        "css": css,
    }
    data = json.dumps(theme, indent=2, ensure_ascii=False) + "\n"
    if len(data.encode()) > FILE_LIMIT:
        raise ValueError("Theme exceeds T3's file import limit")
    return data


if __name__ == "__main__":
    data = build()
    OUTPUT.write_text(data)
    print(
        f"{OUTPUT.name} • {len(data.encode()):,} bytes • {len(json.loads(data)['css']):,} CSS characters"
    )
