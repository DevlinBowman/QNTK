"""Verify hover, completion resolution and type navigation through public Strata entry points."""
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory
import time

from protocol import session

STRATA = Path(__file__).resolve().parents[2]
SOURCE = """-- Exercise catalog assignments and a second grid without loading a game.
local S = require("strata").Std
local C = S.Catalog()
local grid = S.Grid {name="Board", width=8, height=8, cell="Square", member="Unit"}
local D = S.Definitions()
local Enemy = D:concept("Enemy", {where = function() return true end})
local enemies = S.Filter(Enemy)
local Attack = S.Symbol("Fact", "Attack", {subject = "source"})
local Turn = S.Period("BeginTurn", "EndTurn")
local attacked = S.Did(Attack, Turn.this)
local didAttack = S.Did(Enemy, Attack, Turn.this)
C.grid, C.Board, C.Square = grid, grid.zone, grid.zone.cell
C.Occupancy, C.Obstruction = C.Board.occupants, C.Board.blockers
C.Player, C.players = D:participants("Player", {seats={1,2}})
C.Turn = D:field("Turn", "ref", 1)
C.count = D:field("count", "int", 0)
C.ready = D:field("ready", "bool", false)
C.Move = S.Symbol("Action", "Move", {board=C.Board})
local T = require("lua.standard")
local geometry = T.Grid("Empty", {width=4, height=3})
local tiles = T.Space.Grid {name="Map", width=3, height=4, cell="Tile", member="Marker"}
return { geometry, C.Square, C.Board.cell, C.players.next, C.Turn, tiles.zone.cell,
         T.Author.get, T.Space.movement.move, T.Authoring.Definitions }
"""


def fixture(root, checkout):
    if checkout:
        sdk = STRATA.parents[1]
        shutil.copyfile(sdk / "qntk.lua", root / "qntk.lua")
        (root / "qntk").mkdir()
        shutil.copyfile(sdk / "qntk/qntk.lua", root / "qntk/qntk.lua")
        shutil.copyfile(sdk / "strata.lua", root / "strata.lua")
        target = root / "libs/strata"
        target.mkdir(parents=True)
    else:
        target = root
    for folder in ("lua", "editor"):
        for path in (STRATA / folder).rglob("*.lua"):
            dest = target / path.relative_to(STRATA)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, dest)
    shutil.copyfile(STRATA / "strata.lua", target / "strata.lua")
    if checkout:
        return SOURCE.replace('require("lua.standard")', 'require("qntk").Std')
    return SOURCE


def check(client, file, source):
    document = dict(uri=file.as_uri())
    client.send("textDocument/didOpen", dict(textDocument=dict(**document, languageId="lua", version=1, text=source)))

    def at(word, back=1):
        text = source[:source.rindex(word) + len(word) - back]
        return dict(textDocument=document, position=dict(line=text.count("\n"), character=len(text.split("\n")[-1])))

    deadline = time.monotonic() + 12
    while time.monotonic() < deadline:
        if "StrataCellConcept" in str(client.request("textDocument/hover", at("C.Square"))):
            break
        time.sleep(0.2)
    for word, expected in {"enemies": "StrataExpression", "attacked": "StrataFilterCondition",
                           "didAttack": "StrataExpression", "geometry": "StrataGeometry", "C.Square": "StrataCellConcept",
                           "tiles.zone.cell": "StrataCellConcept",
                           "C.players.next": "StrataQuery", "T.Author.get": "StrataExpression",
                           "T.Space.movement.move": "StrataMove", "T.Authoring.Definitions": "StrataDefinitions"}.items():
        result = client.request("textDocument/hover", at(word))
        assert expected in str(result), (word, result)
    target = client.request("textDocument/typeDefinition", at("C.Square"))
    assert "editor/space/zone.lua" in str(target), target
    expected = {"Square": "StrataCellConcept", "Board": "StrataGridZone", "Turn": "StrataRefField",
                "count": "StrataIntField", "ready": "StrataBoolField", "Move": "StrataActionSymbol",
                "Player": "StrataParticipant", "players": "StrataRoster",
                "Occupancy": "StrataOccupantsQuery", "Obstruction": "StrataBlockersQuery"}
    result = client.request("textDocument/completion", at("C.Square", len("Square")))
    for item in result["items"]:
        name = item["label"]
        if name in expected:
            resolved = client.request("completionItem/resolve", item) if "data" in item else item
            assert expected.pop(name) in str(resolved.get("documentation")), resolved
            if name == "Square":
                assert "Std.At" in str(resolved["documentation"]), resolved
    assert not expected, expected


def run(binary, checkout):
    with TemporaryDirectory() as directory:
        root = Path(directory).resolve() / "project"
        root.mkdir()
        source = fixture(root, checkout)
        file = root / "example.lua"
        file.write_text(source)
        with session(binary, root) as client:
            check(client, file, source)
    print("QNTK" if checkout else "Standalone Strata", "LuaLS checks passed")


if __name__ == "__main__":
    program = sys.argv[1] if len(sys.argv) > 1 else "lua-language-server"
    run(program, False)
    if (STRATA.parents[1] / "qntk/qntk.lua").is_file():
        run(program, True)
