"""Count the application code a chess author maintains and optionally run
the example as an independent project with only the selected SDK launcher."""
import argparse
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHESS = ROOT / "examples" / "chess"
ASSEMBLY = {"main.lua", "game.lua", "match.lua", "paths.lua"}


def report():
    sizes = {}
    for path in CHESS.rglob("*.lua"):
        name = path.relative_to(CHESS).as_posix()
        if not name.startswith("tests/"):
            sizes[name] = len(path.read_text().splitlines())
    assembly = sum(lines for name, lines in sizes.items() if name in ASSEMBLY)
    print("Chess application Lua lines (including comments and blanks)")
    for name, old, current in [
        ("Startup and match", 112, assembly),
        ("Screen", 55, sizes["ui/screen.lua"]),
        ("Total", 1019, sum(sizes.values())),
    ]:
        print(f"{name:20} {old:4} -> {current:4}  ({current-old:+d})", flush=True)


def test_external():
    with tempfile.TemporaryDirectory(prefix="QNTK game ") as folder:
        game = Path(folder)
        shutil.copytree(CHESS / "assets", game / "assets")
        for source in CHESS.rglob("*.lua"):
            destination = game / source.relative_to(CHESS)
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, destination)
        subprocess.run([ROOT / "bin" / "qntk", "test"], cwd=game, check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--test", action="store_true", help="test outside the QNTK checkout")
    report()
    if parser.parse_args().test:
        test_external()
