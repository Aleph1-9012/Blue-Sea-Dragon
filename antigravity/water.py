"""Compose self-contained SVG images for Antigravity's three wallpaper surfaces."""
from PIL import Image

from paint import webp
from panel import jelly_art
from pond import paint_koi
from swim import CLIPS, MOTION, swim

SVG = '<svg xmlns="http://www.w3.org/2000/svg"'
KOI = {"cobalt": "c", "vermilion": "v", "dragon-fruit": "d", "reef": "r"}

# Pausing at the negative phase offsets keeps the animals in different poses.
STILL = """@media (prefers-reduced-motion:reduce){
*{animation-play-state:paused!important}
.ripple{display:none}
}"""
CURRENT = """
.pad { animation: drift 12s ease-in-out infinite alternate }
.petal { animation: drift 8s ease-in-out infinite alternate }
@keyframes drift {from{transform:translate(-2px,2px) rotate(-3deg)}
                    to{transform:translate(4px,-3px) rotate(4deg)}}
.ripple { fill:none;stroke-width:1.25;opacity:0;animation:sip var(--interval) linear var(--delay) infinite }
@keyframes sip {66.666%{r:2px;opacity:0}67.1%{r:12px;opacity:.52}
                68.2%{r:26px;opacity:.23}70.6%{r:46px;opacity:0}}
"""


def logo(root):
    ink = webp(paint_koi(root, "cobalt"), 296, 90, 96)
    return (f'{SVG} width="256" height="256" viewBox="0 0 256 256">'
            '<circle cx="128" cy="128" r="125" fill="#060606"/>'
            f'<image x="12" y="70" width="232" height="139" transform="rotate(-40 128 128)" href="{ink}"/></svg>')


def column(page):
    # The host moves this layer with the prose. Its extra 3rem on either side
    # give the pond room to fade without needing to know either sidebar width.
    return f'''{SVG} width="100%" height="100%">
<style>@media(max-width:830px){{.body{{fill-opacity:.83}}.edge{{stop-opacity:.83}}}}</style>
<defs><linearGradient id="paper">
<stop stop-color="{page}" offset="0" stop-opacity="0"/>
<stop stop-color="{page}" offset=".44" stop-opacity=".18"/>
<stop stop-color="{page}" class="edge" offset="1" stop-opacity=".93"/>
</linearGradient></defs>
<rect width="42" height="100%" fill="url(#paper)"/>
<rect class="body" x="42" width="calc(100% - 84px)" height="100%" fill="{page}" fill-opacity=".93"/>
<svg x="100%" width="42" height="100%" overflow="visible">
<rect width="42" height="100%" transform="scale(-1 1)" fill="url(#paper)"/>
</svg></svg>'''


def library(root, mode):
    def stamp(key, source, pixels, width, height):
        url = webp(source, pixels, 89, 94)
        return (f'<image id="{key}" x="{-width/2:g}" y="{-height/2:g}" '
                f'width="{width}" height="{height}" href="{url}"/>')

    items = [stamp(key, paint_koi(root, name, mode), 416, 220, 132)
             for name, key in KOI.items()]
    for key, name, pixels in (("lily", "pad-lily-big", 156), ("leaf", "pad-mid", 134),
                              ("speckle", "pad-mottled", 106), ("petal", "petal", 52)):
        source = root / "artwork/pond/plants" / f"{name}-{mode}.png"
        with Image.open(source) as image:
            items.append(stamp(key, source, pixels, 100, round(100 * image.height / image.width)))
    return f"<defs>{CLIPS}{''.join(items)}</defs>"


def cluster(*marks):
    result = []
    for name, x, y, rotation, size in marks:
        kind = "petal" if name == "petal" else "pad"
        result.append(f'<g transform="translate({x} {y}) rotate({rotation}) scale({size/100:g})">'
                      f'<g class="{kind}" style="animation-delay:-{(x+y)%19}s">'
                      f'<use href="#{name}"/></g></g>')
    return "".join(result)


def bank(content, side, y, width, height, view):
    # The outer image has no intrinsic aspect ratio. Fit each bank separately
    # so object-cover cannot cut off the pond or stretch fish in a narrow pane.
    right = side == "right"
    if right:
        content = f'<g transform="scale(-1 1)">{content}</g>'
    return (f'<svg x="{100 if right else 0}%" y="{y}%" width="{width}" height="{height}" '
            f'viewBox="{view}" overflow="visible" preserveAspectRatio="xMinYMin meet">{content}</svg>')


def frame(root, mode):
    """Use the original sidebar tile at its natural pitch along both pane boundaries."""
    art = root / "artwork/sidebar"
    line = webp(art / "marks/water.png", 20, 94, 100)
    rim = webp(art / "rims/386.png", 453, 94, 100)
    fans = []
    for i, (name, size) in enumerate([("fan1-open", 56), ("fan2", 49), ("fan4", 40)]):
        source = webp(art / "activity" / mode / f"{name}.png", 130, 94, 100)
        fans.append(f'<image x="{8 - size * .22:g}" y="{i * 43}" '
                    f'width="{size}" height="{size * 84/130:g}" href="{source}"/>')

    # Only straight strokes tile. Maintain the two hand-painted bends on resize.
    return f'''<defs>
<pattern id="line" width="16" height="120" patternUnits="userSpaceOnUse">
<image width="16" height="120" href="{line}"/></pattern>
<linearGradient id="tip"><stop offset="0" stop-color="white"/>
<stop offset=".58" stop-color="white"/><stop offset="1" stop-color="white" stop-opacity="0"/></linearGradient>
<mask id="taper"><rect width="352" height="24" fill="url(#tip)"/></mask>
<g id="rim" mask="url(#taper)"><image transform="translate(364 0) scale(-1 1)"
width="362.4" height="21.6" href="{rim}"/></g></defs>
<g opacity=".85">
<rect width="16" y="17" height="100%" fill="url(#line)"/>
<use href="#rim"/>
<svg x="100%" width="16" height="100%" overflow="visible">
<g transform="scale(-1 1)"><use href="#rim"/>
<rect width="16" y="17" height="100%" fill="url(#line)"/></g></svg>
<svg y="24%" width="65" height="128" overflow="visible">{"".join(fans)}</svg></g>'''


def home(root, mode):
    # The app masks the bottom of Home. Anchor the second pair to the pane's
    # height so they can pass the greeting on either side even on tall screens.
    upper = "min(46%,770px)"
    lower = "min(33%,475px)"
    cobalt = swim(KOI["cobalt"], "cobalt-wide", 210, (370, 171), -10, 3.35)
    cobalt += cluster(("speckle", 93, 196, 300, 73), ("leaf", 210, 72, 193, 85),
                      ("lily", 119, 109, 20, 148), ("petal", 193, 258, 31, 29),
                      ("petal", 430, 147, 241, 21))
    red = swim(KOI["vermilion"], "vermilion-wide", 193, (371, 203), -130, 6.25)
    red += cluster(("speckle", 457, 99, 204, 61), ("lily", 371, 65, 58, 107),
                   ("petal", 90, 216, 106, 28), ("petal", 351, 268, 55, 24))

    dragon = swim(KOI["dragon-fruit"], "dragon-fruit", 196, (268, 184), -60, .65)
    dragon += cluster(("speckle", 96, 188, 34, 85), ("leaf", 154, 282, 134, 123),
                      ("lily", 248, 324, 239, 111), ("petal", 286, 115, 66, 26))
    reef = swim(KOI["reef"], "reef", 175, (274, 194), -45, .81)
    reef += cluster(("speckle", 238, 202, 32, 83), ("leaf", 106, 239, 311, 139),
                    ("lily", 203, 314, 157, 97), ("petal", 96, 108, 48, 28))

    # Compensate for the host's fade only on the lower, darker pair.
    exposure = "brightness(1.45)" if mode == "dark" else "saturate(1.25) brightness(.82)"
    return (bank(cobalt, "left", 5, upper, "32%", "0 0 730 342")
            + bank(red, "right", 6, upper, "32%", "0 0 730 342")
            + bank(crab(root), "right", 10, "min(17%,255px)", "12%", "0 0 300 138")
            + bank(jelly(root, mode), "right", 39, "min(22%,325px)", "17%", "0 0 400 208")
            + f'<g style="filter:{exposure}">'
            + bank(dragon, "left", 37, lower, "33%", "0 0 485 374")
            + bank(reef, "right", 43, lower, "28%", "0 0 485 374") + "</g>")


def jelly(root, mode):
    art = jelly_art(root, mode, arms=(220, 88, 94), crown=(245, 90, 96), still="")
    return f'<g transform="translate(178 -26) scale(1.22)">{art}</g>'


def crab(root):
    art = root / "artwork/panel"
    wood = webp(art / "colony/wood.png", 520, 85, 95)
    shell = webp(art / "crab/resting.png", 330, 91, 95)
    joint = webp(art / "colony/holdfast.png", 86, 90, 98)
    stem = webp(art / "colony/tentacle.png", 90, 90, 98)
    return (f'<image x="-19" y="16" width="304" height="29" href="{wood}"/>'
            f'<image x="72" y="-54" width="158" height="94" href="{shell}"/>'
            f'<image x="211" y="35" width="36" height="17" href="{joint}"/>'
            f'<image x="207" y="47" width="33" height="49" href="{stem}"/>')


def chat(root, mode):
    width = "clamp(202px,calc(50% - 345px),400px)"

    def corner(content, side, top):
        if not top:
            content = f'<g transform="translate(0 -374)">{content}</g>'
        return bank(content, side, 0 if top else 100, width, "39%", "0 0 400 374")

    nw = swim(KOI["cobalt"], "cobalt", 180, (264, 223), 0, 3.28)
    nw += cluster(("speckle", 169, 62, 200, 68), ("speckle", 82, 184, 300, 76),
                  ("lily", 95, 104, 20, 124), ("petal", 182, 203, 32, 26))
    ne = swim(KOI["reef"], "reef", 152, (240, 212), -45, 5.2)
    ne += cluster(("speckle", 155, 200, 170, 62), ("lily", 98, 139, 80, 96),
                  ("petal", 194, 131, 127, 23))
    sw = swim(KOI["dragon-fruit"], "dragon-fruit", 178, (245, 160), -60, 8.97)
    sw += cluster(("speckle", 62, 146, 40, 63), ("leaf", 108, 207, 120, 98),
                  ("lily", 172, 274, 250, 96), ("petal", 100, 70, 219, 27),
                  ("petal", 266, 228, 113, 19))
    se = swim(KOI["vermilion"], "vermilion", 171, (240, 153), -135, 7.27)
    se += cluster(("speckle", 59, 141, 196, 71), ("leaf", 192, 183, 30, 96),
                  ("speckle", 139, 317, 100, 62), ("leaf", 109, 247, 330, 122))
    return (corner(nw, "left", True) + corner(ne, "right", True)
            + corner(sw, "left", False) + corner(se, "right", False)
            + bank(crab(root), "left", 50, width, "22%", "0 0 400 208")
            + bank(jelly(root, mode), "right", 50, width, "22%", "0 0 400 208"))


def pond_scene(root, mode, surface):
    scene = home(root, mode) if surface == "home" else chat(root, mode)
    return (f'{SVG} width="100%" height="100%">\n{library(root, mode)}\n'
            f'<style>{MOTION}{CURRENT}{STILL}</style>\n{scene}\n{frame(root, mode)}\n</svg>')
