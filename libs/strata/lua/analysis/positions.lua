-- A game may supply a finite description of all state that affects future decisions.
-- Trace predecessors from terminal positions to distinguish a closed trap from a loop with an exit.
local M={}

function M.key(s,identify)
    if not identify then return end
    s.observing=true
    local id=identify(s)
    s.observing=nil
    assert(type(id)=="string" or (type(id)=="number" and id==id),"expected a position key")
    return id
end

function M.link(node,parent)
    if not node.parents then node.parents={} end
    node.parents[#node.parents+1]=parent
end

local function reach(nodes)
    local pending={}
    local function mark(node)
        if node.reachable then return end
        node.reachable=true
        pending[#pending+1]=node
    end
    for _,node in ipairs(nodes) do
        if node.terminal then mark(node) end
    end
    local i=1
    while pending[i] do
        for _,parent in ipairs(pending[i].parents or {}) do mark(parent) end
        i=i+1
    end
end

function M.verify(ctx,report)
    local result=ctx.result
    result.exhaustive=not (result.incomplete or result.truncated or result.external)
    if not result.exhaustive or not ctx.requireTerminal then return end
    reach(ctx.queue)
    for _,node in ipairs(ctx.queue) do
        if not node.reachable and node.viable>0 then
            report(ctx,node,{code="progress.no_terminal_path",category="progress",stage="analysis",
                revision=node.revision,message="No sequence of available inputs reaches a terminal position from here."})
        end
    end
end

return M
