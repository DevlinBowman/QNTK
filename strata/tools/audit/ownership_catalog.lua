-- Measure the setup and inspection cost of a shared fact as independently
-- owned commands accumulate. A later grant must preserve every original use.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local Session=require("lua.strata")
local lib=assert(arg[1],"expected Strata library")

local function catalog(n)
    local fact=S.define("Fact","Delivered")
    local permission=S.define("Permission","Release")
    local defs={D.fact(fact,"")}
    for i=1,n do
        local owner=S.define("Action","Deliver"..i)
        defs[#defs+1]=D.command(owner,"",{a.emit(fact)})
    end
    local book=D.compose({entities={{id=1}},definitions=defs},R.permission(permission,""))
    return S.catalog():compile(book),fact,permission
end

local function measure(n)
    collectgarbage("collect")
    local start=os.clock()
    local base,fact,permission=catalog(n)
    local indexed=os.clock()
    local extended=R.extend(base,permission,{Open={priority=1,where=true}})
    local linked=os.clock()
    local session=Session.open(lib,extended)
    local opened=os.clock()
    local last=S.usersPage(session,fact,math.ceil(n/256))
    assert(last.total==n and last[#last].id=="Action.Deliver"..n)
    local page=os.clock()
    local users=S.usedBy(session,fact)
    local all=os.clock()
    assert(#users==n and users[1].id=="Action.Deliver1")
    assert(not base.records.SymbolProgram["Release.grant.Open"])
    assert(session:record("SymbolProgram","Release.grant.Open").id==permission.id)
    assert(session:submit(1,"Deliver"..n,{}))
    assert(session:occurrence(session:events(fact)[1]).symbol==fact.id)
    print(("%d\t%.2f\t%.2f\t%.2f\t%.3f\t%.3f"):format(n,
        1000*(indexed-start),1000*(linked-indexed),1000*(opened-linked),1000*(page-opened),1000*(all-page)))
end

print("uses\tsetup_ms\tgrant_ms\topen_ms\tlast_page_ms\tall_users_ms")
for _,n in ipairs({64,513,2048,4096}) do measure(n) end
