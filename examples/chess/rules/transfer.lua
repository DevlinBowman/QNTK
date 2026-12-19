-- Capture releases the displaced member before Strata checks entry.
-- Every relocation, including the rook in castling, uses the same grid action.
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local Grid,Occupant = Chess.grid,Chess.Occupant
local source,target,square = Grid.source,Grid.target,a.arg("square")

local move = Std.Move(Grid.zone,"Relocate",{
    public=false,
    write={a.set(a.arg("unit"),Occupant.virgin,false)},
})
local remove = Std.LeaveGrid(Grid.zone,"RemoveFromBoard",{public=false})
local transfer = Std.Procedure(Chess.Transfer,"source:ref target:ref square:ref step:event",{
    a.when(Occupant.occupied(square),{
        remove.invoke(Occupant.at(square)),
    }),
    move.to(Occupant.at(source),target),
})
local relocate = Std.Invoker(transfer)
local library = Std.Compose(move,remove,{definitions={transfer},rules={Chess.Capture}})
library.relocate = relocate
library.land = relocate(source,target,a.var("square"),a.var("step"))
return library
