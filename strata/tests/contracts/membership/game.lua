-- A depot can dispatch its own crates and receive returns. Deliberate
-- refusal after the handoff exercises rollback of storage and both facts.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")

return function(lib,seed)
    local group=S.Definitions()
    local depot=group:participants("Depot",{seats={1,2}})
    local crate=group:concept("Crate",{where=function(x) return a.negate(depot(x)) end})
    local function store(name,limit)
        return group:zone(name,{owner=depot,accepts=crate,exclusive="Location",visibility="self",capacity=limit})
    end
    local bay,van=store("Bay",3),store("Van",2)
    local setup={}
    for i=3,8 do setup[#setup+1]=bay.add(a.ref(i<=5 and 1 or 2),a.ref(i)) end
    local definitions={
        D.command("Stock","",setup),
        D.command("Mix","",{S.Zone.shuffle(bay,a.actor())}),
        D.command("AbortMix","",{S.Zone.shuffle(bay,a.actor()),a.guard(false,"abort")}),
    }
    local function route(name,source,target)
        local from=a.arg("from")
        local move=S.transfer(name,source,target,{requires={{"authority",a.eq(a.actor(),from)}}})
        local call=move.invoke(from,a.arg("to"),a.arg("member"))
        definitions[#definitions+1]=D.command(name.."Now",move.operation.params,{call})
        definitions[#definitions+1]=D.command(name.."Abort",move.operation.params,{call,a.guard(false,"abort")})
        return move
    end
    local send,back=route("Send",bay,van),route("Return",van,bay)
    local entities={}
    for id=1,8 do entities[id]={id=id} end
    local book=S.compose({entities=entities,seed=seed,definitions=definitions},group:library(),send,back)
    local s=engine.open(lib,book)
    assert(s:submit(1,"Stock",{}))
    return s,{Bay=bay,Van=van,Send=send,Return=back}
end
