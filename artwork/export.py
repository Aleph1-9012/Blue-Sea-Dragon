"""Unpack Blue Sea Dragon's published artwork with Python 3 and ImageMagick 7."""

import base64
import re
import subprocess
from pathlib import Path


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
PAINT = ROOT / "ds/blue_dragon/harness_paint"
GRIDS = ROOT / "ds/blue_dragon/swimmer_grids"


def magick(*args, data=None):
    return subprocess.check_output(["magick", *args], input=data)


def sheet(path):
    """Rejoin the two planes sampled by atlas_shader.luau."""
    source = path.read_text()
    spec = re.search(r"encoded\s*=\s*\{([^}]+)\}", source)[1]
    fields = dict(re.findall(r'(\w+)\s*=\s*"?([\w./-]+)', spec))
    size = int(fields["width"]), int(fields["height"])
    image = magick(ROOT / fields["path"], ROOT / fields["alpha"],
                   "-compose", "CopyAlpha", "-composite", "miff:-")
    return source, image, size


def rectangles(source):
    for key, values in re.findall(r'\["([\w./-]+)"\]\s*=\s*\{([^}]+)\}', source):
        yield key, [float(n) for n in values.split(",")[:6]]


def region(values, size):
    """Convert normalized coordinates to the exact texel bounds."""
    return tuple(round(value * scale) for value, scale in zip(values, size * 2))


def save(name, data):
    path = HERE / (name + ".png")
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists() or path.read_bytes() != data:
        path.write_bytes(data)


def tile(image, name, bounds, *, premultiplied=False):
    x, y, w, h = bounds
    # Only the providers and colony shaders divide RGB by coverage.
    alpha = ["-alpha", "disassociate", "-alpha", "activate"] if premultiplied else []
    png = magick("miff:-", "-crop", f"{w}x{h}+{x}+{y}", "+repage",
                 *alpha, "-strip", "PNG32:-", data=image)
    save(name, png)


def pond():
    _, image, (width, height) = sheet(GRIDS / "painted.luau")
    w, h = width // 2, height // 4
    for index, name in enumerate(("cobalt", "vermilion", "dragon-fruit", "reef")):
        for night, mode in enumerate(("light", "dark")):
            row = 2 * (index // 2) + night
            tile(image, f"pond/koi/{name}-{mode}", (index % 2 * w, row * h, w, h))

    source, image, size = sheet(GRIDS / "pond.luau")
    for key, day, night in re.findall(r"(\w+) = \{ w = .*?day = \{(.*?)\}, night = \{(.*?)\}", source):
        for mode, rect in (("light", day), ("dark", night)):
            bounds = region(map(float, rect.split(",")), size)
            tile(image, f"pond/plants/{key.replace('_', '-')}-{mode}", bounds)


def sidebar():
    source, image, size = sheet(PAINT / "activity_cerata.luau")
    for key, values in rectangles(source):
        tile(image, "sidebar/activity/" + key, region(values, size))

    folders = {
        "creature": "providers/icons", "chipmark": "providers/tabs",
        "working": "providers/working", "top.rim": "sidebar/rims",
        "top.trail": "sidebar/trails", "top.mark": "sidebar/marks",
        "": "sidebar/marks",
    }
    for atlas in ("atlas", "ink"):
        source, image, _ = sheet(PAINT / f"{atlas}.luau")
        for key, values in rectangles(source):
            kind, _, name = key.rpartition(".")
            folder = folders[kind]
            tile(image, f"{folder}/{name}", tuple(map(int, values[:4])),
                 premultiplied=folder.startswith("providers/"))


def colony():
    source, image, _ = sheet(PAINT / "colony.luau")
    crab = {}
    for key, values in rectangles(source):
        kind, _, part = key.partition(".")
        if kind in {"shell", "arm", "dac", "eye", "leg"}:
            if kind == "leg":
                side = "left" if part[0] == "l" else "right"
                name = f"leg-{side}-{int(part[1]) + 1}"
            elif kind == "eye":
                name = "eye-left" if part == "l" else "eye-right"
            else:
                name = key.replace("dac.", "claw-").replace(".", "-")
            path = "panel/crab/" + name
            crab[key] = (path, values[4], values[5])
        else:
            path = "panel/colony/" + key.replace(".", "-")
        tile(image, path, tuple(map(int, values[:4])), premultiplied=True)

    # Neutral pose, before the shader rotates legs, eyes and claws. One crab
    # unit is 2.4 points at 2.5 texels per point. Keep the shell's paint order.
    order = [f"leg.{side}{i}" for side in "lr" for i in range(4)]
    order += ["shell", "eye.l", "eye.r", "arm.add", "dac.add", "arm.del", "dac.del"]
    layers = []
    for key in order:
        path, x, y = crab[key]
        layers.extend([HERE / (path + ".png"), "-geometry",
                       f"+{300 + round(x * 6)}+{240 + round(y * 6)}", "-composite"])
    save("panel/crab/resting", magick("-size", "600x384", "xc:none", *layers,
                                      "-trim", "+repage", "-strip", "PNG32:-"))


def panel():
    marks = (PAINT / "breakwater_marks.luau").read_text()
    png = base64.b64decode(marks.split("[[")[1].split("]]")[0], validate=True)
    dock = magick("png:-", "miff:-", data=png)
    names = ("browser", "file", "terminal", "side-chat", "fork", "changes", "history")
    for column, name in enumerate(names):
        for row, mode in enumerate(("dark", "light")):
            tile(dock, f"panel/dock/{name}-{mode}", (90 * column, 90 * row, 90, 90))

    _, jelly, _ = sheet(PAINT / "panel_jelly.luau")
    # Level zero in jellyfish.luau. Include both edge texels when a strand
    # starts or ends on a half pixel. Lower levels repeat the same painting.
    parts = {
        "bell": (0, 0, 500, 260), "fringe": (0, 270, 500, 380),
        "outer-left": (502, 0, 161, 518), "outer-right": (667, 0, 156, 518),
        "inner-left": (827, 0, 131, 518), "inner-right": (962, 0, 188, 518),
    }
    for name, (x, y, w, h) in parts.items():
        for offset, mode in ((0, "dark"), (660, "light")):
            tile(jelly, f"panel/jellyfish/{name}-{mode}", (x, y + offset, w, h))


if __name__ == "__main__":
    pond()
    sidebar()
    colony()
    panel()
