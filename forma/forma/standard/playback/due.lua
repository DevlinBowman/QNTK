-- Index sleeping samples by their next host deadline. Indexed removal lets
-- cancellation discard a long sleep immediately, without leaving tombstones.
local Due = {}

-- A deadline and the host's compensated sum can round to adjacent doubles
-- when their origins differ. Compare at host clock precision, never a fixed dt.
function Due.reached(now, deadline)
    if deadline == math.huge then return false end
    return deadline <= now or deadline - now <= now * 2^-52
end

local function put(heap, i, node)
    heap[i], node.index = node, i
end

local function place(heap, i, node)
    local parent = math.floor(i / 2)
    if parent > 0 and heap[parent].due > node.due then
        repeat
            put(heap, i, heap[parent])
            i, parent = parent, math.floor(parent / 2)
        until parent == 0 or heap[parent].due <= node.due
    else
        while i * 2 <= #heap do
            local child = i * 2
            if heap[child + 1] and heap[child + 1].due < heap[child].due then child = child + 1 end
            if heap[child].due >= node.due then break end
            put(heap, i, heap[child])
            i = child
        end
    end
    put(heap, i, node)
end

function Due.remove(heap, node)
    if not node.index then return end
    local i, last = node.index, table.remove(heap)
    node.index, node.due = nil, nil
    if i <= #heap then place(heap, i, last) end
end

function Due.add(heap, node, time)
    Due.remove(heap, node)
    if time == math.huge then return end
    node.due = time
    place(heap, #heap + 1, node)
end

return Due
