-- Infer the committed signature from nested uses, even when the request
-- has extra validation inputs. A prebound context cannot be rebound.
local S=require("lua.standard")
local a=require("lua.author")
local C=require("tests.contracts.check")
local T=S.Targets
local one,two=a.ref(1),a.ref(2)
local function field(name,kind,value) return {name=name,type=kind,value=value} end
local function invalid(reason,row) C.rejects(reason,T.define,{context={row}}) end
for _,name in ipairs({false,"2piece"}) do invalid("invalid work input name",field(name,"ref",one)) end
for _,kind in ipairs({false,"bad type"}) do invalid("invalid work input type",field("slot",kind,one)) end
for _,name in ipairs({"targets","intent"}) do invalid("duplicate work input",field(name,"ref",one)) end
local start=field("start","ref",one)
C.rejects("duplicate work input",T.define,{context={start,start}})
local bound=T.define{context={start,field("source","ref",two)},origin="start",source="source"}
local view=bound:selectionContext(one)
C.equal("bound origin",view.origin,one)
C.equal("bound source",view.source,two)
C.equal("packed source",bound:pack()[2],two)
C.rejects("work inputs already bound",bound.pack,bound,{start=one})
local dynamic=T.define{context="origin:ref",origin="origin"}
C.equal("dynamic origin",dynamic:selectionContext(one,{origin=two}).origin,two)
local function install(defs,name,extra)
    local plan=T.define{}
    local spec={route=name,definitions=defs,commit=function() return {} end}
    for key,value in pairs(extra) do spec[key]=value end
    plan:install(spec)
end
local game={entities={{id=1},{id=2}},fields={{"n","int",0}},definitions={}}
install(game.definitions,"Empty",{forward=""})
install(game.definitions,"Blank",{values={}})
install(game.definitions,"Apply",{
    params="first:int unused:int last:int",
    commit=function()
        return {a.when(a.lt(0,a.arg("last")),{a.set(one,"n",a.sub(a.arg("last"),a.arg("first")))})}
    end,
})
local s=require("lua.strata").open(arg[1],game)
C.command(s,1,"Empty.play",{})
C.command(s,1,"Blank.play",{})
C.command(s,1,"Apply.play",{3,400,8})
C.equal("forwarded order",s:get(1,"n"),5)
local args=C.only(s,"Apply.commit")
C.equal("first argument",args.first,3)
C.equal("admission only",args.unused,nil)
C.equal("last argument",args.last,8)
C.recover(s)
