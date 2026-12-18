-- Isolate each visit's LÖVE operations and unwind any extra pushes left
-- by a throwing callback before returning control to the host.
return function(g, x, y, callback, ...)
    local depth = g.getStackDepth and g.getStackDepth()
    g.push("all")
    if x ~= 0 or y ~= 0 then g.translate(x, y) end
    local ok, problem = pcall(callback, ...)
    if depth then
        while g.getStackDepth() > depth do g.pop() end
    else
        g.pop()
    end
    if not ok then error(problem, 0) end
end
