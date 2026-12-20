-- A filter is a pure ordered query and a single-subject test. Neither
-- prompts. Declaration targets and resolution choices can consume it directly.
local a=require("lua.author")
local arguments=require("lua.authoring.arguments")
local unpackValues = table.unpack or rawget(_G, "unpack")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local History=require("lua.standard.history")
local Range=require("lua.standard.space.patterns.offset_range")
local predicate = require("lua.standard.rulebook.predicate")
local criterion = require("lua.standard.selection.criterion")
local M={}

local function conditions(spec,item,origin)
    local matches
    if spec.from and not spec.via then matches=conditions(spec.from,item,origin) end
    local function add(test)
        matches = predicate.combine(matches, test)
    end
    if spec.population then add(predicate.test(spec.population, origin, item)) end
    matches = predicate.restrict(spec, item, origin, matches, criterion.test)
    if spec.concept then add(spec.concept(item)) end
    if spec.relation then
        local actor=spec.relativeTo and a.get(origin,spec.relativeTo) or origin
        add(spec.relation(actor,item))
    end
    if spec.record then add(History.occurred(spec.record,item,origin)) end
    if spec.where then add(spec.where(item,origin)) end
    return matches
end

-- Each hop visits only the ordered children of a selected parent.
-- A member reachable by more than one route retains its first position.
function M.related(items,members,where)
    local source,item=a.var("related.source"),a.var("related.item")
    local children=members(source)
    if where then children=a.filter(children,"related.item",where(item,source)) end
    return a.flat_refs(items,"related.source",children,"distinct")
end

local function project(pool,origin,source)
    if pool.population then return a.entities() end
    if pool.pattern then return pool.pattern(origin,source) end
    if pool.anchor or pool.origin then return pool.query(origin) end
    return pool.query()
end

local function sourcePool(pool)
    while pool.from and not pool.via do pool=pool.from end
    return pool
end

-- Compile a complete path even if intermediate filters are private locals.
local function candidates(spec,origin,source)
    local pool=sourcePool(spec)
    local items
    if pool.any then
        items=a.empty()
        for _,part in ipairs(pool.any) do
            local branch=candidates(part,origin,source)
            items=a.union(items,branch)
        end
    elseif pool.via then
        local parents=candidates(pool.from,origin,source)
        items=M.related(parents,pool.via)
    else
        items=project(pool,origin,source)
    end
    local test=conditions(spec,a.var("candidate"),origin)
    if test~=nil then return a.filter(items,"candidate",test),pool,items end
    return items,pool,items
end

-- Check one subject against each source directly. The hover path never
-- needs to build a merged list just to ask whether one candidate belongs.
local function contains(spec,origin,source,item,pool,items)
    pool=pool or sourcePool(spec)
    local inside
    if pool.any then
        inside=false
        for _,part in ipairs(pool.any) do
            inside=a.either(inside,contains(part,origin,source,item))
        end
    elseif pool.population then inside = a.live(item)
    elseif pool.pattern then inside=Range.contains(pool.pattern,origin,item,source)
    elseif pool.container then inside=pool.container.contains(origin,item)
    elseif not pool.via and pool.query.contains then inside=pool.query.contains(item)
    else
        if not items then items=select(3,candidates(pool,origin,source)) end
        inside=a.contains(items,item)
    end
    local test=conditions(spec,item,origin)
    if test~=nil then inside=a.and_then(inside,test) end
    return inside
end

local function compile(spec,public)
    local origin,source=a.arg("origin"),a.arg("source")
    local item=a.arg("item")
    local items,pool,unfiltered=candidates(spec,origin,source)
    local inside=contains(spec,origin,source,item,pool,unfiltered)
    local params=spec.contextual and "origin:ref source:ref" or ""
    local function expose(def) return public and D.export(def) or def end
    return {definitions={
        expose(D.query(spec.items,params,"list",items)),
        expose(D.query(spec.matches,spec.contextual and params.." item:ref" or "item:ref","bool",inside)),
    }}
end

local constraints=require("lua.standard.selection.constraints")
local members=constraints.members

local function combined(parts)
    require("lua.sequence")(parts,"filters")
    assert(#parts>0,"expected at least one filter")
    local result={any={}}
    for i,part in ipairs(parts) do
        assert(S.is(part,"Selector") and part.items and not part.work,"expected an entity filter")
        if i==1 then result.result,result.anchor=part.result,part.anchor end
        assert(result.result==part.result,"filters return different types")
        assert(result.anchor==part.anchor,"filters require different anchors")
        result.contextual=result.contextual or part.contextual
        result.any[i]=part
    end
    return result
end

function M.define(name,from,filters)
    local union=type(from)=="table" and not S.is(from)
    if union then from=combined(from) end
    local container=S.is(from,"Zone") and from.owner and from
    local anchor=container and container.owner or (S.is(from,"Relation") and from.from)
    local population
    if S.is(from, "Concept") or (S.is(from, "Relation") and not from.members) then
        population = predicate.check(from)
    else
        from = members(from)
    end
    local pattern=S.is(from,"Pattern")
    local parent=S.is(from,"Selector") and from.items
    assert(population or union or pattern or S.is(from,"Query") or parent,"expected an ordered query, projection or filter")
    local result = population or from.result
    if S.is(population, "Relation") then result = population.to end
    assert(result, "missing filter result type")
    local query="Filter."..name
    local spec={result=result,anchor=anchor or from.anchor,container=container,build=compile,
        matches=S.define("Query",query..".matches",{returns="bool"}),
        call=function(self,origin,source)
            if not self.contextual then return self.items() end
            origin=origin or a.arg("origin")
            return self.items(origin,source or origin)
        end}
    if population then spec.population = population
    elseif union then spec.any=from.any
    elseif parent then spec.from=from
    elseif pattern then spec.pattern=from
    else spec.query=from end
    constraints.apply(spec,filters,parent or union)
    if spec.concept then
        assert(S.is(spec.concept,"Concept"),"expected a concept")
        local base=spec.concept
        while base and base~=spec.result do base=base.extends end
        if base then spec.result=spec.concept end
    end
    -- A global question (e.g. all players) remains valid after its source
    -- leaves play. Only filters that read an origin require a live reference.
    local relative = criterion.relative(spec.requires) or criterion.relative(spec.excludes)
    spec.contextual=not not (pattern or spec.origin or spec.anchor or spec.relation or spec.where or relative or
        (spec.record and spec.record.where) or ((parent or union) and from.contextual))
    spec.items=S.define("Query",query,{result=spec.result})
    return S.executable("Selector",name,spec)
end

-- Only a chain of predicate filters preserves the population and its
-- subject identity. Traversing a relationship changes that subject.
function M.refines(spec,base)
    while spec~=base do
        if not S.is(spec,"Selector") or spec.via then return false end
        if arguments.declaration(spec.build)~=compile then return false end
        spec=spec.from
    end
    return true
end

function M.candidates(spec,origin,source,item)
    if item and not spec.contextual then return spec.matches(item) end
    if item then return spec.matches(origin,source or origin,item) end
    return spec(origin,source)
end

function M.library(selectors,public)
    local keys,parts={},{}
    for key,spec in pairs(selectors or {}) do
        if spec.items and spec.build then keys[#keys+1]=key end
    end
    table.sort(keys)
    for _,key in ipairs(keys) do parts[#parts+1]=selectors[key]:build(public) end
    return D.compose({}, unpackValues(parts))
end

return M
