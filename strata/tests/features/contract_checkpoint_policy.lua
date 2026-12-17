-- An automatic game can read an older all-handle checkpoint. An explicit
-- lifetime or a different field default must still protect the catalog boundary.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local function game(policy,n)
    return require("lua.strata").open(arg[1],{
        history={mode="replay",collections=policy},entities={{id=1}},
        fields={{"score","int",n or 0}},definitions={
            D.command("Play","",{a.discard(a.list(a.ref(1))),a.set(a.ref(1),"score",5)}),
        },
    })
end
local legacy,automatic,explicit=game("all"),game(),game("published")
local original=automatic:save()
local probe=automatic:fork()
C.command(probe,1,"Play",{})
C.equal("automatic expiration",probe:storage().expired,1)
C.rejects("expired collection handle",probe.items,probe,1)
C.command(legacy,1,"Play",{})
local bytes=legacy:save()
local resumed=automatic:restore(bytes)
C.unchanged("old lifetime retained",resumed,bytes)
C.rejects("catalog mismatch",resumed.restore,resumed,original)
C.unchanged("base policy retained",automatic,original)
C.rejects("catalog mismatch",explicit.restore,explicit,bytes)
C.rejects("catalog mismatch",automatic.restore,automatic,game("all",3):save())
C.command(resumed,1,"Play",{})
C.command(legacy,1,"Play",{})
C.unchanged("lifetime after next input",resumed,legacy:save())
C.list("old slot after migration",resumed:items(1),{1})
C.list("new slot under old policy",resumed:items(2),{1})
C.recover(resumed)
C.command(automatic,1,"Play",{})
C.command(explicit,1,"Play",{})
C.unchanged("automatic remains published",automatic,explicit:save())
