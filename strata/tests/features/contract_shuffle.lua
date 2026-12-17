-- A shuffle must conserve membership, vary across seeds and reproduce
-- its result after a refused draw, a probe, a fork or a restore.
local C=require("tests.contracts.check")
local game=require("tests.contracts.membership.game")
local orders={}
for seed=1,16 do
    local s,api=game(arg[1],seed)
    local clean=s:fork()
    local saved=clean:save()
    C.command(s,1,"AbortMix",{},"abort")
    s=C.recover(s)
    C.command(s,1,"Mix",{})
    C.unchanged("fork isolation",clean,saved)
    assert(clean:submit(1,"Mix",{}))
    C.unchanged("random stream isolation",s,clean:save())
    local items=s:query_items(1,api.Bay.members.name,{1})
    orders[table.concat(items,",")]=true
    table.sort(items)
    C.list("permutation",items,{3,4,5})
    C.list("other owner",s:query_items(2,api.Bay.members.name,{2}),{6,7,8})
    C.recover(s)
end
C.equal("shuffle diversity",next(orders,next(orders))~=nil,true)
