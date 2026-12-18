# Exercise the installed command from an external game without opening a window.
# A private command path ensures only the stand-in can answer to "love".
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def check(directory, library):
    game = directory / "another game"
    game.mkdir()
    (game / "main.lua").touch()
    (directory / "qntk").symlink_to(ROOT / "bin/qntk")
    for tool in ("realpath", "dirname", "uname", "cat"):
        (directory / tool).symlink_to(shutil.which(tool))
    stub = directory / "love"
    stub.write_text("""#!/bin/sh
# Report exactly what the launcher passes to the game.
set -eu
[ "$#" -eq 1 ]
[ "${SDL_MOUSE_FOCUS_CLICKTHROUGH:-0}" = "$EXPECTED_CLICK" ]
printf '%s\\n' "$PWD" "$1" "$QNTK_STRATA" "$LUA_PATH"
""")
    stub.chmod(0o700)
    env = {"PATH": str(directory), "QNTK_BUILD_DIR": str(library.parent)}

    def run(cwd, *args):
        return subprocess.run(["qntk", *args], cwd=cwd, env=env, capture_output=True,
                              text=True, timeout=10)

    def verify(cwd, *args, dev=False):
        env["EXPECTED_CLICK"] = "1" if dev else "0"
        result = run(cwd, *args)
        assert result.returncode == 0, result.stderr
        here, target, native, paths = result.stdout.splitlines()
        assert Path(here) == Path(target) == game
        assert Path(native) == library
        assert (str(ROOT / "inspector/launch/?.lua") in paths) == dev
        search = paths.split(";")
        assert search.index(str(ROOT / "qntk/?.lua")) < search.index(str(ROOT / "?.lua"))

    verify(game, ".")
    verify(directory, game.name)
    verify(game, "run")
    verify(directory, "run", game.name)
    if sys.platform == "darwin":
        verify(game, "dev", ".", dev=True)
    assert "Missing main.lua" in run(directory, ".").stderr
    assert run(game, ".", "unexpected").returncode == 2


with tempfile.TemporaryDirectory() as temp:
    check(Path(temp).resolve(), Path(sys.argv[1]).resolve())
print("Launcher passed: installed link, current directory, external game and explicit modes")
