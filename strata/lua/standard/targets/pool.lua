-- A selector owns the population. A custom acceptance test can narrow it
-- for both discovery and validation, but cannot admit an unlisted subject.
local a=require("lua.author")
local pending=require("lua.standard.selection.pending")
local M={}

local function resolve(plan,chosen,name)
    if not name then return end
    if type(chosen)=="function" then return chosen(name) end
    return chosen and a.nth(chosen,plan.positions[name]) or a.arg(name)
end

function M:contextFor(input,context,chosen)
    local anchor=resolve(self,chosen,input.anchor)
    local ctx={read=context.read,refinement=self.refinements[input.name],origin=context.origin,source=context.source,controller=context.controller,
        anchor=anchor,exclude=resolve(self,chosen,input.exclude),dependency=resolve(self,chosen,input.source),input=input}
    if self.viewpoint and input.kind~="event" then
        local view=self.viewpoint(anchor or ctx.origin,ctx.source)
        ctx.origin,ctx.source=view.origin,view.source
    end
    return ctx
end

function M:matches(input,context,item,chosen)
    local ctx=self:contextFor(input,context,chosen)
    local selector=self.types[input.name]
    local valid
    if selector.pending then valid=pending.matches(selector,item,ctx.controller,input,ctx.dependency)
    elseif input.kind=="event" and self.accepts then valid=a.has_work(item)
    elseif self.membership then valid=self.membership(selector,ctx,item)
    else valid=a.contains(self.items(selector,ctx),item) end
    if self.accepts then valid=a.and_then(valid,self.accepts(selector,ctx,item)) end
    if ctx.exclude then return a.and_then(a.negate(a.eq(item,ctx.exclude)),valid) end
    return valid
end

local function narrowWork(plan,input,items,context)
    for _,event in ipairs(plan.events) do
        if event.input.source==input.name then
            local selector=plan.types[event.name]
            if selector.pending and plan.accepts then
                -- The indexed source query knows the domain but cannot see
                -- a local refinement. Require an actual matching occurrence.
                local function source() return a.var("target.source") end
                local matches=plan:matches(event.input,context,a.var("target.work"),source)
                items=a.filter(items,"target.source",a.any(a.work_items(),"target.work",matches))
            else
                local reduce=selector.pending and pending.narrow or plan.narrow
                if reduce then items=reduce(items,selector,event.input,context.controller) end
            end
        end
    end
    return items
end

local function population(plan,input,ctx,narrow)
    local selector=plan.types[input.name]
    local items=plan.items(selector,ctx)
    if ctx.exclude then items=a.distinct_options(a.list(ctx.exclude),items)
    else items=a.unique(items) end
    if plan.accepts then
        local key="target.accept."..input.name
        items=a.filter(items,key,plan.accepts(selector,ctx,a.var(key)))
    end
    if narrow then items=narrowWork(plan,input,items,ctx) end
    return items
end

-- Bind each possible answer once while checking its remaining constraints.
-- Independent children may use the same subject unless explicitly excluded.
local function options(plan,node,context,chosen,narrow,witness)
    local input=node.input
    local ctx=plan:contextFor(input,context,chosen)
    local items=population(plan,input,ctx,narrow)
    if #node.children==0 then
        if witness then return a.lt(0,a.count(items)) end
        return items
    end
    local key="target.option."..input.name
    local function path(name)
        if name==input.name then return a.var(key) end
        return resolve(plan,chosen,name)
    end
    local valid=true
    for _,child in ipairs(node.children) do
        valid=a.and_then(valid,options(plan,child,context,path,narrow,true))
    end
    if witness then return a.any(items,key,valid) end
    return a.filter(items,key,valid)
end

function M:pool(input,context,chosen,exclude,narrow)
    if input.kind~="event" then return options(self,self.dependencies[input.name],context,chosen,narrow) end
    local item=a.var("pendingItem")
    local valid=self:matches(input,context,item,chosen)
    if exclude then valid=a.and_then(a.negate(a.eq(item,exclude)),valid) end
    return a.filter(a.work_items(),"pendingItem",valid)
end

return M
