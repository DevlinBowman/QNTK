-- Exercise every exported signature, then check the contracts
-- supplied dynamically by a game, a generated call or a declaration scope.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local Content=require("lua.standard.content")
local Session=require("lua.strata")
local arguments=require("lua.authoring.arguments")
local C=require("tests.contracts.check")

local function audit(api,path)
    for key,fn in pairs(api) do
        local name=path.."."..key
        if type(fn)=="table" then
            audit(fn,name)
        elseif type(fn)=="function" then
            local signature=debug.getinfo(arguments.declaration(fn),"u")
            local inputs={}
            for i=1,signature.nparams do inputs[i]="input" end
            if fn==D.compose then inputs[1]={} end
            local ok,why=pcall(fn,unpack(inputs,1,signature.nparams+1))
            local failure=signature.isvararg and "entry at" or "arguments"
            assert(not ok and tostring(why):find(failure,1,true),name.." missed surplus argument")
        end
    end
end

audit(a,"a")
audit(S,"S")
audit(D,"D")
audit(R,"R")
audit(Content,"C")
assert(a.both==a["and"] and a.either==a["or"])
assert(S.Targets.bind==require("lua.standard.targets").bind)
assert(S.Selection.filter==require("lua.standard.selection").filter)

local fallback=a.guard(false,"requires approval")
local function surplus(fn,...) C.rejects("arguments (maximum",fn,...) end
surplus(a.both,true,true,false)
surplus(a.times,1,{},fallback)
surplus(a.may,"item",a.choose("choice",a.actor(),a.empty()),{},fallback)
surplus(a.actor,nil)
surplus(D.fact,"Approved","",fallback)
surplus(R.publish,{}, {},fallback)
local function assessment(check) return R.assessment("Ready","",{check}) end
for _,check in ipairs({{"ok",true,fallback=false},{name="ok",test=true,fallback=false}}) do
    C.rejects("unknown requirement field fallback",assessment,check)
end
C.rejects("origin requires a relation",assessment,{"ok",true,origin=a.actor()})
C.rejects("arguments require a bound requirement",assessment,{"ok",true,args={}})
C.rejects("expected one requirement",assessment,{"ok",false,bound={predicate=function() return true end}})
local mixed={permission="Permit",predicate=function() return false end}
C.rejects("expected one bound requirement",R.action,"Act",{requires={{"test",bound=mixed}},apply={}})
surplus(S.Definitions().field,S.Definitions(),"active","bool",false,{},fallback)
local graph=S.Symbols.catalog()
local action=S.Symbols.define("Action","Approve")
local scope=graph:scope(action)
surplus(graph.scope,graph,action,{},fallback)
surplus(scope.lower,scope,{},"body",fallback)
local bind=scope:application("cost",S.Symbols.define("Cost","Stamp"),{})
surplus(bind,"cost","payment",fallback)

local custom=S.Symbols.executable("Query","Custom",{
    build=function(self) return D.query(self,"item:bool","bool",a.arg("item")) end,
    call=function(self,item) return a.invoke(self,item) end,
})
surplus(custom,false,fallback)
surplus(custom.build,custom,fallback)
local query=D.export(custom:build())
local invoke=D.invoker(query)
surplus(invoke,true,false)
local book={entities={{id=1}},definitions={query}}
local named=Content.interface(book).Custom
surplus(named,{item=false},fallback)
C.rejects("expects named inputs",named,false)
C.equal("valid named false",named({item=false}).inputs[1],false)
C.equal("valid positional false",invoke(false).inputs[1],false)
C.equal("valid method false",custom(false).inputs[1],false)

-- A nil argument in a genuine variable-length list must survive long
-- enough to report its position. Omission and boolean false stay distinct.
C.rejects("entry at 2",a.invoke,"Custom",true,nil)
C.rejects("entry at 1",a.finish,nil)
C.rejects("entry at 2",a.dispatch,"Family",1,nil)
C.rejects("entry at 2",a.append,a.empty(),nil)
C.rejects("entry at 2",graph.declareAll,graph,{action},nil,{custom})
C.rejects("entry at 2",graph.provide,graph,custom,function() end,nil)
C.equal("omitted return",#a.finish().inputs,0)
C.equal("default ordinal",a.history("Entry").inputs[1],1)
C.equal("explicit ordinal",a.history("Entry",false).inputs[1],false)
C.equal("explicit cursor",a.events_by("Entry","key",1,nil,false).inputs[3],false)
C.equal("optional arguments",a.offer("Pick",a.actor(),a.empty()).op,"offer")

local function play(s)
    C.command(s,1,"Submit",{})
    local restored=C.recover(s)
    C.equal("retained false",C.only(restored,"Approved").active,0)
end
play(Session.open(arg[1],D.compose(book,{definitions={
    D.fact("Approved","active:bool"),
    D.command("Submit","",{a.emit("Approved",invoke(false))}),
}})))
