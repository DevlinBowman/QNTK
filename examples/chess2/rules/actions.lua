-- The two kinds of capture differ only in which square is attacked.
-- King and rook use the same relocation and lose the same movement right.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.reach")
local a = S.Author
local unit = a.arg("unit")

local relocate = S.Move(C.Relocate.board, C.Relocate, {
    public = false, write = {a.set(unit, C.unmoved, false)},
})
local capture = S.LeaveGrid(C.Capture.board, C.Capture, {public = false})
local attack = S.Procedure(C.Attack, "target:ref", {
    capture.invoke(B.occupant(B.to)),
})
local enPassant = S.Procedure(C.EnPassant, B.pair, {
    a.invoke(C.Attack, B.square(B.targetFile, B.rank)),
})
local double = S.Procedure(C.DoubleAdvance, "source:ref", {
    a.set(B.state, C.EnPassant.reply, B.square(B.file, a.add(B.rank, B.forward))),
})

local choice = a.arg("promotion")
local promote = S.Procedure(C.Promotion, "unit:ref promotion:int", {
    a.guard(C.PromotionOptions:test(choice), "choose a promotion"),
    a.set(unit, C.kind, choice),
})

local castle = require("rules.castle")
return S.Compose(relocate, capture, {
    definitions = {attack, double, enPassant, castle, promote},
})
