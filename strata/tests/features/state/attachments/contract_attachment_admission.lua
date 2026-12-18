-- A container's admission follows the values supplied by the attachment.
-- A derived owner is a different participant from the host carrying it.
local check=require("tests.contracts.check")
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local C=require("lua.standard.content")
local E=require("lua.strata")

local function fixture(derived)
    local g=S.Definitions()
    local vehicle=g:concept("Vehicle",{where=function(id) return a.eq(id,a.ref(2)) end})
    local piece=g:concept("Part",{where=function(id) return a.eq(id,a.ref(3)) end})
    local fit=g:relation("Fits",{from=vehicle,to=piece,where=function() return true end})
    local carrier
    if derived then carrier=g:field("carrier","ref",2) end
    local box=g:zone("Bin",{owner=vehicle,accepts=piece,export={add=true},requires={add={
        {"fit",relation=fit,origin=a.arg("owner"),parameter="member",reason="does not fit"},
    }}})
    local link=S.Attachment.define("Mount",{unbound=1,member="item",
        container={zone=box,owner=carrier},attach={public=true}})
    return D.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.command("Place","item:ref host:ref",{link.attach(a.arg("item"),a.arg("host"))}),
    }},g:library(),link)
end

local function requirements(game,derived)
    local ops={}
    for _,row in ipairs(C.describe(game,{semantics=true})) do ops[row.name]=row end
    local part,host=unpack(ops["Mount.attach"].inputs)
    check.list("accepted item",part.concepts,{"Part"})
    check.list("owner requirement",host.concepts,derived and {} or {"Vehicle"})
    check.equal("fit required",#part.relations,1)
    check.equal("original relation",part.relations[1].name,"Fits")
    check.equal("actual origin",part.relations[1].origin,not derived and "host" or nil)
    check.equal("original inputs",ops["Bin.add"].inputs[2].relations[1].origin,"owner")
    return ops["Mount.attach"].allowed
end

local function play(derived)
    local game=fixture(derived)
    local decision=requirements(game,derived)
    local s=E.open(arg[1],game)
    local before=s:save()
    local rejected=s:probe(1,{{query=decision,args={4,2}},{command="Place",args={4,2}}})
    for _,result in ipairs(rejected) do
        check.equal("fit reason",result.reason,"does not fit")
        check.equal("renamed subject",result.parameter,"item")
        check.equal("rejected part",result.effective,4)
    end
    check.unchanged("admission",s,before)
    check.equal("derived eligibility",s:query(1,decision,{3,4}),derived and 1 or 0)
    local host=derived and 4 or 2
    check.command(s,1,"Place",{3,host})
    local copy=check.recover(s)
    check.equal("attached to host",copy:query(1,"Mount.host",{3}),host)
    check.equal("stored by owner",copy:query(1,"Bin.contains",{2,3}),1)
end

play(false)
play(true)
