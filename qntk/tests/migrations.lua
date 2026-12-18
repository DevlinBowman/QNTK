-- Move a suspended courier request across a format boundary and exercise
-- failures before and after publication without ever replacing it with a new game.
local Q = require("qntk")
local courier = require("examples.strata.courier.game")
local D = require("lua.standard.definition")
local library = arg[1]
local M = Q.memoria
local backend = M.memory()
local options = {library=library,backend=backend}
local old = M.open {backend=backend,format="delivery-1"}
local source = Q.strata.open(library,courier.build())
assert(source:submit(1,"Dispatch",{3}))
assert(require("memoria.strata")(old,"parcel"):save(source))
local before = source:save()
local step = {rules=courier.build}
local game = {
    rules=courier.build,
    save={name="parcel",format="delivery-2",migrations={["delivery-1"]=step,other={rules=error,convert=error}}},
    surface={describe=function(id) return {name="Depot "..id} end},
}

local function fails(reason)
    local match,code,detail,issue = Q.match(game,options)
    assert(issue.code==code and issue.message==detail and issue.key=="parcel")
    assert(not match and code==reason and detail,tostring(code))
    assert(old:load("parcel")==before and not backend.files["parcel.pending"])
end

local function upgrade(legacy,empty)
    assert(legacy:save()==before and empty:revision()==0)
    return legacy
end

game.save.migrations["delivery-1"] = nil
fails("format")
game.save.migrations["delivery-1"] = step
step.convert = function()
    local _,missing = M.open {backend=M.memory()}:load("dependency")
    error(missing)
end
fails("callback")
step.convert = function() return nil,"refused" end
fails("callback")
step.convert = function()
    return Q.strata.open(library,{entities={{id=1}},definitions={D.command("Other","",{})}})
end
fails("callback")
step.convert = upgrade
game.seat = function() error("invalid participant") end
fails("callback")
game.seat = nil
local publish = backend.publish
backend.publish = function() return false end
fails("uncertain")
backend.publish = publish

local match = assert(Q.match(game,options))
assert(match.request and #match.answers==2 and match.session:save()==before)
assert(match:play(match.answers[1]))
local expected = match.session:save()
match:close()
step.rules,step.convert = error,error
local resumed = assert(Q.match(game,options))
assert(not resumed.request and resumed.session:save()==expected)
resumed:close()
print("QNTK migration preserved a pending decision, rejected invalid conversions and resumed after save")
