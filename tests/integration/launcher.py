# Exercise the installed command from an external game without opening a window.
# A private command path ensures only the stand-in can answer to "love".
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def check_imports(game, run):
    source = """-- Import each library directly in a game with no SDK setup.
assert(require("helper") == "local module")
local Forma = require("forma")
local Porta = require("porta")
local Memoria = require("memoria")
assert(not package.loaded["qntk"] and not package.loaded["lua.strata"])

local Strata = require("strata")
local Q = require("qntk")
assert(Q.strata == Strata and Q.Std == Strata.Std)
assert(Q.forma == Forma and Q.porta == Porta and Q.memoria == Memoria)
local valid, issues = Q.check(function()
    return {entities = {{id = 1}}, definitions = {}}
end)
assert(valid, issues[1] and issues[1].message)
"""
    (game / "helper.lua").write_text('-- Identify the game directory.\nreturn "local module"\n')
    (game / "main.lua").write_text(source)
    (game / "tests").mkdir()
    (game / "tests/run.lua").write_text(source)

    for cwd, arg in [(game, "main.lua"), (game.parent, "another game/main.lua"), (game, "test")]:
        result = run(cwd, arg)
        assert result.returncode == 0, result.stderr
        assert result.stdout == "", "terminal entry reached LÖVE"

    (game / "failure.lua").write_text("-- Preserve the script's exit code.\nos.exit(7)\n")
    assert run(game, "failure.lua").returncode == 7
    assert "Missing absent.lua" in run(game, "absent.lua").stderr


def check(directory, library):
    game = directory / "another game"
    game.mkdir()
    (directory / "qntk").symlink_to(ROOT / "bin/qntk")
    for tool in ("realpath", "dirname", "uname", "cat", "grep", "luajit"):
        (directory / tool).symlink_to(shutil.which(tool))
    install_love_stub(directory)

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

    check_imports(game, run)
    verify(game, ".")
    verify(directory, game.name)
    verify(game, "run")
    verify(directory, "run", game.name)
    if sys.platform == "darwin":
        verify(game, "dev", ".", dev=True)
    assert "Missing main.lua" in run(directory, ".").stderr
    assert run(game, ".", "unexpected").returncode == 2


def install_love_stub(directory):
    stub = directory / "love"
    stub.write_text("""#!/bin/sh
# Execute the ordinary module imports with no script argument or graphics.
set -eu
[ "$#" -eq 1 ]
[ "${SDL_MOUSE_FOCUS_CLICKTHROUGH:-0}" = "$EXPECTED_CLICK" ]
if [ "$EXPECTED_CLICK" = 0 ]; then
    luajit -e 'arg = {}' -e 'assert(loadfile("main.lua"))("main")'
fi
printf '%s\\n' "$PWD" "$1" "$QNTK_STRATA" "$LUA_PATH"
""")
    stub.chmod(0o700)


with tempfile.TemporaryDirectory() as temp:
    check(Path(temp).resolve(), Path(sys.argv[1]).resolve())
print("Launcher passed: external games, direct imports, native checks and terminal scripts")
