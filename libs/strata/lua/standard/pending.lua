-- Describe one view of the native pending list. Physical order, current
-- resolution and the right to respond remain independently observable.
local a=require("lua.author")
local D=require("lua.standard.definition")
local M={}

local selection=require("lua.standard.selection.pending")
M.domain,M.controller=selection.domain,selection.controller

M.interventions=require("lua.standard.pending.interventions")

-- A trusted reader may inspect a retired occurrence. A historical cutoff
-- must not expose a binding that had not yet been published.
function M.binding(session,actor,domain,work,through)
    local receipt=session:query(actor,domain.bound.name,{work})
    if receipt==0 then return nil end
    if through and through~=0 and session:position(receipt)>session:position(through) then return nil end
    local fields=session:occurrence(receipt,domain.binding).inputs
    return fields,receipt
end

local function position(r)
    local depth=a.arg("depth")
    if r.order=="newest" then return D.query(r.pending,"depth:int","event",a.work_at(depth)) end
    local index=a.add(a.sub(a.queued(),depth),1)
    return D.guarded_query(r.pending,"depth:int","event",a.between(depth,1,a.queued()),a.work_at(index),a.opening())
end

function M.include(game,view)
    local views=view.records and view.records.Pending
    assert(views and views[view.name],"expected a pending declaration")
    local installed=game.records and game.records.Pending
    if not installed or not installed[view.name] then return D.compose(game,view) end
    assert(installed[view.name]==views[view.name],"conflicting pending declaration "..view.name)
    return game
end

-- Bind calls to the compiled order and policy, including custom names.
function M.bind(view,name)
    local r=view.records.Pending[name]
    view.name=name
    function view.depth() return a.invoke(r.depth) end
    function view.busy() return a.invoke(r.busy) end
    function view.pending(depth) return a.invoke(r.pending,depth or 1) end
    if r.drain then
        function view.drain() return a.invoke(r.drain) end
        function view.resolve() return a.invoke(r.resolve) end
    end
    if r.priority then
        local policy=view.records.Priority[r.priority]
        view.pass=policy.pass
        function view.refresh() return a.invoke(policy.refresh) end
        function view.canDeclare() return a.invoke(policy.canDeclare) end
        function view.canPass() return a.invoke(policy.canPass) end
        function view.respond() return a.invoke(policy.respond) end
    end
    return view
end

function M.define(name,spec)
    spec=spec or {}
    local r={depth=name..".depth",pending=name..".pending",items=name..".items",
        order=spec.order or "newest",busy=name..".busy"}
    assert(r.order=="newest" or r.order=="oldest","invalid pending order")
    local function read(def) return spec.public and D.export(def) or def end
    return M.bind({records={Pending={[name]=r}},definitions={
        read(D.query(r.depth,"","int",a.queued())),read(position(r)),
        D.query(r.items,"","event_list",a.work_items(r.order)),
        D.query(r.busy,"","bool",a.lt(0,a.queued())),
    }},name)
end

function M.items(session,actor,view)
    local name=type(view)=="table" and view.name or view
    local r=session:record("Pending",name)
    local result={}
    for index,event in ipairs(session:query_items(actor,r.items,{})) do
        local row=session:work(event)
        row.work=event
        result[index]=row
    end
    return result
end

return require("lua.authoring.arguments").exports("S.Pending.",M)
