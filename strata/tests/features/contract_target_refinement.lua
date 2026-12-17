-- A profile may add predicates to a registered selector. A sibling,
-- relationship traversal or lookalike declaration cannot replace it.
local S=require("lua.standard")
local define,filter=S.Symbols.define,S.Selection.filter
local unit=define("Concept","Unit")
local pool=define("Query","Pool",{result=unit})
local base=filter("Base",pool)
local child=filter("Child",base,{requires=define("Query","Allowed")})
local narrowed=filter("Narrowed",child,{concept=unit})
local sibling=filter("Sibling",pool)
local related=filter("Related",child,{via=pool})
local fake=define("Selector","Fake",{from=base,result=unit})
local selectors={Base=base,Child=child,Narrowed=narrowed,Sibling=sibling,Related=related,Fake=fake}
local target=S.Targets.bind("subject",base)

local function link(selected)
    local graph=S.Symbols.catalog{selectors=selectors}
    local scope=graph:scope(define("Ability","Example"))
    local input=S.Targets.link(scope,target,selectors,{[base]=selected})
    assert(scope.locals.subject==target)
    return input.selector
end

assert(link()==base.name and link(narrowed)==narrowed.name)
for _,invalid in ipairs({sibling,related,fake,filter("Child",base)}) do
    local ok,why=pcall(link,invalid)
    assert(not ok and why:find("refinement"),tostring(why))
end
