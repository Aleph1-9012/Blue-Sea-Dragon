"""Build a portable frontend from a supported, unmodified T3 desktop client."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]


def piece_table(manifest):
    pieces = {}
    for name, fields in re.findall(r"^\s*(\w+) = \{ (w = .*) \},", manifest, re.M):
        props = {}
        for key, value in re.findall(r"(\w+) = (\{[^}]+\}|[\d.]+)", fields):
            props[key] = json.loads(value.replace("{", "[").replace("}", "]"))
        pieces[name] = props
    if len(pieces) != 8:
        raise ValueError("Unexpected pond atlas")
    return "export const pieces = " + json.dumps(pieces, indent=2) + ";\n"


def lossless(source, dest):
    # Transparent RGB still contributes to bilinear sampling at the fin edges.
    pixels = subprocess.check_output([
        "magick", *source, "-depth", "8", "-strip", "-define", "webp:exact=true",
        "-define", "webp:lossless=true", "-define", "webp:method=4", "-write", dest, "RGBA:-",
    ])
    if subprocess.check_output(["magick", dest, "-depth", "8", "RGBA:-"]) != pixels:
        raise ValueError(f"WebP changed pixel data in {dest.name}")


def texture_files(out):
    for source, name in (("swimmer_grids/painted", "atlas"),
                         ("swimmer_grids/pond", "pond"),
                         ("harness_paint/panel_jelly", "jelly")):
        text = (REPO / "ds/blue_dragon" / (source + ".luau")).read_text(encoding="utf-8")
        if name == "pond":
            (out / "pieces.mjs").write_text(piece_table(text), encoding="utf-8")
        for role, path, alpha in re.findall(
            r'(\w+) = \{ path = "([^"]+)", width = \d+, height = \d+(?:, alpha = "([^"]+)")? \}', text
        ):
            if role == "encoded":
                lossless([REPO / path, "(", REPO / alpha, "-channel", "R", "-separate", ")",
                          "-alpha", "off", "-compose", "CopyOpacity", "-composite"], out / (name + ".webp"))
            else:
                key = "swim" if role == "poses" else role
                shutil.copyfile(REPO / path, out / (key + ".webp"))
    for texture in ("atlas.webp", "pond.webp", "jelly.webp", "swim.webp", "fins.webp", "wash.webp"):
        if not (out / texture).is_file():
            raise ValueError("Missing shader texture " + texture)


def stylesheet(dist, out):
    # The stock client scopes its colour aliases to imported theme IDs. Use
    # the same aliases for a fresh install, without changing saved preferences.
    theme = json.loads((REPO / "t3/blue-sea-dragon.json").read_text(encoding="utf-8"))
    aliases = None
    for file in (dist / "assets").glob("*.css"):
        match = re.search(r'html\[data-theme-id\]:not\(\[data-theme-id=""\]\)\{(--background:var\(--app-theme-canvas\)[^}]+)\}', file.read_text(encoding="utf-8"))
        if match:
            aliases = match[1]
            break
    if not aliases:
        raise ValueError("No T3 colour aliases found")
    variables = {}
    for key, dark in theme["colors"].items():
        light = theme["variants"]["light"][key]
        role = re.sub(r"[A-Z]", lambda m: "-" + m[0].lower(), key)
        if key == "terminalSelection":
            role = "terminal-selection-background"
        variables["--app-theme-" + role] = f"light-dark({light}, {dark})"
    missing = set(re.findall(r"var\((--app-theme-[\w-]+)", aliases)) - variables.keys()
    if missing:
        raise ValueError(f"Missing T3 colour roles: {sorted(missing)}")
    fallback = theme["css"][theme["css"].index(":root{--bsd-jelly:"):]
    (out / "fallback.css").write_text(fallback.replace(":root{", ":root:not([data-theme-id]){"), encoding="utf-8")
    style = [":root:not([data-theme-id]) {",
             *(f"  {name}: {value};" for name, value in variables.items()), aliases, "}"]

    def local_asset(match):
        path = Path(match[1]).with_suffix(".webp")
        dst = out / path
        dst.parent.mkdir(parents=True, exist_ok=True)
        lossless([REPO / match[1]], dst)
        return f'url("./{path.as_posix()}")'

    style.append('@scope (:root:not([data-theme-id]), :root[data-theme-id="blue-sea-dragon"]) {')
    for module in ("workspace", "sidebar", "panel"):
        source = (REPO / "t3" / (module + ".css")).read_text(encoding="utf-8")
        if module == "workspace":
            source = source.replace(":root {", ":root:not([data-theme-id]) {", 1)
        source = source.replace(":root", ":scope")
        style.append(re.sub(r"url\('((?:artwork|t3)/[\w./-]+\.png)#width=[^']+'\)", local_asset, source))
    style.append((HERE / "live.css").read_text(encoding="utf-8"))
    style.append("}")
    (out / "live.css").write_text("\n".join(style), encoding="utf-8")


def assemble(app, dist):
    version = subprocess.check_output(
        [app, HERE / "export.cjs", dist],
        env={**os.environ, "ELECTRON_RUN_AS_NODE": "1"}, encoding="utf-8",
    ).strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("Could not verify the T3 web client")
    out = dist / "blue-sea-dragon"
    out.mkdir()
    texture_files(out)
    for module in ("main", "live", "render", "pond", "koi", "jelly", "divider"):
        shutil.copyfile(HERE / f"{module}.mjs", out / f"{module}.mjs")
    stylesheet(dist, out)
    shutil.copyfile(REPO / "LICENSE", dist / "LICENSE-Blue-Sea-Dragon.txt")
    shutil.copyfile(HERE / "LICENSE-T3.txt", dist / "LICENSE-T3.txt")
    guide = (HERE / "INSTALL.txt").read_text(encoding="utf-8")
    (dist / "INSTALL.txt").write_text(guide.replace("{version}", version), encoding="utf-8")
    return version


def compact_archive(dist, archive):
    """Only ship setup and the theme. Electron supplies the versioned T3 files."""
    def add(name, data, executable=False):
        entry = ZipInfo("Blue Sea Dragon Setup/" + name)
        entry.create_system = 3
        entry.external_attr = (0o100755 if executable else 0o100644) << 16
        bundle.writestr(entry, data, compress_type=ZIP_DEFLATED, compresslevel=9)

    setup = HERE / "setup"
    with ZipFile(archive, "w") as bundle:
        unix = (setup / "install.sh").read_bytes().replace(b"\r\n", b"\n")
        windows = (setup / "install.cmd").read_bytes().replace(b"\r\n", b"\n")
        add("Start here.txt", (setup / "start.txt").read_bytes())
        add("Linux.sh", unix, executable=True)
        add("Mac.command", unix, executable=True)
        add("Windows.cmd", windows.replace(b"\n", b"\r\n"))
        add("data/setup.cjs", (setup / "setup.cjs").read_bytes())
        add("data/export.cjs", (HERE / "export.cjs").read_bytes())
        add("data/INSTALL.txt", (HERE / "INSTALL.txt").read_bytes())
        for name in ("LICENSE-Blue-Sea-Dragon.txt", "LICENSE-T3.txt"):
            add("data/" + name, (dist / name).read_bytes())
        checksums = []
        for path in sorted((dist / "blue-sea-dragon").rglob("*")):
            if path.is_file():
                name = path.relative_to(dist).as_posix()
                data = path.read_bytes()
                add("data/" + name, data)
                checksums.append(f"{sha256(data).hexdigest()}  {name}\n")
        add("data/theme.sha256", "".join(sorted(checksums)).encode())


def build():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path, help="New folder for the static frontend")
    parser.add_argument("--app", type=Path, default=Path.home() / ".local/opt/t3code/t3code")
    parser.add_argument("--archive", action="store_true", help="Also create a portable ZIP beside the folder")
    parser.add_argument("--compact", action="store_true", help="Also create a small offline setup ZIP")
    args = parser.parse_args()
    dist = args.destination.resolve()
    archive = dist.with_name(dist.name + ".zip")
    compact = dist.with_name(dist.name + "-Setup.zip")
    if dist.exists() or (args.archive and archive.exists()) or (args.compact and compact.exists()):
        parser.error("Choose an unused destination to keep existing builds intact")

    dist.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=dist.parent) as temp:
        staging = Path(temp) / "client"
        staging.mkdir()
        version = assemble(args.app, staging)
        if args.compact:
            installer = Path(temp) / "setup.zip"
            compact_archive(staging, installer)
            installer.rename(compact)
            print(f"Compact setup at {compact} ({compact.stat().st_size:,} bytes)")
        if args.archive:
            package = Path(temp) / "frontend.zip"
            with ZipFile(package, "w", ZIP_DEFLATED) as bundle:
                for path in sorted(staging.rglob("*")):
                    if path.is_file():
                        bundle.write(path, path.relative_to(staging))
            package.rename(archive)
        staging.rename(dist)
    print(f"Blue Sea Dragon for T3 {version} at {dist}")


if __name__ == "__main__":
    build()
