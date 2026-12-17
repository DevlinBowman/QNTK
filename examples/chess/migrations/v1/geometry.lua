-- Frozen chess-v1 geometry for restoring old checkpoints before conversion.
-- Compile sliding, jumping and attacking patterns once. King safety uses the
-- same attacks as captures, including attacks by pinned pieces.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("migrations.v1.board")
local eq, get, both, either = a.eq, a.get, a.both, a.either
local from, to = a.arg("source"), a.arg("target")
local dx = a.abs(a.sub(get(to,"file"),get(from,"file")))
local dy = a.sub(get(to,"rank"),get(from,"rank"))
local distance = a.max(dx,a.abs(dy))
local kind = get(from,"kind")
local forward = a.sub(3,a.mul(2,get(from,"side")))
local pair = "source:ref target:ref"

local function line(axis, coordinate)
    local start, finish = get(from,coordinate), get(to,coordinate)
    local middle = a.var("middle")
    local value = get(middle,coordinate)
    local between = both(a.lt(a.min(start,finish),value), a.lt(value,a.max(start,finish)))
    local blocked = a.any(a.lookup(axis,get(from,axis)), "middle",
        both(between, a.lt(0,get(middle,"kind"))))
    return a.and_then(eq(get(from,axis),get(to,axis)),a.negate(blocked))
end

local function attacks()
    local straight = either(line("file","rank"),line("rank","file"))
    local diagonal = either(line("rising","rank"),line("falling","rank"))
    return either(
        either(both(eq(kind,B.pawn),both(eq(dx,1),eq(dy,forward))),
            both(eq(kind,B.knight),eq(a.mul(dx,a.abs(dy)),2))),
        either(both(eq(kind,B.king),eq(distance,1)),
            either(a.and_then(either(eq(kind,B.rook),eq(kind,B.queen)),straight),
                a.and_then(either(eq(kind,B.bishop),eq(kind,B.queen)),diagonal))))
end

local side, enemy = a.arg("side"), a.var("enemy")
local king = a.nth(a.lookup_pair("kind",B.king,"side",side),1)
local attacked = a.any(a.lookup("side",a.sub(3,side)),"enemy",a.invoke("Attacks",enemy,to))

return {
    D.query("Attacks",pair,"bool",both(a.negate(eq(from,to)),attacks())),
    D.query("Threatened","side:int target:ref","bool",attacked),
    D.query("InCheck","side:int","bool",a.invoke("Threatened",side,king)),
    D.query("Square","file:int rank:int","ref",
        a.nth(a.lookup_pair("file",a.arg("file"),"rank",a.arg("rank")),1)),
}
