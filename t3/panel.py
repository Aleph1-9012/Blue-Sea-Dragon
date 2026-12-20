"""Sample Zeron's moon jelly poses for the T3 and Antigravity SVGs."""

import re

import numpy as np
from PIL import Image

from paint import STILL, background, webp


def travel(root):
    manifest = (root / "ds/blue_dragon/harness_paint/panel_jelly.luau").read_text()
    pose_file = re.search(r'poses = \{ path = "([^"]+)"', manifest)[1]
    with Image.open(root / pose_file) as atlas:
        # The high and low bytes of each coordinate occupy rows 201 pixels apart.
        track = np.asarray(atlas, dtype=float)
        path = (256 * track[0] + track[201]) / 65535
    keys = []
    for frame in range(0, 1024, 64):
        x, y, heading = path[frame]
        dx, dy = (x - 0.5) * 140, (y - 0.5) * 50
        keys.append(
            f"{100 * frame / 1024:g}%{{transform:translate({dx:.0f}px,{dy:.0f}px)"
            f"rotate({(heading - 0.5) * 180:.0f}deg)}}"
        )
    keys[0] = "100%," + keys[0]
    return "@keyframes swim{" + "".join(keys) + "}"


def jelly_art(root, mode, arms, crown, still):
    """Keep the pose, layers and contractions identical across both SVG hosts."""
    art = root / "artwork/panel/jellyfish"

    def layer(parts):
        # Keep the original paint order and anchors from jellyfish.luau.
        sheet = Image.new("RGBA", (500, 518))
        for name, x in parts:
            with Image.open(art / f"{name}-{mode}.png") as arm:
                sheet.alpha_composite(arm.convert("RGBA"), (x, 0))
        return webp(sheet, *arms)

    fringe = layer([("fringe", 0), ("outer-left", 60), ("outer-right", 268)])
    inner = layer([("inner-left", 132), ("inner-right", 205)])
    bell = webp(art / f"bell-{mode}.png", *crown)
    # Local origin is the bell's centre. The arms lag turns and settle after
    # the crown opens. The 32-second track contains 18 contractions.
    style = (
        f"<style>{still}{travel(root)}"
        ".j{animation:swim 32s linear infinite}"
        ".b{animation:pulse calc(32s / 18) ease-in-out infinite}"
        ".a,.i{animation:follow 32s ease-in-out infinite,trail calc(32s / 18) ease-in-out infinite}"
        ".i{animation-delay:-.35s,-.08s}"
        "@keyframes pulse{25%{transform:scale(.89,1.09)}68%{transform:scale(1.02,.98)}}"
        "@keyframes trail{41%{scale:.94 1.02}82%{scale:1.01 .99}}"
        "@keyframes follow{0%,25%,55%,70%,100%{rotate:0deg}38%{rotate:13deg}86%{rotate:-11deg}}"
        "</style>"
    )
    body = (
        "<g class='j'>"
        f"<image class='a' x='-42' y='2' width='84' height='87' href='{fringe}'/>"
        f"<image class='i' x='-42' y='2' width='84' height='87' href='{inner}'/>"
        f"<image class='b' x='-42' y='-18' width='84' height='35' preserveAspectRatio='none' href='{bell}'/>"
        "</g>"
    )
    return style + body


def jellyfish(root):
    art = jelly_art(root, "dark", arms=(116, 42, 14), crown=(130, 50, 14), still=STILL)
    return background(art, "-130 -48 260 150")
