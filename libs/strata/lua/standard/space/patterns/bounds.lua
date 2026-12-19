-- Keep the geometry that produced a grid predicate through authoring.
-- Rewritten or unrelated expressions cannot inherit its search restriction.
local difference = require("lua.symbol.difference")
local snapshot = require("lua.symbol").snapshot
local origins = setmetatable({},{__mode="k"})
local M = {}

function M.mark(grid,test,bound)
    origins[test] = {grid=grid,expression=snapshot(test),bound=bound}
    return test
end

function M.get(grid,test)
    local origin = origins[test]
    if origin and origin.grid==grid and not difference(test,origin.expression) then
        return origin.bound
    end
end

return M
