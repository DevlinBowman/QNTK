-- A game can have choices forever and still lose every path to its end condition.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local s=S.open(arg[1],{entities={{id=1},{id=2}},fields={{"at","int",0}},definitions={
    D.command("Visit","n:int",{a.set(a.actor(),"at",a.arg("n"))}),
    D.command("Ask","",{a.let("amount",a.prompt("Count",a.ref(2),1,1))}),
}})
local function key(branch) return branch:get(1,"at") end
local function visit(n) return {actor=1,command="Visit",args={n}} end
local function model(branch)
    local n=key(branch)
    local commands=n==0 and {visit(3),visit(1)} or {visit(3-n)}
    return {actors={1,2},commands=commands,terminal=n==3,complete=true,automatic=0,wakeups=0}
end
local result=s:explore(model,{key=key,requireTerminal=true,states=4})
assert(result.exhaustive and result.states==4 and #result.findings==2)
assert(result.findings[1].path[1].args[1]==1 and result.findings[1].report.code=="progress.no_terminal_path")
assert(#s:explore(model,{key=key}).findings==0)
local short=s:explore(model,{key=key,requireTerminal=true,states=3})
assert(short.truncated and not short.exhaustive and #short.findings==0)
local function exit(branch)
    local spec=model(branch)
    if key(branch)==2 then spec.commands[2]=visit(0) end
    return spec
end
local open=s:explore(exit,{key=key,requireTerminal=true})
assert(open.exhaustive and #open.findings==0 and s:revision()==0)
assert(s:submit(1,"Ask",{}))
local missing=s:explore(function(branch)
    return {actors={1},terminal=not branch:pending_actor(),complete=true,automatic=0,wakeups=0}
end)
assert(missing.incomplete and missing.attempts==1 and #missing.findings==0 and s:pending_actor()==2)
