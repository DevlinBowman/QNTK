-- A shared property follows named arguments across unrelated signatures.
-- Reusing one call must leave its original arguments and its other inputs intact.
local S=require("lua.standard.symbols")
local C=require("lua.standard.content")
local D=require("lua.standard.definition")
local a=require("lua.author")

local function linked(lib,book,send,map)
    local graph=S.catalog()
    local owner=S.define("Action","Dispatch")
    local scope=graph:scope(owner)
    local bind=scope:application("steps.1",send,{role="effect"})
    bind("steps.1.body","apply")
    local call=scope:lower(a.invoke(send,3,a.ref(1)),"steps.1.body")
    local command=D.command(owner,"",{},"int",map(call))
    local game=graph:compile(D.compose(book,{definitions={command}}))
    local s=require("lua.strata").open(lib,game)
    assert(s:submit(1,"Dispatch",{})==6 and call.inputs[1]==3)
    for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
        local actual=host:latest("Send")
        assert(actual.application.owner==owner.id and actual.application.site=="steps.1")
        assert(actual.inputs.units==6 and actual.result==6)
    end
end

return function(lib)
    local send=S.define("Action","Send")
    local save=S.define("Action","Store")
    local rate=S.define("Property","rate",{input="units",actions={send,save}})
    local function units(action,params)
        return D.procedure(action,params,{},"int",a.arg("units"))
    end
    local book={entities={{id=1}},definitions={units(send,"units:int destination:ref"),units(save,"owner:ref units:int")}}
    local function double(field,n)
        assert(field==rate)
        return a.add(n,n)
    end
    local map=C.inputMapper(book,{rate},double)
    linked(lib,book,send,map)
    local original=a.invoke(send,2,a.ref(1))
    local other=a.invoke("Store",a.ref(1),3)
    local total=a.add(map(original),map(other))
    assert(original.inputs[1]==2 and other.inputs[2]==3)
    local game=D.compose(book,{definitions={D.command("Total","",{},"int",total)}})
    local s=require("lua.strata").open(lib,game)
    assert(s:submit(1,"Total",{})==10)
    local missing=S.define("Property","missing",{input="quota",actions={send}})
    assert(not pcall(C.inputMapper,book,{missing},double))
    assert(not pcall(C.inputMapper,book,{rate,rate},double))
    assert(not pcall(map,a.invoke(S.define("Action","Send"),2,a.ref(1))))
end
