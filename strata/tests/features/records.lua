-- A prepared catalog preserves empty and mixed keys, rejects behavior and binds checkpoints to data.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local function game(row)
    return {entities={{id=1}},definitions={},records={Model={base=row}}}
end
local Symbol=require("lua.symbol")
local action=Symbol.define("Action","Transfer")
local concept=Symbol.define("Concept","Transfer")
local tagged=S.open(arg[1],game({terms={{operation=action,subject=concept}}}))
local function checkTerms(session)
    local term=session:record("Model","base").terms[1]
    assert(term.operation=="Action.Transfer" and term.subject=="Concept.Transfer")
    term.operation=nil
end
checkTerms(tagged)
checkTerms(tagged:restore(tagged:save()))
checkTerms(tagged:fork())
assert(not pcall(S.open,arg[1],game({input=Symbol.binding("item",concept)})))
assert(not pcall(S.open,arg[1],game({hidden=setmetatable({},{__metatable=false})})))
assert(not pcall(S.open,arg[1],game(action)))
local first=game({field={true,0,{},[0]=false,["0"]="word"}})
local s=S.open(arg[1],first)
first.records.Model.base.field[1]=false
local field=s:record("Model","base").field
assert(field[1] and field[2]==0 and not next(field[3]) and field[0]==false and field["0"]=="word")
assert(s:fork():record("Model","base").field[1])
local different=S.open(arg[1],first)
assert(not pcall(different.restore,different,s:save()))
assert(not pcall(D.compose,first,first))
assert(not pcall(S.open,arg[1],game({run=function() end})))
assert(not pcall(S.open,arg[1],game({n=1.5})))
assert(not pcall(s.record,s,"Model","unknown"))
