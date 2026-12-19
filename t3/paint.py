"""Shared image encoding for CSS and its self-contained SVG backgrounds."""

import base64
import subprocess
from urllib.parse import quote

from PIL import Image


def webp(source, width, quality, alpha):
    if isinstance(source, Image.Image):
        args = ["-size", f"{source.width}x{source.height}", "-depth", "8", "rgba:-"]
        pixels = source.convert("RGBA").tobytes()
    else:
        args = [source]
        pixels = None

    image = subprocess.check_output(
        [
            "magick", *args, "-resize", f"{width}x>", "-strip", "-quality", str(quality),
            "-define", "webp:method=6", "-define", f"webp:alpha-quality={alpha}", "webp:-",
        ],
        input=pixels,
    )
    return "data:image/webp;base64," + base64.b64encode(image).decode("ascii")


def background(content, view_box=""):
    viewport = f" viewBox='{view_box}'" if view_box else ""
    svg = f"<svg xmlns='http://www.w3.org/2000/svg'{viewport}>{content}</svg>"
    url = quote(svg, safe=" /:;,()@.'=+*{}!-")
    return f'url("data:image/svg+xml,{url}")'


# The host sets color-scheme only on the painting to pass its pause setting
# across the SVG document boundary, independently of the app palette.
STILL = "@media(prefers-color-scheme:light),(prefers-reduced-motion:reduce){*{animation:none!important}}"
