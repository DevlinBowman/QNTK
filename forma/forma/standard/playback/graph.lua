-- Lower sequence, joins and marker references to one acyclic dependency
-- graph. Reject competing writers before acquiring any presentation rights.
local Graph = {}

local function leaf(graph, handle, item, needs)
    assert(item.kind ~= "marker", "use F.after for marker dependencies")
    local node = {
        item = item, needs = needs, pending = #needs, edges = {}, order = #graph.nodes + 1,
    }
    graph.nodes[node.order] = node
    if item.kind == "view" then graph.targets[#graph.targets + 1] = item.target end
    if item.kind == "clip" then
        assert(not graph.sources[handle], "duplicate invocation")
        graph.sources[handle] = node
    elseif item.kind == "wait" then
        graph.signals[item.name] = false
    end
    return { { node = node } }
end

local function build(graph, handle, needs)
    local item = assert(graph.read(handle), "expected playback plan")
    if item.kind == "after" then
        local edges = { item.marker }
        for _, need in ipairs(needs) do edges[#edges + 1] = need end
        return build(graph, item.child, edges)
    end
    if not item.children then return leaf(graph, handle, item, needs) end
    local tails = {}
    for _, child in ipairs(item.children) do
        local ends = build(graph, child, needs)
        if item.kind == "sequence" then
            needs, tails = ends, ends
        else
            for _, edge in ipairs(ends) do tails[#tails + 1] = edge end
        end
    end
    return tails
end

local function connect(graph, node)
    if node.complete then return end
    assert(not node.visiting, "playback dependency cycle")
    node.visiting = true
    local complete = {}
    for _, edge in ipairs(node.needs) do
        local parent = assert(edge.node or graph.sources[edge.source], "missing marker invocation")
        connect(graph, parent)
        local spec = parent.item.spec
        assert(not (spec and spec.loop), "cannot wait on unbounded playback")
        if not edge.name or spec.marks[edge.name] == spec.duration then complete[parent] = true end
        for prior in pairs(parent.complete) do complete[prior] = true end
        local event = edge.name or false
        local receivers = parent.edges[event] or {}
        receivers[#receivers + 1] = node
        parent.edges[event] = receivers
    end
    node.complete, node.needs = complete, nil
    graph.ordered[#graph.ordered + 1] = node
end

local function outputs(graph, node, writers)
    local item = node.item
    if item.kind ~= "clip" then return end
    local target = item.target
    local previous = writers[target] or {}
    for name in pairs(item.spec.initial) do
        assert(not previous[name] or node.complete[previous[name]], "unordered writers for " .. name)
        previous[name] = node
    end
    writers[target] = previous
    for _, sample in ipairs({ item.spec.initial, item.spec.final }) do
        graph.outputs[#graph.outputs + 1] = { target = target, values = sample }
    end
end

function Graph.compile(read, handle)
    local graph = { read = read, nodes = {}, ordered = {}, targets = {}, sources = {},
        signals = {}, outputs = {} }
    build(graph, handle, {})
    for _, node in ipairs(graph.nodes) do connect(graph, node) end
    local writers = {}
    for _, node in ipairs(graph.ordered) do
        outputs(graph, node, writers)
        node.complete = nil
    end
    return graph
end

return Graph
