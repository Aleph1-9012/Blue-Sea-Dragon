"""Run the Luau smoke tests on a disposable copy of the installed Zeron UI."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ui", type=Path, default=Path.home() / ".zeron/app/current/ui")
    parser.add_argument("--zgx", default="zgx")
    args = parser.parse_args()

    with TemporaryDirectory(prefix="blue-sea-dragon-") as directory:
        ui = Path(directory) / "ui"
        shutil.copytree(args.ui, ui, ignore=shutil.ignore_patterns("*.test.luau"))
        for folder in ("ds", "screens", "assets"):
            shutil.copytree(ROOT / folder, ui / folder, dirs_exist_ok=True,
                            ignore=shutil.ignore_patterns(".*"))
        (ui / "tests").mkdir(exist_ok=True)
        shutil.copy2(ROOT / "tests/zeron.test.luau", ui / "tests")
        shutil.copy2(ROOT / "tests/sol_fixture.luau", ui)
        env = dict(os.environ, HOME=directory, XDG_CONFIG_HOME=directory, XDG_DATA_HOME=directory)
        subprocess.run([args.zgx, "test", ui], env=env, check=True)


if __name__ == "__main__":
    main()
