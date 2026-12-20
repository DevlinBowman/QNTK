-- Expose declaration handles and the native catalog's detached inspection views
-- through one standard authoring API.
local Symbol=require("lua.symbol")
local S={name=Symbol.name,define=Symbol.define,executable=Symbol.executable,binding=Symbol.binding,is=Symbol.is,bound=Symbol.bound}

S.expansions=require("lua.standard.symbols.expansions")
S.argument=require("lua.standard.symbols.applications").argument
function S.catalog(options)
    return require("lua.standard.symbols.catalog")(Symbol,options or {})
end

local function id(symbol)
    if type(symbol)=="string" then return symbol end
    assert(S.is(symbol),"expected a definition or qualified id")
    return symbol.id
end

-- Inspector-only provenance, detached before the ordinary native session opens.
function S.origins(book)
    local named = require("lua.standard.authoring.named")
    return require("lua.symbol.assembly").describe(book, named.describe)
end

function S.describe(session,symbol)
    return session:record("Symbol",id(symbol))
end

function S.usersPage(session,symbol,index)
    assert(type(index)=="number" and index>=1 and index%1==0,"invalid reference page")
    return session:record("SymbolUsers",index.."."..id(symbol))
end

function S.usedBy(session,symbol)
    local page=S.usersPage(session,symbol,1)
    local rows={}
    for index=1,page.pages do
        if index>1 then page=S.usersPage(session,symbol,index) end
        for _,row in ipairs(page) do rows[#rows+1]=row end
    end
    return rows
end

-- Keep catalog inspection on the session's detached execution evidence.
function S.explain(session,event,expected)
    return session:explain(event,expected)
end

return require("lua.authoring.arguments").exports("S.Symbols.",S)
