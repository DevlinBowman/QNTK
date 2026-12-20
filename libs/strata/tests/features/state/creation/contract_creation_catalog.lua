-- A hidden model swap must not renumber another instance, its members,
-- or the first runtime creation. Exercise the resulting native membership index.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local Session=require("lua.strata")

local field=S.Symbols.define("Field","vehicle",{type="ref"})
local invalid=S.Symbols.define("Field","rank",{type="int"})
C.rejects("reference field",S.Creation.catalog,{memberOf=invalid})

local plain = S.Creation.catalog {}
C.rejects("membership field", plain.define, plain, "kit", {}, {{power = 3}})
plain:define("unit", {}, {})
plain:instance("unit")
C.equal("no child slots reserved", #plain:finish(), 1)

local function build(hidden)
    local catalog=S.Creation.catalog{memberOf=field,entities={{id=1},{id=2}}}
    local parts={{power=7},{power=3}}
    catalog:define("empty",{}, {})
    catalog:define("single",{},{{power=1}})
    local index=catalog:define("pair",{size=2},parts)
    parts[1].power=0
    C.rejects("duplicate model",catalog.define,catalog,"pair",{}, {})
    C.rejects("unknown model",catalog.instance,catalog,"missing")
    C.rejects("membership identities",catalog.define,catalog,"bad",{},{{vehicle=1}})
    catalog:instance(hidden,2)
    C.rejects("duplicate instance",catalog.instance,catalog,"empty",2)
    local first,model,key=catalog:instance("pair")
    assert(key==index and model.size==2)
    local second=catalog:instance("pair")
    local marker=catalog:add()
    local rows=catalog:finish()
    C.rejects("already compiled",catalog.add,catalog)
    C.rejects("already compiled",catalog.instance,catalog,"pair")
    C.rejects("already compiled",catalog.finish,catalog)
    local game=Session.open(arg[1],{
        entities=rows,fields={{"vehicle","ref",1},{"power","int",0}},
        definitions={
            D.query("Parts","unit:ref","list",a.lookup("vehicle",a.arg("unit"))),
            D.command("Spend","part:ref",{a.set(a.arg("part"),"power",0)}),
            D.command("New","",{},"ref",a.create()),
        },
    })
    return game,first.id,second.id,marker
end

local function check(hidden,count)
    local game,first,second,marker=build(hidden)
    local function parts(unit) return game:query_items(1,"Parts",{unit}) end
    C.equal("hidden count",#parts(2),count)
    local left,right=parts(first),parts(second)
    assert(#left==2 and #right==2 and left[1]~=right[1])
    assert(game:get(left[1],"power")==7 and game:get(left[2],"power")==3)
    assert(game:submit(1,"Spend",{left[1]}))
    assert(game:get(left[1],"power")==0 and game:get(right[1],"power")==7)
    local nextId=assert(game:submit(1,"New",{}))
    C.recover(game)
    return {first,second,marker,left[1],left[2],right[1],right[2],nextId}
end

local baseline=check("empty",0)
C.list("one hidden member",check("single",1),baseline)
C.list("two hidden members",check("pair",2),baseline)
