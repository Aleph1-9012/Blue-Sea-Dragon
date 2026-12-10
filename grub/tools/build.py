#!/usr/bin/env python3
"""Build the Blue Sea Dragon GRUB themes from the template's own paintings.

Maintainer tool. Users install the generated themes and never run this.
Needs Python 3, Pillow, NumPy and grub-mkfont.

    python3 grub/tools/build.py

Every profile gets:
  background.png     the whole still scene, for GRUB's stock renderer
  live/water.png     the water alone, under the swimming koi
  live/surface.png   what floats above the koi: lily pads and the menu's glass
  live/koi-N.png     each koi straight, head to the right
  live/jelly.png     the moon jelly
  live/petal-N.png   drifting lotus petals
  item_*.png, selected_*.png   the cerata sprigs and the selected row
"""
import math
import os
import random
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
GRUB = os.path.dirname(HERE)
REPO = os.path.dirname(GRUB)
ASSETS = os.path.join(REPO, 'assets', 'blue-dragon')
OUT = os.path.join(GRUB, 'themes')

# The template's seven blues (ds/tokens.luau, zeron.ink), palest to darkest.
INK = ['#e8eff9', '#cddef5', '#96bcef', '#6b9bef', '#5b8de8', '#4a7be0', '#3d6fe0']
NAVY = '#0e216c'
TEXT = '#bdbdbd'
TEXT_SELECTED = '#f4f7fc'
TEXT_DIM = '#7d8aa3'
WATER = (5, 7, 11)

PROFILES = {'720p': (1280, 720), '1080p': (1920, 1080), '1440p': (2560, 1440)}
FONT_DIR = '/usr/share/fonts/opentype/inter'
MONO = '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf'
FONT_RANGES = '0x20-0x7E,0xA0-0x24F,0x370-0x3FF,0x400-0x4FF,0x2010-0x2027,0x2190-0x2193'


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def atlas(name, alpha=None):
    """Load an atlas with its separate coverage plane as straight RGBA."""
    color = Image.open(os.path.join(ASSETS, 'atlases', name)).convert('RGB')
    if alpha:
        color.putalpha(Image.open(os.path.join(ASSETS, 'atlases', alpha)).convert('L'))
    return color


def crop_uv(image, uv):
    u, v, w, h = uv
    W, H = image.size
    return image.crop((round(u * W), round(v * H), round((u + w) * W), round((v + h) * H)))


def premultiplied_resize(image, size):
    """Resize RGBA without dark fringes: filter premultiplied colour."""
    a = np.asarray(image.convert('RGBA'), dtype=np.float32) / 255
    a[..., :3] *= a[..., 3:4]
    planes = [Image.fromarray(a[..., i]).resize(size, Image.LANCZOS) for i in range(4)]
    out = np.stack([np.asarray(p) for p in planes], -1)
    out = np.clip(out, 0, 1)
    alpha = out[..., 3:4]
    out[..., :3] = np.where(alpha > 1e-4, out[..., :3] / np.maximum(alpha, 1e-4), 0)
    return Image.fromarray(np.round(np.clip(out, 0, 1) * 255).astype(np.uint8), 'RGBA')


def trim(image, pad=2):
    box = image.getchannel('A').point(lambda v: 255 if v > 3 else 0).getbbox()
    x0, y0, x1, y1 = box
    return image.crop((max(0, x0 - pad), max(0, y0 - pad),
                       min(image.width, x1 + pad), min(image.height, y1 + pad)))


# ---------------------------------------------------------------- ink marks
# The template paints with blots: four to eight round lobes filled once, so
# a blot's edge is lumpy and its lobes never stack. Light tones go down first.

class Ink:
    def __init__(self, size, scale=3):
        self.k = scale
        self.size = size
        self.layers = {}

    def blot(self, rnd, x, y, r, tone, alpha):
        key = (tone, round(alpha, 2))
        if key not in self.layers:
            self.layers[key] = Image.new('L', (self.size[0] * self.k, self.size[1] * self.k))
        draw = ImageDraw.Draw(self.layers[key])
        k = self.k
        for _ in range(4 + int(rnd.random() * 5)):
            lx = x + (rnd.random() - .5) * 1.4 * r
            ly = y + (rnd.random() - .5) * 1.3 * r
            lr = r * (.3 + rnd.random() * .38)
            draw.ellipse(((lx - lr) * k, (ly - lr) * k, (lx + lr) * k, (ly + lr) * k), fill=255)

    def render(self):
        out = Image.new('RGBA', self.size, (0, 0, 0, 0))
        for (tone, alpha) in sorted(self.layers, key=lambda t: (-INK.index(t[0]) if t[0] in INK else 0)):
            mask = self.layers[(tone, alpha)].resize(self.size, Image.LANCZOS)
            mask = mask.point(lambda v: round(v * alpha))
            layer = Image.new('RGBA', self.size, rgb(tone) + (0,))
            layer.putalpha(mask)
            out = Image.alpha_composite(out, layer)
        return out


def stroke(ink, rnd, points, width, pale_core=True, density=1.0):
    """The template's stroke: dark bands either side of a pale core."""
    length = sum(math.dist(points[i], points[i + 1]) for i in range(len(points) - 1))
    steps = max(2, int(length / max(1.0, width * .45) * density))
    seg = 0
    acc = 0
    for i in range(steps + 1):
        t = i / steps * length
        while seg < len(points) - 2 and acc + math.dist(points[seg], points[seg + 1]) < t:
            acc += math.dist(points[seg], points[seg + 1])
            seg += 1
        a, b = points[seg], points[seg + 1]
        d = max(1e-6, math.dist(a, b))
        f = min(1.0, (t - acc) / d)
        x, y = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f
        nx, ny = -(b[1] - a[1]) / d, (b[0] - a[0]) / d
        for side in (-1, 1):
            off = side * width * (.30 + rnd.random() * .12)
            ink.blot(rnd, x + nx * off, y + ny * off, width * (.34 + rnd.random() * .16),
                     INK[5 + int(rnd.random() * 2)], .9)
        if pale_core:
            ink.blot(rnd, x, y, width * (.26 + rnd.random() * .1), INK[1 + int(rnd.random() * 2)], .95)
        if rnd.random() < .05:
            ink.blot(rnd, x + nx * width * (rnd.random() - .5) * 2.2, y + ny * width * (rnd.random() - .5) * 2.2,
                     width * .22, INK[3], .6)


def wobble(points, rnd, amount, step):
    """Resample a polyline and let it drift, as a brush held by hand does."""
    out = []
    phase = rnd.random() * 10
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        n = max(1, int(math.dist(a, b) / step))
        d = max(1e-6, math.dist(a, b))
        nx, ny = -(b[1] - a[1]) / d, (b[0] - a[0]) / d
        for j in range(n):
            f = j / n
            w = amount * (math.sin(phase) * .6 + math.sin(phase * 2.3 + 1) * .4)
            phase += step / 37.0
            out.append((a[0] + (b[0] - a[0]) * f + nx * w, a[1] + (b[1] - a[1]) * f + ny * w))
    out.append(points[-1])
    return out


def rounded_rect_path(x0, y0, x1, y1, r, step=4):
    pts = []
    corners = [(x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)]
    for cx, cy, start in corners:
        for k in range(0, 91, 6):
            a = math.radians(start + k)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    pts.append(pts[0])
    return pts


# ------------------------------------------------------------------ pieces

def load_parts():
    painted = atlas('painted-0-471dac88a7714a23.webp', 'painted-0-692679983597531b-alpha.webp')
    W, H = painted.size
    tw, th = W // 2, H // 4
    # Rows 1 and 3 are the koi painted for dark themes.
    koi = [painted.crop((c * tw, r * th, (c + 1) * tw, (r + 1) * th)) for r in (1, 3) for c in (0, 1)]

    pond = atlas('pond-0-6a421fb734467b93.webp', 'pond-0-2ff6ac6a50460f53-alpha.webp')
    night = {
        'pad_lily_big': (0.001192, 0.503125, 0.188319, 0.493750),
        'pad_lily': (0.191895, 0.503125, 0.137068, 0.359375),
        'pad_big': (0.331347, 0.503125, 0.188319, 0.493750),
        'pad_mid': (0.522050, 0.503125, 0.152563, 0.400000),
        'pad_mottled': (0.676996, 0.503125, 0.125149, 0.328125),
        'pad_small': (0.804529, 0.503125, 0.097735, 0.256250),
        'petal': (0.904648, 0.503125, 0.050060, 0.065625),
        'petal_small': (0.957092, 0.503125, 0.041716, 0.056250),
    }
    pads = {k: trim(crop_uv(pond, uv)) for k, uv in night.items()}

    jelly = trim(Image.open(os.path.join(ASSETS, 'moon-jelly', 'graphite.webp')).convert('RGBA'))

    cerata = atlas('activity_cerata-0-783af889de8d96ed.webp', 'activity_cerata-0-cbe166abe49554ac-alpha.webp')
    fans = {}
    for name, uv in {
        'fan1': (0.004975124, 0.003787879, 0.323383085, 0.159090909),
        'fan1-open': (0.338308458, 0.003787879, 0.323383085, 0.159090909),
        'fan2': (0.671641791, 0.003787879, 0.323383085, 0.159090909),
        'fan2-open': (0.004975124, 0.170454545, 0.323383085, 0.159090909),
        'fan3': (0.338308458, 0.170454545, 0.323383085, 0.159090909),
        'fan3-open': (0.671641791, 0.170454545, 0.323383085, 0.159090909),
    }.items():
        fans[name] = crop_uv(cerata, uv)
    return koi, pads, jelly, fans


# ------------------------------------------------------------------ layout
# Coordinates are for 1920x1080 and scale with the profile.

PANEL = (560, 214, 1360, 866)
LIST = (636, 262, 664, 520)       # left, top, width, height
ITEM_H, ITEM_GAP = 48, 10
SPINE_X = 664                     # where the cerata hang
HINT_Y = 806
PADS = [  # piece, centre x, centre y, diameter, turn
    ('pad_lily_big', 250, 205, 176, 15), ('pad_mid', 400, 118, 112, 140), ('pad_small', 118, 330, 74, 260),
    ('pad_mottled', 455, 300, 88, 70),
    ('pad_lily', 175, 835, 124, 300), ('pad_big', 335, 930, 166, 45), ('pad_small', 470, 1010, 70, 200),
    ('pad_lily', 1745, 170, 118, 80), ('pad_mid', 1590, 92, 100, 330),
    ('pad_big', 1640, 915, 170, 120), ('pad_mottled', 1800, 820, 96, 15), ('pad_small', 1505, 1000, 66, 300),
]
KOI_LENGTH = [176, 140, 158, 130]
JELLY_HEIGHT = 250
PETAL_SIZE = [30, 25]


def paint_water(size, s, rnd):
    w, h = size
    base = Image.new('RGB', size, WATER)
    wash = Ink(size, scale=1)
    for _ in range(90):
        wash.blot(rnd, rnd.random() * w, rnd.random() * h, (60 + rnd.random() * 130) * s,
                  INK[6] if rnd.random() < .7 else INK[5], .018 + rnd.random() * .02)
    layer = wash.render().filter(ImageFilter.GaussianBlur(22 * s))
    base = Image.alpha_composite(base.convert('RGBA'), layer)
    # Darken the edges so the menu's glass reads as the brightest water.
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2)
    shade = np.clip(1.06 - .28 * d ** 2, .55, 1.0)[..., None]
    arr = np.asarray(base, dtype=np.float32)
    arr[..., :3] *= shade
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA')


def paint_surface(size, s, pads, rnd):
    w, h = size
    surface = Image.new('RGBA', size, (0, 0, 0, 0))
    for piece, cx, cy, dia, turn in PADS:
        img = pads[piece]
        d = round(dia * s)
        img = premultiplied_resize(img, (d, round(d * img.height / img.width)))
        img = img.rotate(turn, resample=Image.BICUBIC, expand=True)
        # A soft shadow under each pad: it floats.
        sh = Image.new('RGBA', img.size, (0, 0, 0, 0))
        sh.putalpha(img.getchannel('A').filter(ImageFilter.GaussianBlur(5 * s)).point(lambda v: v * .55))
        surface.alpha_composite(sh, (round(cx * s - img.width / 2 + 4 * s), round(cy * s - img.height / 2 + 6 * s)))
        surface.alpha_composite(img, (round(cx * s - img.width / 2), round(cy * s - img.height / 2)))

    # The menu's glass: dark enough to read over a passing koi.
    x0, y0, x1, y1 = [round(v * s) for v in PANEL]
    r = round(26 * s)
    glass = Image.new('L', size, 0)
    ImageDraw.Draw(glass).rounded_rectangle((x0, y0, x1, y1), r, fill=round(255 * .66))
    pane = Image.new('RGBA', size, (3, 5, 10, 0))
    pane.putalpha(glass)
    surface = Image.alpha_composite(surface, pane)

    ink = Ink(size, scale=3)
    frame = wobble(rounded_rect_path(x0, y0, x1, y1, r), rnd, 1.1 * s, 5 * s)
    stroke(ink, rnd, frame, 4.2 * s)
    # The spine the cerata hang from, with a loose drop at its foot.
    lx, ly, lw, lh = [v * s for v in LIST]
    spine = wobble([(SPINE_X * s, ly - 12 * s), (SPINE_X * s, ly + lh + 2 * s)], rnd, .9 * s, 5 * s)
    stroke(ink, rnd, spine, 3.4 * s)
    # A short rule above the key hints.
    hy = (HINT_Y - 14) * s
    rule = wobble([(x0 + 70 * s, hy), (x1 - 70 * s, hy)], rnd, .6 * s, 6 * s)
    for p in rule[::2]:
        ink.blot(rnd, p[0], p[1], 1.3 * s, INK[6], .55)
    return Image.alpha_composite(surface, ink.render())


def row_pieces(s, fans, rnd):
    """Item boxes: a closed sprig for each row, an open one on a blue wash
    for the selected row. Pieces are cut at their final size."""
    width = round(LIST[2] * s)
    height = round(ITEM_H * s)
    spine = round((SPINE_X - LIST[0]) * s)
    west = round(76 * s)
    east = round(18 * s)

    def sprig(name, bright):
        img = fans[name]
        x0 = 6  # the sprig's own stalk sits at the tile's left edge
        img = trim(img.crop((x0, 0, img.width, img.height)), 0)
        k = height * .96 / img.height
        img = premultiplied_resize(img, (max(1, round(img.width * k)), round(img.height * k)))
        if not bright:
            a = np.asarray(img).astype(np.float32)
            a[..., :3] *= .9
            a[..., 3] *= .88
            img = Image.fromarray(a.astype(np.uint8), 'RGBA')
        return img

    pieces = {}
    plain = Image.new('RGBA', (west, height), (0, 0, 0, 0))
    sp = sprig('fan1', False)
    plain.alpha_composite(sp, (spine - round(3 * s), (height - sp.height) // 2))
    pieces['item_w.png'] = plain

    row = Image.new('RGBA', (width, height), (0, 0, 0, 0))
    ink = Ink((width, height), scale=3)
    pad = 3 * s
    path = wobble(rounded_rect_path(spine + 14 * s, pad, width - 2 * s, height - pad, height / 2 - pad, 3), rnd, .7 * s, 4 * s)
    fill = Image.new('L', (width * 3, height * 3), 0)
    ImageDraw.Draw(fill).polygon([(x * 3, y * 3) for x, y in path], fill=255)
    fill = fill.resize((width, height), Image.LANCZOS)
    wash = Image.new('RGBA', (width, height), rgb(NAVY) + (0,))
    wash.putalpha(fill.point(lambda v: round(v * .86)))
    row.alpha_composite(wash)
    # Blue mottling inside the wash, lighter toward its head.
    for _ in range(int(width * height / (90 * s * s))):
        x = spine + 14 * s + rnd.random() * (width - spine - 20 * s)
        y = pad + rnd.random() * (height - 2 * pad)
        if fill.getpixel((min(width - 1, int(x)), min(height - 1, int(y)))) < 200:
            continue
        ink.blot(rnd, x, y, (2.0 + rnd.random() * 3.6) * s, INK[4 + int(rnd.random() * 3)], .22 + rnd.random() * .12)
    stroke(ink, rnd, path, 2.6 * s)
    row = Image.alpha_composite(row, ink.render())
    sp = sprig('fan1-open', True)
    row.alpha_composite(sp, (spine - round(3 * s), (height - sp.height) // 2))
    pieces['selected_w.png'] = row.crop((0, 0, west, height))
    pieces['selected_c.png'] = row.crop((west, 0, width - east, height))
    pieces['selected_e.png'] = row.crop((width - east, 0, width, height))
    return pieces


def koi_sprites(koi, s):
    out = []
    for img, length in zip(koi, KOI_LENGTH):
        # The tile spans 1.1 body lengths.
        k = length * s / (img.width / 1.1)
        out.append(premultiplied_resize(img, (round(img.width * k), round(img.height * k))))
    return out


def font(source, size, family, theme, name):
    subprocess.run(['grub-mkfont', '-s', str(size), '-n', family, '-r', FONT_RANGES,
                    '-o', os.path.join(theme, name), source],
                   check=True, stderr=subprocess.DEVNULL)
    return f'{family} Regular {size}'


THEME = """\
# Blue Sea Dragon for GRUB, {profile}. Generated by grub/tools/build.py.
title-text: ""
desktop-image: "background.png"
desktop-image-scale-method: "stretch"
desktop-color: "#05070b"
terminal-font: "{font_console}"
terminal-box: "terminal_box_*.png"
terminal-left: "{term_left}"
terminal-top: "{term_top}"
terminal-width: "{term_width}"
terminal-height: "{term_height}"
terminal-border: "0"

+ boot_menu {{
  left = {left}
  top = {top}
  width = {width}
  height = {height}
  item_font = "{font_ui}"
  selected_item_font = "{font_selected}"
  item_color = "{text}"
  selected_item_color = "{text_selected}"
  item_height = {item_h}
  item_padding = 0
  item_spacing = {item_gap}
  icon_width = 0
  icon_height = 0
  item_icon_space = 0
  item_pixmap_style = "item_*.png"
  selected_item_pixmap_style = "selected_*.png"
  scrollbar = false
}}

+ label {{
  id = "__timeout__"
  left = {panel_left}
  top = {timeout_y}
  width = {panel_width}
  height = {hint_h}
  align = "center"
  font = "{font_hint}"
  color = "{text}"
  text = "Waking the default in %d s"
}}

+ label {{
  left = {panel_left}
  top = {hint_y}
  width = {panel_width}
  height = {hint_h}
  align = "center"
  font = "{font_hint}"
  color = "{dim}"
  text = "Up and Down choose   ·   Enter boots   ·   E edits   ·   C opens a command line"
}}
"""


def build(profile, size, parts, out_root):
    koi, pads, jelly, fans = parts
    s = size[1] / 1080
    out = os.path.join(out_root, profile)
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(os.path.join(out, 'live'))
    rnd = random.Random(f'blue-sea-dragon-{profile}')

    water = paint_water(size, s, random.Random('water'))
    surface = paint_surface(size, s, pads, random.Random('surface'))
    koi_s = koi_sprites(koi, s)
    jh = round(JELLY_HEIGHT * s)
    jelly_s = premultiplied_resize(jelly, (round(jelly.width * jh / jelly.height), jh))
    petals = []
    for name, ps in zip(('petal', 'petal_small'), PETAL_SIZE):
        p = pads[name]
        w = round(ps * s)
        petals.append(premultiplied_resize(p, (w, max(1, round(p.height * w / p.width)))))

    # The still scene: where the live module's koi start.
    still = water.copy()
    w, h = size
    for img, (x, y, turn) in zip(koi_s, [(.20, .46, 22), (.77, .60, -160), (.29, .76, 53), (.72, .25, -125)]):
        r = img.rotate(turn, resample=Image.BICUBIC, expand=True)
        still.alpha_composite(r, (round(x * w - r.width / 2), round(y * h - r.height / 2)))
    still.alpha_composite(jelly_s, (round(.885 * w - jelly_s.width / 2), round(.47 * h - jelly_s.height / 2)))
    still = Image.alpha_composite(still, surface)
    for img, (x, y, turn) in zip(petals * 2, [(.24, .34, 20), (.83, .70, 75), (.12, .62, 140), (.62, .93, 10)]):
        r = img.rotate(turn, resample=Image.BICUBIC, expand=True)
        still.alpha_composite(r, (round(x * w - r.width / 2), round(y * h - r.height / 2)))

    still.convert('RGB').save(os.path.join(out, 'background.png'), optimize=True)
    water.convert('RGB').save(os.path.join(out, 'live', 'water.png'), optimize=True)
    surface.save(os.path.join(out, 'live', 'surface.png'), optimize=True)
    for i, img in enumerate(koi_s):
        img.save(os.path.join(out, 'live', f'koi-{i}.png'), optimize=True)
    jelly_s.save(os.path.join(out, 'live', 'jelly.png'), optimize=True)
    for i, img in enumerate(petals):
        img.save(os.path.join(out, 'live', f'petal-{i}.png'), optimize=True)
    for name, img in row_pieces(s, fans, rnd).items():
        img.save(os.path.join(out, name), optimize=True)
    # A dark pane behind GRUB's console, used when a command opens it.
    pane = Image.new('RGBA', (8, 8), (3, 5, 10, 235))
    pane.save(os.path.join(out, 'terminal_box_c.png'))

    ui = round(21 * s)
    hint = round(15 * s)
    mono = round(16 * s)
    # GRUB names a font "<family> <style> <size>"; Inter's weights all report "Regular".
    names = {
        'font_ui': font(f'{FONT_DIR}/Inter-Regular.otf', ui, 'Blue Sea Dragon', out, f'bsd-regular-{ui}.pf2'),
        'font_selected': font(f'{FONT_DIR}/Inter-Medium.otf', ui, 'Blue Sea Dragon Medium', out, f'bsd-medium-{ui}.pf2'),
        'font_hint': font(f'{FONT_DIR}/Inter-Regular.otf', hint, 'Blue Sea Dragon', out, f'bsd-regular-{hint}.pf2'),
        # GRUB's console needs a fixed width.
        'font_console': font(MONO, mono, 'Blue Sea Dragon Mono', out, f'bsd-mono-{mono}.pf2'),
    }

    x0, y0, x1, y1 = [round(v * s) for v in PANEL]
    theme = THEME.format(
        profile=profile, left=round(LIST[0] * s), top=round(LIST[1] * s), width=round(LIST[2] * s),
        height=round(LIST[3] * s), item_h=round(ITEM_H * s), item_gap=round(ITEM_GAP * s),
        text=TEXT, text_selected=TEXT_SELECTED, dim=TEXT_DIM,
        panel_left=x0, panel_width=x1 - x0, hint_y=round(HINT_Y * s), hint_h=round(26 * s),
        timeout_y=round((HINT_Y + 28) * s),
        term_left=x0 + round(24 * s), term_top=y0 + round(24 * s),
        term_width=x1 - x0 - round(48 * s), term_height=y1 - y0 - round(48 * s), **names)
    with open(os.path.join(out, 'theme.txt'), 'w') as f:
        f.write(theme)


def main():
    parts = load_parts()
    only = sys.argv[1:] or list(PROFILES)
    for profile in only:
        build(profile, PROFILES[profile], parts, OUT)
        print('built', profile)


if __name__ == '__main__':
    main()
