-- An independent pricing rule selects the first live quote per vendor.
-- Evidence, reclassification and rollback must follow that same selection.
local a=require("lua.author")
local D=require("lua.standard.definition")
local M=require("lua.standard.modifiers")
local S=require("lua.strata")
local offers=a.list(a.ref(4),a.ref(3),a.ref(2),a.ref(4))
local function pool() return a.filter(offers,"offer",a.get(a.var("offer"),"available")) end
local function quote(key)
    return M.define("Discount",{target=a.actor(),base=0,layers={{
        bindings=pool,distinctBy=key,operation="add",
        value=function(item) return a.get(item,"rate") end,
    }}})
end
local setup={
    fields={{"vendor","int",0},{"available","bool",true},{"rate","int",0},{"terms","list",0}},
    entities={{id=1},{id=2,vendor=6,rate=3},{id=3,rate=2},{id=4,vendor=6,rate=1}},
    definitions={
        D.command("Close","",{a.set(a.ref(4),"available",false)}),
        D.command("Change","vendor:int",{
            a.set(a.ref(3),"vendor",a.arg("vendor")),
            a.guard(a.negate(a.lt(a.arg("vendor"),0)),"invalid vendor"),
        }),
    },
}
local function open(key) return S.open(arg[1],D.compose(setup,quote(key))) end
local function check(s,total,items)
    local prior=s:save()
    assert(s:query(1,"Discount",{})==total)
    assert(table.concat(s:query_items(1,"Discount.contributors",{}),",")==items and s:save()==prior)
end
local s=open("vendor")
check(s,3,"4,3")
assert(s:submit(1,"Close",{}))
check(s,5,"3,2")
assert(s:submit(1,"Change",{6}))
s=s:restore(s:save())
local before=s:save()
assert(not s:submit(1,"Change",{-1}) and s:save()==before)
check(s,2,"3")
assert(s:save()==s:replay():save())
local ok,why=pcall(open,"terms")
assert(not ok and why:find("requires a scalar field",1,true))
