-- Test the indexed search independently of chess. Include both senses
-- of a footprint, overlapping axes and a moving member sharing a coordinate.
local Strata = require("strata")
local S = Strata.Std
local grid = S.Grid {name="Rack",width=4,height=3,cell="Bin",member="Parcel"}
local entries = {}
grid:populate(entries)
local zone = grid.zone
entries[13] = {id=13,[zone.field.name]=true,[grid.x]=2,[grid.y]=2}
local session = Strata.open(arg[1],S.Compose({entities=entries},grid))
local step = S.Offsets "Pick" {{1,0},{0,1}}
local function cells(source,patterns,sign)
    return table.concat(grid:candidateCells(session,source,patterns,sign),",")
end
assert(cells(6,{step},1)=="7,10")
assert(cells(6,{step},-1)=="2,5")
assert(cells(1,{step},-1)=="")
assert(cells(6,{grid.orthogonal,step})=="2,5,6,7,8,10")
assert(cells(6,{grid.diagonal})=="1,3,6,9,11")
assert(not pcall(cells,13,{step}))
assert(not pcall(cells,1,{step},0))
