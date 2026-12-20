"""Turn Zeron poses into a continuous articulated rig for secure SVG image mode."""
from functools import cache
import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
FPS = 16
# One body length is 200 units in the 220 x 132 paint. The fins overlap
# the shoulders at the roots, not along their full sweep.
CLIPS = """
<clipPath id="head"><path d="M16 -14H52V-53H110V79H57V19H31L25 30H16Z"/></clipPath>
<clipPath id="waist"><path d="M-30 -27H8V-14H24V27L7 44H-30Z"/></clipPath>
<clipPath id="fork"><path d="M-110 -53H-25L-22 6L-25 23L-32 29V79H-110Z"/></clipPath>
<clipPath id="upper"><path d="M8 -53H55V-11H22L8 -16Z"/></clipPath>
<clipPath id="lower"><path d="M6 79L27 30L32 16H60V79Z"/></clipPath>
"""

# CSS linear() interpolates the measured values at display refresh. Small
# units keep the tables compact enough for the 512 KiB wallpaper limit.
MOTION = """
@keyframes east {from{transform:translateX(0)} to{transform:translateX(.05px)}}
@keyframes south {from{transform:translateY(0)} to{transform:translateY(.05px)}}
@keyframes spread {from{transform:scaleY(1)} to{transform:scaleY(1.001)}}
@keyframes reach {from{transform:scaleX(1)} to{transform:scaleX(1.001)}}
@keyframes yaw {from{transform:rotate(0deg)} to{transform:rotate(.05deg)}}
.joint{animation-duration:var(--period);animation-delay:var(--start);animation-iteration-count:infinite}
"""


@cache
def samples():
    data = json.loads(subprocess.check_output(["node", HERE / "sample.mjs"]))
    return data["margin"], {k: np.asarray(v) for k, v in data["clips"].items()}


@cache
def fins():
    path, = (HERE.parent / "assets/blue-dragon/atlases").glob("painted-1-*.webp")
    with Image.open(path) as image:
        atlas = np.asarray(image, dtype=float)[:, :, :2]
    return (atlas - atlas[1, 1]) * (200 / 1150)


def paddle(scull, force, bend, side):
    # Sample the paired displacement maps at each fin tip. Project the
    # resulting stroke onto the tangent about its attachment to the body.
    x, y = (22, -35) if side < 0 else (17, 61)
    px, py = round((x + 110) * 640 / 220), round((y + 53) * 640 / 220)
    phase = scull + side * (.58 + .15 * np.sin(scull))
    strength = force * (1 - .22 * side * bend)
    a, b = fins()[py, px], fins()[py, 640 + px]
    dx, dy = strength * (np.outer(a, np.sin(phase)) + np.outer(b, np.cos(phase)))
    x -= 37 if side < 0 else 43
    y -= -12 if side < 0 else 18
    return np.arctan2(x * dy - y * dx, x * x + y * y + x * dx + y * dy)


def spine(x, phase, effort, bend, rear, tail, normal=0):
    # Forward form of swimmers.luau's wave() and two unbend() arcs.
    q = .5 - x
    t = np.clip((q - .18) / .72, 0, 1)
    drive = effort + (tail - effort) * t * t * (3 - 2 * t)
    amplitude = .025 + q * (-.065 + .14 * q)
    wave = phase + 6.35 * (1 - q)
    slope = ((drive * (.065 - .28 * q) + amplitude * (effort - tail) * 6 / .72 * t * (1 - t))
             * np.sin(wave) + drive * amplitude * 6.35 * np.cos(wave))
    offset = normal / np.hypot(1, slope)
    y = drive * amplitude * np.sin(wave) + offset
    x = x + .033 * q**3 * tail**2 - offset * slope

    def arc(distance, curvature):
        angle = distance * curvature
        return distance * np.sinc(angle / (2 * np.pi)) * np.exp(.5j * angle)

    front = np.clip(x - .23, -.34, 0)
    aft = np.minimum(x + .11, 0)
    return (.23 + np.maximum(x - .23, 0) + arc(front, bend)
            + np.exp(1j * front * bend) * (arc(aft, rear) + 1j * y * np.exp(1j * aft * rear)))


def fork_pose(root, phase, effort, bend, rear, tail):
    # Fit the fork to both painted lobes, including their delayed fin
    # displacement. A single angle keeps the scales joined at the hinge.
    points = np.array([(-78, -39), (-63, -27), (-49, -16), (-39, -5),
                       (-86, 34), (-71, 27), (-57, 12), (-45, 8)])
    px, py = np.rint((points + [110, 53]) * 640 / 220).astype(int).T
    a, b = fins()[py, px], fins()[py, 640 + px]
    dx, dy = tail * (np.multiply.outer(a.T, np.sin(phase)) + np.multiply.outer(b.T, np.cos(phase)))
    x, y = points.T[:, :, None]
    targets = spine((x + dx) / 200, phase, effort, bend, rear, tail, (y + dy) / 200)
    dx, dy = x + 27, y - 4
    vector = (targets - root) * 200
    turn = np.angle((vector * (dx - 1j * dy)).sum(axis=0))
    local = vector * np.exp(-1j * turn)
    length = (local.real * dx).sum(axis=0) / (dx**2).sum()
    spread = (local.imag * dy).sum(axis=0) / (dy**2).sum()
    return turn, length, spread


def close_loop(values, margin):
    # Spread the small position error over the lap. Crossfade the overlapping
    # glides in joint space, unwrapping heading so a full turn stays a full turn.
    n = len(values) - 1 - 2 * margin
    end = values[-margin - 1] - values[margin]
    turns = np.zeros(values.shape[1])
    turns[2] = np.rint(end[2] / (2 * np.pi)) * (2 * np.pi)
    if np.linalg.norm(end[:2]) > .18 or abs(end[2] - turns[2]) > .3:
        raise ValueError("Koi no longer returns to the selected glide")
    values[:, :2] -= np.outer((np.arange(len(values)) - margin) / n, end[:2])
    count = 2 * margin + 1
    t = np.linspace(0, 1, count)[:, None]
    blend = t * t * (3 - 2 * t)
    seam = (values[-count:] - turns) * (1 - blend) + values[:count] * blend
    values[:count] = seam
    values[-count:] = seam + turns
    return values[margin:-margin]


@cache
def movement(clip):
    margin, recordings = samples()
    x, y, angle, phase, effort, bend, scull, fin, rear, tail = recordings[clip].T
    lip, shoulder, joint = [spine(p, phase, effort, bend, rear, tail) for p in (.478, .1, -.135)]
    head = np.angle(lip - shoulder)
    waist = np.angle(shoulder - joint)
    root = shoulder + .01j * np.exp(1j * head) + (-.235 + .01j) * np.exp(1j * waist)
    tip, reach, spread = fork_pose(root, phase, effort, bend, rear, tail)
    center = x + 1j * y + (shoulder - .1 * np.exp(1j * head)) * np.exp(1j * angle)
    pose = np.column_stack((center.real, center.imag, np.unwrap(angle + head),
                            waist - head, tip - waist, paddle(scull, fin, bend, -1),
                            paddle(scull, fin, bend, 1), reach, spread))
    return close_loop(pose, margin)


def track(values, inner, axis="yaw", pivot="0 0"):
    # Distances and angles use .05 units. Both scales start at one.
    units = (values - 1) * 1000 if axis in ("reach", "spread") else values * 20
    steps = ",".join(map(str, np.rint(units).astype(int)))
    return (f'<g class="joint" style="transform-origin:{pivot};animation-name:{axis};'
            f'animation-timing-function:linear({steps})">{inner}</g>')


def swim(key, clip, length, center, rotation, start):
    x, y, head, waist, fork, upper, lower, reach, spread = movement(clip).T
    period = (len(x) - 1) / FPS
    theta = np.deg2rad(rotation)
    pos = (x + 1j * y) * np.exp(1j * theta)
    origin = (pos.real.min() + pos.real.max() + 1j * (pos.imag.min() + pos.imag.max())) / 2
    xy = (pos - origin) * length + complex(*center)

    def part(name):
        return f'<g clip-path="url(#{name})"><use href="#{key}" y="13"/></g>'

    caudal = track(spread, part("fork"), "spread", pivot="-27px 4px")
    caudal = track(reach, caudal, "reach", pivot="-27px 4px")
    caudal = track(np.degrees(fork), caudal, pivot="-27px 4px")
    rear = track(np.degrees(waist), caudal + part("waist"), pivot="20px 2px")
    top = track(np.degrees(upper), part("upper"), pivot="37px -12px")
    bottom = track(np.degrees(lower), part("lower"), pivot="43px 18px")
    body = f'<g transform="scale({length / 200:g})">{top}{bottom}{rear}{part("head")}</g>'
    turn = track(np.degrees(head) + rotation, body)
    path = track(xy.real, track(xy.imag, turn, "south"), "east")
    result = f'<g style="--period:{period}s;--start:-{start}s">{path}</g>'
    if key != "c":
        return result

    # The surge settles into a sip at the join between two glides.
    nose = xy[0] + length * complex(.478, .013) * np.exp(1j * (theta + head[0]))
    rings = "".join(
        f'<circle class="ripple" cx="{nose.real:.1f}" cy="{nose.imag:.1f}" stroke-dasharray="{dashes}" '
        f'style="--interval:{3 * period}s;--delay:{delay - start}s"/>'
        for delay, dashes in [(0, "58 4 28 2 10 3"), (.23, "16 3 22 8 33 12")]
    )
    return result + f'<g stroke="#598dde">{rings}</g>'
