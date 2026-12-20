"""Build the self-contained T3 pond from the original koi and lily pad art."""

from pathlib import Path

import numpy as np
from PIL import Image

from paint import STILL, background, webp


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (np.asarray(b) - a) * t


def paint_koi(root, name, mode="dark"):
    """Bake original_ink from swimmers.luau once, including the vermilion pearl layer."""
    art = root / "artwork/pond/koi"
    image = Image.open(art / f"{name}-{mode}.png").convert("RGBA")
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

    coverage = a + 0.40 * (1 - pearl) * a * (1 - a) if mode == "dark" else a
    under = (1 - coverage) * fill * (0.32 if mode == "dark" else 0.48)
    alpha = coverage + under
    color = (rgb * coverage + wash * under) / np.maximum(alpha, 0.00001)
    return Image.fromarray(np.clip(np.rint(np.dstack((color, alpha)) * 255), 0, 255).astype("uint8"))


def asset(key, image, width, rendered, quality=42):
    href = webp(image, width, quality, alpha=14)
    height = round(rendered * image.height / image.width)
    return (
        f"<image id='{key}' x='{-rendered // 2}' y='{-height // 2}' width='{rendered}' "
        f"height='{height}' href='{href}'/>"
    )


def bank(upper, lower, right):
    """Keep the Zeron point sizes on large displays. Fit a smaller pond into narrow splits."""
    # Percentage origins make Chromium recompute even the top-left viewport on resize.
    x = "100%" if right else "0%"

    def corner(content, y, top):
        if right:
            content = f"<g transform='scale(-1 1)'>{content}</g>"
        return (
            f"<svg x='{x}' y='{y}' width='min(50%,660px)' height='min(50%,460px)' "
            f"overflow='visible' viewBox='0 {top} 660 460' preserveAspectRatio='xMinYMin meet'>"
            f"{content}</svg>"
        )

    return corner(upper, "0%", 0) + corner(lower, "100%", 920)


# The four paintings share a narrow tail joint at (-27,5) in body coordinates.
# A short overlap under the scales lets the fork turn without opening a seam.
CLIPS = (
    "<clipPath id='body'><path d='M-29 -60H110V80H-29Z'/></clipPath>"
    "<clipPath id='tail'><path d='M-110 -60H-25L-22 6L-25 23L-32 29V80H-110Z'/></clipPath>"
)


# Shoulder recoil leads the fork. Two diminishing sweeps give way to a glide.
STROKE = (
    ".body{transform-origin:32px 3px;animation:lean var(--d) ease-in-out var(--p) infinite}"
    ".tail{transform-origin:-27px 5px;animation:beat var(--d) ease-in-out var(--p) infinite,"
    "var(--turn) var(--lap) linear var(--p) infinite}"
    "@keyframes lean{0%,73%,100%{rotate:0deg}10%{rotate:2deg}26%{rotate:-2deg}"
    "43%{rotate:1.5deg}59%{rotate:-1deg}}"
    "@keyframes beat{0%,83%,100%{transform:rotate(0deg)}16%{transform:rotate(-12deg)}"
    "33%{transform:rotate(12deg)}50%{transform:rotate(-9deg)}67%{transform:rotate(5deg)}}"
)


def swim_path(knots):
    """A closed uniform cubic spline keeps curvature continuous across turns and the lap seam."""
    p = np.asarray(knots)
    q, r, s = (np.roll(p, -i, axis=0) for i in (1, 2, 3))
    start = (p[0] + 4 * q[0] + r[0]) / 6
    curves = np.stack(((2 * q + r) / 3, (q + 2 * r) / 3, (q + 4 * r + s) / 6), axis=1)
    return np.vstack((start, curves.reshape(-1, 2)))


def turn_frames(key, controls, length):
    """Steer the tail toward the tangent a third of a body length behind the shoulder."""
    t = np.linspace(0, 1, 80, endpoint=False)
    weights = np.stack(((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t**3), axis=1)
    samples = [weights @ controls[i : i + 4] for i in range(0, len(controls) - 1, 3)]
    xy = np.vstack([*samples, controls[-1:]])
    step = np.diff(xy, axis=0)
    distance = np.r_[0, np.cumsum(np.linalg.norm(step, axis=1))]
    dx, dy = step.T
    heading = np.arctan2(dy, dx)
    back = int(np.searchsorted(distance, distance[-1] - length))
    d = np.r_[distance[back:-1] - distance[-1], distance]
    yaw = np.unwrap(np.r_[heading[back:], heading, heading[0]])
    ticks = np.arange(0, 101, 5)
    pos = distance[-1] * ticks / 100
    delta = np.interp(pos - 0.36 * length, d, yaw) - np.interp(pos, d, yaw)
    angles = np.rint(np.clip(np.degrees(delta) * 0.50, -16, 16)).astype(int)
    poses = {}
    for tick, angle in zip(ticks, angles):
        poses.setdefault(angle, []).append(f"{tick}%")
    frames = "".join(f"{','.join(times)}{{rotate:{angle}deg}}" for angle, times in poses.items())
    return f"@keyframes turn{key}{{{frames}}}"


def glide(strokes):
    keys = ""
    for i in range(strokes + 1):
        pct = f"{100 * i / strokes:g}%"
        keys += f"{pct}{{offset-distance:{pct}}}"
    return f"@keyframes swim{strokes}{{{keys}}}"


def lap(frequency, strokes):
    return round(3 * strokes / frequency, 3)


def fish(key, length, frequency, phase, strokes, knots):
    controls = swim_path(knots)
    interval = lap(frequency, strokes)
    first, rest = controls[0], controls[1:].flat
    path = f"M{first[0]:g} {first[1]:g}C" + " ".join(f"{n:g}" for n in rest) + "Z"
    styles = (
        f"offset-path:path(&quot;{path}&quot;);offset-anchor:0 0;"
        f"--d:{interval / strokes:.5f}s;--p:-{phase}s;--lap:{interval}s;--turn:turn{key};"
        f"animation:swim{strokes} var(--lap) cubic-bezier(.36,.27,.64,.73) var(--p) infinite"
    )
    return (
        f"<style>{turn_frames(key, controls, length)}</style><g style='{styles}'>"
        f"<g transform='scale({length / 200})'><g class='body'>"
        f"<g class='tail'><g clip-path='url(#tail)'><use href='#{key}' y='13'/></g></g>"
        f"<g clip-path='url(#body)'><use href='#{key}' y='13'/></g></g></g></g>"
    )


def school(root):
    paintings = [
        ("c", "cobalt", 302),
        ("v", "vermilion", 233),
        ("d", "dragon-fruit", 255),
        ("r", "reef", 215),
    ]
    art = "".join(asset(key, paint_koi(root, name), w, 220) for key, name, w in paintings)
    cobalt_rate, start, cadence = 1.43, 0.15, 8
    ripple = 3 * lap(cobalt_rate, cadence)
    style = (
        f"<style>{STROKE}{glide(cadence)}{glide(9)}{STILL}"
        f".rise{{opacity:0;stroke:#84bed6;fill:none;stroke-width:1.6;animation:sip {ripple:.3f}s linear -{start}s infinite}}"
        "@keyframes sip{66.66%{r:2px;opacity:0}66.9%{r:13px;opacity:.55}67.4%{r:26px;opacity:.27}68.65%{r:32px;opacity:0}}"
        "</style>"
    )
    knots = [(78, 360), (216, 378), (450, 372), (606, 282), (480, 78), (228, 102), (84, 168)]
    cobalt = fish("c", 219, cobalt_rate, start, cadence, knots)
    dragon = fish("d", 185, 1.57, 1.2, 9, [
        (528, 714), (366, 804), (120, 828), (36, 642), (162, 462), (414, 498), (594, 558),
    ])
    red = fish("v", 169, 1.73, .65, 9, [
        (60, 636), (222, 540), (432, 444), (618, 546), (546, 804), (306, 780), (108, 816),
    ])
    reef = fish("r", 156, 1.84, .91, 8, [
        (156, 138), (342, 84), (588, 156), (522, 366), (330, 450), (54, 318), (84, 174),
    ])

    # The ripple is anchored to the muzzle at the start of every third lap.
    p, q = swim_path(knots)[:2]
    x, y = p + 0.478 * 219 * (q - p) / np.linalg.norm(q - p)
    cobalt += f"<circle class='rise' cx='{x:.1f}' cy='{y:.1f}'/>"
    left, right = bank(cobalt, dragon, False), bank(reef, red, True)
    return background(f"<defs>{art}{CLIPS}</defs>{style}{left}{right}")


def pads(root):
    plants = root / "artwork/pond/plants"

    def plant(key, name, size):
        image = Image.open(plants / f"{name}-dark.png").convert("RGBA")
        return asset(key, image, size, 100, quality=40)

    art = plant("a", "pad-lily-big", 158) + plant("b", "pad-mid", 128)
    art += plant("c", "pad-mottled", 105) + plant("p", "petal", 42)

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
