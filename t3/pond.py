"""Build the self-contained T3 pond from the original koi and lily pad art."""

import base64
import io
import math
from itertools import pairwise
from pathlib import Path
from urllib.parse import quote

import numpy as np
from PIL import Image


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (np.asarray(b) - a) * t


def paint_koi(root, name):
    """Bake original_ink from swimmers.luau once, including the vermilion pearl layer."""
    art = root / "artwork/pond/koi"
    image = Image.open(art / f"{name}-dark.png").convert("RGBA")
    if name not in ("cobalt", "vermilion"):
        return image

    cobalt = name == "cobalt"
    (guide_file,) = (root / "assets/blue-dragon/atlases").glob("painted-2-*.webp")
    guide = Image.open(guide_file)
    x = 0 if cobalt else guide.width // 2
    cell = guide.crop((x, 0, x + guide.width // 2, guide.height))
    wash_map = np.asarray(cell.resize(image.size, Image.Resampling.BILINEAR)) / 255
    family, saturation, fill = np.split(wash_map, 3, axis=2)
    rgba = np.asarray(image) / 255
    rgb = rgba[:, :, :3]
    r, g, b, a = np.split(rgba, 4, axis=2)
    chroma = np.ptp(rgb, axis=2, keepdims=True)
    pearl = (1 - smooth(0.10, 0.41, chroma)) * smooth(0.43, 0.80, g)
    value = 0.21 * r + 0.72 * g + 0.07 * b

    if cobalt:
        gold = smooth(0.04, 0.25, g - b) * smooth(0.06, 0.35, r - b)
        blue = smooth(0.035, 0.41, b - r) * smooth(0.18, 0.44, b)
        gold_tint = np.dstack((0.57 * (1 - r), 0.24 * (1 - g), -0.32 * b))
        rgb = rgb + 0.30 * gold * (1 - pearl) * gold_tint
        r, g, b = np.split(rgb, 3, axis=2)
        rgb += blue * np.dstack((-0.52 * r, -(0.10 + 0.24 * (1 - g)) * g, 0.64 * (1 - b)))
        dye = mix([0.96, 0.68, 0.40], [0.24, 0.58, 0.93], family)
        wash = mix([0.965, 0.947, 0.905], dye, 0.42 + 0.50 * saturation)
        rgb = mix(rgb, wash * (0.79 + 0.21 * value), pearl * (0.62 + 0.32 * saturation))
    else:
        gilt = smooth(0.30, 0.55, (g - b) / np.maximum(r - b, 0.04))
        pigment = smooth(0.10, 0.45, chroma) * smooth(0.19, 0.55, r)
        red_tint = np.dstack((0.43 * (1 - r), -0.19 * g, -0.18 * b))
        gold_tint = np.dstack((0.40 * (1 - r), 0.25 * (1 - g), -0.29 * b))
        rgb = rgb + pigment * mix(red_tint, gold_tint, gilt)
        crimson = np.array([0.77, 0.14, 0.16])
        gold = np.array([0.85, 0.69, 0.27])
        shadow = np.array([0.72, 0.75, 0.76])
        wash = shadow + (0.32 + 0.50 * saturation) * (
            smooth(0.49, 0.84, family) * (crimson - shadow)
            + (1 - smooth(0.16, 0.51, family)) * (gold - shadow)
        )

        # The lighter scales refer to the neighbouring blue fish's original paper marks.
        mark = np.asarray(Image.open(art / "cobalt-light.png").convert("RGBA")) / 255
        mr, mg, mb, ma = np.split(mark, 4, axis=2)
        tone = 0.24 * mr + 0.63 * mg + 0.13 * mb
        offsets = [(4, 8), (4, -8), (-8, 0)]
        weight = sum(np.roll(ma, delta, axis=(0, 1)) for delta in offsets)
        surround = sum(np.roll(tone * ma, delta, axis=(0, 1)) for delta in offsets)
        crest = smooth(0.007, 0.071, tone - surround / np.maximum(weight, 0.001)) * smooth(
            0.28, 0.68, tone
        )
        silver = smooth(0.11, 0.47, mb - mr) * smooth(0.32, 0.73, tone)
        painted = smooth(0.39, 0.79, ma) * smooth(0.30, 0.95, weight)
        shine = mix(0.69 * silver, 0.97, crest) * painted
        red = smooth(0.35, 0.65, family + 0.78 * family * (1 - family) * (mb - mr))
        glaze = mix(wash, mix(gold, crimson, red), 0.32 * (1 - smooth(0.34, 0.84, tone)))
        nacre = mix([0.78, 0.82, 0.84], [0.965, 0.960, 0.935], tone)
        rgb = mix(rgb, mix(glaze * (0.81 + 0.19 * value), nacre, shine), 0.96 * pearl)

    coverage = a + 0.40 * (1 - pearl) * a * (1 - a)
    under = (1 - coverage) * fill * 0.32
    alpha = coverage + under
    color = (rgb * coverage + wash * under) / np.maximum(alpha, 0.00001)
    return Image.fromarray(np.clip(np.rint(np.dstack((color, alpha)) * 255), 0, 255).astype("uint8"))


def asset(key, image, width, rendered):
    """Original artwork only. A small alpha palette keeps T3's theme JSON under its cap."""
    bitmap = image.resize((width, round(width * image.height / image.width)), Image.Resampling.LANCZOS)
    buffer = io.BytesIO()
    bitmap.save(buffer, "WEBP", quality=57, alpha_quality=14, method=6)
    data = base64.b64encode(buffer.getvalue()).decode("ascii")
    height = round(rendered * image.height / image.width)
    return (
        f"<image id='{key}' x='{-rendered // 2}' y='{-height // 2}' width='{rendered}' "
        f"height='{height}' href='data:image/webp;base64,{data}'/>"
    )


def background(content):
    svg = f"<svg xmlns='http://www.w3.org/2000/svg'>{content}</svg>"
    url = quote(svg, safe=" /:;,()@.'=+*{}!-")
    return f'url("data:image/svg+xml,{url}")'


def bank(upper, lower, right):
    """Anchor each pond quarter to its corner, leaving portrait composers clear."""
    x, horizontal = ("50%", "Max") if right else ("0", "Min")

    def corner(content, y, top, vertical):
        if right:
            content = f"<g transform='translate(660) scale(-1 1)'>{content}</g>"
        return (
            f"<svg x='{x}' y='{y}' width='50%' height='50%' overflow='visible' "
            f"viewBox='0 {top} 660 460' preserveAspectRatio='x{horizontal}Y{vertical} meet'>"
            f"{content}</svg>"
        )

    return corner(upper, 0, 0, "Min") + corner(lower, "50%", 460, "Max")


# A body length is 200 units, plus a 10-unit art margin on each end.
# Reuse the shader's travelling wave. The shoulder eases off the stroke
# before the last sweep reaches the tail. Matching offsets at every joint
# keep the ink continuous between strips as they change angle.
JOINTS = (-110, -73, -43, -10, 38, 110)


def wave(x, time):
    q = max(0, 0.5 - x / 200)
    amplitude = 200 * (0.025 + q * (-0.065 + 0.14 * q))
    lag = smooth(0.18, 0.90, q)
    time = (time - 0.07 * lag) % 1
    effort = 0.08 + 0.85 * smooth(0, 0.12, time) * (1 - smooth(0.49, 0.73, time))
    phase = 2 * math.pi * ((time + 0.07 * lag) % 1)
    return amplitude * effort * math.sin(3 * phase + 6.35 * (1 - q))


def spine():
    clips, frames = [], []
    for i, (x0, x1) in enumerate(pairwise(JOINTS)):
        clips.append(
            f"<clipPath id='k{i}'><rect x='{x0}' y='-75' width='{x1 - x0 + 1}' height='160'/></clipPath>"
        )
        keys = []
        for tick in range(0, 101, 5):
            y0, y1 = wave(x0, tick / 100), wave(x1, tick / 100)
            slope = (y1 - y0) / (x1 - x0)
            offset = y0 - slope * x0
            keys.append(f"{tick}%{{transform:matrix(1,{slope:.3f},0,1,0,{offset:.1f})}}")
        frames.append(
            f".w{i}{{clip-path:url(#k{i});animation:w{i} var(--d) linear var(--p) infinite}}"
            f"@keyframes w{i}{{{''.join(keys)}}}"
        )
    return "".join(clips), "".join(frames)


def turn_frames(key, points, length):
    """Sample the fixed cubic swim path. Bend the rear two joints toward
    the previous heading, then let them straighten as the turn ends."""
    controls = np.array(points).reshape(-1, 2)
    t = np.linspace(0, 1, 80, endpoint=False)
    weights = np.stack(((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t**3), axis=1)
    samples = [weights @ controls[i : i + 4] for i in range(0, len(controls) - 1, 3)]
    xy = np.vstack([*samples, controls[-1:]])
    step = np.diff(xy, axis=0)
    distance = np.r_[0, np.cumsum(np.linalg.norm(step, axis=1))]
    dx, dy = step.T
    heading = np.unwrap(np.arctan2(dy, dx))
    # Extend across the seam so the tail finishes and starts on the same angle.
    back = int(np.searchsorted(distance, distance[-1] - length))
    d = np.r_[distance[back:-1] - distance[-1], distance]
    yaw = np.unwrap(np.r_[heading[back:], heading, heading[0]])
    ticks = np.arange(0, 101, 5)
    pos = distance[-1] * ticks / 100
    delta = np.interp(pos - 0.36 * length, d, yaw) - np.interp(pos, d, yaw)
    angles = np.rint(np.clip(np.degrees(delta) * 0.58, -25, 25)).astype(int)
    frames = "".join(f"{tick}%{{transform:skewY({angle}deg)}}" for tick, angle in zip(ticks, angles))
    return f"@keyframes turn{key}{{{frames}}}"


def glide(strokes):
    # Same easing at each group of strokes, including the last one.
    keys = ""
    for i in range(strokes + 1):
        pct = f"{100 * i / strokes:g}%"
        keys += f"{pct}{{offset-distance:{pct}}}"
    return f"@keyframes swim{strokes}{{{keys}}}"


def lap(frequency, strokes):
    return round(3 * strokes / frequency, 3)


def fish(key, length, frequency, phase, strokes, points):
    interval = lap(frequency, strokes)
    period = interval / strokes
    path = f"M{points[0]} {points[1]}C" + " ".join(map(str, points[2:])) + "Z"
    styles = (
        f"offset-path:path(&quot;{path}&quot;);offset-anchor:0 0;"
        f"--d:{period:.4f}s;--p:-{phase}s;--lap:{interval}s;"
        f"animation:swim{strokes} var(--lap) cubic-bezier(.35,.24,.57,.76) var(--p) infinite"
    )
    bands = [f"<use href='#{key}' class='w{i}' y='13'/>" for i in range(len(JOINTS) - 1)]
    tail = (
        f"<g style='transform-origin:{JOINTS[2]}px 0;"
        f"animation:turn{key} var(--lap) linear var(--p) infinite'>"
        f"{''.join(bands[:2])}</g>"
    )
    pose = f"<g transform='scale({length / 200})'>{tail}{''.join(bands[2:])}</g>"
    return f"<style>{turn_frames(key, points, length)}</style><g style='{styles}'>{pose}</g>"


def school(root):
    paintings = [
        ("c", "cobalt", 199),
        ("v", "vermilion", 165),
        ("d", "dragon-fruit", 170),
        ("r", "reef", 157),
    ]
    art = "".join(asset(key, paint_koi(root, name), w, 220) for key, name, w in paintings)
    clips, waves = spine()

    cobalt_rate, start, cadence = 1.43, 0.15, 8
    ripple = 3 * lap(cobalt_rate, cadence)
    # A background SVG can read the pseudo-element's color scheme even
    # where it cannot see reduced-motion preferences. Light freezes the
    # pose, keeping the same four koi in both palettes without more assets.
    style = f"""<style>{waves}{glide(cadence)}{glide(9)}
    @media(prefers-color-scheme:light),(prefers-reduced-motion:reduce){{*{{animation:none!important}}}}
    .rise{{opacity:0;stroke:#84bed6;fill:none;stroke-width:1.6;animation:sip {ripple:.3f}s linear -{start}s infinite}}
    @keyframes sip{{66.66%{{r:2px;opacity:0}}66.9%{{r:13px;opacity:.55}}67.4%{{r:26px;opacity:.27}}68.65%{{r:32px;opacity:0}}}}
    </style>"""
    # Each group after the start point is one cubic Bézier segment.
    # fmt: off
    cobalt = fish("c", 219, cobalt_rate, start, cadence, (
        211,373, 360,353, 465,440, 538,305, 611,170, 444,65, 287,126,
        130,187, 79,219, 105,316, 118,365, 150,381, 211,373
    ))
    dragon = fish("d", 185, 1.57, 1.2, 9, (
        382,776, 278,831, 86,824, 75,694, 64,564, 225,469, 353,523,
        458,567, 588,586, 544,675, 516,732, 445,743, 382,776
    ))
    red = fish("v", 169, 1.73, .65, 9, (
        231,568, 347,567, 448,450, 544,552, 640,654, 541,811, 384,782,
        227,753, 105,806, 79,682, 66,620, 118,569, 231,568
    ))
    reef = fish("r", 156, 1.84, .91, 8, (
        342,119, 491,85, 610,176, 544,305, 478,434, 352,423, 216,355,
        80,287, 19,198, 121,135, 178,100, 249,140, 342,119
    ))
    # fmt: on
    # World-space rings stay put as cobalt passes the starting point every third lap.
    cobalt += "<circle class='rise' cx='313' cy='362'/>"
    left, right = bank(cobalt, dragon, False), bank(reef, red, True)
    return background(f"<defs>{art}{clips}</defs>{style}{left}{right}")


def pads(root):
    plants = root / "artwork/pond/plants"

    def plant(key, name, size):
        image = Image.open(plants / f"{name}-dark.png").convert("RGBA")
        return asset(key, image, size, 100)

    art = plant("a", "pad-lily-big", 118) + plant("b", "pad-mid", 94)
    art += plant("c", "pad-mottled", 66) + plant("p", "petal", 30)

    def cluster(x, y, pieces):
        return "".join(
            f"<use href='#{key}' transform='translate({x + u} {y + v}) rotate({turn}) scale({size / 100})'/>"
            for key, u, v, turn, size in pieces
        )

    # The four clusters follow CLUSTERS in ds/blue_dragon/pond.luau.
    nw = cluster(135, 119, [("c", -30, 92, 300, 84), ("c", 78, -44, 200, 66), ("a", 0, 0, 20, 126)])
    sw = cluster(158, 608, [("c", -60, -50, 40, 66), ("b", 0, 0, 120, 102), ("a", 70, 52, 250, 92)])
    sw += cluster(0, 0, [("p", 180, 500, 32, 27), ("p", 269, 544, 119, 21)])
    ne = cluster(145, 184, [("c", 58, 50, 160, 66), ("a", 0, 0, 80, 92)])
    se = cluster(
        137,
        736,
        [
            ("c", -20, -100, 210, 84),
            ("b", 95, -55, 30, 102),
            ("b", 0, 0, 330, 126),
            ("c", 60, 72, 100, 66),
        ],
    )
    ne += cluster(0, 0, [("p", 244, 380, 226, 25), ("p", 78, 312, 143, 26)])
    return background(f"<defs>{art}</defs>{bank(nw, sw, False)}{bank(ne, se, True)}")


def pond_css(root: Path) -> str:
    return f":root{{--bsd-pond:{school(root)};--bsd-pads:{pads(root)}}}"
