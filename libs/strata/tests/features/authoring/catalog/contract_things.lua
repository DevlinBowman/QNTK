-- Thing declarations belong to one game and can refer to one another.
-- Only the initial state supplies runtime instances.
local S = require("lua.standard")
local game = S.Catalog()
local Product
Product = S.Thing(game,"Product") {
    size = S.ParameterInteger(1,10),
    contains = S.ParameterOptional(function(value,path) return Product.check(value,path) end),
}

local function bind(_,fields,resolve)
    if fields.contains then fields.contains = resolve(fields.contains) end
    return fields
end

local function rejected(data,message)
    local ok,err = pcall(function() Product:defineAll(data,bind) end)
    assert(not ok and tostring(err):find(message,1,true),tostring(err))
    assert(not game.Box and not game.Crate)
end
rejected({Box={size=2},Crate={size=4,typo=true}},"unknown parameter")
rejected({Box={size=2,contains="Crate"}},"references unknown Crate")
rejected({Box={size=2,contains="Box"}},"circular definition")
rejected({compile={size=2}},"duplicate game name")

local data = {Crate={size=4},Box={size=2,contains="Crate"}}
Product:defineAll(data,bind)
assert(game.Box.classification=="Thing" and game.Box.kind=="Concept")
assert(Product:items()[1]==game.Box and Product:code(game.Crate)==2)
assert(game.Box.contains==game.Crate and data.Box.contains=="Crate")
local original = game.Crate
data.Crate.size = 9
Product:variant(function(name,fields)
    if name=="Box" then fields.size = 3 end
end)
assert(game.Box.size==3 and game.Box.contains==game.Crate and game.Crate.size==4)
assert(not pcall(function() Product:code(original) end))

local book = game:compile{entities={{id=1}}}
local session = require("lua.strata").open(arg[1],book)
assert(#session:entities()==1)
assert(S.DescribeSymbol(session,game.Box.id) and S.DescribeSymbol(session,game.Crate.id))
assert(not pcall(function() Product:variant(function() end) end))
local other = S.Catalog()
S.Thing(other,"Product") {}:defineAll{Box={}}
assert(not pcall(function() Product:code(other.Box) end))
local restored = session:restore(session:save())
assert(#restored:entities()==1 and S.DescribeSymbol(restored,game.Crate.id))
