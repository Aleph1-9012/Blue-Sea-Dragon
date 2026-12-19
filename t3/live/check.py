"""Run the numerical tests with the same generated atlas metadata as the app."""
from tempfile import TemporaryDirectory
from pathlib import Path
import shutil
import subprocess

from build import HERE, REPO, piece_table


def check():
    atlas = REPO / "ds/blue_dragon/swimmer_grids/pond.luau"
    with TemporaryDirectory() as temp:
        dest = Path(temp)
        (dest / "pieces.mjs").write_text(piece_table(atlas.read_text(encoding="utf-8")), encoding="utf-8")
        for module in (HERE / "koi.mjs", HERE / "pond.mjs", HERE / "divider.mjs", *HERE.glob("*.test.mjs")):
            shutil.copyfile(module, dest / module.name)
        subprocess.run(["node", "--test", *sorted(dest.glob("*.test.mjs"))], check=True)


if __name__ == "__main__":
    check()
